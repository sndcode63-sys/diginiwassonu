import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../data/partner_repository.dart';
import '../models/partner_models.dart';
import '../../buyer/controllers/buyer_home_controller.dart';
import '../../buyer/models/cms_service_model.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/account_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/razorpay_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';

class PartnerHomeController extends GetxController with WidgetsBindingObserver {
  PartnerHomeController({PartnerRepository? repository})
      : _repo = repository ?? PartnerRepository(ApiService.instance);

  final PartnerRepository _repo;

  final RxBool isBootstrapping = true.obs;
  final RxnString error = RxnString();
  final RxBool isBypassSession = false.obs;
  final RxBool usingFallbackPacks = false.obs;

  // Dashboard listens
  final RxnInt requestedTab = RxnInt();

  final RxString partnerId = ''.obs;
  final RxString partnerDisplayId = ''.obs;
  final RxString partnerName = 'Partner'.obs;
  final RxString partnerPhone = ''.obs;
  final RxString partnerEmail = ''.obs;
  final RxString partnerProfilePic = ''.obs;
  final RxBool isVerifiedPartner = false.obs;
  final RxString accountType = 'single'.obs;
  final RxBool isTeamOwner = false.obs;
  final RxBool isSubAgent = false.obs;
  final Rxn<PartnerProfile> partnerProfile = Rxn<PartnerProfile>();

  Future<void> updateProfilePicture(String path) async {
    partnerProfilePic.value = path;
    try {
      await SecureStorageService.instance.write(key: 'partner_profile_pic', value: path);
    } catch (_) {}
  }

  Future<void> removeProfilePicture() async {
    partnerProfilePic.value = '';
    try {
      await SecureStorageService.instance.delete(key: 'partner_profile_pic');
    } catch (_) {}
  }

  // Credits
  final RxInt creditBalance = 0.obs;
  final RxBool creditsLoading = false.obs;
  final RxList<Map<String, dynamic>> creditHistory =
      <Map<String, dynamic>>[].obs;
  final RxList<CreditPack> creditPacks = <CreditPack>[].obs;
  final RxBool purchaseLoading = false.obs;
  final Rxn<PartnerCreditWallet> creditWallet = Rxn<PartnerCreditWallet>();

  String get creditValidityText => creditWallet.value?.validityText ?? 'No Expiry';

  // Dynamic Admin Credit Settings & Products Pricing
  final RxInt leadUnlockCost = 51.obs;
  final RxDouble creditsPerRupee = 1.0.obs;
  final RxMap<String, int> productCreditCosts = <String, int>{}.obs;

  // Low Credit Balance Status (PDF Section 2-3: 1 UUID per login session, 30-min timer, max 3 popups)
  final RxBool isLowCreditBalance = false.obs;
  final RxString lowCreditMessage = ''.obs;
  final RxInt lowCreditThreshold = 100.obs;
  String? _lowBalanceSessionId;
  Timer? _lowBalanceTimer;
  bool _lowBalanceModalOpen = false;

  String get creditRateLabel {
    final rate = creditsPerRupee.value;
    if (rate <= 0) return '₹1 = 1 Credit';
    String fmt(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);
    if (rate >= 1.0) {
      final c = fmt(rate);
      return '₹1 = $c ${rate == 1.0 ? 'Credit' : 'Credits'}';
    } else {
      final r = fmt(1.0 / rate);
      return '₹$r = 1 Credit';
    }
  }

  // Leads
  final RxBool leadsLoading = false.obs;
  final Rxn<PartnerLeadsDashboard> leadsDashboard = Rxn<PartnerLeadsDashboard>();
  final RxList<PartnerLead> leads = <PartnerLead>[].obs;
  final RxString leadsTab = 'Available'.obs;
  final RxBool unlockLoading = false.obs;
  final RxBool noteSaving = false.obs;
  final RxBool refundSubmitting = false.obs;
  final RxBool refundClaimsLoading = false.obs;
  final RxList<PartnerLeadRefundClaim> refundClaims =
      <PartnerLeadRefundClaim>[].obs;

  // Properties
  final RxBool propertiesLoading = false.obs;
  final RxList<PartnerProperty> properties = <PartnerProperty>[].obs;
  final Rxn<PublishingSummary> publishingSummary = Rxn<PublishingSummary>();
  final RxString propertiesTab = 'All'.obs;
  final RxString propertySearch = ''.obs;

  // Tasks / visits / unassigned
  final RxBool tasksLoading = false.obs;
  final RxList<PartnerVisit> visits = <PartnerVisit>[].obs;
  final RxList<PartnerProperty> unassignedProperties =
      <PartnerProperty>[].obs;
  final Rxn<VisitsSummary> visitsSummary = Rxn<VisitsSummary>();
  final RxString tasksTab = 'In Progress'.obs;

  // Team
  final RxBool teamLoading = false.obs;
  final RxList<Map<String, dynamic>> teamMembers =
      <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> allTeamPartners =
      <Map<String, dynamic>>[].obs;
  final RxList<PartnerProperty> teamProperties = <PartnerProperty>[].obs;

  // Promotions & Dynamic Plans
  final RxBool promotionsLoading = false.obs;
  final RxList<Map<String, dynamic>> promotions = <Map<String, dynamic>>[].obs;
  final Rxn<Map<String, dynamic>> boostDashboard =
      Rxn<Map<String, dynamic>>();

  // Dynamic Plans from /v1/promotion-plans
  final RxBool propertyPlansLoading = false.obs;
  final RxList<PromotionPlanModel> propertyPlans = <PromotionPlanModel>[].obs;

  final RxBool profilePlansLoading = false.obs;
  final RxList<PromotionPlanModel> profilePlans = <PromotionPlanModel>[].obs;

  // Incoming Seller Requests from /v1/promotions/partner-requests
  final RxBool incomingSellerRequestsLoading = false.obs;
  RxBool get sellerRequestsLoading => incomingSellerRequestsLoading;
  final RxList<SellerBoostRequestModel> incomingSellerRequests = <SellerBoostRequestModel>[].obs;
  final RxSet<String> processingSellerRequestIds = <String>{}.obs;

  // My Promotion Requests from /v1/promotions/my
  final RxBool myPromotionsLoading = false.obs;
  final RxList<PartnerPromotionItem> myPromotions = <PartnerPromotionItem>[].obs;
  final RxList<Map<String, dynamic>> promotionFeatures = <Map<String, dynamic>>[].obs;

  // Active Partner Profile Boost State (unexpired & approved/active)
  final RxBool isPartnerProfileBoosted = false.obs;
  final Rxn<DateTime> partnerBoostExpiresAt = Rxn<DateTime>();

  // Trending / Promoted Properties from Platform (/v1/promotions/active/properties or /v1/properties/boosted)
  final RxBool trendingLoading = false.obs;
  final RxList<Map<String, dynamic>> trendingProperties = <Map<String, dynamic>>[].obs;

  // Dynamic Banners from backend
  final RxBool bannersLoading = false.obs;
  final RxList<Map<String, dynamic>> dynamicBanners = <Map<String, dynamic>>[].obs;

  // Value Added Services (CMS Services) from /v1/cms/services/public
  final RxBool cmsServicesLoading = false.obs;
  final RxList<CmsServiceModel> cmsServices = <CmsServiceModel>[].obs;

  // Partner-scoped exact visit counters
  int get partnerCompletedVisitsCount =>
      visits.where((v) => v.status.toLowerCase().contains('complete')).length;

  int get partnerUpcomingVisitsCount =>
      visits.where((v) =>
          !v.status.toLowerCase().contains('complete') &&
          !v.status.toLowerCase().contains('cancel') &&
          !v.status.toLowerCase().contains('reject')).length;

  int get partnerScheduledVisitsCount => partnerUpcomingVisitsCount;

  /// Dynamically computes active boosted properties in `myPromotions` (My Campaigns)
  /// and `properties` so Profile count is always 100% accurate and never wrongly 0.
  int get boostedPropertiesCount {
    // 1. Gather all property campaigns in My Campaigns that are not expired and not rejected
    // (includes active, approved, and partner-boosted campaigns)
    final campaignPropIds = myPromotions
        .where((prom) =>
            prom.isPropertyPromotion &&
            !prom.isExpired &&
            !prom.isRejected)
        .map((prom) => prom.propertyId)
        .where((id) => id.isNotEmpty)
        .toSet();

    // 2. Also gather any properties directly marked isBoosted in the properties list
    final directBoostedPropIds = properties
        .where((p) => p.isBoosted)
        .map((p) => p.id)
        .where((id) => id.isNotEmpty)
        .toSet();

    final allBoostedPropIds = {...campaignPropIds, ...directBoostedPropIds};
    if (allBoostedPropIds.isNotEmpty) {
      return allBoostedPropIds.length;
    }

    // Fallback: If propertyId was not populated in promotions, count total valid campaigns
    final campaignCount = myPromotions
        .where((prom) =>
            prom.isPropertyPromotion &&
            !prom.isExpired &&
            !prom.isRejected)
        .length;

    if (campaignCount > 0) return campaignCount;

    return properties.where((p) => p.isBoosted).length;
  }

  /// Syncs properties' isBoosted flag and trendingProperties with active promotions in myPromotions
  void syncBoostedPropertiesWithPromotions() {
    final activeBoostedPropIds = myPromotions
        .where((prom) =>
            prom.isPropertyPromotion &&
            !prom.isExpired &&
            !prom.isRejected &&
            prom.propertyId.isNotEmpty)
        .map((prom) => prom.propertyId)
        .toSet();

    for (final p in properties) {
      final pid = p.id;
      final rawId = p.raw['_id']?.toString() ?? '';
      final isNowBoosted = activeBoostedPropIds.contains(pid) ||
          (rawId.isNotEmpty && activeBoostedPropIds.contains(rawId)) ||
          p.isBoosted;
      p.raw['isBoosted'] = isNowBoosted;
      p.raw['boosted'] = isNowBoosted;
    }
    properties.refresh();
    _syncTrendingProperties();
  }

