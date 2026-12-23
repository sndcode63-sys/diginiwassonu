import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/utils/map_marker_icon_helper.dart';
import '../../../core/widgets/app_adaptive_back_button.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../controllers/buyer_home_controller.dart';
import 'notification_screen.dart';
import 'select_city_screen.dart';
import 'widgets/buyer_morphic_ui.dart';

enum _ExploreTab { all, nearYou, apartment, villa, plot, commercial, rent }

enum _ExploreSort { relevance, priceLowHigh, priceHighLow, newest, nearest }

class ExplorePropertiesScreen extends StatefulWidget {
  const ExplorePropertiesScreen({super.key});

  @override
  State<ExplorePropertiesScreen> createState() => _ExplorePropertiesScreenState();
}

class _ExplorePropertiesScreenState extends State<ExplorePropertiesScreen> {
  final BuyerHomeController _c = Get.find<BuyerHomeController>();
  final TextEditingController _searchCtrl = TextEditingController();

  _ExploreTab _tab = _ExploreTab.all;
  _ExploreSort _sort = _ExploreSort.relevance;
  bool _isMapMode = false;

  // Filter Sheet state (aligned with GET /api/newproperties/filter)
  String _statusFilter = 'All'; // All, Buy, Rent
  String _typeFilter = 'All'; // All, Apartment, Villa, Plot, Commercial
  bool _onlyVerified = false; // propertyVerificationStatus: 'verified'
  RangeValues _budgetRange = const RangeValues(10, 500); // minPrice / maxPrice in Lakhs

  // Map state
  GoogleMapController? _mapCtrl;
  final PageController _mapPageCtrl = PageController(viewportFraction: 0.88);
  int _mapSelectedIndex = 0;
  Timer? _searchDebounce;
  BitmapDescriptor? _markerIcon;
  BitmapDescriptor? _selectedMarkerIcon;
  Map<String, dynamic>? _popupProperty;
  Offset? _popupOffset;
  bool _isMarkerTapAnimating = false;

  @override
  void initState() {
    super.initState();
    _loadMapIcons();
    if (_c.getAllKnownProperties().isEmpty && !_c.isLoading.value) {
      _c.loadHomeFeed();
    }
  }

  Future<void> _loadMapIcons() async {
    final normal = await MapMarkerIconHelper.getPropertyMarkerIcon(size: 92);
    final selected = await MapMarkerIconHelper.getPropertyMarkerIcon(selected: true, size: 92);
    if (!mounted) return;
    setState(() {
      _markerIcon = normal;
      _selectedMarkerIcon = selected;
    });
  }

  Future<void> _updateExplorePopupOffset() async {
    final p = _popupProperty;
    final ctrl = _mapCtrl;
    if (p == null || ctrl == null || !mounted) return;
    final la = _lat(p);
    final ln = _lng(p);
    if (la == null || ln == null) return;
    try {
      final sc = await ctrl.getScreenCoordinate(LatLng(la, ln));
      if (!mounted || _popupProperty == null) return;
      final dpr = Platform.isAndroid ? MediaQuery.of(context).devicePixelRatio : 1.0;
      setState(() {
        _popupOffset = Offset(sc.x / dpr, sc.y / dpr);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _mapPageCtrl.dispose();
    _mapCtrl?.dispose();
    super.dispose();
  }

  int get _activeFilterCount {
    int count = 0;
    if (_statusFilter != 'All') count++;
    if (_typeFilter != 'All') count++;
    if (_onlyVerified) count++;
    if (_budgetRange.start > 10 || _budgetRange.end < 500) count++;
    return count;
  }

  // ---------------------------------------------------------------
  //  DATA EXTRACTION & FILTERING
  // ---------------------------------------------------------------
  String _propId(Map<String, dynamic> p) =>
      (p['_id'] ?? p['id'] ?? p['propertyId'] ?? p['propertyCode'] ?? '').toString();

  String _propTitle(Map<String, dynamic> p) =>
      (p['title'] ?? p['name'] ?? p['propertyTitle'] ?? p['projectName'] ?? '').toString().trim();

  String _propLocality(Map<String, dynamic> p) {
    final locMap = p['location'] is Map ? p['location'] as Map : null;
    final locality = (p['locality'] ?? p['sector'] ?? locMap?['locality'] ?? '').toString().trim();
    final city = (p['city'] ?? locMap?['city'] ?? '').toString().trim();
    final address = (p['address'] ?? locMap?['address'] ?? '').toString().trim();
    return formatPropertyLocation(
      locality: locality,
      city: city,
      address: address,
      fallback: '',
    );
  }

  double _propPrice(Map<String, dynamic> p) {
    final pricingMap = p['pricing'] is Map ? p['pricing'] as Map : null;
    final v = p['price'] ??
        p['expectedPrice'] ??
        p['rent'] ??
        p['monthlyRent'] ??
        p['askingPrice'] ??
        p['budget'] ??
        p['amount'] ??
        pricingMap?['price'] ??
        pricingMap?['amount'];
    if (v is num) return v.toDouble();
    if (v is Map) {
      final a = v['amount'] ?? v['value'] ?? v['price'] ?? v['expectedPrice'];
      if (a is num) return a.toDouble();
    }
    return double.tryParse(v?.toString().replaceAll(RegExp(r'[^0-9.]'), '') ?? '') ?? 0;
  }

  int _propBhk(Map<String, dynamic> p) {
    final v = p['bedrooms'] ?? p['bhk'];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '') ?? 0;
  }

  int _propBath(Map<String, dynamic> p) {
    final v = p['bathrooms'] ?? p['bath'];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '') ?? 0;
  }

  String _propAreaLabel(Map<String, dynamic> p) {
    final raw = p['superBuiltupArea'] ?? p['carpetArea'] ?? p['area'] ?? p['plotArea'];
    if (raw == null) return '';
    final s = raw.toString().trim();
    if (s.isEmpty || s == '0') return '';
    if (RegExp(r'[a-zA-Z]').hasMatch(s)) return s;
    final unit = (p['areaUnit'] ?? (_tab == _ExploreTab.plot ? 'Sq.Yd.' : 'Sq.Ft.')).toString();
    return '$s $unit';
  }

  String _propType(Map<String, dynamic> p) =>
      (p['propertyType'] ?? p['type'] ?? p['category'] ?? '').toString().toLowerCase();

  String _propStatus(Map<String, dynamic> p) =>
      (p['transactionType'] ?? p['listingType'] ?? p['purpose'] ?? p['lookingTo'] ?? 'buy')
          .toString()
          .toLowerCase();

  bool _isVerified(Map<String, dynamic> p) =>
      p['verified'] == true ||
      p['isVerified'] == true ||
      p['propertyVerificationStatus']?.toString().toLowerCase() == 'verified';

  String? _imageUrl(Map<String, dynamic> p) {
    for (final k in ['image', 'imageUrl', 'coverImage', 'thumbnail', 'mainImage']) {
      final v = p[k]?.toString().trim() ?? '';
      if (v.isNotEmpty && v != 'null') return ImageCase.sanitizeUrl(v);
    }
    final imgs = p['images'] ?? p['photos'];
    if (imgs is List && imgs.isNotEmpty) {
      final first = imgs.first;
      if (first is String && first.trim().isNotEmpty) return ImageCase.sanitizeUrl(first.trim());
      if (first is Map) {
        final u = (first['url'] ?? first['secure_url'] ?? first['imageUrl'] ?? '').toString().trim();
        if (u.isNotEmpty) return ImageCase.sanitizeUrl(u);
      }
    }
    return null;
  }

  double? _lat(Map<String, dynamic> p) {
    final v = p['latitude'] ?? p['lat'] ?? (p['location'] is Map ? p['location']['latitude'] : null);
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '');
  }

