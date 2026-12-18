import 'package:get/get.dart';

import '../../partner/models/partner_models.dart';
import '../../auth/application/auth_controller.dart';
import '../../../core/widgets/app_toast.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import '../models/seller_home_feed_model.dart';
import '../models/seller_model.dart';
import '../models/seller_insights_model.dart';
import '../../buyer/models/buyer_dashboard_model.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/location_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/services/notification_service.dart';
import '../data/seller_repository.dart';
import '../../partner/controllers/partner_home_controller.dart';

/// GetX Controller for managing Seller Dashboard state & API integrations
class SellerController extends GetxController with WidgetsBindingObserver {
  final SellerRepository _repository;

  SellerController({SellerRepository? repository})
      : _repository = repository ?? SellerRepository();

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);

    // Run seller data loads only when a seller session exists. Creating this
    // controller on public screens (registration, etc.) must not trigger API
    // calls or a location prompt before login.
    Future.microtask(() async {
      String role = '';
      String? sellerMongoId;
      try {
        role = ((await StorageService.instance.role) ?? '').trim().toLowerCase();
        sellerMongoId = await SecureStorageService.instance.getSellerMongoId();
      } catch (_) {}
      if (role.isNotEmpty && role != 'seller') return;
      if (sellerMongoId == null || sellerMongoId.isEmpty) return;

      loadSellerHome();
      fetchNotifications();
      loadSellerAvatar();
      fetchSellerLocation();

      // Subscribe to seller FCM topics + register device with backend
      StorageService.instance.userId.then((uid) {
        NotificationService.instance.syncRoleTopics(
          role: 'seller',
          userId: uid,
        );
        // ✅ Register FCM device token with backend
        NotificationService.instance.registerDeviceAfterLogin();
      });
    });
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && sellerId.value.isNotEmpty) {
      syncSilently();
    }
  }

  /// Silent refresh on app resume / explicit refresh. Uses a single
  /// loadSellerHome call (it already refreshes notifications in enrichment)
  /// instead of a separate polling timer, saving battery and data.
  Future<void> syncSilently() async {
    if (sellerId.value.isEmpty) return;
    try {
      await loadSellerHome(silent: true);
      await loadLocalDraft();
    } catch (e) {
      debugPrint('⚠️ SellerController silent sync notice: $e');
    }
  }

  // Observable state variables
  final RxBool isLoading = false.obs;
  final RxBool isSubmittingKYC = false.obs;
  final RxString errorMessage = ''.obs;

  final Rxn<SellerModel> sellerProfile = Rxn<SellerModel>();
  final Rxn<SellerSummaryModel> summaryStats = Rxn<SellerSummaryModel>();
  final RxList<dynamic> sellerProperties = <dynamic>[].obs;
  final Rxn<SellerApplicationModel> currentApplication = Rxn<SellerApplicationModel>();
  final Rxn<Map<String, dynamic>> localDraft = Rxn<Map<String, dynamic>>();

  Future<void> loadLocalDraft() async {
    try {
      final draft = await StorageService.instance.getPropertyDraft();
      localDraft.value = draft;
    } catch (_) {}
  }

  // Dynamic Promotion Plans & Submitted Boost Requests
  final RxList<PromotionPlanModel> propertyPromotionPlans = <PromotionPlanModel>[].obs;
  final RxBool promotionPlansLoading = false.obs;

  final RxList<SellerBoostRequestModel> submittedBoostRequests = <SellerBoostRequestModel>[].obs;
  final RxBool boostRequestsLoading = false.obs;

  // ---------------------------------------------------------------------
  // Dashboard Header & Notifications (/api/v1/user/dashboard-header)
  // ---------------------------------------------------------------------
  final Rxn<BuerDashboardModel> dashboardHeader = Rxn<BuerDashboardModel>();
  final RxInt unreadNotificationsCount = 0.obs;
  final RxList<dynamic> notificationsList = <dynamic>[].obs;
  final RxBool notificationsLoading = false.obs;

  // ---------------------------------------------------------------------
  // Profile avatar management & sync
  // ---------------------------------------------------------------------
  final RxString sellerAvatarLocalPath = ''.obs;
  final RxString sellerAvatarNetworkUrl = ''.obs;

  Future<void> loadSellerAvatar() async {
    final local = await StorageService.instance.sellerLocalAvatarPath;
    if (local != null && local.isNotEmpty && File(local).existsSync()) {
      sellerAvatarLocalPath.value = local;
    }
    final net = sellerProfile.value?.avatar;
    if (net != null && net.isNotEmpty) {
      sellerAvatarNetworkUrl.value = net;
    }
  }

  Future<void> updateSellerAvatar(String newPath) async {
    sellerAvatarLocalPath.value = newPath;
    await StorageService.instance.saveSellerLocalAvatarPath(newPath);
  }

  // ---------------------------------------------------------------------
  // Seller Location state & GPS capture
  // ---------------------------------------------------------------------
  final RxString sellerLocation = 'Fetching location...'.obs;
  final RxBool isLocationLoading = false.obs;

  Future<void> fetchSellerLocation() async {
    // 1. Check seller profile location
    final locMap = sellerProfile.value?.location;
    if (locMap != null) {
      final city = locMap['city']?.toString() ?? '';
      final locality = locMap['locality']?.toString() ?? '';
      final state = locMap['state']?.toString() ?? '';
      if (locality.isNotEmpty && city.isNotEmpty) {
        sellerLocation.value = '$locality, $city';
        return;
      } else if (city.isNotEmpty) {
        sellerLocation.value = state.isNotEmpty ? '$city, $state' : city;
        return;
      }
    }

    // 2. Check locally stored location
    try {
      final stored = await StorageService.instance.location;
      if (stored != null && stored['city'] != null && stored['city'].toString().isNotEmpty) {
        final city = stored['city'].toString();
        final state = stored['state']?.toString() ?? '';
        sellerLocation.value = state.isNotEmpty ? '$city, $state' : city;
        return;
      }
    } catch (_) {}

    // 3. Try live device location via LocationService
    try {
      isLocationLoading.value = true;
      final result = await LocationService().getCurrentLocation();
      if (result.city.isNotEmpty) {
        sellerLocation.value = result.state.isNotEmpty
            ? '${result.city}, ${result.state}'
            : result.city;
        return;
      }
    } catch (_) {
    } finally {
      isLocationLoading.value = false;
    }

    if (sellerLocation.value == 'Fetching location...') {
      sellerLocation.value = 'Location not set';
    }
  }

  // ---------------------------------------------------------------------
  // Seller Home dashboard state (stat cards, partner card, progress
  // tracker, AI suggestion, recent updates feed).
  // ---------------------------------------------------------------------

  final RxBool isHomeLoading = false.obs;
  final RxString homeError = ''.obs;
  final RxString sellerId = ''.obs;

  final RxList<SellerPropertyBrief> properties = <SellerPropertyBrief>[].obs;
  final Rxn<SellerPropertyBrief> progressProperty = Rxn<SellerPropertyBrief>();

  final RxInt myListingsCount = 0.obs;
  final RxInt partnerReviewCount = 0.obs;
  final RxInt buyerInterestCount = 0.obs;
  final RxInt offersToReviewCount = 0.obs;

  final RxBool aiSuggestionAvailable = false.obs;
  final RxString aiSuggestionBody = ''.obs;

  final RxList<SellerUpdateItem> recentUpdates = <SellerUpdateItem>[].obs;

  // Used by the "My Partner" and "Seller Profile" screens (Site Visits stat
  // card + the onboarding progress card's "Next appointment" notice).
  final RxInt siteVisitsCount = 0.obs;
  final Rxn<DateTime> nextVisitAt = Rxn<DateTime>();

  // Raw leads/visits scoped to this seller's own properties (already
  // filtered down from the assigned partner's full lists inside
  // loadSellerHome). Exposed so screens like Seller Insights can compute
  // their own aggregates (weekly buckets, per-property breakdowns, trend
  // deltas) straight from live data without re-fetching.
  final RxList<Map<String, dynamic>> sellerLeads = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> sellerVisits = <Map<String, dynamic>>[].obs;

  // Canonical Seller Insights counts (GET /v1/sellers/me/insights).
  final Rxn<SellerInsightsModel> sellerInsights = Rxn<SellerInsightsModel>();
  final RxBool isInsightsLoading = false.obs;
  final RxString insightsError = ''.obs;
  final RxString insightsPeriod = '30d'.obs;
  int _insightsRequestSeq = 0;

  /// Loads canonical seller counts for the selected period. On failure the
  /// previous counts are cleared so the UI can show failure, not zero.
  Future<void> loadSellerInsights({String? period, bool silent = false}) async {
    final p = period ?? insightsPeriod.value;
    insightsPeriod.value = p;
    final seq = ++_insightsRequestSeq;
    if (!silent) isInsightsLoading.value = true;
    insightsError.value = '';
    try {
      final result = await _repository.getSellerInsights(period: p);
      if (seq != _insightsRequestSeq) return;
      sellerInsights.value = result;
    } catch (e) {
      if (seq != _insightsRequestSeq) return;
      sellerInsights.value = null;
      insightsError.value = 'Could not load insights right now.';
      debugPrint('⚠️ Seller Insights fetch notice: $e');
    } finally {
      if (seq == _insightsRequestSeq) isInsightsLoading.value = false;
    }
  }

  final RxList<Map<String, dynamic>> sellerOffers = <Map<String, dynamic>>[].obs;
  final RxBool isOffersLoading = false.obs;
  final RxString offersError = ''.obs;
  final RxnString updatingOfferId = RxnString();

  Future<void> loadSellerOffers({String? period, bool silent = false}) async {
    final p = period ?? insightsPeriod.value;
    if (!silent) isOffersLoading.value = true;
    offersError.value = '';
    try {
      final list = await _repository.getSellerOffers(period: p);
      sellerOffers.assignAll(list);
    } catch (e) {
      offersError.value = 'Could not load offers right now.';
      debugPrint('⚠️ Seller Offers fetch notice: $e');
    } finally {
      isOffersLoading.value = false;
    }
  }

  Future<bool> respondToOffer(String offerId, String status) async {
    if (offerId.isEmpty) return false;
    updatingOfferId.value = offerId;
    try {
      final updated = await _repository.updateOfferStatus(offerId, status: status);
      final idx = sellerOffers.indexWhere((o) => o['_id']?.toString() == offerId);
      if (idx >= 0) {
        if (updated.isNotEmpty) {
          sellerOffers[idx] = updated;
        } else {
          final copy = Map<String, dynamic>.from(sellerOffers[idx]);
          copy['status'] = status;
          sellerOffers[idx] = copy;
        }
        sellerOffers.refresh();
      }
      await Future.wait([
        loadSellerInsights(period: insightsPeriod.value, silent: true),
        loadSellerOffers(period: insightsPeriod.value, silent: true),
      ]);
      return true;
    } catch (e) {
      offersError.value = e.toString();
      return false;
    } finally {
      updatingOfferId.value = null;
    }
  }

  /// Returns the assigned partner name across seller properties or null
  String? get assignedPartnerName {
    if (progressProperty.value?.partnerName?.isNotEmpty == true) {
      return progressProperty.value!.partnerName;
    }
    for (final p in properties) {
      if (p.partnerName != null && p.partnerName!.isNotEmpty) {
        return p.partnerName;
      }
    }
    return null;
  }

  /// Returns the assigned partner phone across seller properties or null
  String? get assignedPartnerPhone {
    if (progressProperty.value?.partnerPhone?.isNotEmpty == true) {
      return progressProperty.value!.partnerPhone;
    }
    for (final p in properties) {
      if (p.partnerPhone != null && p.partnerPhone!.isNotEmpty) {
        return p.partnerPhone;
      }
    }
    return null;
  }

  /// Load complete dashboard data for a given Seller ID
  Future<void> fetchSellerDashboardData(String sellerId) async {
    if (sellerId.isEmpty) return;

    try {
      isLoading.value = true;
      errorMessage.value = '';

      await Future.wait([
        () async {
          try {
            final profile = await _repository.getSellerById(sellerId);
            sellerProfile.value = profile;
            debugPrint('✅ Seller Profile loaded: ${profile.name} (${profile.sellerId})');
          } catch (e) {
            debugPrint('⚠️ Seller Profile fetch notice: $e');
          }
        }(),
        () async {
          try {
            final summary = await _repository.getSellerSummary(sellerId);
            summaryStats.value = summary;
            debugPrint('✅ Seller Summary loaded: Total=${summary.totalProperties}, Listed=${summary.listedProperties}');
          } catch (e) {
            debugPrint('⚠️ Seller Summary fetch notice: $e');
          }
        }(),
        () async {
          try {
            final properties = await _repository.getSellerProperties(sellerId);
            sellerProperties.assignAll(properties);
            debugPrint('✅ Seller Properties loaded: ${properties.length} properties');
          } catch (e) {
            debugPrint('⚠️ Seller Properties fetch notice: $e');
          }
        }(),
      ]);
    } catch (e) {
      errorMessage.value = e.toString();
    } finally {
      isLoading.value = false;
    }
  }

  bool _isCurrentlyLoadingHome = false;

  /// Loads everything the Seller Home screen needs with fast parallel fetching:
  /// profile, stats, and properties are loaded simultaneously so properties appear
  /// instantly on screen. Secondary partner enrichment, leads & visits follow in
  /// the background without delaying the primary UI render.
  Future<void> loadSellerHome({bool silent = false}) async {
    if (_isCurrentlyLoadingHome) return;
    _isCurrentlyLoadingHome = true;

    if (!silent && properties.isEmpty) {
      isHomeLoading.value = true;
    }
    homeError.value = '';

    try {
      final id = await SecureStorageService.instance.getSellerMongoId();
      if (id == null || id.isEmpty) {
        homeError.value = 'Please log in again to load your dashboard.';
        return;
      }
      sellerId.value = id;

      // 1. Fetch Profile, Summary Stats & Properties ALL IN PARALLEL!
      final results = await Future.wait([
        _repository.getSellerById(id).then<SellerModel?>((p) => p).catchError((e) {
          debugPrint('⚠️ Seller Home: profile fetch notice: $e');
          return null;
        }),
        _repository.getSellerSummary(id).then<SellerSummaryModel?>((s) => s).catchError((e) {
          debugPrint('⚠️ Seller Home: summary fetch notice: $e');
          return null;
        }),
        _repository.getSellerProperties(id).then<List<dynamic>>((r) => r).catchError((e) {
          debugPrint('⚠️ Seller Home: properties fetch notice: $e');
          return <dynamic>[];
        }),
      ]);

      final profile = results[0] as SellerModel?;
      final summary = results[1] as SellerSummaryModel?;
      final rawProps = results[2] as List<dynamic>;

      if (profile != null) {
        sellerProfile.value = profile;
        loadSellerAvatar();
        fetchSellerLocation();
      }

      if (summary != null) {
        summaryStats.value = summary;
      }

      sellerProperties.assignAll(rawProps);
      List<SellerPropertyBrief> parsedProperties = rawProps
          .whereType<Map>()
          .map((e) => SellerPropertyBrief.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      properties.assignAll(parsedProperties);

      final summaryTotal = summaryStats.value?.totalProperties ?? 0;
      myListingsCount.value = parsedProperties.length > summaryTotal
          ? parsedProperties.length
          : summaryTotal;
      partnerReviewCount.value = parsedProperties
          .where((p) =>
              p.stage == SellerPropertyStage.partnerReview ||
              p.stage == SellerPropertyStage.submitted)
          .length;

      // Focus property for progress tracker
      final notLive = parsedProperties.where((p) => p.stage != SellerPropertyStage.live).toList()
        ..sort((a, b) => (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
      SellerPropertyBrief? focus = notLive.isNotEmpty ? notLive.first : null;
      if (focus == null && parsedProperties.isNotEmpty) {
        final sorted = [...parsedProperties]
          ..sort((a, b) => (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
        focus = sorted.first;
      }
      progressProperty.value = focus;

      aiSuggestionAvailable.value = focus?.documentsPending ?? false;
      aiSuggestionBody.value = aiSuggestionAvailable.value
          ? 'Add the ownership document requested by your partner to complete verification.'
          : '';

      // ⚡ INSTANT FIRST-PAINT: Unblock the UI immediately so properties and stats render in < 1 second!
      isHomeLoading.value = false;
      loadLocalDraft();

      // 2. Background Enrichment: Partner Details, Leads & Visits (Non-blocking)
      _enrichPartnersAndLeads(parsedProperties, focus);
    } catch (e) {
      homeError.value = 'Could not load your dashboard right now.';
      debugPrint('⚠️ Seller Home: unexpected error: $e');
    } finally {
      isHomeLoading.value = false;
      _isCurrentlyLoadingHome = false;
    }
  }

  /// Background enrichment for partner profile details, leads, visits & notifications
  Future<void> _enrichPartnersAndLeads(
      List<SellerPropertyBrief> currentProps,
      SellerPropertyBrief? focus,
  ) async {
    try {
      // 1. Parallel partner profile lookup for properties that have partnerId
      final partnerIdsToFetch = currentProps
          .where((p) =>
              p.partnerId != null &&
              p.partnerId!.isNotEmpty &&
              (p.partnerName == null ||
                  p.partnerName!.isEmpty ||
                  p.partnerName == 'DigiNiwas Partner'))
          .map((p) => p.partnerId!)
          .toSet();

      if (partnerIdsToFetch.isNotEmpty) {
        final partnerEntries = await Future.wait(
          partnerIdsToFetch.map((pid) async {
            try {
              final pMap = await _repository.getPartnerByIdRaw(pid);
              if (pMap != null && pMap.isNotEmpty) {
                return MapEntry(pid, pMap);
              }
            } catch (_) {}
            return null;
          }),
        );

        final Map<String, Map<String, dynamic>> fetchedPartners = {
          for (final entry in partnerEntries)
            if (entry != null) entry.key: entry.value
        };

        if (fetchedPartners.isNotEmpty) {
          final enriched = properties.map((p) {
            if (p.partnerId != null && fetchedPartners.containsKey(p.partnerId!)) {
              final pMap = fetchedPartners[p.partnerId!]!;
              return p.copyWith(
                partnerName: pMap['name']?.toString() ??
                    pMap['fullName']?.toString() ??
                    'DigiNiwas Partner',
                partnerPhone: pMap['phone']?.toString() ?? pMap['mobile']?.toString(),
                partnerAvatarUrl: pMap['avatar']?.toString() ?? pMap['photo']?.toString(),
                partnerLocality: pMap['city']?.toString() ?? pMap['operatingAreas']?.toString(),
                partnerVerified: pMap['isVerified'] == true,
              );
            }
            return p;
          }).toList();
          properties.assignAll(enriched);
        }
      }

      // 2. Resolve Partner Leads & Visits in parallel
      String? partnerId = focus?.partnerId;
      if (partnerId == null || partnerId.isEmpty) {
        for (final p in properties) {
          if (p.partnerId != null && p.partnerId!.isNotEmpty) {
            partnerId = p.partnerId;
            break;
          }
        }
      }

      final propertyIds = properties.map((p) => p.id).where((id) => id.isNotEmpty).toSet();
      List<Map<String, dynamic>> leads = [];
      List<Map<String, dynamic>> visits = [];
      if (partnerId != null && partnerId.isNotEmpty) {
        final pair = await Future.wait([
          _repository.getPartnerLeadsRaw(partnerId).catchError((_) => <Map<String, dynamic>>[]),
          _repository.getPartnerVisitsRaw(partnerId).catchError((_) => <Map<String, dynamic>>[]),
        ]);
        leads = pair[0];
        visits = pair[1];
      }

      final myLeads = propertyIds.isEmpty
          ? leads
          : leads.where((l) => propertyIds.contains((l['propertyId'] ?? '').toString())).toList();
      final myVisits = propertyIds.isEmpty
          ? visits
          : visits.where((v) => propertyIds.contains((v['propertyId'] ?? '').toString())).toList();

      buyerInterestCount.value = myLeads.length;
      offersToReviewCount.value = myLeads.where((l) {
        final status = (l['status'] ?? '').toString().toLowerCase();
        return status.contains('offer') || status.contains('negotiat');
      }).length;

      siteVisitsCount.value = myVisits.length;
      sellerLeads.assignAll(myLeads);
      sellerVisits.assignAll(myVisits);

      DateTime? upcoming;
      for (final v in myVisits) {
        final status =
            (v['status'] ?? v['approvalStatus'] ?? '').toString().toLowerCase();
        if (status.contains('cancel') ||
            status.contains('complet') ||
            status.contains('reject')) {
          continue;
        }
        final when = DateTime.tryParse(
          (v['approvedVisitAt'] ?? v['requestedVisitAt'] ?? '').toString(),
        );
        if (when == null) continue;
        if (upcoming == null || when.isBefore(upcoming)) upcoming = when;
      }
      nextVisitAt.value = upcoming;

      recentUpdates.assignAll(_buildRecentUpdates(myLeads, myVisits, properties));
      await fetchNotifications(silent: true);
    } catch (e) {
      debugPrint('⚠️ _enrichPartnersAndLeads notice: $e');
    }
  }

  List<SellerUpdateItem> _buildRecentUpdates(
      List<Map<String, dynamic>> leads,
      List<Map<String, dynamic>> visits,
      List<SellerPropertyBrief> properties,
      ) {
    final items = <SellerUpdateItem>[];

    for (final v in visits) {
      final when = DateTime.tryParse(
        (v['requestedVisitAt'] ?? v['createdAt'] ?? '').toString(),
      ) ??
          DateTime.now();
      final status = (v['status'] ?? '').toString().toLowerCase();
      final who = (v['requestedBy'] is Map ? v['requestedBy']['name'] : null) ??
          (v['buyerSnapshot'] is Map ? v['buyerSnapshot']['name'] : null);
      items.add(SellerUpdateItem(
        kind: SellerUpdateKind.visit,
        title: status.contains('complet')
            ? 'Site visit completed${who != null ? ' with $who' : ''}'
            : 'Site visit requested${who != null ? ' by $who' : ''}',
        timestamp: when,
      ));
    }

    for (final l in leads) {
      final when = DateTime.tryParse((l['createdAt'] ?? '').toString()) ?? DateTime.now();
      final status = (l['status'] ?? '').toString().toLowerCase();
      final isOffer = status.contains('offer') || status.contains('negotiat');
      items.add(SellerUpdateItem(
        kind: isOffer ? SellerUpdateKind.offer : SellerUpdateKind.lead,
        title: isOffer
            ? '1 offer ready for your review'
            : 'New buyer interest${l['name'] != null ? ' from ${l['name']}' : ''}',
        timestamp: when,
      ));
    }

    for (final p in properties) {
      if (p.updatedAt == null) continue;
      items.add(SellerUpdateItem(
        kind: SellerUpdateKind.property,
        title: '${p.title} — ${stageLabel(p.stage)}',
        timestamp: p.updatedAt!,
      ));
    }

    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return items.take(6).toList();
  }

  /// Send Login OTP to Seller Email
  Future<bool> sendSellerLoginOtp(String email) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      await _repository.sendLoginOtp(email: email);
      return true;
    } catch (e) {
      errorMessage.value = e.toString();
      AppToast.showError(errorMessage.value);
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Verify Login OTP and Login Seller
  Future<bool> loginWithOtp(String email, String otp) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      final response = await _repository.loginWithOtp(email: email, otp: otp);
      if (response['success'] == true && response['data'] != null) {
        sellerProfile.value = SellerModel.fromJson(response['data']);
        return true;
      }
      return false;
    } catch (e) {
      errorMessage.value = e.toString();
      AppToast.showError(errorMessage.value);
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Submit Seller Registration Application (no KYC — plain registration
  /// per the API guide: name, email, phone, address, city, state, pinCode,
  /// country, latitude, longitude).
  Future<bool> submitRegistrationApplication({
    required String name,
    required String email,
    required String phone,
    required String address,
    required String city,
    required String state,
    required String pinCode,
    required String country,
    double? latitude,
    double? longitude,
  }) async {
    try {
      isSubmittingKYC.value = true;
      errorMessage.value = '';

      final appResult = await _repository.registerSellerApplication(
        name: name,
        email: email,
        phone: phone,
        address: address,
        city: city,
        state: state,
        pinCode: pinCode,
        country: country,
        latitude: latitude,
        longitude: longitude,
      );

      currentApplication.value = appResult;
      AppToast.showSuccess('Registration submitted. Please verify your email.');
      return true;
    } catch (e) {
      errorMessage.value = e.toString();
      AppToast.showError(errorMessage.value);
      return false;
    } finally {
      isSubmittingKYC.value = false;
    }
  }

  void addOrUpdateLocalProperty(Map<String, dynamic> rawProperty) {
    if (rawProperty.isEmpty) return;
    final pId = (rawProperty['_id'] ?? rawProperty['id'] ?? rawProperty['propertyId'])?.toString();
    if (pId == null || pId.isEmpty) return;

    // 1. Update or insert in sellerProperties
    final existingRawIdx = sellerProperties.indexWhere((p) {
      if (p is Map) {
        final id = (p['_id'] ?? p['id'] ?? p['propertyId'])?.toString();
        return id == pId;
      }
      return false;
    });
    if (existingRawIdx >= 0) {
      sellerProperties[existingRawIdx] = rawProperty;
    } else {
      sellerProperties.insert(0, rawProperty);
    }

    // 2. Update or insert in properties (SellerPropertyBrief)
    final brief = SellerPropertyBrief.fromJson(rawProperty);
    final existingBriefIdx = properties.indexWhere((p) => p.id == brief.id);
    if (existingBriefIdx >= 0) {
      properties[existingBriefIdx] = brief;
    } else {
      properties.insert(0, brief);
    }

    // 3. Update reactive counters
    myListingsCount.value = properties.length;
    partnerReviewCount.value = properties
        .where((p) =>
            p.stage == SellerPropertyStage.partnerReview ||
            p.stage == SellerPropertyStage.submitted)
        .length;
  }

  // ---------------------------------------------------------------------
  // Add Property flow — submits the new listing to POST /api/newproperties.
  // ---------------------------------------------------------------------

  final RxBool isSubmittingProperty = false.obs;
  final RxString submitPropertyError = ''.obs;
  final Rxn<Map<String, dynamic>> submittedProperty = Rxn<Map<String, dynamic>>();

  /// Submits a new property listing on behalf of the logged-in seller.
  /// Returns the created property map on success, null on failure (with
  /// [submitPropertyError] set and a snackbar already shown).
  Future<Map<String, dynamic>?> submitNewProperty({
    required Map<String, dynamic> fields,
    List<File> images = const [],
    File? floorPlan,
    File? reraCertificate,
    File? video,
    List<File> documents = const [],
  }) async {
    try {
      isSubmittingProperty.value = true;
      submitPropertyError.value = '';

      // Attach the logged-in seller or partner's identity as the listing creator
      final currentRoute = Get.currentRoute;
      bool isPartner = currentRoute == AppRoutes.agentAddProperty || fields['isPartnerFlow'] == true;
      String creatorRole = 'Seller';
      String? partnerId;
      String? id;
      String roleStr = '';

      try {
        final rawUser = await SecureStorageService.instance.getUserData();
        if (rawUser != null && rawUser.isNotEmpty) {
          final userMap = Map<String, dynamic>.from(jsonDecode(rawUser) as Map);
          roleStr = (userMap['role'] ?? userMap['accountType'] ?? '').toString().toLowerCase();
          if (roleStr == 'partner' || roleStr == 'agent') {
            isPartner = true;
          } else if (roleStr == 'seller') {
            isPartner = false;
          }

          if (isPartner) {
            String? pId = (userMap['_id'] ?? userMap['id'] ?? userMap['partnerId'])?.toString();
            if ((pId == null || pId.isEmpty) && Get.isRegistered<PartnerHomeController>()) {
              final phId = Get.find<PartnerHomeController>().partnerId.value;
              if (phId.isNotEmpty) pId = phId;
            }
            id = pId;
            partnerId = pId;
            creatorRole = 'Partner';
          } else {
            creatorRole = 'Seller';
            partnerId = null;
            for (final k in ['_id', 'id', 'userId']) {
              final v = userMap[k]?.toString();
              if (v != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(v.trim())) {
                id = v.trim();
                break;
              }
            }
            id ??= (userMap['_id'] ?? userMap['id'] ?? userMap['userId'] ?? userMap['sellerId'])?.toString();
          }
        }
      } catch (_) {}

      if (isPartner) {
        if ((partnerId == null || partnerId.isEmpty) && Get.isRegistered<PartnerHomeController>()) {
          final phId = Get.find<PartnerHomeController>().partnerId.value;
          if (phId.isNotEmpty) {
            partnerId = phId;
            id = phId;
          }
        }
        creatorRole = 'Partner';
      } else {
        if (id == null || id.isEmpty || !RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(id.trim())) {
          final mId = await SecureStorageService.instance.getSellerMongoId();
          if (mId != null && mId.isNotEmpty) id = mId;
        }
        creatorRole = 'Seller';
        partnerId = null;
      }

      var profile = sellerProfile.value;
      if (creatorRole == 'Seller' && profile == null && id != null && id.isNotEmpty) {
        try {
          profile = await _repository.getSellerById(id);
          sellerProfile.value = profile;
        } catch (e) {
          debugPrint('⚠️ submitNewProperty: could not load seller profile: $e');
        }
      }

      String? creatorName = profile?.name;
      String? creatorEmail = profile?.email;
      String? creatorPhone = profile?.phone;

      // Fallback to SecureStorage / SharedPreferences if profile was not fetched yet
      try {
        final rawUser = await SecureStorageService.instance.getUserData();
        if (rawUser != null && rawUser.isNotEmpty) {
          final uMap = Map<String, dynamic>.from(jsonDecode(rawUser) as Map);
          Map<String, dynamic> nested = {};
          if (uMap['seller'] is Map) {
            nested = Map<String, dynamic>.from(uMap['seller'] as Map);
          } else if (uMap['partner'] is Map) {
            nested = Map<String, dynamic>.from(uMap['partner'] as Map);
          } else if (uMap['user'] is Map) {
            nested = Map<String, dynamic>.from(uMap['user'] as Map);
          } else if (uMap['buyer'] is Map) {
            nested = Map<String, dynamic>.from(uMap['buyer'] as Map);
          }

          if (creatorName == null || creatorName.isEmpty) {
            creatorName = (uMap['name'] ?? uMap['fullName'] ?? uMap['userName'] ?? nested['name'] ?? nested['fullName'] ?? nested['userName'])?.toString();
          }
          if (creatorEmail == null || creatorEmail.isEmpty) {
            creatorEmail = (uMap['email'] ?? nested['email'])?.toString();
          }
          if (creatorPhone == null || creatorPhone.isEmpty) {
            creatorPhone = (uMap['phone'] ?? uMap['mobile'] ?? uMap['phoneNumber'] ?? nested['phone'] ?? nested['mobile'])?.toString();
          }
          if (id == null || id.isEmpty) {
            id = (uMap['_id'] ?? uMap['id'] ?? nested['_id'] ?? nested['id'])?.toString();
          }
        }
      } catch (_) {}

      if (creatorName == null || creatorName.isEmpty) {
        try {
          final sName = await StorageService.instance.name;
          if (sName != null && sName.isNotEmpty) creatorName = sName;
        } catch (_) {}
      }
      if (creatorPhone == null || creatorPhone.isEmpty) {
        try {
          final sPhone = await StorageService.instance.phone;
          if (sPhone != null && sPhone.isNotEmpty) creatorPhone = sPhone;
        } catch (_) {}
      }

      if ((creatorName == null || creatorName.isEmpty) && Get.isRegistered<AuthController>()) {
        try {
          final authData = Get.find<AuthController>().state.value.userData;
          if (authData != null) {
            Map<String, dynamic> nested = {};
            if (authData['seller'] is Map) {
              nested = Map<String, dynamic>.from(authData['seller'] as Map);
            } else if (authData['partner'] is Map) {
              nested = Map<String, dynamic>.from(authData['partner'] as Map);
            } else if (authData['user'] is Map) {
              nested = Map<String, dynamic>.from(authData['user'] as Map);
            }

            creatorName ??= (authData['name'] ?? authData['fullName'] ?? nested['name'] ?? nested['fullName'])?.toString();
            creatorEmail ??= (authData['email'] ?? nested['email'])?.toString();
            creatorPhone ??= (authData['phone'] ?? nested['phone'])?.toString();
          }
        } catch (_) {}
      }

      if (isPartner && Get.isRegistered<PartnerHomeController>()) {
        final ph = Get.find<PartnerHomeController>();
        if ((creatorName == null || creatorName.isEmpty) && ph.partnerName.value.isNotEmpty) {
          creatorName = ph.partnerName.value;
        }
        if ((creatorEmail == null || creatorEmail.isEmpty) && ph.partnerEmail.value.isNotEmpty) {
          creatorEmail = ph.partnerEmail.value;
        }
        if ((creatorPhone == null || creatorPhone.isEmpty) && ph.partnerPhone.value.isNotEmpty) {
          creatorPhone = ph.partnerPhone.value;
        }
      }

      String? sellerCode;
      try {
        final rawUser = await SecureStorageService.instance.getUserData();
        if (rawUser != null && rawUser.isNotEmpty) {
          final uMap = Map<String, dynamic>.from(jsonDecode(rawUser) as Map);
          sellerCode = uMap['sellerId']?.toString();
        }
      } catch (_) {}

      String effectiveRole = 'seller';
      if (isPartner) {
        effectiveRole = 'partner';
      } else if (roleStr.contains('admin')) {
        effectiveRole = 'admin';
      } else if (roleStr.contains('partner') || roleStr.contains('agent')) {
        effectiveRole = 'partner';
      } else {
        effectiveRole = 'seller';
      }

      final creatorFields = <String, dynamic>{
        if (id != null && id.isNotEmpty) ...{
          'creatorId': id,
          'userId': id,
          'createdBy': {
            'id': id,
            'role': effectiveRole,
            if (creatorName != null && creatorName.isNotEmpty) 'name': creatorName,
            if (creatorEmail != null && creatorEmail.isNotEmpty) 'email': creatorEmail,
            if (creatorPhone != null && creatorPhone.isNotEmpty) 'phone': creatorPhone,
          },
          'addedBy': {
            'userId': id,
            'role': creatorRole,
            'name': creatorName ?? '',
            'email': creatorEmail ?? '',
            'phone': creatorPhone ?? '',
          },
          'ownerId': id,
          if (creatorRole == 'Seller') ...{
            'sellerId': RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(id)
                ? id
                : ((sellerCode != null && sellerCode.isNotEmpty) ? sellerCode : id),
            if (sellerCode != null && sellerCode.isNotEmpty && sellerCode != id) 'sellerCode': sellerCode,
          },
        },
        'creatorRole': creatorRole,
        if (creatorRole == 'Partner' && partnerId != null && partnerId.isNotEmpty) 'partnerId': partnerId,
        if (creatorName != null && creatorName.isNotEmpty) ...{
          'creatorName': creatorName,
          'createdByName': creatorName,
          'addedByName': creatorName,
        },
        if (creatorEmail != null && creatorEmail.isNotEmpty) 'creatorEmail': creatorEmail,
        if (creatorPhone != null && creatorPhone.isNotEmpty) 'creatorPhone': creatorPhone,
      };

      final result = await _repository.createProperty(
        fields: {...fields, ...creatorFields},
        images: images,
        floorPlan: floorPlan,
        reraCertificate: reraCertificate,
        video: video,
        documents: documents,
      );

      submittedProperty.value = result;

      // Construct a complete property map merging form fields and server result
      final mergedCreated = <String, dynamic>{
        ...fields,
        ...creatorFields,
        ...result,
        '_id': (result['_id'] ?? result['id'] ?? fields['_id'] ?? 'prop_${DateTime.now().millisecondsSinceEpoch}').toString(),
        'title': (result['title'] ?? result['projectName'] ?? fields['title'] ?? fields['projectName'] ?? 'My Property').toString(),
        'price': result['price'] ?? fields['price'] ?? fields['expectedPrice'],
        'status': (result['status'] ?? result['propertyStatus'] ?? 'Submitted').toString(),
        'createdAt': (result['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
        'updatedAt': (result['updatedAt'] ?? DateTime.now().toIso8601String()).toString(),
      };

      // Immediately update observable state for the respective role only (backend is source of truth)
      if (creatorRole == 'Seller') {
        addOrUpdateLocalProperty(mergedCreated);
        if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
          Get.find<SellerController>(tag: 'sellerHome').addOrUpdateLocalProperty(mergedCreated);
        }
        if (Get.isRegistered<SellerController>(tag: 'myPropertiesScreen')) {
          Get.find<SellerController>(tag: 'myPropertiesScreen').addOrUpdateLocalProperty(mergedCreated);
        }

        // Auto-reload seller dashboards
        await loadSellerHome(silent: true);
        if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
          await Get.find<SellerController>(tag: 'sellerHome').loadSellerHome(silent: true);
        }
        if (Get.isRegistered<SellerController>(tag: 'myPropertiesScreen')) {
          await Get.find<SellerController>(tag: 'myPropertiesScreen').loadSellerHome(silent: true);
        }
      } else if (creatorRole == 'Partner') {
        if (Get.isRegistered<PartnerHomeController>()) {
          try {
            final ph = Get.find<PartnerHomeController>();
            ph.addOrUpdateLocalProperty(mergedCreated);
            ph.loadProperties();
          } catch (_) {}
        }
      }

      return result;
    } catch (e) {
      submitPropertyError.value = e.toString();
      return null;
    } finally {
      isSubmittingProperty.value = false;
    }
  }

  /// Delete a seller property: DELETE /api/newproperties/:id/delete
  Future<bool> deleteSellerProperty(String propertyId) async {
    try {
      isLoading.value = true;
      final ok = await _repository.deleteProperty(propertyId);
      if (ok) {
        properties.removeWhere((p) => p.id == propertyId);
        sellerProperties.removeWhere((p) => (p['_id'] ?? p['id']).toString() == propertyId);
        myListingsCount.value = properties.length;
        AppToast.showSuccess('Listing was removed successfully.');
        return true;
      }
      return false;
    } catch (e) {
      errorMessage.value = e.toString();
      AppToast.showError(errorMessage.value);
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Fetch live property boost plans (GET /v1/promotion-plans?targetType=PROPERTY)
  Future<void> loadPropertyPromotionPlans() async {
    try {
      promotionPlansLoading.value = true;
      final plans = await _repository.getPromotionPlans();
      propertyPromotionPlans.assignAll(plans);
    } catch (_) {
    } finally {
      promotionPlansLoading.value = false;
    }
  }

  /// Fetch submitted boost requests and track approval status (GET /v1/promotions/seller-requests)
  Future<void> loadSubmittedBoostRequests() async {
    try {
      boostRequestsLoading.value = true;
      final requests = await _repository.getSubmittedBoostRequests();
      submittedBoostRequests.assignAll(requests);
    } catch (_) {
    } finally {
      boostRequestsLoading.value = false;
    }
  }

  /// Submit boost request to assigned partner (POST /v1/promotions/seller-request)
  Future<bool> submitSellerBoostRequest({
    required String propertyId,
    required String promotionType,
    String? message,
    String? sellerId,
    String? partnerId,
  }) async {
    try {
      isLoading.value = true;
      final currentSellerId = sellerId ??
          (this.sellerId.value.isNotEmpty
              ? this.sellerId.value
              : (sellerProfile.value?.id.isNotEmpty == true
                  ? sellerProfile.value!.id
                  : sellerProfile.value?.sellerId));
      final res = await _repository.submitBoostRequest(
        propertyId: propertyId,
        promotionType: promotionType,
        message: message,
        sellerId: currentSellerId,
        partnerId: partnerId,
      );
      await loadSubmittedBoostRequests();
      final dynamicMsg = res['message']?.toString() ?? 'Boost request submitted to your assigned partner!';
      AppToast.showSuccess(dynamicMsg);
      return true;
    } catch (e) {
      final msg = (e is SellerException)
          ? e.message
          : e.toString().replaceAll('Exception: ', '').replaceAll('SellerException: ', '');
      errorMessage.value = msg;
      AppToast.showError(msg);
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Boost property
  Future<bool> boostSellerProperty(String propertyId, {String boostType = 'featured', int days = 7}) async {
    try {
      isLoading.value = true;
      final res = await _repository.boostProperty(propertyId, boostType: boostType, days: days);
      await loadSellerHome(silent: true);
      final dynamicMsg = res['message']?.toString() ?? 'Your property is now prioritized for higher visibility.';
      AppToast.showSuccess(dynamicMsg);
      return true;
    } catch (e) {
      final msg = (e is SellerException)
          ? e.message
          : e.toString().replaceAll('Exception: ', '').replaceAll('SellerException: ', '');
      errorMessage.value = msg;
      AppToast.showError(msg);
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Unboost property
  Future<bool> unboostSellerProperty(String propertyId) async {
    try {
      isLoading.value = true;
      await _repository.unboostProperty(propertyId);
      await loadSellerHome(silent: true);
      AppToast.showInfo('Property boost has been paused.');
      return true;
    } catch (e) {
      errorMessage.value = e.toString();
      AppToast.showError(errorMessage.value);
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Change Seller Password
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } catch (e) {
      errorMessage.value = e.toString();
      AppToast.showError(errorMessage.value);
      return false;
    } finally {
      isLoading.value = false;
    }
  }
  // ---------------------------------------------------------------------
  // Notification Actions
  // ---------------------------------------------------------------------
  // ---------------------------------------------------------------------
  // Notification Actions
  // ---------------------------------------------------------------------
  Future<void> loadDashboardHeader() async {
    // Kept for backward compatibility; silently handled if server is seller-role
    try {
      final header = await _repository.getDashboardHeader();
      if (header != null) {
        dashboardHeader.value = header;
      }
    } catch (_) {}
  }

  Future<void> fetchNotifications({bool silent = false}) async {
    if (!silent && notificationsList.isEmpty) {
      notificationsLoading.value = true;
    }
    try {
      final result = await _repository.getNotifications(page: 1, limit: 50);
      final rawList = (result['data'] as List?)?.whereType<Map<String, dynamic>>().toList() ?? [];

      // Deduplicate by _id
      final seenIds = <String>{};
      final freshList = <Map<String, dynamic>>[];
      for (final item in rawList) {
        final id = item['_id']?.toString() ?? item['id']?.toString() ?? '';
        if (id.isNotEmpty && seenIds.add(id)) {
          freshList.add(Map<String, dynamic>.from(item));
        }
      }

      // Sort newest first
      freshList.sort((a, b) {
        final da = DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime(0);
        final db = DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime(0);
        return db.compareTo(da);
      });

      // Detect newly arrived unread notifications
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

      notificationsList.assignAll(freshList);

      final apiUnreadCount = result['unreadCount'];
      if (apiUnreadCount is int) {
        unreadNotificationsCount.value = apiUnreadCount;
      } else {
        unreadNotificationsCount.value =
            freshList.where((item) => item['isRead'] != true && item['read'] != true).length;
      }

      if (newUnread.isNotEmpty) {
        NotificationService.syncInAppNotificationsToPush(
          notifications: newUnread,
          role: 'seller',
          maxNewToPush: 3,
        );
      }
    } catch (e) {
      debugPrint('⚠️ Error fetching seller notifications: $e');
    } finally {
      notificationsLoading.value = false;
    }
  }

  Future<void> markNotificationAsRead(String id) async {
    for (int i = 0; i < notificationsList.length; i++) {
      final item = notificationsList[i];
      if (item is Map) {
        final itemId = item['_id']?.toString() ?? item['id']?.toString();
        if (itemId == id) {
          final updated = Map<String, dynamic>.from(item);
          updated['isRead'] = true;
          updated['read'] = true;
          notificationsList[i] = updated;
          break;
        }
      }
    }
    if (unreadNotificationsCount.value > 0) {
      unreadNotificationsCount.value--;
    }
    await _repository.markNotificationAsRead(id);
  }

  Future<void> deleteNotification(String id) async {
    if (id.isEmpty) return;
    notificationsList.removeWhere((item) {
      if (item is Map) {
        final itemId = item['_id']?.toString() ?? item['id']?.toString() ?? item['notificationId']?.toString();
        return itemId == id;
      }
      return false;
    });
    unreadNotificationsCount.value = notificationsList
        .where((item) => item is Map && item['isRead'] != true && item['read'] != true)
        .length;
    try {
      await _repository.deleteNotification(id);
    } catch (_) {}
  }

  Future<void> clearAllNotifications() async {
    notificationsList.clear();
    unreadNotificationsCount.value = 0;
    await _repository.clearAllNotifications();
  }

  Future<void> markAllNotificationsAsRead() async {
    for (int i = 0; i < notificationsList.length; i++) {
      if (notificationsList[i] is Map) {
        final item = notificationsList[i] as Map;
        final updated = Map<String, dynamic>.from(item);
        updated['isRead'] = true;
        updated['read'] = true;
        notificationsList[i] = updated;
      }
    }
    unreadNotificationsCount.value = 0;
    await _repository.markAllNotificationsAsRead();
  }
}