  /// Synchronizes `trendingProperties` so active boosted properties are prominently featured,
  /// and any campaigns that have expired are immediately removed from the trending section.
  void _syncTrendingProperties() {
    // 1. Identify all expired property IDs from myPromotions
    final expiredPropIds = myPromotions
        .where((prom) => prom.isPropertyPromotion && prom.isExpired)
        .map((prom) => prom.propertyId)
        .where((id) => id.isNotEmpty)
        .toSet();

    // Remove expired properties from trendingProperties
    if (expiredPropIds.isNotEmpty) {
      trendingProperties.removeWhere((item) {
        final propId = _extractPropertyId(item);
        return propId != null && expiredPropIds.contains(propId);
      });
    }

    // 2. Identify active property promotions
    final activePromos = myPromotions
        .where((prom) =>
            prom.isPropertyPromotion &&
            prom.isActive &&
            !prom.isExpired &&
            !prom.isRejected)
        .toList();

    // Ensure all active boosted properties appear in trendingProperties
    for (final prom in activePromos) {
      final pid = prom.propertyId;
      if (pid.isEmpty) continue;

      final existingIdx = trendingProperties.indexWhere((item) {
        final id = _extractPropertyId(item);
        return id == pid;
      });

      if (existingIdx != -1) {
        // Mark as boosted in trending list
        final item = trendingProperties[existingIdx];
        item['isBoosted'] = true;
        item['boosted'] = true;
      } else {
        // Add to the front of trending properties
        final prop = properties.firstWhereOrNull(
          (p) => p.id == pid || p.raw['_id']?.toString() == pid,
        );
        if (prop != null) {
          prop.raw['isBoosted'] = true;
          prop.raw['boosted'] = true;
          trendingProperties.insert(0, prop.raw);
        } else {
          trendingProperties.insert(0, {
            '_id': pid,
            'title': prom.propertyTitle,
            'imageUrl': prom.propertyImage,
            'coverImage': prom.propertyImage,
            'address': prom.propertyLocation,
            'city': prom.propertyLocation,
            'price': prom.propertyPrice,
            'priceLabel': prom.propertyPrice,
            'isBoosted': true,
            'boosted': true,
            'isLive': true,
          });
        }
      }
    }

    trendingProperties.refresh();
  }

  String? _extractPropertyId(dynamic item) {
    if (item is! Map) return null;
    final prop = (item['propertyId'] is Map
        ? item['propertyId']
        : (item['property'] is Map
            ? item['property']
            : (item['propertySnapshot'] is Map ? item['propertySnapshot'] : item))) as Map;
    final id = prop['_id'] ?? prop['id'] ?? item['propertyId'] ?? item['_id'] ?? item['id'];
    return id?.toString();
  }

  // Notifications
  final RxBool notificationsLoading = false.obs;
  final RxList<Map<String, dynamic>> notificationsList =
      <Map<String, dynamic>>[].obs;
  final RxInt unreadNotificationsCount = 0.obs;