  double? _lng(Map<String, dynamic> p) {
    final v = p['longitude'] ?? p['lng'] ?? (p['location'] is Map ? p['location']['longitude'] : null);
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '');
  }

  List<Map<String, dynamic>> _filteredProperties({bool enforceLocation = true}) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final raw = _c.getAllKnownProperties();

    final list = raw.where((p) {
      if (_propTitle(p).trim().isEmpty) return false;

      // Search query (includes title, locality, city, state, address, type)
      if (q.isNotEmpty) {
        final locMap = p['location'] is Map ? p['location'] as Map : null;
        final cityStr = (p['city'] ?? locMap?['city'] ?? '').toString();
        final stateStr = (p['state'] ?? locMap?['state'] ?? '').toString();
        final addrStr = (p['address'] ?? locMap?['address'] ?? '').toString();
        final hay = '${_propTitle(p)} ${_propLocality(p)} $cityStr $stateStr $addrStr ${_propType(p)}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }

      final type = _propType(p);
      final status = _propStatus(p);

      // Strictly show properties for the active location unless falling back to active cities
      // or when the user explicitly typed a search query (e.g. another city name).
      if (enforceLocation && q.isEmpty) {
        final radiusLimit = _tab == _ExploreTab.nearYou ? 50.0 : 100.0;
        if (!_c.isItemInActiveLocation(p, maxRadiusKm: radiusLimit)) {
          return false;
        }
      }

      // Category Tab Filter
      switch (_tab) {
        case _ExploreTab.all:
          break;
        case _ExploreTab.nearYou:
          break;
        case _ExploreTab.apartment:
          if (!type.contains('apart') && !type.contains('flat') && !type.contains('bhk')) {
            return false;
          }
          break;
        case _ExploreTab.villa:
          if (!type.contains('villa') && !type.contains('house') && !type.contains('duplex') && !type.contains('bungalow')) {
            return false;
          }
          break;
        case _ExploreTab.plot:
          if (!type.contains('plot') && !type.contains('land')) return false;
          break;
        case _ExploreTab.commercial:
          if (!type.contains('comm') && !type.contains('office') && !type.contains('shop') && !type.contains('retail')) {
            return false;
          }
          break;
        case _ExploreTab.rent:
          if (!status.contains('rent') && !status.contains('lease') && !status.contains('pg')) {
            return false;
          }
          break;
      }

      // Filter Sheet: Status
      if (_statusFilter != 'All') {
        if (!status.contains(_statusFilter.toLowerCase())) return false;
      }
      // Filter Sheet: Type
      if (_typeFilter != 'All') {
        final tf = _typeFilter.toLowerCase();
        if (tf == 'apartment' && !type.contains('apart') && !type.contains('flat')) return false;
        if (tf == 'villa' && !type.contains('villa') && !type.contains('house')) return false;
        if (tf == 'plot' && !type.contains('plot') && !type.contains('land')) return false;
        if (tf == 'commercial' && !type.contains('comm') && !type.contains('office') && !type.contains('shop')) {
          return false;
        }
      }
      // Filter Sheet: Verification
      if (_onlyVerified && !_isVerified(p)) return false;
      // Filter Sheet: Budget (in Lakhs)
      if (_budgetRange.start > 10 || _budgetRange.end < 500) {
        final priceLakhs = _propPrice(p) / 100000.0;
        if (priceLakhs > 0) {
          if (priceLakhs < _budgetRange.start) return false;
          if (_budgetRange.end < 500 && priceLakhs > _budgetRange.end) return false;
        }
      }

      return true;
    }).toList();

    bool isFeatured(Map<String, dynamic> p) {
      if (p['isBoosted'] == true || p['featured'] == true || p['sponsored'] == true) {
        return true;
      }
      final promo = p['promotion'];
      if (promo is Map) {
        return promo['boost'] == true ||
            promo['featured'] == true ||
            promo['sponsored'] == true ||
            promo['localityTop'] == true;
      }
      return false;
    }

    bool isLocal(Map<String, dynamic> p) {
      return _c.isItemInActiveLocation(p, maxRadiusKm: 50.0);
    }

    // Uniform Sort Order across every Explore Properties tab:
    // 1. Active location first (featured first in increasing distance, then remaining local in increasing distance)
    // 2. Remaining non-local properties in increasing distance (unless user chose Price/Newest)
    if (_sort == _ExploreSort.priceLowHigh) {
      list.sort((a, b) => _propPrice(a).compareTo(_propPrice(b)));
    } else if (_sort == _ExploreSort.priceHighLow) {
      list.sort((a, b) => _propPrice(b).compareTo(_propPrice(a)));
    } else if (_sort == _ExploreSort.newest) {
      list.sort((a, b) => (b['createdAt']?.toString() ?? '').compareTo(a['createdAt']?.toString() ?? ''));
    } else {
      list.sort((a, b) {
        final la = isLocal(a) ? 0 : 1;
        final lb = isLocal(b) ? 0 : 1;
        if (la != lb) return la.compareTo(lb);
        if (la == 0) {
          final fa = isFeatured(a) ? 0 : 1;
          final fb = isFeatured(b) ? 0 : 1;
          if (fa != fb) return fa.compareTo(fb);
        }
        final da = _c.computeDistanceKm(_lat(a), _lng(a)) ?? 99999;
        final db = _c.computeDistanceKm(_lat(b), _lng(b)) ?? 99999;
        return da.compareTo(db);
      });
    }

    return list;
  }

  void _syncBackendFilters() {
    String? categoryParam;
    if (_tab == _ExploreTab.apartment || _typeFilter == 'Apartment') categoryParam = 'Apartment';
    if (_tab == _ExploreTab.villa || _typeFilter == 'Villa') categoryParam = 'Villa';
    if (_tab == _ExploreTab.plot || _typeFilter == 'Plot') categoryParam = 'Plot';
    if (_tab == _ExploreTab.commercial || _typeFilter == 'Commercial') categoryParam = 'Commercial';

    String? txParam;
    if (_tab == _ExploreTab.rent || _statusFilter == 'Rent') txParam = 'Rent';
    if (_statusFilter == 'Buy') txParam = 'Buy';

    _c.applyPropertyFilters(
      category: categoryParam,
      transactionType: txParam,
      propertyVerificationStatus: _onlyVerified ? 'verified' : null,
      minPrice: _budgetRange.start > 10 ? _budgetRange.start * 100000 : null,
      maxPrice: _budgetRange.end < 500 ? _budgetRange.end * 100000 : null,
    );
  }

  Future<void> _toggleSave(Map<String, dynamic> p) async {
    final id = _propId(p);
    if (id.isEmpty) return;
    final buyerId = await StorageService.instance.getBuyerId() ?? '';
    await _c.toggleSaveProperty(buyerId, id);
  }

  void _openDetails(Map<String, dynamic> p) {
    final id = _propId(p);
    Get.toNamed(AppRoutes.propertyDetails, arguments: {'propertyId': id, 'property': p});
  }

  void _handleBack() {
    if (_isMapMode || _tab != _ExploreTab.all) {
      setState(() {
        _isMapMode = false;
        _tab = _ExploreTab.all;
      });
      return;
    }
    if (_c.bottomNavIndex.value == 1) {
      _c.changeBottomNavIndex(0);
    } else {
      Get.back();
    }
  }

  // ---------------------------------------------------------------
  //  UI BUILD
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isMapMode && _tab == _ExploreTab.all,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: BuyerAppBar(
          titleWidget: BuyerShiningText(
            'Explore Properties',
            shineColor: const Color(0xFF7FE0C8),
            style: GoogleFonts.poppins(
              fontSize: 17.sp,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          onBackPressed: _handleBack,
          actions: [
            IconButton(
              onPressed: () => Get.to(() => const NotificationScreen()),
              icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
            ),
          ],
        ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Obx(() {
          final strictProps = _filteredProperties();
          final fallbackProps = (strictProps.isEmpty &&
                  !_c.isAllCitiesMode.value &&
                  _searchCtrl.text.trim().isEmpty)
              ? _filteredProperties(enforceLocation: false)
              : const <Map<String, dynamic>>[];
          final isLocationFallback =
              strictProps.isEmpty && fallbackProps.isNotEmpty;
          final props = isLocationFallback ? fallbackProps : strictProps;
          return Stack(
            children: [
              if (_isMapMode)
                _buildMapView(props)
              else
                _buildListOrGridView(
                  props,
                  isLocationFallback: isLocationFallback,
                ),

              // Floating List Property Button (moved from Buyer Property Details screen)
              Positioned(
                right: 16.w,
                bottom: _isMapMode ? 246.h : 74.h,
                child: _buildListPropertyButton(),
              ),

              // Bottom Floating Pill Bar (List | Map | Sort)
              Positioned(
                left: 0,
                right: 0,
                bottom: 16.h,
                child: Center(child: _buildFloatingPillBar()),
              ),
            ],
          );
        }),
      ),
      ),
    );
  }

  Widget _buildSearchAndFilterRow() {
    final badge = _activeFilterCount;
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 44.h,
              decoration: BuyerMorphicTheme.cardDecoration(radius: 24),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (val) {
                  setState(() {});
                  _searchDebounce?.cancel();
                  _searchDebounce = Timer(const Duration(milliseconds: 350), () {
                    if (val.trim().length >= 2) _c.searchProperties(val.trim());
                  });
                },
                style: GoogleFonts.poppins(fontSize: 12.5.sp, color: BuyerMorphicTheme.ink),
                decoration: InputDecoration(
                  hintText: 'Search by location, project...',
                  hintStyle: GoogleFonts.poppins(fontSize: 12.sp, color: BuyerMorphicTheme.muted),
                  prefixIcon: Icon(Icons.search_rounded, size: 19.sp, color: BuyerMorphicTheme.primaryGreen),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, size: 17.sp, color: BuyerMorphicTheme.muted),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 11.h),
                ),
              ),
            ),
          ),
          SizedBox(width: 10.w),
          ScaleTap(
            onTap: _openFiltersSheet,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44.h,
                  height: 44.h,
                  decoration: BuyerMorphicTheme.cardDecoration(
                    radius: 14,
                    borderColor: badge > 0 ? BuyerMorphicTheme.primaryGreen : null,
                  ),
                  child: Icon(
                    Icons.tune_rounded,
                    color: badge > 0 ? BuyerMorphicTheme.primaryGreen : BuyerMorphicTheme.ink,
                    size: 20.sp,
                  ),
                ),
                if (badge > 0)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Container(
                      padding: EdgeInsets.all(5.r),
                      decoration: const BoxDecoration(
                        color: BuyerMorphicTheme.primaryGreen,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$badge',
                        style: TextStyle(fontSize: 9.sp, color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCityPicker() async {
    final current = _c.isAllCitiesMode.value
        ? ''
        : (_c.userCurrentLocation.value.split(',').first.trim());
    final picked = await Get.to<String>(
      () => SelectCityScreen(selectedCity: current),
    );
    if (picked != null) {
      await _c.switchToLocationSelection(picked);
      _syncBackendFilters();
    }
  }

  Widget _buildLocationFilterBar() {
    final isAll = _c.isAllCitiesMode.value;
    final isGps = !_c.isManualCityMode.value && !isAll;
    final rawLoc = _c.userCurrentLocation.value.trim();
    final cityLabel = isAll
        ? 'All Cities'
        : (rawLoc.isNotEmpty && rawLoc != 'Fetching location...'
            ? rawLoc
            : 'Select City');

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 10.h),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ScaleTap(
              onTap: _openCityPicker,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F3EF),
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(
                    color: BuyerMorphicTheme.primaryGreen.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isAll ? Icons.public_rounded : Icons.location_on_rounded,
                      size: 14.sp,
                      color: BuyerMorphicTheme.primaryGreen,
                    ),
                    SizedBox(width: 4.w),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: 140.w),
                      child: Text(
                        cityLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w600,
                          color: BuyerMorphicTheme.primaryGreen,
                        ),
                      ),
                    ),
                    SizedBox(width: 2.w),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16.sp,
                      color: BuyerMorphicTheme.primaryGreen,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: 8.w),
            ScaleTap(
              onTap: () async {
                await _c.switchToLocationSelection('__USE_GPS__');
                _syncBackendFilters();
              },
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: isGps ? BuyerMorphicTheme.primaryGreen : Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(
                    color: isGps
                        ? BuyerMorphicTheme.primaryGreen
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.my_location_rounded,
                      size: 13.sp,
                      color: isGps ? Colors.white : BuyerMorphicTheme.ink,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      'Current Location',
                      style: GoogleFonts.poppins(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                        color: isGps ? Colors.white : BuyerMorphicTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: 8.w),
            ScaleTap(
              onTap: () async {
                await _c.switchToLocationSelection('');
                _syncBackendFilters();
              },
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: isAll ? BuyerMorphicTheme.primaryGreen : Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(
                    color: isAll
                        ? BuyerMorphicTheme.primaryGreen
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.public_rounded,
                      size: 13.sp,
                      color: isAll ? Colors.white : BuyerMorphicTheme.ink,
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      'All Cities',
                      style: GoogleFonts.poppins(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                        color: isAll ? Colors.white : BuyerMorphicTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTabs() {
    final tabs = [
      (_ExploreTab.all, 'All', Icons.home_rounded),
      (_ExploreTab.nearYou, 'Near You', Icons.near_me_rounded),
      (_ExploreTab.apartment, 'Apartment', Icons.apartment_rounded),
      (_ExploreTab.villa, 'Villa', Icons.villa_rounded),
      (_ExploreTab.plot, 'Plot', Icons.landscape_rounded),
      (_ExploreTab.commercial, 'Commercial', Icons.storefront_rounded),
      (_ExploreTab.rent, 'Rent', Icons.key_rounded),
    ];

    return SizedBox(
      height: 40.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        itemCount: tabs.length,
        separatorBuilder: (_, __) => SizedBox(width: 8.w),
        itemBuilder: (_, i) {
          final (tab, label, icon) = tabs[i];
          final active = _tab == tab;
          return ScaleTap(
            onTap: () {
              setState(() => _tab = tab);
              _syncBackendFilters();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
              decoration: active
                  ? BoxDecoration(
                      color: BuyerMorphicTheme.primaryGreen,
                      borderRadius: BorderRadius.circular(22.r),
                      boxShadow: BuyerMorphicTheme.morphicShadows,
                    )
                  : BuyerMorphicTheme.cardDecoration(radius: 22, elevated: false),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15.sp, color: active ? Colors.white : BuyerMorphicTheme.primaryGreen),
                  SizedBox(width: 6.w),
                  Text(
                    label,
                    style: GoogleFonts.poppins(
                      fontSize: 12.sp,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      color: active ? Colors.white : BuyerMorphicTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildExploreLocationFallbackBanner() {
    final rawRequested = _c.fallbackRequestedCity.value.trim().isNotEmpty
        ? _c.fallbackRequestedCity.value.trim()
        : _c.userCurrentLocation.value.split(',').first.trim();
    final cityLabel = (rawRequested.isNotEmpty &&
            rawRequested != 'Fetching location...' &&
            rawRequested.toLowerCase() != 'india' &&
            rawRequested.toLowerCase() != 'all cities')
        ? rawRequested
        : 'this area';
    final activeCities = _c.fallbackActiveCities;

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.r),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(
                  Icons.location_city_rounded,
                  color: BuyerMorphicTheme.primaryGreen,
                  size: 18.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No properties in $cityLabel yet',
                      style: GoogleFonts.poppins(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                        color: BuyerMorphicTheme.ink,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      'Showing top listings from active cities below.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              GestureDetector(
                onTap: _openCityPicker,
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: BuyerMorphicTheme.primaryGreen,
                    borderRadius: BorderRadius.circular(18.r),
                  ),
                  child: Text(
                    'Change',
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (activeCities.isNotEmpty) ...[
            SizedBox(height: 10.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: Row(
                children: [
                  _exploreFallbackCityChip('All Cities'),
                  ...activeCities.map((c) => Padding(
                        padding: EdgeInsets.only(left: 8.w),
                        child: _exploreFallbackCityChip(c),
                      )),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _exploreFallbackCityChip(String city) {
    return GestureDetector(
      onTap: () async {
        await _c.switchToLocationSelection(city);
        _syncBackendFilters();
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 13.sp,
              color: BuyerMorphicTheme.primaryGreen,
            ),
            SizedBox(width: 4.w),
            Text(
              city,
              style: GoogleFonts.poppins(
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w600,
                color: BuyerMorphicTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListOrGridView(
    List<Map<String, dynamic>> props, {
    bool isLocationFallback = false,
  }) {
    final useGrid = _tab != _ExploreTab.all && _tab != _ExploreTab.nearYou;
    return RefreshIndicator(
      color: BuyerMorphicTheme.primaryGreen,
      onRefresh: () async {
        await _c.loadHomeFeed();
        _syncBackendFilters();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildSearchAndFilterRow()),
          SliverToBoxAdapter(child: _buildLocationFilterBar()),
          SliverToBoxAdapter(child: _buildCategoryTabs()),
          SliverToBoxAdapter(child: SizedBox(height: 12.h)),
          if (isLocationFallback || _c.isShowingFallbackFeed.value)
            SliverToBoxAdapter(child: _buildExploreLocationFallbackBanner()),
          if (props.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.only(bottom: 70.h),
                child: AppEmptyState(
                  type: EmptyStateType.search,
                  title: 'No Matching Properties',
                  message: 'Try switching tabs or adjusting your search and filters.',
                  actionLabel: 'Reset Filters',
                  onAction: () {
                    setState(() {
                      _tab = _ExploreTab.all;
                      _statusFilter = 'All';
                      _typeFilter = 'All';
                      _onlyVerified = false;
                      _budgetRange = const RangeValues(10, 500);
                      _searchCtrl.clear();
                    });
                    _c.clearPropertyFilters();
                  },
                ),
              ),
            )
          else if (!useGrid)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 72.h),
              sliver: SliverList.separated(
                itemCount: props.length,
                separatorBuilder: (_, __) => SizedBox(height: 14.h),
                itemBuilder: (_, i) => _staggerCard(i, _buildFullWidthCard(props[i])),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 72.h),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12.h,
                  crossAxisSpacing: 12.w,
                  childAspectRatio: 0.74,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _staggerCard(i, _buildGridCard(props[i])),
                  childCount: props.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _staggerCard(int index, Widget child) {
    final ms = 240 + (index.clamp(0, 5) * 45);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: c),
      ),
      child: child,
    );
  }

  Widget _buildFullWidthCard(Map<String, dynamic> p) {
    final id = _propId(p);
    final saved = _c.savedPropertyIds.contains(id);
    final img = _imageUrl(p);
    final price = _propPrice(p);
    final bhk = _propBhk(p);
    final bath = _propBath(p);
    final area = _propAreaLabel(p);
    final distKm = _c.computeDistanceKm(_lat(p), _lng(p));

    return BuyerMorphicCard(
      onTap: () => _openDetails(p),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(18.r)),
                child: ImageCase(
                  url: img,
                  height: 162.h,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  fallbackIcon: Icons.home_work_rounded,
                ),
              ),
              Positioned(
                top: 10.h,
                right: 10.w,
                child: BuyerGlassPill(
                  onTap: () => _toggleSave(p),
                  padding: EdgeInsets.all(7.r),
                  child: Icon(
                    saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 18.sp,
                    color: saved ? const Color(0xFFEF4444) : BuyerMorphicTheme.primaryGreen,
                  ),
                ),
              ),
              if (_isVerified(p))
                Positioned(
                  bottom: 10.h,
                  left: 10.w,
                  child: BuyerGlassPill(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_rounded, size: 12.sp, color: BuyerMorphicTheme.primaryGreen),
                        SizedBox(width: 4.w),
                        Text(
                          'Verified',
                          style: GoogleFonts.poppins(
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w700,
                            color: BuyerMorphicTheme.primaryGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (distKm != null)
                Positioned(
                  bottom: 10.h,
                  right: 10.w,
                  child: BuyerGlassPill(
                    child: Text(
                      '${distKm.toStringAsFixed(1)} km',
                      style: GoogleFonts.poppins(
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w700,
                        color: BuyerMorphicTheme.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: EdgeInsets.all(12.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (price > 0)
                      Text(
                        formatPrice(price),
                        style: GoogleFonts.poppins(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          color: BuyerMorphicTheme.primaryGreen,
                        ),
                      ),
                    const Spacer(),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: BuyerMorphicTheme.softMint,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        _propStatus(p).contains('rent') ? 'RENT' : 'BUY',
                        style: GoogleFonts.poppins(
                          fontSize: 9.5.sp,
                          fontWeight: FontWeight.w700,
                          color: BuyerMorphicTheme.primaryGreen,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  _propTitle(p),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w700,
                    color: BuyerMorphicTheme.ink,
                  ),
                ),
                SizedBox(height: 2.h),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 13.sp, color: BuyerMorphicTheme.muted),
                    SizedBox(width: 3.w),
                    Expanded(
                      child: Text(
                        _propLocality(p),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(fontSize: 11.sp, color: BuyerMorphicTheme.muted),
                      ),
                    ),
                  ],
                ),
                if (bhk > 0 || bath > 0 || area.isNotEmpty) ...[
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      if (bhk > 0) _specChip(Icons.bed_outlined, '$bhk BHK'),
                      if (bath > 0) _specChip(Icons.bathtub_outlined, '$bath Bath'),
                      if (area.isNotEmpty) _specChip(Icons.square_foot_rounded, area),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _specChip(IconData icon, String text) {
    return Padding(
      padding: EdgeInsets.only(right: 12.w),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: BuyerMorphicTheme.primaryGreen),
          SizedBox(width: 4.w),
          Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w600,
              color: BuyerMorphicTheme.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridCard(Map<String, dynamic> p) {
    final id = _propId(p);
    final saved = _c.savedPropertyIds.contains(id);
    final img = _imageUrl(p);
    final price = _propPrice(p);
    final bhk = _propBhk(p);
    final area = _propAreaLabel(p);
    final subSpec = [if (bhk > 0) '$bhk BHK', if (area.isNotEmpty) area].join(' · ');

    return BuyerMorphicCard(
      onTap: () => _openDetails(p),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
                child: ImageCase(
                  url: img,
                  height: 112.h,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  fallbackIcon: Icons.apartment_rounded,
                ),
              ),
              Positioned(
                top: 8.h,
                right: 8.w,
                child: BuyerGlassPill(
                  onTap: () => _toggleSave(p),
                  padding: EdgeInsets.all(6.r),
                  child: Icon(
                    saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    size: 15.sp,
                    color: saved ? const Color(0xFFEF4444) : BuyerMorphicTheme.primaryGreen,
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(10.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (price > 0)
                    Text(
                      formatPrice(price),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800,
                        color: BuyerMorphicTheme.primaryGreen,
                      ),
                    ),
                  Text(
                    subSpec.isNotEmpty ? subSpec : _propTitle(p),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: BuyerMorphicTheme.ink,
                    ),
                  ),
                  Text(
                    _propLocality(p),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(fontSize: 10.sp, color: BuyerMorphicTheme.muted),
                  ),
                  Builder(
                    builder: (_) {
                      final distKm = _c.computeDistanceKm(_lat(p), _lng(p));
                      if (distKm == null) return const SizedBox.shrink();
                      return Padding(
                        padding: EdgeInsets.only(top: 2.h),
                        child: Text(
                          '${distKm.toStringAsFixed(1)} km away',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 9.5.sp,
                            fontWeight: FontWeight.w600,
                            color: BuyerMorphicTheme.primaryGreen,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  //  MAP VIEW (All Near Properties + Horizontal Scroll Carousel)
  // ---------------------------------------------------------------
  Widget _buildMapView(List<Map<String, dynamic>> props) {
    final userCoord = _c.userCoordinates.value ?? const LatLng(26.9124, 75.7873);
    final mapProps = props.where((p) {
      final la = _lat(p);
      final ln = _lng(p);
      return la != null && ln != null && !(la == 0 && ln == 0);
    }).toList()
      ..sort((a, b) {
        final da = _c.computeDistanceKm(_lat(a), _lng(a)) ?? 99999;
        final db = _c.computeDistanceKm(_lat(b), _lng(b)) ?? 99999;
        return da.compareTo(db);
      });

    final safeIdx = mapProps.isEmpty ? 0 : _mapSelectedIndex.clamp(0, mapProps.length - 1);
    final markers = <Marker>{};
    if (_markerIcon != null) {
      for (int i = 0; i < mapProps.length; i++) {
        final p = mapProps[i];
        final la = _lat(p)!;
        final ln = _lng(p)!;
        final isSelected = i == safeIdx;
        final icon = isSelected
            ? (_selectedMarkerIcon ?? _markerIcon!)
            : _markerIcon!;
        markers.add(
          Marker(
            markerId: MarkerId(_propId(p).isNotEmpty ? _propId(p) : 'm_$i'),
            position: LatLng(la, ln),
            icon: icon,
            anchor: const Offset(0.5, 0.5),
            zIndexInt: isSelected ? 2 : 1,
            onTap: () {
              setState(() {
                _mapSelectedIndex = i;
                _popupProperty = p;
                _isMarkerTapAnimating = true;
              });
              _mapCtrl?.animateCamera(CameraUpdate.newLatLng(LatLng(la, ln))).then((_) {
                _updateExplorePopupOffset();
              });
              _updateExplorePopupOffset();
              if (_mapPageCtrl.hasClients) {
                _mapPageCtrl
                    .animateToPage(
                  i,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                )
                    .whenComplete(() {
                  _isMarkerTapAnimating = false;
                });
              } else {
                _isMarkerTapAnimating = false;
              }
            },
          ),
        );
      }
    }

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(target: userCoord, zoom: 12.5),
          myLocationEnabled: true,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          markers: markers,
          onMapCreated: (c) => _mapCtrl = c,
          onTap: (_) {
            if (_popupProperty != null || _popupOffset != null) {
              setState(() {
                _popupProperty = null;
                _popupOffset = null;
              });
            }
          },
          onCameraMove: (_) {
            if (_popupProperty != null) _updateExplorePopupOffset();
          },
          onCameraIdle: () {
            if (_popupProperty != null) _updateExplorePopupOffset();
          },
        ),
        if (_popupProperty != null && _popupOffset != null)
          _buildExploreMarkerPopup(_popupProperty!, _popupOffset!),
        Positioned(
          top: 12.h,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: EdgeInsets.all(4.r),
              decoration: BuyerMorphicTheme.cardDecoration(radius: 26),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _mapToggleBtn('List', Icons.grid_view_rounded, !_isMapMode, () {
                    setState(() => _isMapMode = false);
                  }),
                  _mapToggleBtn('Map', Icons.location_on_rounded, _isMapMode, () {}),
                ],
              ),
            ),
          ),
        ),
        if (mapProps.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 78.h,
            height: 158.h,
            child: PageView.builder(
              controller: _mapPageCtrl,
              itemCount: mapProps.length,
              onPageChanged: (idx) {
                if (_isMarkerTapAnimating) return;
                if (idx < 0 || idx >= mapProps.length) return;
                final selected = mapProps[idx];
                setState(() {
                  _mapSelectedIndex = idx;
                  _popupProperty = selected;
                });
                final la = _lat(selected);
                final ln = _lng(selected);
                if (la != null && ln != null && !(la == 0 && ln == 0)) {
                  _mapCtrl
                      ?.animateCamera(CameraUpdate.newLatLng(LatLng(la, ln)))
                      .then((_) => _updateExplorePopupOffset());
                  _updateExplorePopupOffset();
                }
              },
              itemBuilder: (_, idx) {
                final item = mapProps[idx];
                final isSelected = idx == safeIdx;
                final p = _propPrice(item);
                final loc = _propLocality(item);
                final distKm = _c.computeDistanceKm(_lat(item), _lng(item));
                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6.w),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18.r),
                      border: Border.all(
                        color: isSelected
                            ? BuyerMorphicTheme.primaryGreen
                            : Colors.transparent,
                        width: isSelected ? 1.8 : 0,
                      ),
                    ),
                    child: BuyerMorphicCard(
                      onTap: () => _openDetails(item),
                      padding: EdgeInsets.all(11.w),
                      child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12.r),
                              child: ImageCase(
                                url: _imageUrl(item),
                                width: 64.w,
                                height: 64.w,
                                fit: BoxFit.cover,
                                fallbackIcon: Icons.home_work_rounded,
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _propTitle(item),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w700,
                                      color: BuyerMorphicTheme.ink,
                                    ),
                                  ),
                                  if (p > 0)
                                    Text(
                                      formatPrice(p),
                                      style: GoogleFonts.poppins(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w800,
                                        color: BuyerMorphicTheme.primaryGreen,
                                      ),
                                    ),
                                  if (loc.isNotEmpty || distKm != null)
                                    Text(
                                      [
                                        if (loc.isNotEmpty) loc,
                                        if (distKm != null) '${distKm.toStringAsFixed(1)} km',
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.poppins(fontSize: 10.5.sp, color: BuyerMorphicTheme.muted),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _openDetails(item),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: BuyerMorphicTheme.primaryGreen,
                                  side: const BorderSide(color: BuyerMorphicTheme.primaryGreen),
                                  padding: EdgeInsets.symmetric(vertical: 8.h),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                                ),
                                child: const Text('View Details'),
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  final phone = (item['partnerPhone'] ?? item['phone'] ?? '').toString();
                                  if (phone.isEmpty) {
                                    AppToast.showInfo('Contact available on property details.');
                                    return;
                                  }
                                  await launchUrl(Uri.parse('tel:$phone'));
                                },
                                icon: Icon(Icons.call_rounded, size: 15.sp),
                                label: const Text('Call'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: BuyerMorphicTheme.primaryGreen,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(vertical: 8.h),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _mapToggleBtn(String label, IconData icon, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: active ? BuyerMorphicTheme.primaryGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(22.r),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15.sp, color: active ? Colors.white : BuyerMorphicTheme.ink),
            SizedBox(width: 5.w),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : BuyerMorphicTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  FLOATING PILL BAR (List | Map | Sort)
  // ---------------------------------------------------------------
  Widget _buildListPropertyButton() {
    return SizedBox(
      height: 36.h,
      child: Material(
        color: BuyerMorphicTheme.primaryGreen.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20.r),
        elevation: 4,
        shadowColor: Colors.black26,
        child: InkWell(
          borderRadius: BorderRadius.circular(20.r),
          onTap: () => Get.toNamed(
            AppRoutes.chooseRole,
            arguments: {'preselect': 'seller'},
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_home_work_outlined, size: 15.sp, color: Colors.white),
                SizedBox(width: 6.w),
                Text(
                  'List Property',
                  style: GoogleFonts.poppins(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingPillBar() {
    return Container(
      padding: EdgeInsets.all(5.r),
      decoration: BuyerMorphicTheme.cardDecoration(radius: 32),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pillAction('List', Icons.grid_view_rounded, !_isMapMode, () {
            setState(() => _isMapMode = false);
          }),
          SizedBox(width: 4.w),
          _pillAction('Map', Icons.location_on_outlined, _isMapMode, () {
            setState(() => _isMapMode = true);
          }),
          SizedBox(width: 4.w),
          _pillAction('Sort', Icons.swap_vert_rounded, false, () {
            if (_isMapMode) {
              setState(() {
                _isMapMode = false;
                _tab = _ExploreTab.all;
              });
            }
            _openSortSheet();
          }),
        ],
      ),
    );
  }

  Widget _pillAction(String label, IconData icon, bool active, VoidCallback onTap) {
    return ScaleTap(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: active ? BuyerMorphicTheme.primaryGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(26.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16.sp, color: active ? Colors.white : BuyerMorphicTheme.ink),
            SizedBox(width: 6.w),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : BuyerMorphicTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  FILTERS BOTTOM SHEET (Backend-supported params only)
  // ---------------------------------------------------------------
  void _openFiltersSheet() {
    String status = _statusFilter;
    String type = _typeFilter;
    bool onlyVerified = _onlyVerified;
    RangeValues budget = _budgetRange;

    Get.bottomSheet(
      StatefulBuilder(
        builder: (ctx, setModal) => Container(
          padding: EdgeInsets.fromLTRB(18.w, 12.h, 18.w, 20.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(onPressed: Get.back, icon: const Icon(Icons.close_rounded)),
                    Expanded(
                      child: Center(
                        child: Text(
                          'Filters',
                          style: GoogleFonts.poppins(fontSize: 16.sp, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setModal(() {
                        status = 'All';
                        type = 'All';
                        onlyVerified = false;
                        budget = const RangeValues(10, 500);
                      }),
                      child: Text(
                        'Clear All',
                        style: GoogleFonts.poppins(
                          color: BuyerMorphicTheme.primaryGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                _sheetLabel('Transaction Type'),
                Wrap(
                  spacing: 8.w,
                  children: ['All', 'Buy', 'Rent']
                      .map((s) => _choiceChip(s, status == s, () => setModal(() => status = s)))
                      .toList(),
                ),
                SizedBox(height: 14.h),
                _sheetLabel('Category'),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: ['All', 'Apartment', 'Villa', 'Plot', 'Commercial']
                      .map((t) => _choiceChip(t, type == t, () => setModal(() => type = t)))
                      .toList(),
                ),
                SizedBox(height: 14.h),
                _sheetLabel('Verification Status'),
                Wrap(
                  spacing: 8.w,
                  children: [
                    _choiceChip('All', !onlyVerified, () => setModal(() => onlyVerified = false)),
                    _choiceChip('Verified Only', onlyVerified, () => setModal(() => onlyVerified = true)),
                  ],
                ),
                SizedBox(height: 14.h),
                _sheetLabel('Budget'),
                RangeSlider(
                  values: budget,
                  min: 10,
                  max: 500,
                  activeColor: BuyerMorphicTheme.primaryGreen,
                  inactiveColor: BuyerMorphicTheme.softMint,
                  onChanged: (v) => setModal(() => budget = v),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('₹${budget.start.round()} L', style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600)),
                    Text(
                      budget.end >= 500 ? '₹5 Cr+' : '₹${(budget.end / 100).toStringAsFixed(1)} Cr',
                      style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _statusFilter = 'All';
                            _typeFilter = 'All';
                            _onlyVerified = false;
                            _budgetRange = const RangeValues(10, 500);
                          });
                          _c.clearPropertyFilters();
                          Get.back();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Reset'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 13.h),
                          foregroundColor: BuyerMorphicTheme.ink,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _statusFilter = status;
                            _typeFilter = type;
                            _onlyVerified = onlyVerified;
                            _budgetRange = budget;
                          });
                          _syncBackendFilters();
                          Get.back();
                        },
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 13.h),
                          backgroundColor: BuyerMorphicTheme.primaryGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                        ),
                        child: const Text('Apply Filters'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _sheetLabel(String text) => Padding(
        padding: EdgeInsets.only(bottom: 8.h),
        child: Text(
          text,
          style: GoogleFonts.poppins(
            fontSize: 13.sp,
            fontWeight: FontWeight.w700,
            color: BuyerMorphicTheme.ink,
          ),
        ),
      );

  Widget _choiceChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: selected ? BuyerMorphicTheme.primaryGreen : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: selected ? BuyerMorphicTheme.primaryGreen : BuyerMorphicTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12.sp,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : BuyerMorphicTheme.ink,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  SORT BY BOTTOM SHEET
  // ---------------------------------------------------------------
  void _openSortSheet() {
    _ExploreSort tempSort = _sort;
    bool tempMap = _isMapMode;

    Get.bottomSheet(
      StatefulBuilder(
        builder: (ctx, setModal) => Container(
          padding: EdgeInsets.fromLTRB(18.w, 14.h, 18.w, 22.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Sort By', style: GoogleFonts.poppins(fontSize: 17.sp, fontWeight: FontWeight.w700)),
                  IconButton(onPressed: Get.back, icon: const Icon(Icons.close_rounded)),
                ],
              ),
              ...[
                (_ExploreSort.relevance, 'Relevance'),
                (_ExploreSort.priceLowHigh, 'Price: Low to High'),
                (_ExploreSort.priceHighLow, 'Price: High to Low'),
                (_ExploreSort.newest, 'Newest First'),
                (_ExploreSort.nearest, 'Nearest to You'),
              ].map((entry) {
                final selected = tempSort == entry.$1;
                return InkWell(
                  onTap: () => setModal(() => tempSort = entry.$1),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    child: Row(
                      children: [
                        Container(
                          width: 20.w,
                          height: 20.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected ? BuyerMorphicTheme.primaryGreen : BuyerMorphicTheme.muted,
                              width: selected ? 6 : 1.6,
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          entry.$2,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5.sp,
                            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                            color: BuyerMorphicTheme.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              SizedBox(height: 8.h),
              _sheetLabel('View Type'),
              Row(
                children: [
                  Expanded(
                    child: _viewTypeBox('List', Icons.grid_view_rounded, !tempMap, () {
                      setModal(() => tempMap = false);
                    }),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _viewTypeBox('Map', Icons.location_on_outlined, tempMap, () {
                      setModal(() => tempMap = true);
                    }),
                  ),
                ],
              ),
              SizedBox(height: 18.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _sort = tempSort;
                      _isMapMode = tempMap;
                    });
                    Get.back();
                  },
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    backgroundColor: BuyerMorphicTheme.primaryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                  ),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _viewTypeBox(String label, IconData icon, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          color: selected ? BuyerMorphicTheme.softMint : Colors.white,
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: selected ? BuyerMorphicTheme.primaryGreen : BuyerMorphicTheme.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? BuyerMorphicTheme.primaryGreen : BuyerMorphicTheme.ink),
            SizedBox(height: 4.h),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: selected ? BuyerMorphicTheme.primaryGreen : BuyerMorphicTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExploreMarkerPopup(Map<String, dynamic> item, Offset markerPos) {
    final size = MediaQuery.of(context).size;
    final double cardWidth = 232.w.clamp(200.0, size.width - 24.0);
    const double cardHeight = 92.0;
    const double arrowHeight = 8.0;
    const double markerClearance = 24.0;

    final double left = (markerPos.dx - cardWidth / 2).clamp(
      12.0,
      (size.width - cardWidth - 12.0).clamp(12.0, double.infinity),
    );
    final double rawTop = markerPos.dy - markerClearance - cardHeight - arrowHeight;
    final double maxTop = (size.height - cardHeight - arrowHeight - 250.h).clamp(64.0, size.height);
    final double top = rawTop.clamp(64.0, maxTop);
    final double arrowDx = (markerPos.dx - left - 7.0).clamp(14.0, cardWidth - 28.0);
    final price = _propPrice(item);
    final loc = _propLocality(item);

    return Positioned(
      left: left,
      top: top,
      width: cardWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _openDetails(item),
            child: Container(
              height: cardHeight,
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14.r),
                border: Border.all(
                  color: BuyerMorphicTheme.primaryGreen.withValues(alpha: 0.25),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10.r),
                    child: ImageCase(
                      url: _imageUrl(item),
                      width: 68.w,
                      height: 74.h,
                      fit: BoxFit.cover,
                      fallbackIcon: Icons.home_work_rounded,
                    ),
                  ),
                  SizedBox(width: 9.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                _propTitle(item),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: BuyerMorphicTheme.ink,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() {
                                _popupProperty = null;
                                _popupOffset = null;
                              }),
                              child: Padding(
                                padding: EdgeInsets.only(left: 4.w),
                                child: Icon(Icons.close_rounded, size: 15.sp, color: BuyerMorphicTheme.muted),
                              ),
                            ),
                          ],
                        ),
                        if (loc.isNotEmpty)
                          Text(
                            loc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 10.sp,
                              color: BuyerMorphicTheme.muted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                price > 0 ? formatPrice(price) : 'Price on Request',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: BuyerMorphicTheme.primaryGreen,
                                ),
                              ),
                            ),
                            Icon(Icons.arrow_forward_ios_rounded, size: 11.sp, color: BuyerMorphicTheme.primaryGreen),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(left: arrowDx),
            child: CustomPaint(
              size: const Size(14, arrowHeight),
              painter: _ExploreMapTrianglePainter(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExploreMapTrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
