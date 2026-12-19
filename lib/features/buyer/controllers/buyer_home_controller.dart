import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/buyer_dashboard_model.dart';
import '../models/explore_property.dart';
import '../models/home_feed_model.dart';
import '../models/property_boosted.dart';
import '../models/property_category_filter.dart' hide Images;
import '../../../core/network/api_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/widgets/app_toast.dart';
import '../data/home_repository.dart';
import '../models/property_filter_model.dart';
import '../models/property_model.dart';
import '../models/testimonial_model.dart';
import '../models/cms_service_model.dart';
import '../data/services_repository.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/services/notification_service.dart';

/// GetX controller for the Buyer Home screen and saved properties workflow.
class BuyerHomeController extends GetxController {
  BuyerHomeController({HomeRepository? repository})
      : _homeRepository = repository ?? HomeRepository(ApiService.instance);

  final HomeRepository _homeRepository;
  HomeRepository get homeRepository => _homeRepository;
  final ServicesRepository _servicesRepository = ServicesRepository(ApiService.instance);
  final ApiService _apiService = ApiService.instance;


  // ---------------------------------------------------------------------
  // REACTIVE STATE
  // ---------------------------------------------------------------------

  /// Primary home-feed loading flag — drives the full-screen shimmer.
  final RxBool isLoading = true.obs;

  /// Error message for the primary home-feed call (null when there's none).
  final RxnString error = RxnString();

  // Data returned by each API endpoint. `Rxn<T>` = nullable reactive value.
  final Rxn<HomeFeedModel> homeFeed = Rxn<HomeFeedModel>();
  final RxBool isShowingFallbackFeed = false.obs;
  final RxString fallbackRequestedCity = ''.obs;
  final Rxn<BuerDashboardModel> dashboardHeader = Rxn<BuerDashboardModel>();
  final Rxn<ProperttCategoryFilter> categoryFilterData = Rxn<ProperttCategoryFilter>();
  final Rxn<ExploreNearbyData> exploreNearby = Rxn<ExploreNearbyData>();

  // Saved properties reactive state
  final RxList<dynamic> savedPropertiesList = <dynamic>[].obs;
  final RxBool savedPropertiesLoading = false.obs;
  // Saved property IDs ka track rakhne ke liye set
  final RxSet<String> savedPropertyIds = <String>{}.obs;

  // Independent loading flags — each secondary section loads on its own.
  final RxBool dashboardLoading = true.obs;
  final RxBool categoryFilterLoading = true.obs;
  final RxBool exploreLoading = true.obs;
  final Rxn<PropertyBoosted> boostedPropertiesData = Rxn<PropertyBoosted>();
  final RxBool boostedLoading = false.obs;

  // Active Promoted Properties & Partners from /v1/promotions/active/...
  final RxList<Map<String, dynamic>> activePromotedProperties = <Map<String, dynamic>>[].obs;
  final RxBool activePromotedLoading = false.obs;

  final RxList<Map<String, dynamic>> activePromotedPartners = <Map<String, dynamic>>[].obs;
  final RxBool activePartnersLoading = false.obs;

  // Community Testimonials reactive state
  final RxList<TestimonialModel> testimonials = <TestimonialModel>[].obs;
  final RxBool testimonialsLoading = false.obs;

  // CMS Services & Stories reactive state
  final RxList<CmsServiceModel> cmsServices = <CmsServiceModel>[].obs;
  final RxBool cmsServicesLoading = false.obs;

  // NOTE: boosted / newListings / popularAreas / agents — ye alag APIs se
  // nahi, sirf `/home/feed` (loadHomeFeed -> homeFeed) se aate hain. UI in
  // sections ke liye `isLoading` (home-feed ka loading state) use karti hai.

  /// Search radius (in meters) used for the Explore Nearby map. Changing
  /// this from the full-screen map re-fetches markers at the new radius.
  final RxInt exploreRadius = 3000.obs;

  // Search reactive state
  final RxList<dynamic> searchResultsList = <dynamic>[].obs;
  final RxBool searchLoading = false.obs;

  // Filter reactive state (GET /api/newproperties/filter)
  final RxList<PfPropertyData> filteredResultsList = <PfPropertyData>[].obs;

  // Multi-section synced Compare selection
  final RxList<String> comparePropertyIds = <String>[].obs;

  bool isCompareSelected(String id) =>
      id.isNotEmpty && comparePropertyIds.contains(id);

  void toggleCompareProperty(String id) {
    if (id.isEmpty) return;
    if (comparePropertyIds.contains(id)) {
      comparePropertyIds.remove(id);
    } else {
      if (comparePropertyIds.length >= 4) {
        AppToast.showInfo('You can compare up to 4 properties at once.');
        return;
      }
      comparePropertyIds.add(id);
    }
  }

  List<Map<String, dynamic>> getSelectedCompareProperties() {
    final all = getAllKnownProperties();
    final selected = <Map<String, dynamic>>[];
    for (final id in comparePropertyIds) {
      final match = all.firstWhereOrNull((p) =>
          (p['_id']?.toString() == id) ||
          (p['id']?.toString() == id) ||
          (p['propertyId']?.toString() == id));
      if (match != null) selected.add(match);
    }
    return selected;
  }