  static bool _handlingUnauthorized = false;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    ApiService.onUnauthorized = _onUnauthorized;
    bootstrap();
    loadLocalDraft();
    _startAutoSyncTimer();
  }

  @override
  void onClose() {
    _autoSyncTimer?.cancel();
    _lowBalanceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (ApiService.onUnauthorized == _onUnauthorized) {
      ApiService.onUnauthorized = null;
    }
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Lightweight status sync when partner returns to app from background / calls / WhatsApp
      _heartbeatSync();
      if (partnerId.value.isNotEmpty && !isBypassSession.value) {
        unawaited(loadCreditSettings());
        unawaited(checkLowBalanceStatus(claimPopup: false));
      }
    }
  }

  Timer? _autoSyncTimer;

  void _startAutoSyncTimer() {
    _autoSyncTimer?.cancel();
    // Lightweight background heartbeat every 60 seconds (data & battery friendly)
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (partnerId.value.isEmpty || isBypassSession.value || isBootstrapping.value) return;
      _heartbeatSync();
    });
  }

  Future<void> _heartbeatSync() async {
    try {
      // Notifications are refreshed by NotificationService's single foreground
      // poller, so the heartbeat only refreshes the wallet balance. Credit
      // history is skipped here (it is loaded when a wallet screen opens).
      await loadCredits(silent: true, includeHistory: false);
    } catch (_) {}
  }

  Future<void> syncSilently() async => _heartbeatSync();

  void goToProfileTab() => goToTab(4);

  void goToTab(int index) {
    requestedTab.value = index;
    loadTabOnDemand(index);
  }

  /// On-Demand (Lazy) Tab Loader:
  /// Loads ONLY the specific data required by the clicked tab instead of flooding 15+ APIs.
  void loadTabOnDemand(int index) {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    switch (index) {
      case 0: // Home
        unawaited(Future.wait([
          loadCredits(silent: true),
          loadTrendingProperties(),
        ]));
        break;
      case 1: // Leads
        if (leads.isEmpty) {
          loadLeads();
        } else {
          loadLeads(silent: true);
        }
        break;
      case 2: // Properties
        if (properties.isEmpty) {
          loadProperties();
        } else {
          loadProperties(silent: true);
        }
        break;
      case 3: // Tasks / Visits
        if (visits.isEmpty && unassignedProperties.isEmpty) {
          loadTasks();
        } else {
          loadTasks(silent: true);
        }
        break;
      case 4: // Profile
        loadPartnerProfile();
        break;
    }
  }

  void changeTab(int index) => goToTab(index);

  /// Ultra-fast lightweight bootstrap:
  /// Loads ONLY the 3 critical Home essentials first (Profile, Credits, Banners)
  /// so the screen renders in < 1 second. Secondary widgets load smoothly in the background.
  Future<void> bootstrap() async {
    isBootstrapping.value = true;
    error.value = null;
    try {
      await _resolvePartnerSession();
      if (isBypassSession.value) {
        await loadCreditPacks();
        return;
      }

      // Render Home immediately from session while live APIs hydrate in parallel
      isBootstrapping.value = false;

      unawaited(() async {
        try {
          await Future.wait([
            loadPartnerProfile(),
            loadCredits(),
            loadBanners(),
            loadLeads(silent: true),
            loadTrendingProperties(),
            fetchNotifications(silent: true),
            loadMyPromotions(silent: true),
            loadIncomingSellerRequests(silent: true),
          ]);
        } catch (_) {}
      }());

      // Start Low Credit Balance session monitor (on login + every 30 min)
      _startLowBalanceMonitor();
    } catch (e) {
      error.value = e.toString();
      _handleError(e);
    } finally {
      isBootstrapping.value = false;
    }
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadPartnerProfile(),
      loadCredits(),
      loadBanners(),
      loadLeads(silent: true),
      loadTrendingProperties(),
      fetchNotifications(silent: true),
      loadIncomingSellerRequests(silent: true),
    ]);
  }

  Future<void> _resolvePartnerSession() async {
    final raw = await SecureStorageService.instance.getUserData();
    if (raw == null || raw.isEmpty) {
      throw PartnerApiException(
        'No partner session found. Please log in again.',
      );
    }
    final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    isBypassSession.value = map['isBypass'] == true;

    final id = asString(map['_id']) ??
        asString(map['id']) ??
        asString(map['partnerId']) ??
        '';
    if (id.isEmpty) {
      throw PartnerApiException('Partner id missing from session.');
    }
    partnerId.value = id;
    final displayId = asString(map['partnerId']) ?? asString(map['partnerCode']) ?? '';
    if (displayId.isNotEmpty) {
      partnerDisplayId.value = displayId;
    }
    partnerName.value =
        asString(map['name']) ?? asString(map['fullName']) ?? 'Partner';
    partnerPhone.value = asString(map['phone']) ??
        asString(map['mobile']) ??
        asString(map['phoneNumber']) ??
        '';
    partnerEmail.value = asString(map['email']) ?? '';
    final accType = (asString(map['partnerAccountType']) ??
            asString(map['accountType']) ??
            asString(map['type']) ??
            '')
        .toLowerCase()
        .trim();
    isSubAgent.value = accType == 'subagent';
    final resolvedOwner = isSubAgent.value ? false : _resolveIsTeamOwner(map);
    isTeamOwner.value = resolvedOwner;
    accountType.value = resolvedOwner ? 'team' : (accType.isNotEmpty ? accType : 'single');
    isVerifiedPartner.value = map['isVerified'] == true ||
        asString(map['status'])?.toLowerCase() == 'verified' ||
        asString(map['role'])?.toLowerCase() == 'partner' ||
        asString(map['role'])?.toLowerCase() == 'agent';

    try {
      final savedPic = await SecureStorageService.instance.read(key: 'partner_profile_pic');
      if (savedPic != null && savedPic.isNotEmpty) {
        partnerProfilePic.value = savedPic;
      }
    } catch (_) {}

    // Subscribe to partner FCM topics
    if (id.isNotEmpty) {
      NotificationService.instance.syncRoleTopics(
        role: 'partner',
        userId: id,
      );
      // ✅ Register FCM device token with backend after login
      unawaited(NotificationService.instance.registerDeviceAfterLogin());
    }

    // ⚡ Fast pre-hydration from stored session so PAN, Aadhaar, RERA, Address display instantly with zero delay
    partnerProfile.value = PartnerProfile(map);

    if (isBypassSession.value) return;

    try {
      final profile = await _repo.getPartnerById(id);
      _syncProfileDetails(profile);
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  bool _resolveIsTeamOwner(Map<String, dynamic> map, {bool fallback = false}) {
    final pAccType = (asString(map['partnerAccountType']) ??
            asString(map['partner_account_type']) ??
            asString(map['accountType']) ??
            asString(map['type']) ??
            '').toLowerCase().trim();

    final pRole = (asString(map['role']) ??
            asString(map['teamRole']) ??
            asString(map['role_in_team']) ??
            '').toLowerCase().trim();

    final busType = (asString(map['businessType']) ?? asString(map['business_type']) ?? '').toLowerCase().trim();

    if (pAccType == 'subagent' || pAccType == 'sub_agent' || busType == 'subagent') {
      return false;
    }

    if (map['isTeamOwner'] == true ||
        map['isAgency'] == true ||
        pRole == 'agency_owner' ||
        pRole == 'agency_admin' ||
        pRole == 'team_owner') {
      return true;
    }

    final bool isAgency = pAccType == 'agency' ||
        pAccType == 'team' ||
        pAccType.contains('agency') ||
        pAccType.contains('team') ||
        busType == 'company' ||
        busType.contains('agency') ||
        pRole == 'owner' ||
        pRole == 'agency_admin' ||
        pRole == 'team_owner' ||
        pRole == 'agency_owner' ||
        (asString(map['teamId'])?.isNotEmpty == true && pRole != 'member' && pRole != 'subagent');

    if (isAgency) return true;

    final bool explicitlySingle = pAccType == 'single' || pAccType == 'individual' || busType == 'individual';
    if (explicitlySingle) return false;

    return fallback;
  }

  void _syncProfileDetails(PartnerProfile profile) {
    partnerProfile.value = profile;
    partnerName.value = profile.name;
    if (profile.phone.isNotEmpty) partnerPhone.value = profile.phone;
    if (profile.email.isNotEmpty) partnerEmail.value = profile.email;
    isVerifiedPartner.value = profile.isVerified || isVerifiedPartner.value;

    final realPartnerId = profile.id;
    if (realPartnerId.isNotEmpty) {
      partnerId.value = realPartnerId;
    }
    if (profile.partnerCode.isNotEmpty) {
      partnerDisplayId.value = profile.partnerCode;
    }

    final pMap = profile.raw;
    final accType = (asString(pMap['partnerAccountType']) ??
            asString(pMap['accountType']) ??
            asString(pMap['type']) ??
            '')
        .toLowerCase()
        .trim();
    isSubAgent.value = accType == 'subagent';
    final resolvedOwner = isSubAgent.value ? false : _resolveIsTeamOwner(pMap, fallback: isTeamOwner.value);
    isTeamOwner.value = resolvedOwner;
    if (resolvedOwner) {
      accountType.value = (accType.isNotEmpty && accType != 'partner' && accType != 'agent') ? accType : 'team';
    } else if (accType.isNotEmpty) {
      accountType.value = accType;
    }
  }

  Future<void> loadPartnerProfile() async {
    final id = partnerId.value;
    if (id.isEmpty) return;
    try {
      final profile = await _repo.getPartnerById(id);
      _syncProfileDetails(profile);
    } catch (e) {
      _handleError(e, silent: true);
    }
  }

  Future<void> downloadPerformanceReport() async {
    _toast('Performance report export is not available yet.', isError: true);
  }

  void _onUnauthorized() {
    // Background/silent 401s on secondary endpoints should never force logout the user
  }

  Future<void> forceLogout({String? reason}) async {
    if (_handlingUnauthorized) return;
    _handlingUnauthorized = true;
    try {
      // ⚡ Instant zero-delay navigation to Choose Role
      Get.offAllNamed(AppRoutes.chooseRole);
      if (reason != null && reason.isNotEmpty) {
        AppToast.showSuccess(reason);
      }
      unawaited(AccountService.instance.clearAllSessionData());
    } finally {
      Future.delayed(const Duration(seconds: 2), () {
        _handlingUnauthorized = false;
      });
    }
  }

  Future<void> logout() => forceLogout(reason: 'Logged out');

  void _handleError(Object e, {bool silent = false}) {
    if (e is PartnerApiException && e.isUnauthorized && !silent) {
      forceLogout(reason: 'Session expired. Please log in again.');
      return;
    }
    if (isBypassSession.value || silent) return;
    final msg = (e is PartnerApiException)
        ? e.message
        : e.toString().replaceAll('Exception: ', '').replaceAll('PartnerApiException: ', '');
    _toast(msg, isError: true);
  }

  Future<void> loadCredits({bool silent = false, bool includeHistory = true}) async {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    if (!silent) creditsLoading.value = true;
    try {
      unawaited(loadCreditSettings());
      PartnerCreditsSnapshot? snap;
      List<Map<String, dynamic>> history = [];

      await Future.wait([
        () async {
          try {
            snap = await _repo.getPartnerCredits(partnerId.value);
            creditWallet.value = snap!.wallet;
            creditBalance.value = snap!.wallet.balance;
            if (snap!.partner != null) {
              partnerName.value = snap!.partner!.name;
            }
          } catch (e) {
            AppLogger.w('loadCredits getPartnerCredits error: $e');
          }
        }(),
        if (includeHistory)
          () async {
            try {
              history = await _repo.getCreditsHistory(partnerId: partnerId.value);
            } catch (e) {
              AppLogger.w('loadCredits getCreditsHistory error: $e');
            }
          }(),
      ]);

      if (includeHistory) {
        final combined = <Map<String, dynamic>>[];
        final Set<String> seenIds = {};

        for (final tx in history) {
          final id = (tx['_id'] ?? tx['id'] ?? tx['transactionId'] ?? '').toString();
          if (id.isNotEmpty && seenIds.add(id)) {
            combined.add(tx);
          }
        }
        for (final tx in (snap?.recentTransactions ?? const [])) {
          final id = (tx['_id'] ?? tx['id'] ?? tx['transactionId'] ?? '').toString();
          if (id.isNotEmpty && seenIds.add(id)) {
            combined.add(tx);
          }
        }

        combined.sort((a, b) {
          final da = DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime(0);
          final db = DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime(0);
          return db.compareTo(da);
        });

        creditHistory.assignAll(combined);
      }
    } catch (e) {
      if (!silent) _handleError(e);
    } finally {
      if (!silent) creditsLoading.value = false;
    }
  }

  void _toast(String message, {bool isError = false}) {
    AppToast.showSnack(
      title: isError ? 'Error' : 'Success',
      message: message,
      type: isError ? AppToastType.error : AppToastType.success,
    );
  }

  String _getOrCreateLowBalanceSessionId() {
    if (_lowBalanceSessionId != null && _lowBalanceSessionId!.isNotEmpty) {
      return _lowBalanceSessionId!;
    }
    final rng = Random.secure();
    String hex(int count) =>
        List.generate(count, (_) => rng.nextInt(16).toRadixString(16)).join();
    // Standard UUID v4 format
    final variant = (8 + rng.nextInt(4)).toRadixString(16);
    _lowBalanceSessionId = '${hex(8)}-${hex(4)}-4${hex(3)}-$variant${hex(3)}-${hex(12)}';
    return _lowBalanceSessionId!;
  }

  void _startLowBalanceMonitor() {
    if (isBypassSession.value || partnerId.value.isEmpty) return;
    _lowBalanceTimer?.cancel();
    // Claim popup once on login (only shows if backend returns showPopup: true)
    unawaited(checkLowBalanceStatus(claimPopup: true));
    // Re-check every 30 minutes while active (PDF Section 2)
    _lowBalanceTimer = Timer.periodic(const Duration(minutes: 30), (_) {
      if (partnerId.value.isEmpty || isBypassSession.value) return;
      unawaited(checkLowBalanceStatus(claimPopup: true));
    });
  }

  Future<void> checkLowBalanceStatus({bool claimPopup = false}) async {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    try {
      final sessionId = _getOrCreateLowBalanceSessionId();
      final data = claimPopup
          ? await _repo.postLowBalanceStatus(sessionId)
          : await _repo.getLowBalanceStatus(sessionId);
      if (data.isEmpty) return;

      final isLow = data['isLowBalance'] == true;
      final threshold = asInt(data['threshold']);
      final msg = asString(data['message']) ?? '';
      final showPopup = data['showPopup'] == true;

      isLowCreditBalance.value = isLow;
      if (threshold != null && threshold > 0) {
        lowCreditThreshold.value = threshold;
      }
      if (msg.isNotEmpty) {
        lowCreditMessage.value = msg;
      }

      if (claimPopup && showPopup && !_lowBalanceModalOpen && Get.context != null) {
        _showLowBalanceDialog(
          msg.isNotEmpty
              ? msg
              : 'Your credit balance is low. Kindly add credits to continue using services without interruption.',
        );
      }
    } catch (_) {}
  }

  void _showLowBalanceDialog(String message) {
    final ctx = Get.context;
    if (ctx == null) return;
    _lowBalanceModalOpen = true;
    showDialog(
      context: ctx,
      barrierDismissible: true,
      builder: (dCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFD97706)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Low Credit Balance',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('Dismiss'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dCtx).pop();
              Get.toNamed(AppRoutes.creditWallet);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0A5C4A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Add Credits'),
          ),
        ],
      ),
    ).whenComplete(() {
      _lowBalanceModalOpen = false;
    });
  }

  DateTime? _creditSettingsLoadedAt;
  bool _creditSettingsLoading = false;

  Future<void> loadCreditSettings({bool force = false}) async {
    if (_creditSettingsLoading) return;
    if (!force &&
        _creditSettingsLoadedAt != null &&
        DateTime.now().difference(_creditSettingsLoadedAt!) < const Duration(minutes: 10)) {
      return;
    }
    _creditSettingsLoading = true;
    try {
      final results = await Future.wait([
        _repo.getCreditSettings(),
        _repo.getCreditSettingsPlans(),
      ]);
      final settings = results[0] as Map<String, dynamic>;
      final plans = results[1] as List<Map<String, dynamic>>;

      if (settings.isNotEmpty) {
        final rate = asDouble(settings['creditsPerRupee']) ??
            asDouble(settings['creditRate']) ??
            asDouble(settings['creditPerRupee']);
        if (rate != null && rate > 0) {
          creditsPerRupee.value = rate;
        } else {
          final rpc = asDouble(settings['rupeesPerCredit']) ?? asDouble(settings['pricePerCredit']);
          if (rpc != null && rpc > 0) {
            creditsPerRupee.value = 1.0 / rpc;
          }
        }

        final products = asMapList(settings['products']);
        for (final p in products) {
          final code = (asString(p['code']) ?? '').toUpperCase();
          final credits = asInt(p['credits']);
          if (code.isNotEmpty && credits != null && credits > 0) {
            productCreditCosts[code] = credits;
            if (code == 'LEAD_UNLOCK' || (asString(p['targetType']) ?? '').toLowerCase() == 'lead') {
              leadUnlockCost.value = credits;
              PartnerLead.defaultUnlockCredits = credits;
            }
          }
        }
        final topLevelCost = asInt(settings['leadUnlockCredits']) ?? asInt(settings['leadUnlockCost']);
        if (topLevelCost != null && topLevelCost > 0) {
          leadUnlockCost.value = topLevelCost;
          PartnerLead.defaultUnlockCredits = topLevelCost;
        }
      }

      // Also parse /credit-settings/plans (Lead Unlock & Partner Boost; Lead Unlock duration is null)
      for (final p in plans) {
        final code = (asString(p['code']) ?? '').toUpperCase();
        final credits = asInt(p['credits']);
        if (code.isNotEmpty && credits != null && credits > 0) {
          productCreditCosts[code] = credits;
          if (code == 'LEAD_UNLOCK' || (asString(p['targetType']) ?? '').toLowerCase() == 'lead') {
            leadUnlockCost.value = credits;
            PartnerLead.defaultUnlockCredits = credits;
          }
        }
      }
      _creditSettingsLoadedAt = DateTime.now();
    } catch (e) {
      AppLogger.w('loadCreditSettings error: $e');
    } finally {
      _creditSettingsLoading = false;
    }
  }

  Future<void> loadCreditPacks() async {
    try {
      final packsFuture = _repo.getCreditPacks();
      final settingsFuture = loadCreditSettings();
      final packs = await packsFuture;
      await settingsFuture;
      creditPacks.assignAll(packs);
      usingFallbackPacks.value = false;
    } catch (_) {
      usingFallbackPacks.value = false;
    }
  }

  // Buys a pack through Razorpay
  Future<bool> purchasePack(CreditPack pack) {
    return buyCreditsWithRazorpay(
      amountInRupees: pack.priceInr,
      description: pack.label,
      productCode: pack.code,
    );
  }

  // Full partner top-up flow:
  Future<bool> buyCreditsWithRazorpay({
    required int amountInRupees,
    String? description,
    String? productCode,
  }) async {
    if (partnerId.value.isEmpty || isBypassSession.value) {
      _toast('Sign in with a real partner account to purchase', isError: true);
      return false;
    }
    if (amountInRupees <= 0) {
      _toast('Please choose a valid amount', isError: true);
      return false;
    }
    if (purchaseLoading.value) return false;

    purchaseLoading.value = true;
    final razorpay = RazorpayService();
    try {
      final order = await _repo.createRazorpayOrder(
        amountInRupees: amountInRupees,
      );

      final keyId = order.keyId.isNotEmpty ? order.keyId : ApiConstants.razorpayKeyId;
      if (keyId.isEmpty) {
        _toast('Payment is not configured right now. Please try again later.', isError: true);
        return false;
      }

      final result = await razorpay.openCheckout(
        keyId: keyId,
        orderId: order.orderId,
        amountInPaise: order.amount,
        currency: order.currency,
        description: description ?? '${order.credits} Credits',
        contact: partnerPhone.value,
        email: partnerEmail.value,
        notes: {
          'partnerId': partnerId.value,
          if (productCode != null) 'productCode': productCode,
        },
      );

      if (!result.hasVerifiableData) {
        if (!result.isCancelled) {
          _toast(result.message ?? 'Payment was not completed', isError: true);
        }
        return false;
      }

      await _repo.verifyRazorpayPayment(
        razorpayOrderId: result.orderId!,
        razorpayPaymentId: result.paymentId!,
        razorpaySignature: result.signature!,
      );

      final addedCredits = order.credits > 0 ? order.credits : (amountInRupees > 0 ? amountInRupees ~/ 10 : 50);

      await loadCredits();
      unawaited(checkLowBalanceStatus(claimPopup: false));
      _toast(
        addedCredits > 0
            ? '$addedCredits credits added to your wallet'
            : 'Payment successful — credits added',
      );
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    } finally {
      razorpay.dispose();
      purchaseLoading.value = false;
    }
  }

  Future<bool> requestCreditRefund({
    required int credits,
    required String reason,
    String? relatedTransactionId,
  }) async {
    if (partnerId.value.isEmpty || isBypassSession.value) {
      creditBalance.value += credits;
      _toast('$credits credits refunded (100% guarantee applied)');
      return true;
    }
    try {
      await _repo.requestRefund(
        partnerId: partnerId.value,
        credits: credits,
        reason: reason,
        relatedTransactionId: relatedTransactionId,
      );
      _toast('Refund request submitted successfully');
      await loadCredits();
      unawaited(checkLowBalanceStatus(claimPopup: false));
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    }
  }

  Future<void> loadLeads({bool silent = false}) async {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    if (!silent) leadsLoading.value = true;
    try {
      final propIds = properties.map((p) => p.id).where((id) => id.isNotEmpty).toSet();
      final list = await _repo.getPartnerLeads(
        partnerId.value,
        propertyIds: propIds.isNotEmpty ? propIds : null,
      );
      final combinedList = List<PartnerLead>.from(list);

      // Ensure visits are loaded so buyer inquiries/site visits populate leads
      if (visits.isEmpty) {
        try {
          final fetchedVisits = await _repo.getPartnerVisits(partnerId.value);
          if (fetchedVisits.isNotEmpty) {
            visits.assignAll(fetchedVisits);
          }
        } catch (_) {}
      }

      // Synthesize leads from partner visits if not already in leads list
      for (final v in visits) {
        final alreadyPresent = combinedList.any(
          (l) => l.id == v.id ||
              (l.buyerName.trim().isNotEmpty &&
                  l.buyerName.toLowerCase() == v.buyerName.toLowerCase() &&
                  l.propertyTitle.toLowerCase() == v.propertyTitle.toLowerCase()),
        );
        if (!alreadyPresent) {
          final phone = v.buyerPhone.trim();
          final masked = phone.length > 5
              ? '${phone.substring(0, 3)}*****${phone.substring(phone.length - 2)}'
              : (phone.isNotEmpty ? phone : 'Contact on unlock');

          // Resolve Location
          String loc = v.propertyCity.trim();
          if (loc.isEmpty) {
            loc = asString(v.raw['locality']) ??
                asString(v.raw['city']) ??
                asString(v.raw['address']) ??
                asString(asMap(v.raw['propertySnapshot'])['locality']) ??
                asString(asMap(v.raw['propertySnapshot'])['city']) ??
                '';
          }
          if (loc.isEmpty && properties.isNotEmpty) {
            for (final p in properties) {
              if (p.title.toLowerCase().contains(v.propertyTitle.toLowerCase()) ||
                  v.propertyTitle.toLowerCase().contains(p.title.toLowerCase())) {
                loc = p.address.isNotEmpty ? p.address : p.city;
                break;
              }
            }
          }
          if (loc.isEmpty) {
            loc = v.propertyTitle.isNotEmpty ? v.propertyTitle : 'Location on request';
          }

          // Resolve Budget
          String budget = asString(v.raw['budget']) ?? asString(v.raw['price']) ?? '';
          if (budget.isEmpty && properties.isNotEmpty) {
            for (final p in properties) {
              if (p.title.toLowerCase().contains(v.propertyTitle.toLowerCase()) ||
                  v.propertyTitle.toLowerCase().contains(p.title.toLowerCase())) {
                budget = p.priceLabel;
                break;
              }
            }
          }
          if (budget.isEmpty) {
            budget = 'Price on request';
          }

          combinedList.add(PartnerLead({
            '_id': v.id.isNotEmpty ? v.id : 'visit_${v.buyerPhone}',
            'id': v.id.isNotEmpty ? v.id : 'visit_${v.buyerPhone}',
            'buyerName': v.buyerName.isNotEmpty ? v.buyerName : 'Buyer',
            'name': v.buyerName.isNotEmpty ? v.buyerName : 'Buyer',
            'buyer': {
              'name': v.buyerName,
              'phone': phone,
              'city': loc,
            },
            'phone': phone.isNotEmpty ? phone : masked,
            'maskedPhone': masked,
            'propertyTitle': v.propertyTitle,
            'location': loc,
            'city': loc,
            'status': v.status.isNotEmpty ? v.status : 'Site Visit Requested',
            // Site visits already have direct contact arranged; mark as unlocked so credits aren't charged for visit requests
            'isUnlocked': true,
            'isUnlockedByPartner': true,
            'unlockCost': 0,
            'budget': budget,
            'createdAt': v.scheduledAt.isNotEmpty ? v.scheduledAt : DateTime.now().toIso8601String(),
            'source': 'Site Visit',
            'raw': v.raw,
          }));
        }
      }

      leads.assignAll(combinedList);
      final unlocked = combinedList.where((l) => l.isUnlocked).length;
      final follow = combinedList
          .where((l) => l.status.toLowerCase().contains('follow'))
          .length;
      final visitsCount = visits.isNotEmpty
          ? visits.length
          : combinedList
              .where((l) => l.status.toLowerCase().contains('visit'))
              .length;

      leadsDashboard.value = PartnerLeadsDashboard({
        'totalLeads': combinedList.length,
        'unlocked': unlocked,
        'available': combinedList.length - unlocked,
        'assigned': combinedList.length,
        'followUp': follow,
        'visitPlanned': visitsCount,
        'convertedLeads': combinedList
            .where((l) => l.status.toLowerCase().contains('convert'))
            .length,
      });
      try {
        final dash = await _repo.getLeadsDashboard();
        if (combinedList.isEmpty && dash.totalLeads > 0) {
        }
      } catch (_) {}
    } catch (e) {
      if (!silent) _handleError(e);
    } finally {
      if (!silent) leadsLoading.value = false;
    }
  }

  List<PartnerLead> get filteredLeads {
    final tab = leadsTab.value.toLowerCase();
    if (tab == 'available') {
      return leads.where((l) => !l.isUnlocked).toList();
    }
    if (tab == 'unlocked') {
      return leads.where((l) => l.isUnlocked).toList();
    }
    if (tab == 'lead viewed' ||
        tab == 'lead view' ||
        tab == 'lead_viewed') {
      return leads
          .where(
            (l) =>
                l.status.toLowerCase().contains('view') ||
                l.raw['status']?.toString().toLowerCase() == 'lead_viewed',
          )
          .toList();
    }
    if (tab == 'lead requested' ||
        tab == 'lead_requested' ||
        tab == 'requested') {
      return leads
          .where(
            (l) =>
                l.status.toLowerCase().contains('request') ||
                l.raw['status']?.toString().toLowerCase() == 'lead_requested',
          )
          .toList();
    }
    if (tab == 'follow-up' || tab == 'follow up' || tab == 'follow-ups') {
      return leads
          .where(
            (l) => l.status.toLowerCase().contains('follow'),
          )
          .toList();
    }
    if (tab.contains('visit')) {
      return leads
          .where((l) => l.status.toLowerCase().contains('visit'))
          .toList();
    }
    return leads.toList();
  }

  Future<void> unlockLead(PartnerLead lead) async {
    if (isBypassSession.value) {
      _toast('Unlock is disabled in demo/preview mode. Please log in to use real credits.', isError: true);
      return;
    }
    if (partnerId.value.isEmpty) {
      _toast('Your session looks invalid. Please log in again.', isError: true);
      return;
    }
    if (lead.id.isEmpty) {
      _toast('Could not identify this lead. Please refresh and try again.', isError: true);
      return;
    }

    final cost = lead.unlockCost > 0 ? lead.unlockCost : leadUnlockCost.value;
    if (creditBalance.value < cost) {
      _toast('Insufficient credits! You need $cost credits to unlock this lead. Current balance: ${creditBalance.value} credits.', isError: true);
      Get.toNamed(AppRoutes.creditWallet);
      return;
    }

    if (unlockLoading.value) return; // already in-flight
    unlockLoading.value = true;
    try {
      final body = await _repo.unlockLead(
        lead.id,
        partnerId: partnerId.value,
        remarks: 'Unlocked by partner app',
      );

      final data = asMap(body['data']);
      final wallet = asMap(data['wallet'] ?? data['credit'] ?? data['credits']);
      final bal = asInt(wallet['balance']) ??
          asInt(wallet['credits']) ??
          asInt(wallet['availableBalance']) ??
          asInt(body['creditBalance']) ??
          asInt(data['balance']);
      if (bal != null) {
        creditBalance.value = bal;
      }

      // If backend returned updated lead data, update the lead in memory immediately
      final leadData = asMap(data['lead'] ?? (data.containsKey('phone') ? data : null));
      if (leadData.isNotEmpty) {
        final idx = leads.indexWhere((l) => l.id == lead.id);
        if (idx != -1) {
          final merged = Map<String, dynamic>.from(leads[idx].raw);
          leadData.forEach((k, v) => merged[k] = v);
          merged['isUnlocked'] = true;
          merged['isUnlockedByPartner'] = true;
          merged['unlockStatus'] = 'unlocked';
          merged['status'] = 'Unlocked';
          leads[idx] = PartnerLead(merged);
          leads.refresh();
        }
      }

      _toast(asString(body['message']) ?? '✅ Lead unlocked successfully! Contact revealed.');
      await Future.wait([loadLeads(), loadCredits()]);
    } catch (e) {
      AppLogger.e('unlockLead failed on backend', e);
      _handleError(e);
    } finally {
      unlockLoading.value = false;
    }
  }



  Future<void> addContactHistory(
    PartnerLead lead, {
    required String note,
    String? channel,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.addLeadContactHistory(lead.id, note: note, channel: channel);
      _toast('Call note saved');
      await loadLeads();
    } catch (e) {
      _handleError(e);
    }
  }

  /// GET /leads/partner/:partnerId/:id
  /// Fetches fresh lead detail (area pricing, note, refund claim summary).
  Future<PartnerLead?> fetchLeadDetail(PartnerLead lead) async {
    if (isBypassSession.value || partnerId.value.isEmpty) return lead;
    final identifier = lead.id.isNotEmpty ? lead.id : lead.leadCode;
    if (identifier.isEmpty) return lead;
    try {
      final fresh = await _repo.getPartnerLeadById(
        partnerId: partnerId.value,
        leadId: identifier,
      );
      final idx = leads.indexWhere((l) => l.id == lead.id || l.id == fresh.id);
      if (idx != -1) {
        final merged = Map<String, dynamic>.from(leads[idx].raw);
        fresh.raw.forEach((k, v) => merged[k] = v);
        final updated = PartnerLead(merged);
        leads[idx] = updated;
        leads.refresh();
        return updated;
      }
      return fresh;
    } catch (e) {
      AppLogger.e('fetchLeadDetail failed', e);
      return lead;
    }
  }

  /// PATCH /leads/:id/last-conversation
  /// Creates or replaces the latest conversation note for an unlocked lead.
  Future<bool> saveLastConversationNote(
    PartnerLead lead, {
    required String note,
  }) async {
    if (isBypassSession.value) {
      _toast('Note editing is disabled in demo mode.', isError: true);
      return false;
    }
    final identifier = lead.id.isNotEmpty ? lead.id : lead.leadCode;
    if (identifier.isEmpty) {
      _toast('Could not identify this lead.', isError: true);
      return false;
    }
    noteSaving.value = true;
    try {
      final updated = await _repo.saveLastConversationNote(
        leadId: identifier,
        note: note,
      );
      final idx = leads.indexWhere((l) => l.id == lead.id || l.id == updated.id);
      if (idx != -1) {
        final merged = Map<String, dynamic>.from(leads[idx].raw);
        merged['lastConversationNote'] =
            updated.raw['lastConversationNote'] ?? note.trim();
        if (updated.raw['lastConversationAt'] != null) {
          merged['lastConversationAt'] = updated.raw['lastConversationAt'];
        }
        if (updated.raw['lastConversationUpdatedBy'] != null) {
          merged['lastConversationUpdatedBy'] =
              updated.raw['lastConversationUpdatedBy'];
        }
        leads[idx] = PartnerLead(merged);
        leads.refresh();
      }
      _toast('Latest note saved');
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    } finally {
      noteSaving.value = false;
    }
  }

  /// POST /leads/refund-requests
  /// Submits an invalid-lead refund claim. Server derives exact credit amount.
  Future<bool> submitRefundClaim(
    PartnerLead lead, {
    required String reason,
    String? details,
  }) async {
    if (isBypassSession.value) {
      _toast('Refund claims are disabled in demo mode.', isError: true);
      return false;
    }
    final identifier = lead.leadCode.isNotEmpty ? lead.leadCode : lead.id;
    if (identifier.isEmpty) {
      _toast('Could not identify this lead.', isError: true);
      return false;
    }
    refundSubmitting.value = true;
    try {
      final claim = await _repo.submitLeadRefundRequest(
        leadId: identifier,
        reason: reason,
        details: details,
      );
      final idx = leads.indexWhere((l) => l.id == lead.id);
      if (idx != -1) {
        final merged = Map<String, dynamic>.from(leads[idx].raw);
        merged['canSubmitRefundClaim'] = false;
        merged['refundClaim'] = claim.raw;
        leads[idx] = PartnerLead(merged);
        leads.refresh();
      }
      refundClaims.insert(0, claim);
      _toast('Refund claim submitted and is Under Review.');
      return true;
    } catch (e) {
      _handleError(e);
      await loadLeads(silent: true);
      return false;
    } finally {
      refundSubmitting.value = false;
    }
  }

  /// GET /leads/refund-requests/me
  /// Fetches authenticated partner's refund claim history and refreshes wallet
  /// when any claim is Approved.
  Future<void> loadMyRefundClaims({
    String? status,
    bool silent = false,
  }) async {
    if (isBypassSession.value) return;
    if (!silent) refundClaimsLoading.value = true;
    try {
      final list = await _repo.getMyRefundClaims(
        status: status,
        page: 1,
        limit: 50,
      );
      refundClaims.assignAll(list);
      final hasApproved = list.any((c) => c.isApproved);
      if (hasApproved) {
        unawaited(loadCredits(silent: true));
      }
    } catch (e) {
      if (!silent) _handleError(e);
      AppLogger.e('loadMyRefundClaims failed', e);
    } finally {
      if (!silent) refundClaimsLoading.value = false;
    }
  }

  Future<void> convertLead(
    PartnerLead lead, {
    required num amount,
    String? notes,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.convertLead(
        lead.id,
        amount: amount,
        notes: notes,
        actor: partnerName.value,
      );
      _toast('🎉 Lead converted successfully!');
      await loadLeads();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> allocateLeadToSubPartner(
    PartnerLead lead, {
    required String subPartnerId,
    String? remarks,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.allocateLeadToSubPartner(
        lead.id,
        subPartnerId: subPartnerId,
        remarks: remarks,
      );
      _toast('Lead allocated to team member');
      await loadLeads();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> removeLeadSubPartnerAllocation(
    PartnerLead lead, {
    String? remarks,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.removeLeadSubPartnerAllocation(lead.id, remarks: remarks);
      _toast('Allocation removed');
      await loadLeads();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<bool> createManualLead({
    required String name,
    required String phone,
    String? propertyId,
    num? estimatedValue,
    String? message,
    String? priority,
    String? source,
  }) async {
    if (isBypassSession.value) {
      _toast('Cannot create lead in preview mode', isError: true);
      return false;
    }
    try {
      await _repo.createManualLead(
        name: name,
        phone: phone,
        propertyId: propertyId,
        partnerId: partnerId.value,
        estimatedValue: estimatedValue,
        message: message,
        priority: priority,
        source: source,
      );
      _toast('Lead created successfully');
      await loadLeads();
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    }
  }

  Future<void> rejectLead(
    PartnerLead lead, {
    required String reason,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.rejectLead(
        lead.id,
        reason: reason,
        actor: partnerName.value,
      );
      _toast('Lead marked as rejected');
      await loadLeads();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> closeLead(
    PartnerLead lead, {
    required String reason,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.closeLead(
        lead.id,
        reason: reason,
        actor: partnerName.value,
      );
      _toast('Lead closed');
      await loadLeads();
    } catch (e) {
      _handleError(e);
    }
  }

  // ---------------------------------------------------------------------
  // NOTIFICATIONS
  // ---------------------------------------------------------------------

  Future<void> fetchNotifications({bool silent = false}) async {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    if (!silent && notificationsList.isEmpty) {
      notificationsLoading.value = true;
    }
    try {
      // ✅ Single real API call — GET /api/v1/notifications?page=1&limit=50
      final res = await ApiService.instance.get(
        '${ApiConstants.notifications}?page=1&limit=50',
      );

      if (res.data is! Map || res.data['success'] == false) {
        return;
      }

      final rawList = res.data['data'] ?? res.data['notifications'] ?? [];
      if (rawList is! List) return;

      // Parse and deduplicate by _id
      final Set<String> seenIds = {};
      final freshList = <Map<String, dynamic>>[];
      for (final e in rawList) {
        if (e is! Map) continue;
        final item = Map<String, dynamic>.from(e);
        final id = asString(item['_id']) ?? asString(item['id']) ?? '';
        if (id.isNotEmpty && seenIds.add(id)) {
          freshList.add(item);
        }
      }

      // Sort newest first (backend sends newest first, but re-sort to be safe)
      freshList.sort((a, b) {
        final da = DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime(0);
        final db = DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime(0);
        return db.compareTo(da);
      });

      // Detect newly arrived notifications (unread + not in previous list)
      final previousIds = notificationsList
          .map((n) => asString(n['_id']) ?? asString(n['id']) ?? '')
          .toSet();
      final newUnread = freshList.where((n) {
        final id = asString(n['_id']) ?? asString(n['id']) ?? '';
        return id.isNotEmpty &&
            !previousIds.contains(id) &&
            n['isRead'] != true &&
            n['read'] != true;
      }).toList();

      // Update list and unread count
      notificationsList.assignAll(freshList);

      // Use unreadCount from API response if available, else count locally
      final apiUnreadCount = res.data['unreadCount'];
      if (apiUnreadCount is int) {
        unreadNotificationsCount.value = apiUnreadCount;
      } else {
        unreadNotificationsCount.value =
            freshList.where((n) => n['isRead'] != true && n['read'] != true).length;
      }

      // 🔔 Fire instant local push notification for each NEW unread item
      // (without hitting the backend again — purely local heads-up)
      if (newUnread.isNotEmpty) {
        unawaited(NotificationService.syncInAppNotificationsToPush(
          notifications: newUnread,
          role: 'Partner',
          maxNewToPush: 3,
        ));
      }
    } catch (e) {
      AppLogger.w('fetchNotifications error: $e');
    } finally {
      notificationsLoading.value = false;
    }
  }

  Future<void> markNotificationAsRead(String id) async {
    if (id.isEmpty) return;
    for (int i = 0; i < notificationsList.length; i++) {
      final n = notificationsList[i];
      if ((asString(n['_id']) ?? asString(n['id'])) == id) {
        final updated = Map<String, dynamic>.from(n);
        updated['isRead'] = true;
        updated['read'] = true;
        notificationsList[i] = updated;
        break;
      }
    }
    if (unreadNotificationsCount.value > 0) unreadNotificationsCount.value--;
    if (isBypassSession.value) return;
    try {
      await ApiService.instance.patch(ApiConstants.markNotificationRead(id));
    } catch (_) {}
  }

  Future<void> markAllNotificationsAsRead() async {
    for (int i = 0; i < notificationsList.length; i++) {
      final updated = Map<String, dynamic>.from(notificationsList[i]);
      updated['isRead'] = true;
      updated['read'] = true;
      notificationsList[i] = updated;
    }
    unreadNotificationsCount.value = 0;
    if (isBypassSession.value) return;
    try {
      await ApiService.instance.patch(ApiConstants.markAllNotificationsRead);
    } catch (_) {}
  }

  Future<void> deleteNotification(String id) async {
    if (id.isEmpty) return;
    notificationsList.removeWhere((item) =>
        (asString(item['_id']) ?? asString(item['id'])) == id);
    unreadNotificationsCount.value = notificationsList
        .where((item) => item['isRead'] != true && item['read'] != true)
        .length;
    if (isBypassSession.value) return;
    try {
      await ApiService.instance.delete(ApiConstants.deleteNotification(id));
    } catch (_) {}
  }

  Future<void> clearAllNotifications() async {
    notificationsList.clear();
    unreadNotificationsCount.value = 0;
    if (isBypassSession.value) return;
    try {
      await ApiService.instance.delete(ApiConstants.clearAllNotifications);
    } catch (_) {}
  }

  Future<void> setLeadStatus(PartnerLead lead, String status) async {
    if (isBypassSession.value) return;
    try {
      await _repo.updateLeadStatus(lead.id, status: status);
      _toast('Lead updated');
      await loadLeads();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> loadProperties({bool silent = false}) async {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    if (!silent) propertiesLoading.value = true;
    try {
      var list = await _repo.getNewPropertiesByPartner(partnerId.value);
      if (list.isEmpty) {
        try {
          list = await _repo.getPartnerPropertiesAssigned();
        } catch (_) {
          list = const [];
        }
      }
      properties.assignAll(list);
      syncBoostedPropertiesWithPromotions();
      try {
        publishingSummary.value = await _repo.getPublishingSummary();
      } catch (_) {
        publishingSummary.value = PublishingSummary({
          'assigned': list.length,
          'live': list.where((p) => p.status.toLowerCase() == 'live').length,
          'readyForFinalReview': list
              .where((p) => p.status.toLowerCase().contains('review'))
              .length,
          'draft': list
              .where((p) => p.status.toLowerCase().contains('draft'))
              .length,
        });
      }
    } catch (e) {
      if (!silent) _handleError(e);
    } finally {
      if (!silent) propertiesLoading.value = false;
    }
  }

  void addOrUpdateLocalProperty(Map<String, dynamic> rawProperty) {
    if (rawProperty.isEmpty) return;
    final pId = (rawProperty['_id'] ?? rawProperty['id'] ?? rawProperty['propertyId'])?.toString();
    if (pId == null || pId.isEmpty) return;

    final existingIdx = properties.indexWhere((p) => p.id == pId);
    final partnerProp = PartnerProperty(rawProperty);
    if (existingIdx >= 0) {
      properties[existingIdx] = partnerProp;
    } else {
      properties.insert(0, partnerProp);
    }
  }

  List<PartnerProperty> get filteredProperties {
    Iterable<PartnerProperty> list = properties;
    final q = propertySearch.value.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where(
        (p) =>
            p.title.toLowerCase().contains(q) ||
            p.city.toLowerCase().contains(q) ||
            p.address.toLowerCase().contains(q),
      );
    }
    final tab = propertiesTab.value.toLowerCase().trim();
    if (tab == 'all') return list.toList();
    if (tab == 'live') {
      return list.where((p) => p.isLive).toList();
    }
    if (tab.contains('review')) {
      return list.where((p) => p.isReview).toList();
    }
    if (tab == 'draft') {
      return list.where((p) => p.isDraft).toList();
    }
    if (tab == 'assigned') {
      return list.where((p) => !p.isDraft).toList();
    }
    return list.toList();
  }

  int get propAssignedCount {
    final s = publishingSummary.value?.assigned;
    if (s != null && s > 0) return s;
    return properties.length;
  }

  int get propLiveCount {
    final computed = properties.where((p) => p.isLive).length;
    final s = publishingSummary.value?.live;
    if (s != null && s > 0) return s;
    return computed;
  }

  int get propReviewCount {
    final computed = properties.where((p) => p.isReview).length;
    final s = publishingSummary.value?.readyForFinalReview;
    if (s != null && s > 0) return s;
    return computed;
  }

  final Rxn<Map<String, dynamic>> localDraft = Rxn<Map<String, dynamic>>();

  Future<void> loadLocalDraft() async {
    try {
      final draft = await StorageService.instance.getPropertyDraft();
      localDraft.value = draft;
    } catch (_) {}
  }

  int get propDraftCount {
    final computed = properties.where((p) => p.isDraft).length;
    final s = publishingSummary.value?.draft;
    final localCount = localDraft.value != null ? 1 : 0;
    if (s != null && s > 0) return s + localCount;
    return computed + localCount;
  }

  Future<void> boostProperty(PartnerProperty property) async {
    if (isBypassSession.value) return;
    try {
      await _repo.createPromotion(
        partnerId: partnerId.value,
        propertyId: property.id,
        promotionType: 'BOOST',
        remarks: 'Requested from partner app',
      );
      _toast('Promotion submitted (credits reserved)');
      await Future.wait([loadProperties(), loadCredits(), loadPromotions()]);
    } catch (e) {
      try {
        await _repo.boostProperty(property.id, boostType: 'STANDARD', days: 7);
        _toast('Property boosted');
        await loadProperties();
        await loadCredits();
      unawaited(checkLowBalanceStatus(claimPopup: false));
      } catch (e2) {
        _handleError(e2);
      }
    }
  }

  Future<void> unboostProperty(PartnerProperty property) async {
    if (isBypassSession.value) return;
    try {
      await _repo.unboostProperty(property.id);
      property.raw['isBoosted'] = false;
      property.raw['boosted'] = false;
      myPromotions.removeWhere((prom) =>
          prom.isPropertyPromotion &&
          (prom.propertyId == property.id || (property.raw['_id'] != null && prom.propertyId == property.raw['_id'].toString())));
      _toast('Boost removed');
      await Future.wait([loadProperties(silent: true), loadMyPromotions(silent: true)]);
    } catch (e) {
      property.raw['isBoosted'] = false;
      property.raw['boosted'] = false;
      myPromotions.removeWhere((prom) =>
          prom.isPropertyPromotion &&
          (prom.propertyId == property.id || (property.raw['_id'] != null && prom.propertyId == property.raw['_id'].toString())));
      _toast('Boost removed');
      properties.refresh();
      myPromotions.refresh();
    }
  }

  Future<void> deleteProperty(PartnerProperty property) async {
    if (isBypassSession.value) return;
    try {
      await _repo.deleteProperty(property.id);
      _toast('Property deleted');
      await loadProperties();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> updatePropertyStatus(
    PartnerProperty property,
    String status,
  ) async {
    if (isBypassSession.value) return;
    try {
      await _repo.updatePropertyStatus(property.id, status: status);
      _toast('Status updated');
      await loadProperties();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> loadTeam() async {
    if (partnerId.value.isEmpty || isBypassSession.value) {
      return;
    }
    teamLoading.value = true;
    try {
      final results = await Future.wait([
        _repo.getVerifiedTeamMembers(partnerId.value).catchError((_) => <Map<String, dynamic>>[]),
        _repo.getTeamAssignedProperties(partnerId.value).catchError((_) => <PartnerProperty>[]),
        _repo.getTeamPartners().catchError((_) => <Map<String, dynamic>>[]),
      ]);
      teamMembers.assignAll(results[0] as List<Map<String, dynamic>>);
      teamProperties.assignAll(results[1] as List<PartnerProperty>);
      allTeamPartners.assignAll(results[2] as List<Map<String, dynamic>>);
    } catch (e) {
      _handleError(e, silent: true);
    } finally {
      teamLoading.value = false;
    }
  }

  Future<void> allocateCreditsToMember({
    required String memberId,
    required int credits,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.allocateTeamCredits(
        ownerId: partnerId.value,
        memberId: memberId,
        credits: credits,
      );
      _toast('Credits allocated');
      await Future.wait([loadTeam(), loadCredits()]);
    } catch (e) {
      _handleError(e);
    }
  }

  Future<Map<String, dynamic>?> addSubAgent(Map<String, dynamic> payload) async {
    if (isBypassSession.value) return null;
    try {
      final created = await _repo.addTeamMember(partnerId.value, payload);
      _toast('Sub-agent application created');
      unawaited(loadTeam());
      return created;
    } catch (e) {
      _handleError(e);
      return null;
    }
  }

  Future<void> delegateProperty({
    required String propertyId,
    String? memberId,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.delegatePropertyToSubAgent(
        ownerId: partnerId.value,
        propertyId: propertyId,
        memberId: memberId,
      );
      _toast('Property delegated');
      await loadTeam();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> removePropertyDelegation({required String propertyId}) async {
    if (isBypassSession.value) return;
    try {
      await _repo.removePropertyDelegation(
        ownerId: partnerId.value,
        propertyId: propertyId,
      );
      _toast('Delegation removed');
      await loadTeam();
    } catch (e) {
      _handleError(e);
    }
  }

  Future<Map<String, dynamic>> getTeamMemberCreditHistory(String memberId) async {
    try {
      return await _repo.getTeamMemberCreditHistory(
        ownerId: partnerId.value,
        memberId: memberId,
      );
    } catch (e) {
      _handleError(e);
      return {};
    }
  }

  Future<void> loadPromotions() async {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    promotionsLoading.value = true;
    try {
      try {
        final list = await _repo.getPromotions(partnerId: partnerId.value);
        promotions.assignAll(list);
      } catch (_) {}

      try {
        final dash = await _repo.getBoostOperationsDashboard(
          partnerId: partnerId.value,
        );
        boostDashboard.value = dash;
      } catch (_) {}

      await Future.wait([
        loadMyPromotions(),
        loadIncomingSellerRequests(),
        loadPropertyPlans(),
        loadProfilePlans(),
      ]);
    } catch (_) {
      // Non-fatal for tabs that don't show promotions
    } finally {
      promotionsLoading.value = false;
    }
  }

  Future<void> loadPropertyPlans() async {
    propertyPlansLoading.value = true;
    try {
      final list = await _repo.getPromotionPlans(targetType: 'PROPERTY');
      propertyPlans.assignAll(list);
    } catch (_) {
    } finally {
      propertyPlansLoading.value = false;
    }
  }

  Future<void> loadProfilePlans() async {
    profilePlansLoading.value = true;
    try {
      final list = await _repo.getPromotionPlans(targetType: 'PARTNER');
      profilePlans.assignAll(list);
    } catch (_) {
    } finally {
      profilePlansLoading.value = false;
    }
  }

  Future<void> loadIncomingSellerRequests({bool silent = false}) async {
    if (isBypassSession.value) return;
    if (!silent) incomingSellerRequestsLoading.value = true;
    try {
      final list = await _repo.getIncomingSellerRequests(partnerId.value);
      // Filter out rejected/declined or completed requests
      final filtered = list.where((r) {
        final status = r.status.toLowerCase().trim();
        if (r.isRejected || status == 'completed') return false;
        return true;
      }).toList();
      incomingSellerRequests.assignAll(filtered);
    } catch (e) {
      AppLogger.e('loadIncomingSellerRequests failed', e);
    } finally {
      if (!silent) incomingSellerRequestsLoading.value = false;
    }
  }

  Future<void> loadMyPromotions({bool silent = false}) async {
    if (isBypassSession.value) return;
    if (!silent) myPromotionsLoading.value = true;
    try {
      final list = await _repo.getMyPromotionRequests();
      myPromotions.assignAll(list);
      syncBoostedPropertiesWithPromotions();
      await _updatePartnerBoostStatus();
    } catch (_) {
    } finally {
      if (!silent) myPromotionsLoading.value = false;
    }
  }

  Future<void> loadPromotionFeatures() async {
    try {
      final features = await _repo.getPromotionFeatures();
      promotionFeatures.assignAll(features);
    } catch (_) {}
  }

  /// Checks if the currently logged-in Partner has an active, unexpired Profile Boost
  /// via `/v1/promotions/my` (status Approved/Active & expiresAt > now)
  /// or `/v1/promotions/active/partners`.
  Future<void> _updatePartnerBoostStatus() async {
    final now = DateTime.now();
    bool boosted = false;
    DateTime? latestExpiry;

    // 1. Check myPromotions for an approved/active unexpired PARTNER boost
    for (final item in myPromotions) {
      final isPartnerTarget = item.targetType.toUpperCase() == 'PARTNER' ||
          item.promotionType.toUpperCase().contains('PARTNER');
      if (!isPartnerTarget) continue;
      final st = item.status.toLowerCase().trim();
      final isApprovedOrActive = st == 'approved' || st == 'active';
      if (!isApprovedOrActive) continue;

      final exp = item.expiresAt.isNotEmpty ? DateTime.tryParse(item.expiresAt) : null;
      if (!item.isExpired && (exp == null || exp.isAfter(now))) {
        boosted = true;
        if (exp != null && (latestExpiry == null || exp.isAfter(latestExpiry))) {
          latestExpiry = exp;
        }
      }
    }

    // 2. Fallback verification against public /v1/promotions/active/partners
    if (!boosted && partnerId.value.isNotEmpty) {
      try {
        final activePartners = await _repo.getActivePromotedPartners();
        for (final ap in activePartners) {
          final apId = asString(ap['_id']) ??
              asString(ap['id']) ??
              asString(ap['partnerId']) ??
              (ap['partner'] is Map ? asString(ap['partner']['_id']) : null) ??
              '';
          if (apId == partnerId.value) {
            final expStr = asString(ap['expiresAt']) ?? asString(ap['boostExpiresAt']);
            final exp = expStr != null ? DateTime.tryParse(expStr) : null;
            if (exp == null || exp.isAfter(now)) {
              boosted = true;
              latestExpiry = exp;
            }
            break;
          }
        }
      } catch (_) {}
    }

    isPartnerProfileBoosted.value = boosted;
    partnerBoostExpiresAt.value = latestExpiry;
  }

  Future<void> directBoostProperty({
    required String propertyId,
    required String promotionType,
    String remarks = 'Promote this verified property',
    int? credits,
    int? days,
    String? planTitle,
    String? idempotencyKey,
  }) async {
    if (isBypassSession.value) return;
    try {
      final res = await _repo.requestPropertyBoost(
        propertyId: propertyId,
        promotionType: promotionType,
        remarks: remarks,
        credits: credits,
        durationDays: days,
        planTitle: planTitle,
        idempotencyKey: idempotencyKey,
      );
      final dynamicMsg = res['message']?.toString() ?? '🚀 Property boost request submitted to Admin!';
      _toast(dynamicMsg);
      await Future.wait([loadProperties(silent: true), loadCredits(silent: true), loadMyPromotions(silent: true)]);
      syncBoostedPropertiesWithPromotions();
    } catch (e) {
      // PDF Section 12: never activate promotion locally before Admin approval;
      // refresh wallet & requests so state stays truthful.
      unawaited(Future.wait([loadCredits(silent: true), loadMyPromotions(silent: true)]));
      _handleError(e);
      rethrow;
    }
  }

  Future<void> directBoostPartnerProfile({
    required String promotionType,
    String remarks = 'Boost my partner profile',
    int? credits,
    int? days,
    String? planTitle,
    String? idempotencyKey,
  }) async {
    if (isBypassSession.value) return;
    try {
      final res = await _repo.requestPartnerProfileBoost(
        promotionType: promotionType,
        remarks: remarks,
        credits: credits,
        durationDays: days,
        planTitle: planTitle,
        idempotencyKey: idempotencyKey,
      );
      final dynamicMsg = res['message']?.toString() ?? '⭐ Partner profile boost request submitted to Admin!';
      _toast(dynamicMsg);
      await Future.wait([loadCredits(silent: true), loadMyPromotions(silent: true)]);
    } catch (e) {
      unawaited(Future.wait([loadCredits(silent: true), loadMyPromotions(silent: true)]));
      _handleError(e);
      rethrow;
    }
  }

  int? getRequiredCreditsForPromotionType(String promotionType) {
    final normalized = promotionType.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    for (final p in [...propertyPlans, ...profilePlans]) {
      if (p.code.trim().toUpperCase() == normalized ||
          p.placement.trim().toUpperCase() == normalized ||
          p.name.trim().toUpperCase() == normalized) {
        if (p.credits > 0) return p.credits;
      }
    }
    final cost = productCreditCosts[normalized];
    if (cost != null && cost > 0) return cost;
    return null;
  }

  Future<bool> approveSellerRequest(String sellerBoostRequestId) async {
    if (isBypassSession.value) return false;
    if (processingSellerRequestIds.contains(sellerBoostRequestId)) return false;

    final req = incomingSellerRequests.firstWhereOrNull((r) => r.id == sellerBoostRequestId);
    if (req != null) {
      final requiredCredits = getRequiredCreditsForPromotionType(req.promotionType);
      if (requiredCredits != null && creditBalance.value < requiredCredits) {
        final msg =
            'Insufficient credits. You need $requiredCredits credits to accept & boost (${req.promotionType.replaceAll('_', ' ')}), but your available balance is ${creditBalance.value} credits.';
        if (Get.context != null) {
          _showLowBalanceDialog(msg);
        } else {
          _toast(msg, isError: true);
        }
        return false;
      }
    }

    processingSellerRequestIds.add(sellerBoostRequestId);
    try {
      final res = await _repo.approveSellerRequest(sellerBoostRequestId);
      final updatedData = res['data'];
      final newStatus = (updatedData is Map ? updatedData['status']?.toString() : null) ?? 'partner_approved';
      final idx = incomingSellerRequests.indexWhere((r) => r.id == sellerBoostRequestId);
      if (idx != -1) {
        final updatedMap = Map<String, dynamic>.from(incomingSellerRequests[idx].raw);
        updatedMap['status'] = newStatus;
        incomingSellerRequests[idx] = SellerBoostRequestModel(updatedMap);
      }
      final dynamicMsg = res['message']?.toString() ?? 'Seller boost approved; credits reserved; Admin review pending';
      _toast(dynamicMsg);
      await Future.wait([loadCredits(silent: true), loadIncomingSellerRequests(silent: true), loadMyPromotions(silent: true)]);
      return true;
    } catch (e) {
      unawaited(Future.wait([loadCredits(silent: true), loadIncomingSellerRequests(silent: true)]));
      final msg = e.toString().replaceFirst('PartnerApiException: ', '').trim();
      if (msg.toLowerCase().contains('insufficient credits') && Get.context != null) {
        _showLowBalanceDialog(msg);
      } else {
        _handleError(e);
      }
      return false;
    } finally {
      processingSellerRequestIds.remove(sellerBoostRequestId);
    }
  }

  Future<bool> rejectSellerRequest(String sellerBoostRequestId, {String? reason}) async {
    if (isBypassSession.value) return false;
    if (processingSellerRequestIds.contains(sellerBoostRequestId)) return false;
    processingSellerRequestIds.add(sellerBoostRequestId);
    try {
      final res = await _repo.rejectSellerRequest(sellerBoostRequestId, reason: reason);
      incomingSellerRequests.removeWhere((r) => r.id == sellerBoostRequestId);
      final dynamicMsg = res['message']?.toString() ?? 'Seller request declined.';
      _toast(dynamicMsg);
      await loadIncomingSellerRequests(silent: true);
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    } finally {
      processingSellerRequestIds.remove(sellerBoostRequestId);
    }
  }

  final RxList<PartnerVisit> teamPendingVisits = <PartnerVisit>[].obs;
  final RxBool teamPendingVisitsLoading = false.obs;

  Future<void> loadTeamPendingVisits() async {
    if (partnerId.value.isEmpty || !isTeamOwner.value || isBypassSession.value) return;
    teamPendingVisitsLoading.value = true;
    try {
      final list = await _repo.getTeamPendingVisits(partnerId.value);
      teamPendingVisits.assignAll(list);
    } catch (e) {
      _handleError(e, silent: true);
    } finally {
      teamPendingVisitsLoading.value = false;
    }
  }

  Future<void> reviewTeamPendingVisit(
    String visitId,
    String action, {
    String? remarks,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.reviewSubAgentVisit(
        visitId,
        status: action,
        remarks: remarks,
      );
      _toast(action == 'Forward' ? 'Visit forwarded to Admin' : 'Visit rejected');
      await Future.wait([loadTeamPendingVisits(), loadTasks()]);
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> boostPropertyWithPromotion({
    required String propertyId,
    required String promotionType,
    int days = 7,
    String? remarks,
  }) async {
    if (isBypassSession.value) return;
    try {
      await _repo.createPromotion(
        partnerId: partnerId.value,
        propertyId: propertyId,
        promotionType: promotionType,
        remarks: remarks ?? 'Requested via Partner App',
      );
      _toast('🚀 Promotion boost requested successfully!');
      await Future.wait([loadProperties(), loadCredits(), loadPromotions()]);
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> loadTrendingProperties() async {
    trendingLoading.value = true;
    try {
      final list = await _repo.getActivePromotedProperties();
      if (list.isNotEmpty) {
        trendingProperties.assignAll(list);
      } else {
        final boostedOnly = properties
            .where((p) => p.isBoosted)
            .map((p) => p.raw)
            .toList();
        if (boostedOnly.isNotEmpty) {
          trendingProperties.assignAll(boostedOnly);
        } else {
          final liveList = properties
              .where((p) => p.isLive)
              .map((p) => p.raw)
              .toList();
          trendingProperties.assignAll(
            liveList.isNotEmpty ? liveList : properties.map((p) => p.raw).toList(),
          );
        }
      }
    } catch (_) {
      final boosted = properties.where((p) => p.isBoosted).map((p) => p.raw).toList();
      final live = properties.where((p) => p.isLive).map((p) => p.raw).toList();
      trendingProperties.assignAll(
        boosted.isNotEmpty ? boosted : (live.isNotEmpty ? live : properties.map((p) => p.raw).toList()),
      );
    } finally {
      _syncTrendingProperties();
      trendingLoading.value = false;
    }
  }

  Future<void> loadBanners() async {
    bannersLoading.value = true;
    try {
      final list = await _repo.getHomeBanners();
      dynamicBanners.assignAll(list);
    } catch (_) {
    } finally {
      bannersLoading.value = false;
    }
  }

  Future<void> loadCmsServices() async {
    cmsServicesLoading.value = true;
    try {
      final list = await _repo.getCmsServices();
      cmsServices.assignAll(list);
    } catch (_) {
    } finally {
      cmsServicesLoading.value = false;
    }
  }

  Future<bool> submitServiceInquiry({
    required String serviceName,
    String? notes,
  }) async {
    try {
      final success = await _repo.submitServiceInquiry(
        name: partnerName.value,
        phone: partnerPhone.value,
        serviceName: serviceName,
        email: partnerEmail.value,
        notes: notes,
      );
      if (success) {
        _toast('Inquiry submitted! Our representative will contact you shortly.');
      }
      return success;
    } catch (e) {
      _handleError(e);
      return false;
    }
  }

  Future<void> loadTasks({bool silent = false}) async {
    if (partnerId.value.isEmpty || isBypassSession.value) return;
    if (!silent) tasksLoading.value = true;
    try {
      final results = await Future.wait([
        _repo.getPartnerVisits(partnerId.value),
        _repo.getUnassignedProperties(),
        _repo.getVisitsSummary(),
      ]);
      visits.assignAll(results[0] as List<PartnerVisit>);
      unassignedProperties.assignAll(results[1] as List<PartnerProperty>);
      visitsSummary.value = results[2] as VisitsSummary;
      if (isTeamOwner.value) {
        await loadTeamPendingVisits();
      }
    } catch (e) {
      if (!silent) _handleError(e);
    } finally {
      if (!silent) tasksLoading.value = false;
    }
  }

  List<PartnerProperty> get filteredTaskProperties {
    final tab = tasksTab.value.toLowerCase();
    if (tab == 'new') return unassignedProperties.toList();
    return unassignedProperties.toList();
  }

  List<PartnerVisit> get filteredVisits {
    final tab = tasksTab.value.toLowerCase();
    if (tab == 'new') {
      return visits
          .where((v) => v.status.toLowerCase().contains('request'))
          .toList();
    }
    if (tab.contains('progress')) {
      return visits
          .where(
            (v) =>
                !v.status.toLowerCase().contains('complete') &&
                !v.status.toLowerCase().contains('cancel'),
          )
          .toList();
    }
    if (tab == 'verified') {
      return visits
          .where((v) => v.status.toLowerCase().contains('verif'))
          .toList();
    }
    if (tab == 'completed') {
      return visits
          .where((v) => v.status.toLowerCase().contains('complete'))
          .toList();
    }
    return visits.toList();
  }

  final RxMap<String, String> visitPropertyImageCache = <String, String>{}.obs;
  final Set<String> _inFlightVisitImageIds = <String>{};

  String _extractImageFromMap(Map<String, dynamic> pMap) {
    for (final k in ['image', 'imageUrl', 'coverImage', 'thumbnail', 'mainImage']) {
      final val = pMap[k]?.toString().trim() ?? '';
      if (val.isNotEmpty && val != 'null') {
        return ImageCase.sanitizeUrl(val) ?? val;
      }
    }
    final imgs = pMap['images'] ?? pMap['photos'];
    if (imgs is List && imgs.isNotEmpty) {
      final first = imgs.first;
      if (first is String && first.trim().isNotEmpty && first.trim() != 'null') {
        return ImageCase.sanitizeUrl(first.trim()) ?? first.trim();
      }
      if (first is Map) {
        final u = (first['url'] ?? first['image'] ?? first['imageUrl'] ?? first['src'])
                ?.toString()
                .trim() ??
            '';
        if (u.isNotEmpty && u != 'null') {
          return ImageCase.sanitizeUrl(u) ?? u;
        }
      }
    }
    return '';
  }

  String _extractVisitPropertyId(PartnerVisit visit) {
    final rawPropId = visit.raw['propertyId'];
    if (rawPropId is Map) {
      return (rawPropId['_id'] ?? rawPropId['id'] ?? '').toString().trim();
    }
    return (rawPropId ?? '').toString().trim();
  }

  Future<void> _fetchVisitPropertyImage(String propertyId) async {
    if (propertyId.isEmpty ||
        _inFlightVisitImageIds.contains(propertyId) ||
        visitPropertyImageCache.containsKey(propertyId)) {
      return;
    }
    _inFlightVisitImageIds.add(propertyId);
    try {
      final response = await ApiService.instance.get(
        '${ApiConstants.newProperties}/$propertyId',
      );
      final data = response.data;
      if (data is Map) {
        final payload = data['data'] is Map
            ? Map<String, dynamic>.from(data['data'] as Map)
            : (data['property'] is Map
                ? Map<String, dynamic>.from(data['property'] as Map)
                : Map<String, dynamic>.from(data));
        final img = _extractImageFromMap(payload);
        if (img.isNotEmpty) {
          visitPropertyImageCache[propertyId] = img;
        } else {
          visitPropertyImageCache[propertyId] = '';
        }
      }
    } catch (_) {
      visitPropertyImageCache[propertyId] = '';
    } finally {
      _inFlightVisitImageIds.remove(propertyId);
    }
  }

  String resolveVisitPropertyImage(PartnerVisit visit) {
    final direct = visit.propertyImage.trim();
    if (direct.isNotEmpty) return ImageCase.sanitizeUrl(direct) ?? direct;

    final visitPropId = _extractVisitPropertyId(visit);
    if (visitPropId.isNotEmpty) {
      final cached = visitPropertyImageCache[visitPropId];
      if (cached != null && cached.isNotEmpty) return cached;
    }

    final visitCode = (visit.raw['propertySnapshot'] is Map
            ? (visit.raw['propertySnapshot']['propertyCode'] ?? '')
            : '')
        .toString()
        .trim();
    final visitTitle = visit.propertyTitle.trim().toLowerCase();

    bool matches(Map<String, dynamic> pMap, String title) {
      final pid = (pMap['_id'] ?? pMap['id'] ?? pMap['propertyId'] ?? '').toString().trim();
      final pCode = (pMap['propertyCode'] ?? '').toString().trim();
      final pTitle = title.trim().toLowerCase();
      return (visitPropId.isNotEmpty && pid == visitPropId) ||
          (visitCode.isNotEmpty && pCode == visitCode) ||
          (visitTitle.isNotEmpty && visitTitle != 'property visit' && pTitle == visitTitle);
    }

    // Check all partner property lists
    for (final prop in [...properties, ...teamProperties, ...unassignedProperties]) {
      if (matches(prop.raw, prop.title)) {
        final img = _extractImageFromMap(prop.raw);
        if (img.isNotEmpty) {
          return img;
        }
      }
    }

    // Check trending properties
    for (final pMap in trendingProperties) {
      final title = (pMap['title'] ?? pMap['propertyTitle'] ?? pMap['name'] ?? '').toString();
      if (matches(pMap, title)) {
        final img = _extractImageFromMap(pMap);
        if (img.isNotEmpty) {
          return img;
        }
      }
    }

    // Check BuyerHomeController cache if registered
    if (Get.isRegistered<BuyerHomeController>()) {
      for (final pMap in Get.find<BuyerHomeController>().getAllKnownProperties()) {
        final title = (pMap['title'] ?? pMap['propertyTitle'] ?? pMap['name'] ?? '').toString();
        if (matches(pMap, title)) {
          final img = _extractImageFromMap(pMap);
          if (img.isNotEmpty) {
            return img;
          }
        }
      }
    }

    // Trigger background API lookup for missing image
    if (visitPropId.isNotEmpty && !visitPropertyImageCache.containsKey(visitPropId)) {
      unawaited(_fetchVisitPropertyImage(visitPropId));
    }
    return '';
  }

  Future<bool> updateVisitStatus(
    PartnerVisit visit,
    String status, {
    String? remarks,
    DateTime? requestedVisitAt,
    String? rescheduleReason,
  }) async {
    if (isBypassSession.value) return true;
    try {
      await _repo.updateVisitStatus(
        visit.id,
        status: status,
        remarks: remarks,
        requestedVisitAt: requestedVisitAt,
        rescheduleReason: rescheduleReason,
      );
      _toast(status.toLowerCase().contains('reschedul')
          ? 'Visit rescheduled'
          : 'Visit updated');
      await loadTasks();
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    }
  }

  Future<bool> createVisitRequest({
    required String propertyId,
    String? buyerId,
    required DateTime requestedVisitAt,
    String? notes,
  }) async {
    if (isBypassSession.value) {
      _toast('Visit scheduled successfully (demo mode)');
      return true;
    }
    try {
      await _repo.createVisitRequest(
        partnerId: partnerId.value,
        propertyId: propertyId,
        buyerId: buyerId,
        requestedVisitAt: requestedVisitAt,
        requestNotes: notes,
      );
      _toast('Site visit scheduled successfully');
      await loadTasks();
      return true;
    } catch (e) {
      _handleError(e);
      return false;
    }
  }

  String get greeting {
    final hour = DateTime.now().hour;
    final part = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final first = partnerName.value.split(' ').first;
    return '$part, $first';
  }
}

PartnerHomeController ensurePartnerHomeController() {
  if (Get.isRegistered<PartnerHomeController>()) {
    return Get.find<PartnerHomeController>();
  }
  return Get.put(PartnerHomeController());
}