  // Distance calculation & nearest-first sorting
  double? computeDistanceKm(double? lat, double? lng) {
    final origin = userCoordinates.value;
    if (origin == null || lat == null || lng == null) return null;
    if (lat == 0.0 && lng == 0.0) return null;
    const r = 6371.0;
    final dLat = (lat - origin.latitude) * math.pi / 180.0;
    final dLng = (lng - origin.longitude) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(origin.latitude * math.pi / 180.0) *
            math.cos(lat * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  double? distanceKmForDynamic(dynamic item) {
    if (item == null) return null;
    double? toD(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }
    double? lat;
    double? lng;
    double? existing;
    if (item is Map) {
      lat = toD(item['latitude'] ?? item['lat'] ?? (item['location'] is Map ? item['location']['latitude'] : null));
      lng = toD(item['longitude'] ?? item['lng'] ?? (item['location'] is Map ? item['location']['longitude'] : null));
      existing = toD(item['distanceKm']);
    } else {
      try { lat = toD((item as dynamic).latitude); } catch (_) {}
      try { lng = toD((item as dynamic).longitude); } catch (_) {}
      try {
        final loc = (item as dynamic).location;
        if (lat == null && loc != null) lat = toD(loc.latitude);
        if (lng == null && loc != null) lng = toD(loc.longitude);
      } catch (_) {}
      try { existing = toD((item as dynamic).distanceKm); } catch (_) {}
    }
    return computeDistanceKm(lat, lng) ?? existing;
  }

  String? formatDistanceLabel(dynamic item) {
    final km = distanceKmForDynamic(item);
    if (km == null || km.isNaN || km.isInfinite) return null;
    return '${km.toStringAsFixed(1)} km';
  }

  final RxBool isManualCityMode = false.obs;
  final RxBool isAllCitiesMode = false.obs;

  String get activeUserCity {
    if (isAllCitiesMode.value) return '';
    final label = userCurrentLocation.value.trim();
    if (label.isNotEmpty &&
        label != 'Fetching location...' &&
        label != 'India' &&
        label != 'All Cities') {
      final first = label.split(',').first.trim().toLowerCase();
      if (first.isNotEmpty) return first;
    }
    if (isManualCityMode.value) return '';
    return homeFeed.value?.location?.city?.trim().toLowerCase() ?? '';
  }

  String get activeUserState {
    if (isAllCitiesMode.value || isManualCityMode.value) return '';
    final label = userCurrentLocation.value.trim();
    if (label.isNotEmpty &&
        label != 'Fetching location...' &&
        label != 'India' &&
        label != 'All Cities') {
      final parts = label.split(',');
      if (parts.length > 1) {
        final st = parts[1].trim().toLowerCase();
        if (st.isNotEmpty) return st;
      }
    }
    return homeFeed.value?.location?.state?.trim().toLowerCase() ?? '';
  }

  bool isBoostedOrFeaturedDynamic(dynamic item) {
    if (item == null) return false;
    if (item is Map) {
      if (item['isBoosted'] == true ||
          item['boosted'] == true ||
          item['isFeatured'] == true ||
          item['featured'] == true ||
          item['isPromoted'] == true) {
        return true;
      }
      final promo = item['promotions'];
      if (promo is List && promo.isNotEmpty) return true;
      if (promo is Map) {
        final boost = promo['boost'];
        if (boost is Map && boost['isActive'] == true) return true;
        if (promo['featured'] == true || promo['sponsored'] == true || promo['localityTop'] == true) return true;
      }
      return false;
    }
    try {
      final d = item as dynamic;
      if (d.isBoosted == true) return true;
    } catch (_) {}
    try {
      final d = item as dynamic;
      if (d.boosted == true) return true;
    } catch (_) {}
    try {
      final d = item as dynamic;
      if (d.isFeatured == true) return true;
    } catch (_) {}
    try {
      final d = item as dynamic;
      if (d.promotions != null) {
        final p = d.promotions;
        if (p is List && p.isNotEmpty) return true;
        if (p is Map && (p['boost']?['isActive'] == true || p['featured'] == true)) return true;
      }
    } catch (_) {}
    return false;
  }

  bool isItemInActiveLocation(dynamic item, {double maxRadiusKm = 100.0}) {
    if (item == null) return false;
    if (isAllCitiesMode.value) return true;
    final uCity = activeUserCity;
    final uState = activeUserState;
    final hasCoords = !isManualCityMode.value && userCoordinates.value != null;
    if (!hasCoords && uCity.isEmpty && uState.isEmpty) return true;

    double? km;
    if (!isManualCityMode.value) {
      km = distanceKmForDynamic(item);
      if (km != null && km <= maxRadiusKm) return true;
    }

    String propCity = '';
    String propState = '';
    String propAddress = '';
    bool sameCityFlag = false;

    if (item is Map) {
      final inner = item['property'] is Map ? item['property'] as Map : item;
      final locMap = inner['location'] is Map ? inner['location'] as Map : null;
      propCity = (inner['city'] ?? locMap?['city'] ?? '').toString().trim().toLowerCase();
      propState = (inner['state'] ?? locMap?['state'] ?? '').toString().trim().toLowerCase();
      propAddress = (inner['address'] ?? locMap?['address'] ?? inner['locality'] ?? locMap?['locality'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      sameCityFlag = inner['sameCity'] == true;
    } else {
      try { propCity = ((item as dynamic).city ?? '').toString().trim().toLowerCase(); } catch (_) {}
      try { propState = ((item as dynamic).state ?? '').toString().trim().toLowerCase(); } catch (_) {}
      try { propAddress = ((item as dynamic).address ?? (item as dynamic).locality ?? '').toString().trim().toLowerCase(); } catch (_) {}
      try {
        final loc = (item as dynamic).location;
        if (loc != null) {
          if (propCity.isEmpty) propCity = (loc.city ?? '').toString().trim().toLowerCase();
          if (propState.isEmpty) propState = (loc.state ?? '').toString().trim().toLowerCase();
          if (propAddress.isEmpty) propAddress = (loc.address ?? loc.locality ?? '').toString().trim().toLowerCase();
        }
      } catch (_) {}
      try { sameCityFlag = (item as dynamic).sameCity == true; } catch (_) {}
    }

    if (sameCityFlag) return true;
    if (uCity.isNotEmpty &&
        (propCity.contains(uCity) || (propCity.isNotEmpty && uCity.contains(propCity)) || propAddress.contains(uCity))) {
      return true;
    }
    if (uState.isNotEmpty &&
        propState.isNotEmpty &&
        (propState.contains(uState) || uState.contains(propState))) {
      return true;
    }
    // Keep items that have no location metadata at all (many popular areas,
    // agents and projects do not carry lat/lng or city). Dropping them made
    // whole home sections look empty once GPS location was resolved.
    final itemHasCoords = km != null;
    final hasRegionText =
        propCity.isNotEmpty || propState.isNotEmpty || propAddress.isNotEmpty;
    if (!itemHasCoords && !hasRegionText) return true;
    return false;
  }

  void sortDynamicListByDistance(List list) {
    list.sort((a, b) {
      final ba = isBoostedOrFeaturedDynamic(a) ? 0 : 1;
      final bb = isBoostedOrFeaturedDynamic(b) ? 0 : 1;
      if (ba != bb) return ba.compareTo(bb);
      final da = distanceKmForDynamic(a);
      final db = distanceKmForDynamic(b);
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
  }

  void filterAndSortByActiveLocation(List list, {double maxRadiusKm = 100.0}) {
    list.removeWhere((item) => !isItemInActiveLocation(item, maxRadiusKm: maxRadiusKm));
    sortDynamicListByDistance(list);
  }

  bool _isFeedEmpty(HomeFeedModel feed) {
    return (feed.recommendedProperties?.isEmpty ?? true) &&
        (feed.newListings?.isEmpty ?? true) &&
        (feed.boostedProperties?.isEmpty ?? true) &&
        (feed.popularNearLocation?.isEmpty ?? true) &&
        (feed.projects?.isEmpty ?? true);
  }

  List<String> get fallbackActiveCities {
    final feed = homeFeed.value;
    if (feed == null) return const [];
    final cities = <String>{};
    void addCity(String? raw) {
      final c = raw?.trim() ?? '';
      if (c.isNotEmpty && c.toLowerCase() != 'india') {
        cities.add(c);
      }
    }

    for (final p in feed.recommendedProperties ?? const []) {
      addCity(p.city);
    }
    for (final p in feed.newListings ?? const []) {
      addCity(p.city);
    }
    for (final p in feed.popularNearLocation ?? const []) {
      addCity(p.city);
    }
    for (final p in feed.boostedProperties ?? const []) {
      addCity(p.city);
    }
    for (final p in feed.projects ?? const []) {
      addCity(p.location?.city);
    }
    return cities.take(6).toList();
  }

  void _sortFeedByDistance(HomeFeedModel feed) {
    if (feed.recommendedProperties != null) filterAndSortByActiveLocation(feed.recommendedProperties!);
    if (feed.popularNearLocation != null) filterAndSortByActiveLocation(feed.popularNearLocation!, maxRadiusKm: 50.0);
    if (feed.niwasAiSuggestedProperties != null) filterAndSortByActiveLocation(feed.niwasAiSuggestedProperties!);
    if (feed.propertyStories != null) filterAndSortByActiveLocation(feed.propertyStories!);
    if (feed.boostedProperties != null) filterAndSortByActiveLocation(feed.boostedProperties!);
    if (feed.newListings != null) filterAndSortByActiveLocation(feed.newListings!);
    if (feed.projects != null) filterAndSortByActiveLocation(feed.projects!);
    if (feed.popularAreas != null) filterAndSortByActiveLocation(feed.popularAreas!);
    if (feed.agents != null) filterAndSortByActiveLocation(feed.agents!);
  }
  final RxBool filterLoading = false.obs;
  final RxBool isFilterApplied = false.obs;
  final Rxn<PfAppliedFilters> currentAppliedFilters = Rxn<PfAppliedFilters>();
  final RxnString filterError = RxnString();

  /// Buyer's first name, shown in the header greeting/avatar initials.
  final RxString buyerName = 'Guest'.obs;

  /// Selected bottom-navigation tab index.
  final RxInt bottomNavIndex = 0.obs;

  /// Currently active category chip (Buy/Rent/Plot/Commercial), or null.
  final RxnString selectedCategoryTab = RxnString();

  /// Real-time or detected user location for the home header.
  final RxString userCurrentLocation = 'Fetching location...'.obs;

  // Notifications reactive state
  final RxList<dynamic> notificationsList = <dynamic>[].obs;
  final RxInt unreadNotificationsCount = 0.obs;
  final RxBool notificationsLoading = false.obs;

  // User Profile Avatar reactive state (synced across Home and Profile screens)
  final RxString userAvatarLocalPath = ''.obs;
  final RxString userAvatarNetworkUrl = ''.obs;

  /// User coordinates for map & distance calculations
  final Rxn<LatLng> userCoordinates = Rxn<LatLng>();

  /// Map type for home screen map view (Normal / Satellite)
  final Rx<MapType> homeMapType = MapType.normal.obs;

  void toggleHomeMapType() {
    homeMapType.value = homeMapType.value == MapType.normal
        ? MapType.hybrid
        : MapType.normal;
  }

  /// True once the device GPS gave us a real city. After that, stale profile
  /// locations from the backend (e.g. old Maharashtra address) must NOT override it.
  bool _gpsLocationResolved = false;
  bool _fetchingLocation = false;
  String? _lastFeedCity;

  // ---------------------------------------------------------------------
  // LIFECYCLE
  // ---------------------------------------------------------------------

  @override
  void onInit() {
    super.onInit();
    Future.microtask(() async {
      final role = (await StorageService.instance.role ?? '').trim().toLowerCase();
      // Skip buyer-only API calls when logged in as seller/partner/agent.
      if (role.isNotEmpty && role != 'buyer') {
        isLoading.value = false;
        dashboardLoading.value = false;
        categoryFilterLoading.value = false;
        exploreLoading.value = false;
        return;
      }

      // ⚡ Instant Cache Hydration: Render immediately without showing loaders
      _loadCachedHomeFeed();
      _loadBuyerNameAndSavedProperties();
      loadUserAvatar();
      fetchNotifications(silent: true);

      // Subscribe to buyer FCM topics + register device with backend only when active role is buyer
      final activeRole = ((await StorageService.instance.role) ?? '').trim().toLowerCase();
      if (activeRole.isEmpty || activeRole == 'buyer') {
        final uid = await StorageService.instance.userId;
        NotificationService.instance.syncRoleTopics(
          role: 'buyer',
          userId: uid,
        );
        // ✅ Register FCM device token with backend
        NotificationService.instance.registerDeviceAfterLogin();
      }

      // Load home feed and secondary sections immediately. GPS runs in
      // parallel so a slow location fix never delays fresh data.
      loadAllApiSections();
      final locationFuture = fetchUserLocation();
      await loadHomeFeed();
      await locationFuture;
      // If GPS resolved a city after the feed request started, refresh once
      // so results match the real city.
      final gpsCity = activeUserCity;
      if (_gpsLocationResolved &&
          gpsCity.isNotEmpty &&
          gpsCity != (_lastFeedCity ?? '')) {
        loadHomeFeed();
      }
    });
  }

  /// Instant offline / cached data loader — eliminates full-screen shimmers on revisit
  Future<void> _loadCachedHomeFeed() async {
    try {
      final cached = await StorageService.instance.getCachedHomeFeed();
      if (cached != null) {
        homeFeed.value = HomeFeedModel.fromJson(cached);
        isLoading.value = false;
        dashboardLoading.value = false;
        categoryFilterLoading.value = false;
        exploreLoading.value = false;
      }
    } catch (_) {}
  }

  /// Returns all cached and loaded properties from home feed, filters, boosted, and saved lists
  List<Map<String, dynamic>> getAllKnownProperties() {
    final List<Map<String, dynamic>> allProps = [];
    final Set<String> seenIds = {};

    void addProp(dynamic item) {
      if (item == null) return;
      Map<String, dynamic>? map;
      if (item is PfPropertyData) {
        map = item.toJson();
        map['_id'] = item.sId ?? item.propertyId;
        map['propertyId'] = item.propertyId ?? item.sId;
        map['title'] = item.title;
        map['name'] = item.title;
        map['area'] = item.superBuiltupArea != null ? '${item.superBuiltupArea} sqft' : null;
        map['isCompared'] = item.isCompared;
        map['isVerified'] = item.propertyVerificationStatus?.toString().toLowerCase() == 'verified';
      } else if (item is Map<String, dynamic>) {
        map = item;
      } else if (item is Map) {
        map = Map<String, dynamic>.from(item);
      } else {
        try {
          final m = PropertyModel.fromDynamic(item);
          if (m.isNotEmpty) map = m.toJson();
        } catch (_) {}
      }

      if (map != null) {
        // Skip empty/ghost records that have no title/name (e.g., unwrapped saved wrappers or stubs)
        final rawTitle = (map['title'] ?? map['name'] ?? map['propertyName'] ?? '').toString().trim();
        if (rawTitle.isEmpty) return;

        final id = (map['_id'] ?? map['id'] ?? map['propertyId'] ?? map['propertyCode'] ?? '').toString().trim();
        if (id.isNotEmpty) {
          if (!seenIds.contains(id)) {
            seenIds.add(id);
            allProps.add(map);
          }
        }
      }
    }

    // 1. From filteredResultsList
    for (final p in filteredResultsList) {
      addProp(p);
    }
    // 2. From homeFeed
    final hf = homeFeed.value;
    if (hf != null) {
      for (final p in hf.recommendedProperties ?? []) {
        addProp(p.toJson());
      }
      for (final p in hf.popularNearLocation ?? []) {
        addProp(p.toJson());
      }
      for (final p in hf.niwasAiSuggestedProperties ?? []) {
        addProp(p.toJson());
      }
      for (final p in hf.propertyStories ?? []) {
        addProp(p.toJson());
      }
      for (final p in hf.boostedProperties ?? []) {
        addProp(p.toJson());
      }
      for (final p in hf.newListings ?? []) {
        addProp(p.toJson());
      }
    }
    // 3. From boosted
    final bp = boostedPropertiesData.value?.properties;
    if (bp != null) {
      for (final p in bp) {
        addProp(p.toJson());
      }
    }
    // 4. From saved (unwrap nested property / propertySnapshot so wrapper docs never appear as blank cards)
    for (final item in savedPropertiesList) {
      if (item is Map) {
        final nested = item['property'] is Map
            ? Map<String, dynamic>.from(item['property'] as Map)
            : (item['propertySnapshot'] is Map
                ? Map<String, dynamic>.from(item['propertySnapshot'] as Map)
                : Map<String, dynamic>.from(item));
        final propId = (nested['_id'] ?? item['propertyId'] ?? nested['propertyId'] ?? '').toString().trim();
        if (propId.isNotEmpty && (nested['_id']?.toString().trim().isEmpty ?? true)) {
          nested['_id'] = propId;
        }
        addProp(nested);
      } else {
        addProp(item);
      }
    }
    // 5. From active promoted & category filter results
    for (final item in activePromotedProperties) {
      final p = item['property'] is Map ? item['property'] : item;
      addProp(p);
    }
    for (final p in categoryFilterData.value?.properties ?? const []) {
      addProp(p.toJson());
    }

    return allProps;
  }

  /// GET /properties/search/list?keyword=value
  Future<void> searchProperties(String keyword) async {
    final q = keyword.trim().toLowerCase();
    if (q.isEmpty) {
      searchResultsList.clear();
      searchLoading.value = false;
      return;
    }

    // 1. INSTANT LOCAL FILTER (Fast instant response when typing 2+ chars)
    final allKnown = getAllKnownProperties();
    final localMatches = allKnown.where((prop) {
      final title = (prop['title'] ?? prop['name'] ?? prop['propertyName'] ?? '').toString().toLowerCase();
      final locality = (prop['locality'] ?? prop['subLocality'] ?? '').toString().toLowerCase();
      final city = (prop['city'] ?? '').toString().toLowerCase();
      final address = (prop['address'] ?? prop['fullAddress'] ?? '').toString().toLowerCase();
      final category = (prop['category'] ?? prop['propertyType'] ?? '').toString().toLowerCase();
      final desc = (prop['description'] ?? '').toString().toLowerCase();
      final code = (prop['propertyCode'] ?? prop['propertyId'] ?? '').toString().toLowerCase();

      return title.contains(q) ||
          locality.contains(q) ||
          city.contains(q) ||
          address.contains(q) ||
          category.contains(q) ||
          desc.contains(q) ||
          code.contains(q);
    }).toList();

    // Show local matches instantly
    if (localMatches.isNotEmpty) {
      searchResultsList.value = localMatches;
    }

    // 2. Query backend API in parallel and merge
    searchLoading.value = searchResultsList.isEmpty;
    try {
      final response = await _apiService.get(
        ApiConstants.searchProperties,
        queryParameters: {'keyword': keyword},
      );
      final data = response.data;
      if (data is Map && data['success'] == true) {
        final apiList = (data['data'] ?? data['properties'] ?? []) as List<dynamic>;
        if (apiList.isNotEmpty) {
          final Set<String> seenIds = {};
          final List<dynamic> merged = [];
          for (final item in apiList) {
            final id = item is Map ? (item['_id'] ?? item['id'] ?? item['propertyId'])?.toString() : null;
            if (id != null && id.isNotEmpty) seenIds.add(id);
            merged.add(item);
          }
          for (final item in localMatches) {
            final id = (item['_id'] ?? item['id'] ?? item['propertyId'])?.toString();
            if (id != null && id.isNotEmpty && !seenIds.contains(id)) {
              seenIds.add(id);
              merged.add(item);
            }
          }
          searchResultsList.value = merged;
        } else if (localMatches.isNotEmpty) {
          searchResultsList.value = localMatches;
        } else {
          searchResultsList.clear();
        }
      } else if (localMatches.isNotEmpty) {
        searchResultsList.value = localMatches;
      } else {
        searchResultsList.clear();
      }
    } catch (_) {
      if (localMatches.isNotEmpty) {
        searchResultsList.value = localMatches;
      } else {
        searchResultsList.clear();
      }
    } finally {
      searchLoading.value = false;
    }
  }

  /// GET /api/newproperties/filter
  Future<void> applyPropertyFilters({
    String? city,
    String? category,
    String? transactionType,
    String? status,
    String? propertyVerificationStatus,
    num? minPrice,
    num? maxPrice,
  }) async {
    filterLoading.value = true;
    filterError.value = null;
    try {
      final result = await _homeRepository.getNewPropertiesFilter(
        city: city,
        category: category,
        transactionType: transactionType,
        status: status,
        propertyVerificationStatus: propertyVerificationStatus,
        minPrice: minPrice,
        maxPrice: maxPrice,
      );
      final rawFiltered = List<PfPropertyData>.from(result.data ?? result.properties ?? []);
      sortDynamicListByDistance(rawFiltered);
      filteredResultsList.value = rawFiltered;
      currentAppliedFilters.value = result.appliedFilters;
      isFilterApplied.value = true;
    } on HomeFeedException catch (e) {
      filteredResultsList.clear();
      filterError.value = e.message;
    } catch (_) {
      filteredResultsList.clear();
      filterError.value = 'Could not apply filters. Try again.';
    } finally {
      filterLoading.value = false;
    }
  }

  /// Clears active filters and returns the screen to its default state.
  void clearPropertyFilters() {
    filteredResultsList.clear();
    currentAppliedFilters.value = null;
    isFilterApplied.value = false;
    filterError.value = null;
  }

  Future<void> _loadBuyerNameAndSavedProperties() async {
    await _loadBuyerName();

    // Buyer ID fetch karke backend saved properties sync karo
    String? buyerId = await StorageService.instance.buyerId;
    if (buyerId == null || buyerId.isEmpty) {
      buyerId = await StorageService.instance.userId;
    }
    if (buyerId == null || buyerId.isEmpty) {
      final raw = await SecureStorageService.instance.getUserData();
      if (raw != null && raw.isNotEmpty) {
        try {
          final user = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          buyerId = user['id']?.toString() ?? user['_id']?.toString() ?? user['buyerId']?.toString();
        } catch (_) {}
      }
    }
    if (buyerId != null && buyerId.isNotEmpty) {
      await fetchSavedProperties(buyerId);
    }
  }

  /// Fetches the user's current city/state from header, feed, local storage,
  /// or live device GPS via [LocationService].
  Future<void> fetchUserLocation() async {
    if (_fetchingLocation) return;
    _fetchingLocation = true;
    try {
      await _fetchUserLocationInternal();
    } finally {
      _fetchingLocation = false;
    }
  }

  Future<void> _fetchUserLocationInternal() async {
    // 1. Try live GPS capture via LocationService for accurate coordinates & location
    try {
      final locResult = await LocationService().getCurrentLocation();
      userCoordinates.value = LatLng(locResult.latitude, locResult.longitude);
      try {
        await StorageService.instance.saveLastKnownCoordinates(
          latitude: locResult.latitude,
          longitude: locResult.longitude,
        );
      } catch (_) {}
      if (locResult.city.isNotEmpty) {
        _gpsLocationResolved = true;
        userCurrentLocation.value = locResult.state.isNotEmpty
            ? '${locResult.city}, ${locResult.state}'
            : locResult.city;
        unawaited(NotificationService.instance.subscribeToPropertyAlerts(city: locResult.city));
        return;
      }
    } catch (_) {}

    // 2. Last known device coordinates (device truth beats stale backend profile location)
    try {
      final coords = await StorageService.instance.getLastKnownCoordinates();
      if (coords != null) {
        userCoordinates.value = LatLng(coords.latitude, coords.longitude);
        final placemarks = await Geocoding().placemarkFromCoordinates(coords.latitude, coords.longitude);
        if (placemarks.isNotEmpty) {
          final p = placemarks.first;
          final city = p.locality ?? p.subAdministrativeArea ?? '';
          final state = p.administrativeArea ?? '';
          if (city.isNotEmpty) {
            _gpsLocationResolved = true;
            userCurrentLocation.value = state.isNotEmpty ? '$city, $state' : city;
            return;
          }
        }
      }
    } catch (_) {}

    // 3. Check if dashboardHeader has city
    final headerCity = dashboardHeader.value?.location?.city;
    if (headerCity != null && headerCity.isNotEmpty) {
      final state = dashboardHeader.value?.location?.state ?? '';
      userCurrentLocation.value = state.isNotEmpty ? '$headerCity, $state' : headerCity;
      return;
    }

    // 3. Check if homeFeed has city
    final feedCity = homeFeed.value?.location?.city;
    if (feedCity != null && feedCity.isNotEmpty) {
      final state = homeFeed.value?.location?.state ?? '';
      userCurrentLocation.value = state.isNotEmpty ? '$feedCity, $state' : feedCity;
      return;
    }

    // 4. Check locally persisted location
    try {
      final loc = await StorageService.instance.location;
      if (loc != null && loc['city'] != null && loc['city'].toString().isNotEmpty) {
        final city = loc['city'].toString();
        final state = loc['state']?.toString() ?? '';
        userCurrentLocation.value = state.isNotEmpty ? '$city, $state' : city;
        return;
      }
    } catch (_) {}

    // 6. Default fallback if still unresolved
    if (userCurrentLocation.value == 'Fetching location...') {
      userCurrentLocation.value = 'India';
    }
  }

  // ---------------------------------------------------------------------
  // LOADERS
  // ---------------------------------------------------------------------

  /// Reads the cached user object from secure storage just to get a name
  /// to show immediately, before the dashboard-header API responds.
  Future<void> _loadBuyerName() async {
    final raw = await SecureStorageService.instance.getUserData();
    if (raw == null || raw.isEmpty) return;
    try {
      final user = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final name = (user['name'] as String?)?.trim();
      if (name != null && name.isNotEmpty) {
        buyerName.value = name.split(' ').first;
      }
    } catch (_) {
      // Ignore malformed cached user data — fall back to "Guest".
    }
  }

  Future<void> switchToLocationSelection(String result) async {
    clearPropertyFilters();
    final trimmed = result.trim();
    if (trimmed == '__USE_GPS__') {
      isManualCityMode.value = false;
      isAllCitiesMode.value = false;
      _gpsLocationResolved = false;
      userCurrentLocation.value = 'Fetching location...';
      await fetchUserLocation();
    } else if (trimmed.isEmpty || trimmed.toLowerCase() == 'all cities') {
      isManualCityMode.value = false;
      isAllCitiesMode.value = true;
      userCurrentLocation.value = 'All Cities';
    } else {
      isAllCitiesMode.value = false;
      isManualCityMode.value = true;
      userCurrentLocation.value = trimmed;
    }
    await loadHomeFeed();
    loadAllApiSections();
  }

  /// 1. GET /api/v1/home/feed — the primary/blocking call for this screen.
  Future<void> loadHomeFeed() async {
    if (homeFeed.value == null) {
      isLoading.value = true;
    }
    error.value = null;
    try {
      double? lat;
      double? lng;
      String? city;
      if (isAllCitiesMode.value) {
        lat = null;
        lng = null;
        city = null;
      } else if (isManualCityMode.value) {
        lat = null;
        lng = null;
        city = userCurrentLocation.value.split(',').first.trim();
      } else {
        lat = userCoordinates.value?.latitude;
        lng = userCoordinates.value?.longitude;
        final locLabel = userCurrentLocation.value.trim();
        if (locLabel.isNotEmpty &&
            locLabel != 'Fetching location...' &&
            locLabel != 'India' &&
            locLabel != 'All Cities') {
          city = locLabel.split(',').first.trim();
        }
        if (city == null || city.isEmpty) {
          try {
            final loc = await StorageService.instance.location;
            final savedCity = loc?['city']?.toString().trim() ?? '';
            if (savedCity.isNotEmpty) city = savedCity;
          } catch (_) {}
        }
        if (lat == null || lng == null) {
          try {
            final coords = await StorageService.instance.getLastKnownCoordinates();
            if (coords != null) {
              lat = coords.latitude;
              lng = coords.longitude;
              userCoordinates.value = LatLng(lat, lng);
            }
          } catch (_) {}
        }
      }
      _lastFeedCity = city;
      final feed = await _homeRepository.getHomeFeed(
        latitude: lat,
        longitude: lng,
        city: city,
      );

      HomeFeedModel effectiveFeed = feed;
      if (city != null && city.isNotEmpty && _isFeedEmpty(feed)) {
        fallbackRequestedCity.value = city;
        try {
          final allFeed = await _homeRepository.getHomeFeed();
          if (!_isFeedEmpty(allFeed)) {
            effectiveFeed = allFeed;
            isShowingFallbackFeed.value = true;
          } else {
            isShowingFallbackFeed.value = false;
          }
        } catch (_) {
          isShowingFallbackFeed.value = false;
        }
      } else {
        isShowingFallbackFeed.value = false;
        fallbackRequestedCity.value = '';
      }

      _sortFeedByDistance(effectiveFeed);
      homeFeed.value = effectiveFeed;
      isLoading.value = false;

      // Save to local cache for instant zero-shimmer render on reopen
      try {
        await StorageService.instance.saveCachedHomeFeed(jsonEncode(effectiveFeed.toJson()));
      } catch (_) {}
      if (!_gpsLocationResolved &&
          (userCurrentLocation.value == 'Fetching location...' || userCurrentLocation.value == 'India')) {
        final loc = effectiveFeed.location;
        if (loc?.city != null && loc!.city!.isNotEmpty) {
          userCurrentLocation.value = loc.state?.isNotEmpty == true ? '${loc.city}, ${loc.state}' : loc.city!;
        }
      }
      if (userCoordinates.value == null && effectiveFeed.location?.latitude != null && effectiveFeed.location?.longitude != null) {
        final dLat = (effectiveFeed.location!.latitude as num).toDouble();
        final dLng = (effectiveFeed.location!.longitude as num).toDouble();
        if (dLat != 0.0 && dLng != 0.0) {
          userCoordinates.value = LatLng(dLat, dLng);
        }
      }
      loadExploreNearby();
    } on HomeFeedException catch (e) {
      error.value = e.message;
      isLoading.value = false;
    } catch (_) {
      error.value = 'Something went wrong while loading the home feed.';
      isLoading.value = false;
    }
  }

  /// Kicks off remaining secondary API calls independently (in parallel).
  /// Boosted / new-listings / popular-areas / nearby-agents ab is function
  /// se call nahi hote — woh sab `homeFeed` (loadHomeFeed) se hi milte hain,
  /// taaki UI aur terminal ka data hamesha same/single-source rahe.
  void loadAllApiSections() {
    loadDashboardHeader();
    loadCategoryFilter();
    loadBoostedProperties();
    loadActivePromotions();
    loadTestimonials();
    loadCmsServices();
  }

  /// GET /api/v1/promotions/active/properties & /active/partners
  Future<void> loadActivePromotions() async {
    activePromotedLoading.value = true;
    activePartnersLoading.value = true;
    try {
      final futures = await Future.wait([
        _homeRepository.getActivePromotedProperties(),
        _homeRepository.getActivePromotedPartners(),
      ]);
      final merged = <Map<String, dynamic>>[];
      final seenIds = <String>{};
      for (final item in futures[0]) {
        final prop = item['property'] is Map ? item['property'] as Map : item;
        final id = (prop['_id'] ?? prop['id'] ?? prop['propertyId'] ?? '').toString();
        if (id.isNotEmpty && seenIds.contains(id)) continue;
        if (id.isNotEmpty) seenIds.add(id);
        merged.add(item);
      }
      filterAndSortByActiveLocation(merged);
      final partnerList = List<Map<String, dynamic>>.from(futures[1]);
      filterAndSortByActiveLocation(partnerList);
      activePromotedProperties.assignAll(merged);
      activePromotedPartners.assignAll(partnerList);
    } catch (_) {
    } finally {
      activePromotedLoading.value = false;
      activePartnersLoading.value = false;
    }
  }

  /// GET /api/v1/cms/services/public
  Future<void> loadCmsServices() async {
    cmsServicesLoading.value = true;
    try {
      final list = await _servicesRepository.getPublicServices();
      cmsServices.value = list;
    } catch (_) {
      cmsServices.value = [];
    } finally {
      cmsServicesLoading.value = false;
    }
  }

  /// Submit Service Inquiry / Booking Lead to Admin
  Future<bool> submitServiceLead({
    required String name,
    required String phone,
    required String serviceName,
    required String actionType,
    String? email,
    String? notes,
  }) async {
    return await _servicesRepository.submitServiceLead(
      name: name,
      phone: phone,
      serviceName: serviceName,
      actionType: actionType,
      email: email,
      notes: notes,
    );
  }


  /// GET /api/v1/cms/testimonials
  Future<void> loadTestimonials() async {
    testimonialsLoading.value = true;
    try {
      final list = await _homeRepository.getTestimonials();
      testimonials.value = list;
    } catch (_) {
      testimonials.value = [];
    } finally {
      testimonialsLoading.value = false;
    }
  }

  /// 5. GET /api/v1/properties/boosted
  Future<void> loadBoostedProperties() async {
    boostedLoading.value = true;
    try {
      final res = await _homeRepository.getBoostedPropertiesList();
      if (res.properties != null) {
        filterAndSortByActiveLocation(res.properties!);
      }
      boostedPropertiesData.value = res;
    } catch (_) {
      // Gracefully fall back to homeFeed if separate call is empty
    } finally {
      boostedLoading.value = false;
    }
  }

  /// 2. GET /api/v1/user/dashboard-header
  Future<void> loadDashboardHeader() async {
    dashboardLoading.value = true;
    try {
      final header = await _homeRepository.getDashboardHeader();
      dashboardHeader.value = header;
      dashboardLoading.value = false;
      if (!_gpsLocationResolved &&
          header.location?.city != null &&
          header.location!.city!.isNotEmpty) {
        final loc = header.location!;
        userCurrentLocation.value = loc.state?.isNotEmpty == true ? '${loc.city}, ${loc.state}' : loc.city!;
      }
      if (header.user?.name != null && header.user!.name!.isNotEmpty) {
        buyerName.value = header.user!.name!.split(' ').first;
      }
      if (header.notifications != null) {
        notificationsList.value = header.notifications!;
      }
      if (header.unreadNotificationsCount != null) {
        unreadNotificationsCount.value = header.unreadNotificationsCount!;
      }
      if (header.user?.avatar != null && header.user!.avatar!.isNotEmpty) {
        userAvatarNetworkUrl.value = header.user!.avatar!;
      }
    } catch (_) {
      dashboardLoading.value = false;
    }
  }

  /// 4. GET /api/v1/properties/categories
  Future<void> loadCategoryFilter({String? tab}) async {
    selectedCategoryTab.value = tab;

    if (tab == null) {
      categoryFilterLoading.value = true;
      try {
        categoryFilterData.value = await _homeRepository.getPropertyCategoryFilter();
      } catch (_) {}
      categoryFilterLoading.value = false;
      return;
    }

    final localMatches = _findLocalPropertiesForTab(tab);
    if (localMatches.isNotEmpty) {
      categoryFilterData.value = ProperttCategoryFilter(
        properties: localMatches,
        tabs: categoryFilterData.value?.tabs,
        categories: categoryFilterData.value?.categories,
        selected: categoryFilterData.value?.selected,
        location: categoryFilterData.value?.location,
      );
    } else {
      categoryFilterLoading.value = true;
    }

    try {
      final apiData = await _homeRepository.getPropertyCategoryFilter(tab: tab);
      final apiProps = apiData.properties ?? [];
      filterAndSortByActiveLocation(apiProps);

      if (apiProps.isNotEmpty) {
        categoryFilterData.value = ProperttCategoryFilter(
          properties: apiProps,
          tabs: apiData.tabs,
          categories: apiData.categories,
          selected: apiData.selected,
          location: apiData.location,
        );
      } else {
        // If API /categories returns empty, query secondary filter endpoint or live properties
        List<Properties> secondaryProps = [];
        try {
          final isPlot = tab.toLowerCase().contains('plot') || tab.toLowerCase().contains('land');
          final isCommercial = tab.toLowerCase().contains('commercial');
          final filterRes = await _homeRepository.getNewPropertiesFilter(
            category: isPlot ? 'Plot' : (isCommercial ? 'Commercial' : null),
            transactionType: tab.toLowerCase() == 'rent' ? 'Rent' : (tab.toLowerCase() == 'buy' ? 'Buy' : null),
          );
          final list = filterRes.data ?? filterRes.properties ?? [];
          secondaryProps = list.map((e) => Properties.fromJson(e.toJson())).toList();
          filterAndSortByActiveLocation(secondaryProps);
        } catch (_) {}

        final combined = <Properties>[
          ...secondaryProps,
          ...localMatches.where((loc) => !secondaryProps.any((sec) =>
              (sec.id != null && sec.id == loc.id) ||
              (sec.propertyId != null && sec.propertyId == loc.propertyId))),
        ];
        filterAndSortByActiveLocation(combined);

        if (combined.isNotEmpty) {
          categoryFilterData.value = ProperttCategoryFilter(
            properties: combined,
            tabs: apiData.tabs,
            categories: apiData.categories,
            selected: apiData.selected,
            location: apiData.location,
          );
        } else {
          categoryFilterData.value = ProperttCategoryFilter(
            properties: const [],
            tabs: apiData.tabs,
            categories: apiData.categories,
            selected: apiData.selected,
            location: apiData.location,
          );
        }
      }
    } catch (_) {
      if (localMatches.isNotEmpty) {
        categoryFilterData.value = ProperttCategoryFilter(
          properties: localMatches,
          tabs: categoryFilterData.value?.tabs,
          categories: categoryFilterData.value?.categories,
          selected: categoryFilterData.value?.selected,
          location: categoryFilterData.value?.location,
        );
      }
    } finally {
      categoryFilterLoading.value = false;
    }
  }

  /// Finds any known loaded properties matching the given tab/category.
  List<Properties> _findLocalPropertiesForTab(String? tab) {
    if (tab == null || tab.isEmpty) return [];
    final tLower = tab.toLowerCase();
    final allKnown = getAllKnownProperties();
    final List<Properties> matched = [];
    final Set<String> seenIds = {};

    for (final raw in allKnown) {
      final id = (raw['_id'] ?? raw['id'] ?? raw['propertyId'] ?? raw['propertyCode'] ?? '').toString();
      if (id.isNotEmpty && seenIds.contains(id)) continue;

      final cat = (raw['category'] ?? raw['propertyCategory'] ?? '').toString().toLowerCase();
      final pType = (raw['propertyType'] ?? raw['type'] ?? raw['subCategory'] ?? '').toString().toLowerCase();
      final title = (raw['title'] ?? raw['name'] ?? '').toString().toLowerCase();
      final trType = (raw['transactionType'] ?? raw['purpose'] ?? raw['for'] ?? '').toString().toLowerCase();

      bool isMatch = false;
      if (tLower.contains('plot') || tLower.contains('land')) {
        isMatch = cat.contains('plot') || cat.contains('land') ||
            pType.contains('plot') || pType.contains('land') ||
            title.contains('plot') || title.contains('land');
      } else if (tLower.contains('commercial')) {
        isMatch = cat.contains('commercial') || pType.contains('commercial') ||
            title.contains('commercial') || cat.contains('office') || pType.contains('office') ||
            cat.contains('shop') || pType.contains('shop');
      } else if (tLower == 'rent') {
        isMatch = trType.contains('rent') || trType.contains('lease');
      } else if (tLower == 'buy') {
        isMatch = trType.contains('buy') || trType.contains('sale') || trType.isEmpty;
      }

      if (isMatch) {
        if (id.isNotEmpty) seenIds.add(id);
        matched.add(Properties.fromJson(raw));
      }
    }
    return matched;
  }

  void clearCategoryFilter() {
    selectedCategoryTab.value = null;
  }

  /// 8. GET /api/v1/properties/explore-nearby?propertyId=...&radius=...
  /// Pass [radius] (meters) to change the search radius — used by the
  /// full-screen Explore Map's radius chips. Defaults to [exploreRadius].
  Future<void> loadExploreNearby({String? propertyId, int? radius}) async {
    String? targetId = propertyId;
    if (targetId == null || targetId.isEmpty) {
      for (final p in homeFeed.value?.recommendedProperties ?? const <RecommendedProperties>[]) {
        if (p.latitude != null && p.longitude != null && !p.latitude!.isNaN && !p.longitude!.isNaN) {
          targetId = p.propertyId ?? p.id;
          break;
        }
      }
      if (targetId == null || targetId.isEmpty) {
        for (final p in homeFeed.value?.boostedProperties ?? const <RecommendedProperties>[]) {
          if (p.latitude != null && p.longitude != null && !p.latitude!.isNaN && !p.longitude!.isNaN) {
            targetId = p.propertyId ?? p.id;
            break;
          }
        }
      }
      if (targetId == null || targetId.isEmpty) {
        for (final p in homeFeed.value?.newListings ?? const <NewListings>[]) {
          if (p.latitude != null && p.longitude != null && !p.latitude!.isNaN && !p.longitude!.isNaN) {
            targetId = p.propertyId ?? p.id;
            break;
          }
        }
      }
    }

    if (targetId == null || targetId.isEmpty) {
      exploreNearby.value = null;
      exploreLoading.value = false;
      return;
    }
    if (radius != null) {
      exploreRadius.value = radius;
    }
    exploreLoading.value = true;
    try {
      final res = await _homeRepository.getExploreNearby(
        propertyId: targetId,
        radius: exploreRadius.value,
      );
      exploreNearby.value = res;
      exploreLoading.value = false;

      // Print debug logs in debug builds only
      if (kDebugMode) {
        await debugCheckExploreNearby();
      }
    } catch (_) {
      exploreLoading.value = false;
    }
  }
  /// Change the search radius (meters) on the full-screen Explore Map and
  /// re-fetch nearby markers for the currently loaded property.
  Future<void> changeExploreRadius(int radiusMeters) async {
    if (exploreRadius.value == radiusMeters && exploreNearby.value != null) return;
    await loadExploreNearby(radius: radiusMeters);
  }

  // ---------------------------------------------------------------------
  // SAVED PROPERTIES & WISHLIST API INTEGRATIONS
  // ---------------------------------------------------------------------

  /// GET /api/saved-properties/buyer/:buyerId
  Future<void> fetchSavedProperties(String buyerId) async {
    if (savedPropertiesList.isEmpty) {
      savedPropertiesLoading.value = true;
    }
    try {
      final endpoint = ApiConstants.getBuyerSavedProperties(buyerId);
      final response = await _apiService.get(endpoint);

      final data = response.data;
      if (data is Map && data['success'] == true) {
        final List<dynamic> rawList = List<dynamic>.from(data['data'] ?? []);
        final Map<String, Map<String, dynamic>> knownById = {};
        for (final kp in getAllKnownProperties()) {
          for (final k in ['_id', 'id', 'propertyId', 'propertyCode']) {
            final v = kp[k]?.toString().trim() ?? '';
            if (v.isNotEmpty) knownById[v] = kp;
          }
        }

        final List<dynamic> list = rawList.map((item) {
          if (item is! Map) return item;
          final map = Map<String, dynamic>.from(item);
          final propObj = map['property'] is Map
              ? Map<String, dynamic>.from(map['property'] as Map)
              : null;
          final snapObj = map['propertySnapshot'] is Map
              ? Map<String, dynamic>.from(map['propertySnapshot'] as Map)
              : null;
          final propIdObj = map['propertyId'] is Map
              ? Map<String, dynamic>.from(map['propertyId'] as Map)
              : null;

          Map<String, dynamic>? matchedKnown;
          for (final candidate in [
            propObj?['_id'],
            propObj?['id'],
            propObj?['propertyId'],
            propObj?['propertyCode'],
            snapObj?['propertyId'],
            snapObj?['_id'],
            snapObj?['id'],
            snapObj?['propertyCode'],
            propIdObj?['_id'],
            propIdObj?['id'],
            propIdObj?['propertyId'],
            map['propertyId'],
            map['propertyCode'],
            map['_id'],
            map['id'],
          ]) {
            final key = candidate?.toString().trim() ?? '';
            if (key.isNotEmpty && knownById.containsKey(key)) {
              matchedKnown = knownById[key];
              break;
            }
          }

          if (matchedKnown != null) {
            final mergedKnown = Map<String, dynamic>.from(matchedKnown);
            if (propObj != null) {
              propObj.forEach((k, v) {
                if (v != null && !(v is String && v.trim().isEmpty)) {
                  mergedKnown[k] = v;
                }
              });
            }
            if (snapObj != null) {
              snapObj.forEach((k, v) {
                if (v != null && !(v is String && v.trim().isEmpty)) {
                  mergedKnown[k] = v;
                }
              });
            }
            // Ensure location fields from known property are preserved if snapshot had empty location
            for (final locKey in ['location', 'city', 'locality', 'address', 'state']) {
              final curVal = mergedKnown[locKey];
              final knownVal = matchedKnown[locKey];
              final isEmptyCur = curVal == null ||
                  (curVal is String && curVal.trim().isEmpty) ||
                  (curVal is Map &&
                      (curVal['city']?.toString().trim().isEmpty ?? true) &&
                      (curVal['locality']?.toString().trim().isEmpty ?? true) &&
                      (curVal['address']?.toString().trim().isEmpty ?? true));
              if (isEmptyCur && knownVal != null) {
                mergedKnown[locKey] = knownVal;
              }
            }
            map['property'] = mergedKnown;
          }
          return map;
        }).toList();

        savedPropertiesList.assignAll(list);

        final backendIds = <String>{};
        for (var item in list) {
          final p = item is Map ? item : null;
          if (p == null) continue;
          final propObj = p['property'] is Map ? p['property'] : null;
          final snapObj = p['propertySnapshot'] is Map ? p['propertySnapshot'] : null;

          final candidateIds = [
            propObj?['_id']?.toString(),
            propObj?['id']?.toString(),
            propObj?['propertyId']?.toString(),
            propObj?['propertyCode']?.toString(),
            snapObj?['propertyId']?.toString(),
            snapObj?['_id']?.toString(),
            snapObj?['id']?.toString(),
            snapObj?['propertyCode']?.toString(),
            p['propertyId']?.toString(),
            p['propertyCode']?.toString(),
            p['_id']?.toString(),
            p['id']?.toString(),
          ];

          for (final cid in candidateIds) {
            if (cid != null && cid.isNotEmpty) {
              backendIds.add(cid);
            }
          }
        }
        savedPropertyIds.assignAll(backendIds);
      }
    } catch (e) {
      debugPrint('⚠️ Error fetching saved properties: $e');
    } finally {
      savedPropertiesLoading.value = false;
    }
  }

  /// Helper to check if any property is saved by code, ObjectId, or snapshot
  bool isPropertySaved(String? pId) {
    if (pId == null || pId.isEmpty) return false;
    final trimmed = pId.trim();
    if (savedPropertyIds.contains(trimmed)) return true;
    final resolved = _resolveMongoPropertyId(trimmed);
    if (resolved.isNotEmpty && savedPropertyIds.contains(resolved)) return true;
    return false;
  }

  /// Helper to resolve any property identifier (DWRS-..., DWCR-..., etc.) to MongoDB 24-char ObjectId
  String _resolveMongoPropertyId(String pId) {
    final trimmed = pId.trim();
    if (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(trimmed)) {
      return trimmed;
    }

    // 1. Check all sections in homeFeed
    for (final list in [
      homeFeed.value?.recommendedProperties ?? const <RecommendedProperties>[],
      homeFeed.value?.popularNearLocation ?? const <RecommendedProperties>[],
      homeFeed.value?.niwasAiSuggestedProperties ?? const <RecommendedProperties>[],
      homeFeed.value?.propertyStories ?? const <RecommendedProperties>[],
      homeFeed.value?.boostedProperties ?? const <RecommendedProperties>[],
    ]) {
      for (final p in list) {
        if (p.propertyId == trimmed || p.id == trimmed) {
          final mId = p.id?.trim();
          if (mId != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(mId)) return mId;
        }
      }
    }
    for (final p in homeFeed.value?.newListings ?? const <NewListings>[]) {
      if (p.propertyId == trimmed || p.id == trimmed) {
        final mId = p.id?.trim();
        if (mId != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(mId)) return mId;
      }
    }

    // 2. Check boostedPropertiesData
    for (final p in boostedPropertiesData.value?.properties ?? const <BoostedPropertyItem>[]) {
      if (p.propertyId == trimmed || p.id == trimmed) {
        final mId = p.id?.trim();
        if (mId != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(mId)) return mId;
      }
    }

    // 3. Check filtered results list
    for (final p in filteredResultsList) {
      if (p.propertyId == trimmed || p.sId == trimmed) {
        final mId = p.sId?.trim();
        if (mId != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(mId)) return mId;
      }
    }

    // 4. Check saved properties list
    for (final item in savedPropertiesList) {
      final pData = (item is Map && item['propertySnapshot'] != null)
          ? item['propertySnapshot']
          : (item is Map && item['property'] != null ? item['property'] : item);
      if (pData is Map) {
        final code = pData['propertyId']?.toString() ?? pData['propertyCode']?.toString();
        final rawId = pData['_id'] ?? pData['id'];
        final mId = rawId?.toString().trim();
        if ((code == trimmed || mId == trimmed) && mId != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(mId)) {
          return mId;
        }
      }
    }

    // 5. Check all known properties
    for (final p in getAllKnownProperties()) {
      final code = p['propertyId']?.toString() ?? p['propertyCode']?.toString();
      final rawId = p['_id'] ?? p['id'] ?? p['sId'];
      final mId = rawId?.toString().trim();
      if ((code == trimmed || mId == trimmed) && mId != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(mId)) {
        return mId;
      }
    }

    // 6. Check searchResultsList
    for (final item in searchResultsList) {
      if (item is Map) {
        final code = item['propertyId']?.toString() ?? item['propertyCode']?.toString();
        final rawId = item['_id'] ?? item['id'];
        final mId = rawId?.toString().trim();
        if ((code == trimmed || mId == trimmed) && mId != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(mId)) {
          return mId;
        }
      }
    }

    return trimmed;
  }

  /// Toggle save / remove property with instant optimistic UI update (no snackbar/toast)
  Future<void> toggleSaveProperty(String buyerId, String propertyId) async {
    if (propertyId.isEmpty) return;

    // Resolve proper buyerId if guest or empty
    if (buyerId.isEmpty || buyerId == 'buyer_guest') {
      buyerId = await StorageService.instance.getBuyerId() ??
          await StorageService.instance.buyerId ??
          await StorageService.instance.userId ??
          '';
      if (buyerId.isEmpty) {
        final raw = await SecureStorageService.instance.getUserData();
        if (raw != null && raw.isNotEmpty) {
          try {
            final user = Map<String, dynamic>.from(jsonDecode(raw) as Map);
            buyerId = user['id']?.toString() ?? user['_id']?.toString() ?? user['buyerId']?.toString() ?? '';
          } catch (_) {}
        }
      }
    }

    if (buyerId.isEmpty || buyerId == 'buyer_guest') {
      AppToast.showError('Please login to save properties.');
      return;
    }

    final resolvedMongoId = _resolveMongoPropertyId(propertyId);
    final isAlreadySaved = isPropertySaved(propertyId);

    // 1. OPTIMISTIC UI UPDATE
    if (isAlreadySaved) {
      savedPropertyIds.remove(propertyId);
      if (resolvedMongoId.isNotEmpty) {
        savedPropertyIds.remove(resolvedMongoId);
      }
      savedPropertiesList.removeWhere((item) {
        final pData = (item is Map && item['propertySnapshot'] != null)
            ? item['propertySnapshot']
            : (item is Map && item['property'] != null ? item['property'] : item);
        final pId = pData['propertyId']?.toString() ?? pData['_id']?.toString() ?? (item is Map ? item['propertyId']?.toString() : null) ?? '';
        final mId = pData['_id']?.toString() ?? pData['id']?.toString() ?? '';
        final wrapperId = item is Map ? (item['_id']?.toString() ?? '') : '';
        return pId == propertyId ||
            pId == resolvedMongoId ||
            mId == propertyId ||
            mId == resolvedMongoId ||
            wrapperId == propertyId;
      });
    } else {
      savedPropertyIds.add(propertyId);
      if (resolvedMongoId.isNotEmpty) {
        savedPropertyIds.add(resolvedMongoId);
      }
      // Optimistically add to savedPropertiesList if not already present
      final alreadyInList = savedPropertiesList.any((item) {
        final pData = (item is Map && item['propertySnapshot'] != null)
            ? item['propertySnapshot']
            : (item is Map && item['property'] != null ? item['property'] : item);
        final pId = pData['propertyId']?.toString() ?? pData['_id']?.toString() ?? '';
        return pId == propertyId || pId == resolvedMongoId;
      });
      if (!alreadyInList) {
        Map<String, dynamic>? known;
        for (final p in getAllKnownProperties()) {
          final pid = p['propertyId']?.toString() ?? p['_id']?.toString() ?? '';
          if (pid == propertyId || pid == resolvedMongoId) {
            known = p;
            break;
          }
        }
        if (known != null) {
          savedPropertiesList.insert(0, {
            'property': known,
            'propertySnapshot': known,
            'propertyId': propertyId,
            '_id': resolvedMongoId,
          });
        }
      }
    }

    // 2. Real Backend API Call (revert & show error if backend fails)
    final apiPropId = (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(resolvedMongoId)) ? resolvedMongoId : propertyId;
    if (isAlreadySaved) {
      try {
        await _apiService.delete(
          ApiConstants.removeSavedProperty(buyerId, apiPropId),
        );
        unawaited(fetchSavedProperties(buyerId));
        AppToast.showSuccess('Removed from saved properties.');
      } catch (e) {
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('404')) {
          unawaited(fetchSavedProperties(buyerId));
          AppToast.showSuccess('Removed from saved properties.');
          return;
        }
        savedPropertyIds.add(propertyId);
        if (resolvedMongoId.isNotEmpty) savedPropertyIds.add(resolvedMongoId);
        debugPrint('⚠️ Error removing saved property from backend: $e');
        AppToast.showError('Could not remove saved property.');
      }
    } else {
      try {
        final res = await _apiService.post(
          ApiConstants.saveProperty,
          data: {'buyerId': buyerId, 'propertyId': apiPropId},
        );
        if (res.statusCode == 200 || res.statusCode == 201) {
          unawaited(fetchSavedProperties(buyerId));
          AppToast.showSuccess('Property saved successfully.');
        }
      } catch (e) {
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('409') || errStr.contains('already')) {
          unawaited(fetchSavedProperties(buyerId));
          AppToast.showSuccess('Property saved successfully.');
          return;
        }
        savedPropertyIds.remove(propertyId);
        if (resolvedMongoId.isNotEmpty) savedPropertyIds.remove(resolvedMongoId);
        debugPrint('⚠️ Error saving property to backend: $e');
        AppToast.showError('Could not save property. Please try again.');
      }
    }
  }

  Future<void> savePropertyCall(String buyerId, String propertyId) async {
    final resolvedMongoId = _resolveMongoPropertyId(propertyId);
    final apiPropId = (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(resolvedMongoId)) ? resolvedMongoId : propertyId;
    try {
      final response = await _apiService.post(
        ApiConstants.saveProperty,
        data: {
          'buyerId': buyerId,
          'propertyId': apiPropId,
        },
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        await fetchSavedProperties(buyerId);
      }
    } catch (_) {}
  }

  Future<void> removeSavedPropertyCall(String buyerId, String propertyId) async {
    final resolvedMongoId = _resolveMongoPropertyId(propertyId);
    final apiPropId = (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(resolvedMongoId)) ? resolvedMongoId : propertyId;
    try {
      final response = await _apiService.delete(
        ApiConstants.removeSavedProperty(buyerId, apiPropId),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        await fetchSavedProperties(buyerId);
      }
    } catch (_) {}
  }

  /// 🧪 Explore Nearby API data ko console par debug / check karne ke liye test method
  Future<void> debugCheckExploreNearby() async {
    debugPrint('EXPLORE_DEBUG: -----------------------------------------');
    debugPrint('EXPLORE_DEBUG: exploreLoading value -> ${exploreLoading.value}');

    final explore = exploreNearby.value;
    if (explore == null) {
      debugPrint('EXPLORE_DEBUG: exploreNearby data is currently NULL or empty.');
    } else {
      debugPrint('EXPLORE_DEBUG: Property Title -> ${explore.property?.title}');
      debugPrint('EXPLORE_DEBUG: Map Center Lat -> ${explore.map?.center?.latitude}');
      debugPrint('EXPLORE_DEBUG: Map Center Lng -> ${explore.map?.center?.longitude}');

      final markers = explore.map?.markers ?? [];
      debugPrint('EXPLORE_DEBUG: Total Markers found -> ${markers.length}');

      for (int i = 0; i < markers.length; i++) {
        final m = markers[i];
        debugPrint('EXPLORE_DEBUG: Marker [$i] -> Name: ${m.name}, Type: ${m.markerType}, Lat: ${m.latitude}, Lng: ${m.longitude}');
      }
    }
    debugPrint('EXPLORE_DEBUG: -----------------------------------------');
  }

  /// Pull-to-refresh: reloads the primary feed, then every secondary section.
  Future<void> refreshAll() async {
    fetchUserLocation();
    loadUserAvatar();
    fetchNotifications(silent: true);
    await loadHomeFeed();
    loadAllApiSections();
    String? buyerId = await StorageService.instance.buyerId;
    if (buyerId == null || buyerId.isEmpty) {
      buyerId = await StorageService.instance.userId;
    }
    if (buyerId != null && buyerId.isNotEmpty) {
      await fetchSavedProperties(buyerId);
    }
  }

  // ---------------------------------------------------------------------
  // NOTIFICATIONS API INTEGRATIONS
  // ---------------------------------------------------------------------

  Future<void> fetchNotifications({bool silent = false}) async {
    if (!silent && notificationsList.isEmpty) {
      notificationsLoading.value = true;
    }
    try {
      final res = await _apiService.get(
        '${ApiConstants.notifications}?page=1&limit=50',
      );
      if (res.data is! Map || res.data['success'] == false) {
        return;
      }

      final rawList = res.data['data'] ?? res.data['notifications'] ?? [];
      if (rawList is! List) return;

      final seenIds = <String>{};
      final freshList = <Map<String, dynamic>>[];
      for (final e in rawList) {
        if (e is! Map) continue;
        final item = Map<String, dynamic>.from(e);
        final id = item['_id']?.toString() ?? item['id']?.toString() ?? '';
        if (id.isNotEmpty && seenIds.add(id)) {
          freshList.add(item);
        }
      }

      // Sort newest first
      freshList.sort((a, b) {
        final da = DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime(0);
        final db = DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime(0);
        return db.compareTo(da);
      });

      final previousIds = notificationsList
          .whereType<Map>()
          .map((n) => n['_id']?.toString() ?? n['id']?.toString() ?? '')
          .toSet();
      final newUnread = freshList.where((n) {
        final id = n['_id']?.toString() ?? n['id']?.toString() ?? '';
        return id.isNotEmpty &&
            !previousIds.contains(id) &&
            n['isRead'] != true &&
            n['read'] != true;
      }).toList();

      notificationsList.value = freshList;

      final apiUnreadCount = res.data['unreadCount'];
      if (apiUnreadCount is int) {
        unreadNotificationsCount.value = apiUnreadCount;
      } else {
        unreadNotificationsCount.value =
            freshList.where((item) => item['isRead'] != true && item['read'] != true).length;
      }

      // 🔔 Fire instant push notification only for newly arrived unread notifications
      if (newUnread.isNotEmpty) {
        NotificationService.syncInAppNotificationsToPush(
          notifications: newUnread,
          role: 'buyer',
          maxNewToPush: 3,
        );
      }
    } catch (e) {
      debugPrint("Error fetching buyer notifications: $e");
    } finally {
      notificationsLoading.value = false;
    }
  }

  Future<void> markNotificationAsRead(String id) async {
    for (int i = 0; i < notificationsList.length; i++) {
      if (notificationsList[i] is Map && notificationsList[i]['_id']?.toString() == id) {
        final updated = Map<String, dynamic>.from(notificationsList[i] as Map);
        updated['isRead'] = true;
        updated['read'] = true;
        notificationsList[i] = updated;
        break;
      }
    }
    unreadNotificationsCount.value = notificationsList
        .where((item) => item is Map && item['isRead'] != true && item['read'] != true)
        .length;
    try {
      await _apiService.patch(ApiConstants.markNotificationRead(id));
    } catch (_) {}
  }

  Future<void> deleteNotification(String id) async {
    if (id.isEmpty) return;
    notificationsList.removeWhere((item) =>
        item is Map && (item['_id']?.toString() == id || item['id']?.toString() == id));
    unreadNotificationsCount.value = notificationsList
        .where((item) => item is Map && item['isRead'] != true && item['read'] != true)
        .length;
    try {
      await _apiService.delete(ApiConstants.deleteNotification(id));
    } catch (_) {}
  }

  /// Saari notifications list se hata deta hai
  Future<void> clearAllNotifications() async {
    notificationsList.clear();
    unreadNotificationsCount.value = 0;
    try {
      await _apiService.delete(ApiConstants.clearAllNotifications);
    } catch (_) {}
  }

  Future<void> markAllNotificationsAsRead() async {
    for (int i = 0; i < notificationsList.length; i++) {
      if (notificationsList[i] is Map) {
        final updated = Map<String, dynamic>.from(notificationsList[i] as Map);
        updated['isRead'] = true;
        updated['read'] = true;
        notificationsList[i] = updated;
      }
    }
    unreadNotificationsCount.value = 0;
    try {
      await _apiService.patch(ApiConstants.markAllNotificationsRead);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------
  // PROFILE AVATAR MANAGEMENT & SYNC
  // ---------------------------------------------------------------------

  Future<void> loadUserAvatar() async {
    final local = await StorageService.instance.localAvatarPath;
    if (local != null && local.isNotEmpty && File(local).existsSync()) {
      userAvatarLocalPath.value = local;
    }
    final net = dashboardHeader.value?.user?.avatar;
    if (net != null && net.isNotEmpty) {
      userAvatarNetworkUrl.value = net;
    }
  }

  Future<void> updateProfileAvatar(String newPath) async {
    userAvatarLocalPath.value = newPath;
    await StorageService.instance.saveLocalAvatarPath(newPath);
  }

  // ---------------------------------------------------------------------
  // UI ACTIONS
  // ---------------------------------------------------------------------

  void changeBottomNavIndex(int index) {
    bottomNavIndex.value = index;
  }

  void onCategoryChipTap(String label) {
    if (selectedCategoryTab.value == label) {
      clearCategoryFilter();
    } else {
      loadCategoryFilter(tab: label);
    }
  }

  // ---------------------------------------------------------------------
  // PURE HELPERS
  // ---------------------------------------------------------------------

  String greetingByTime() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }
}