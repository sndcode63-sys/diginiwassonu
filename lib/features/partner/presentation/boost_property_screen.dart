import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:diginiwas/core/network/api_service.dart';
import 'package:diginiwas/core/utils/shimmer.dart';
import 'package:diginiwas/core/widgets/app_toast.dart';
import 'package:diginiwas/core/widgets/app_image.dart';
import 'package:diginiwas/features/partner/controllers/partner_home_controller.dart';
import 'package:diginiwas/features/partner/models/partner_models.dart';
import 'package:diginiwas/features/partner/presentation/partner_bottom_sheets.dart';

import 'widgets/partner_ui.dart';

class _UiPlanItem {
  final String id;
  final String code;
  final String title;
  final int days;
  final String daysBadge;
  final int costCredits;
  final String priceLabel;
  final String description;
  final IconData icon;
  final Color accentColor;
  final Color tintBg;
  final Color iconBg;
  final bool isRecommended;
  final List<({IconData icon, String text})> featureTags;
  final List<String> rawFeatures;

  const _UiPlanItem({
    required this.id,
    required this.code,
    required this.title,
    required this.days,
    required this.daysBadge,
    required this.costCredits,
    required this.priceLabel,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.tintBg,
    required this.iconBg,
    this.isRecommended = false,
    required this.featureTags,
    this.rawFeatures = const [],
  });

  factory _UiPlanItem.fromApiModel(PromotionPlanModel m) {
    IconData ic = Icons.rocket_launch_rounded;
    Color accentColor = const Color(0xFF10B981); // Emerald
    Color tintBg = const Color(0xFFECFDF5);
    Color iconBg = const Color(0xFFD1FAE5);
    bool recommended = false;

    List<({IconData icon, String text})> tags = [];

    if (m.code.contains('AI')) {
      ic = Icons.auto_awesome_rounded;
      accentColor = const Color(0xFFD97706); // Amber/Gold
      tintBg = const Color(0xFFFFFBEB);
      iconBg = const Color(0xFFFEF3C7);
      recommended = true;
      tags = const [
        (icon: Icons.psychology_rounded, text: 'AI Suggested Properties'),
        (icon: Icons.description_outlined, text: 'Property Stories'),
        (icon: Icons.groups_outlined, text: 'AI Matching'),
      ];
    } else if (m.code.contains('PREMIUM') || m.code.contains('PARTNER')) {
      ic = Icons.workspace_premium_rounded;
      accentColor = const Color(0xFF2563EB); // Royal Blue
      tintBg = const Color(0xFFEFF6FF);
      iconBg = const Color(0xFFDBEAFE);
      tags = const [
        (icon: Icons.star_rounded, text: 'All AI benefits'),
        (icon: Icons.campaign_rounded, text: '7 days Meta Ads'),
        (icon: Icons.videocam_outlined, text: 'Professional videography'),
        (icon: Icons.event_available_rounded, text: 'Appointment help'),
      ];
    } else if (m.code.contains('PLATINUM')) {
      ic = Icons.diamond_rounded;
      accentColor = const Color(0xFF7C3AED); // Royal Purple
      tintBg = const Color(0xFFF5F3FF);
      iconBg = const Color(0xFFEDE9FE);
      tags = const [
        (icon: Icons.workspace_premium_rounded, text: 'All premium benefits'),
        (icon: Icons.bar_chart_rounded, text: 'Custom Meta services'),
        (icon: Icons.shield_outlined, text: 'Priority placement'),
      ];
    } else {
      tags = const [
        (icon: Icons.star_rounded, text: 'Recommended for You'),
        (icon: Icons.location_on_outlined, text: 'Popular Near Location'),
        (icon: Icons.visibility_outlined, text: 'Higher visibility'),
      ];
    }

    // PDF Section 8: Use plan.displayFeatures for marketing text when non-empty;
    // when empty, fall back to existing feature labels. Keep rawFeatures as placement keys.
    if (m.displayFeatures.isNotEmpty) {
      tags = m.displayFeatures
          .map((label) => (icon: Icons.check_circle_outline_rounded, text: label))
          .toList();
    }

    return _UiPlanItem(
      id: m.id,
      code: m.code,
      title: m.name,
      days: m.durationDays,
      daysBadge: '${m.durationDays} Days',
      costCredits: m.credits,
      priceLabel: '${m.credits} Credits',
      description: m.description.isNotEmpty
          ? m.description
          : 'High visibility boost to reach more genuine buyers.',
      icon: ic,
      accentColor: accentColor,
      tintBg: tintBg,
      iconBg: iconBg,
      isRecommended: recommended,
      featureTags: tags,
      rawFeatures: m.features,
    );
  }
}

class BoostPropertyScreen extends StatefulWidget {
  final PartnerProperty? property;
  final int initialTabIndex;

  const BoostPropertyScreen({
    super.key,
    this.property,
    this.initialTabIndex = 3,
  });

  @override
  State<BoostPropertyScreen> createState() => _BoostPropertyScreenState();
}

class _BoostPropertyScreenState extends State<BoostPropertyScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  final ScrollController _tableHorizontalScrollController = ScrollController();

  int _selectedPropertyPlanIndex = 1;
  int _selectedProfilePlanIndex = 0;
  PartnerProperty? _selectedProperty;
  bool _isSubmitting = false;
  bool _isAccordionExpanded = true;
  final Map<String, String> _fetchedSellerReqImages = {};
  final Set<String> _fetchingSellerReqIds = {};

  PartnerHomeController get _controller => ensurePartnerHomeController();

  static const Color _navy = Color(0xFF0B1B2E);
  static const Color _teal = Color(0xFF0A4F40);
  static const Color _mintText = Color(0xFF12805C);

  void _refreshAllPromotionData() {
    _controller.loadPropertyPlans();
    _controller.loadProfilePlans();
    _controller.loadPromotionFeatures();
    _controller.loadIncomingSellerRequests(silent: true);
    _controller.loadMyPromotions(silent: true);
    _controller.loadCredits(silent: true, includeHistory: false);
  }

  /// Only reload the data used by the selected tab instead of firing every
  /// promotion API on each tab switch.
  void _refreshDataForTab(int index) {
    switch (index) {
      case 0:
        _controller.loadPropertyPlans();
        _controller.loadCredits(silent: true, includeHistory: false);
        break;
      case 1:
        _controller.loadProfilePlans();
        _controller.loadPromotionFeatures();
        _controller.loadCredits(silent: true, includeHistory: false);
        break;
      case 2:
        _controller.loadIncomingSellerRequests(silent: true);
        break;
      case 3:
        _controller.loadMyPromotions(silent: true);
        break;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedProperty = widget.property ??
        (_controller.properties.isNotEmpty ? _controller.properties.first : null);

    int startTab = widget.initialTabIndex;
    final args = Get.arguments;
    if (args is Map) {
      if (args['initialTabIndex'] is int) {
        startTab = args['initialTabIndex'] as int;
      } else if (args['tab'] is int) {
        startTab = args['tab'] as int;
      }
    }

    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: startTab.clamp(0, 3),
    );
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _refreshDataForTab(_tabController.index);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAllPromotionData();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAllPromotionData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _tableHorizontalScrollController.dispose();
    super.dispose();
  }

  List<_UiPlanItem> _getEffectivePropertyPlans() {
    return _controller.propertyPlans.map(_UiPlanItem.fromApiModel).toList();
  }

  List<_UiPlanItem> _getEffectiveProfilePlans() {
    return _controller.profilePlans.map(_UiPlanItem.fromApiModel).toList();
  }

  Future<void> _handlePropertyBoostSubmit() async {
    final plans = _getEffectivePropertyPlans();
    if (plans.isEmpty) return;
    final plan = plans[_selectedPropertyPlanIndex.clamp(0, plans.length - 1)];

    final effectiveProperty = _selectedProperty ??
        (_controller.properties.isNotEmpty ? _controller.properties.first : null);
    if (effectiveProperty == null) {
      AppToast.showError('Please select a property to boost.');
      return;
    }

    final balance = _controller.creditBalance.value;
    if (balance < plan.costCredits) {
      _showInsufficientCreditsSheet(plan);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await _controller.directBoostProperty(
        propertyId: effectiveProperty.id,
        promotionType: plan.code,
        credits: plan.costCredits,
        days: plan.days,
        planTitle: plan.title,
      );
      if (mounted) {
        _showSuccessDialog(
          title: 'Boost Request Submitted!',
          message:
          'Your request for "${effectiveProperty.title}" has been sent to Admin. ${plan.costCredits} credits are reserved and promotion will go live upon Admin approval.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError('Could not submit boost request: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleProfileBoostSubmit() async {
    final plans = _getEffectiveProfilePlans();
    if (plans.isEmpty) return;
    final plan = plans[_selectedProfilePlanIndex.clamp(0, plans.length - 1)];

    final balance = _controller.creditBalance.value;
    if (balance < plan.costCredits) {
      _showInsufficientCreditsSheet(plan);
      return;
    }

    final partnerName = _controller.partnerName.value.isNotEmpty
        ? _controller.partnerName.value
        : (_controller.partnerProfile.value?.name.isNotEmpty == true
        ? _controller.partnerProfile.value!.name
        : 'Partner Profile');

    setState(() => _isSubmitting = true);
    try {
      await _controller.directBoostPartnerProfile(
        promotionType: plan.code,
        credits: plan.costCredits,
        days: plan.days,
        planTitle: plan.title,
      );
      if (mounted) {
        _showSuccessDialog(
          title: 'Profile Boost Submitted!',
          message:
          'Partner Profile boost request for "$partnerName" has been submitted to Admin! ${plan.costCredits} credits are reserved and your Top Partner badge will go live upon review.',
        );
      }
    } catch (e) {
      if (mounted) {
        final errStr = e.toString();
        if (errStr.contains('already exists') ||
            errStr.contains('pending or active')) {
          _showAlreadyActiveDialog(partnerName);
        } else {
          AppToast.showError('Could not submit profile boost: $e');
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showAlreadyActiveDialog(String partnerName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
        title: Row(
          children: [
            const Icon(Icons.verified_rounded,
                color: Color(0xFF12805C), size: 26),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                'Profile Already Boosted!',
                style: GoogleFonts.poppins(
                    fontSize: 16.sp, fontWeight: FontWeight.bold, color: _navy),
              ),
            ),
          ],
        ),
        content: Text(
          'A promotion for partner "$partnerName" is already active or in review. You can check the live status under "My Campaigns".',
          style: GoogleFonts.poppins(
              fontSize: 12.5.sp, color: const Color(0xFF4B5B6B), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _tabController.animateTo(3);
            },
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            child: const Text('View My Campaigns',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showInsufficientCreditsSheet(_UiPlanItem plan) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE3E8ED)),
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          boxShadow: const [
            BoxShadow(
                color: Colors.black12, blurRadius: 20, offset: Offset(0, -4)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFEE2E2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.account_balance_wallet_outlined,
                          color: const Color(0xFFC73A3A), size: 20.sp),
                    ),
                    SizedBox(width: 10.w),
                    Text(
                      'Insufficient Balance',
                      style: GoogleFonts.poppins(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            Text(
              'You need ${plan.costCredits} credits for ${plan.title}. Your current wallet balance is ${_controller.creditBalance.value} credits.',
              style: GoogleFonts.poppins(
                fontSize: 13.sp,
                color: const Color(0xFF5B6B7C),
                height: 1.4,
              ),
            ),
            SizedBox(height: 16.h),
            SizedBox(
              width: double.infinity,
              height: 46.h,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  showTopUpCreditsSheet(context);
                },
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: Text(
                  'Top Up Credits Now',
                  style: GoogleFonts.poppins(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF12805C),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessDialog({required String title, required String message}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded,
                color: Color(0xFF12805C), size: 28),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                    fontSize: 16.sp, fontWeight: FontWeight.bold, color: _navy),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: GoogleFonts.poppins(
              fontSize: 12.5.sp, color: const Color(0xFF4B5B6C), height: 1.4),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _tabController.animateTo(3);
            },
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            child: const Text('View Campaigns',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    return Scaffold(
      backgroundColor: PartnerColors.canvas,
      appBar: PartnerRectangleAppBar(
        title: 'Boost Property & Profile',
        subtitle: 'Increase visibility and attract genuine buyer enquiries.',
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(42.h),
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 2.w),
            height: 42.h,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(14.r),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: const Color(0xFF10B981),
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
                ],
              ),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.bold),
              unselectedLabelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w500),
              dividerColor: Colors.transparent,
              padding: EdgeInsets.all(3.r),
              labelPadding: EdgeInsets.symmetric(horizontal: 12.w),
              tabs: [
                const Tab(text: '🚀 Property Boost'),
                const Tab(text: '⭐ Profile Boost'),
                Tab(
                  child: Obx(() {
                    final count = _controller.incomingSellerRequests.length;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('📥 Seller Requests'),
                        if (count > 0) ...[
                          SizedBox(width: 6.w),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 6.w, vertical: 1.h),
                            decoration: const BoxDecoration(
                              color: Color(0xFFC73A3A),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '$count',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    );
                  }),
                ),
                const Tab(text: '📊 My Campaigns'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPropertyBoostTab(),
          _buildProfileBoostTab(),
          _buildSellerRequestsTab(),
          _buildMyCampaignsTab(),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 1: PROPERTY BOOST TAB
  // ===========================================================================
  Widget _buildPropertyBoostTab() {
    return Obx(() {
      final plans = _getEffectivePropertyPlans();
      if (_controller.propertyPlansLoading.value) {
        return const Scaffold(
          backgroundColor: PartnerColors.canvas,
          body: Center(
            child: CircularProgressIndicator(color: _teal),
          ),
        );
      }
      if (plans.isEmpty) {
        return Scaffold(
          backgroundColor: PartnerColors.canvas,
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.rocket_launch_outlined,
                      size: 54.w, color: Colors.grey.shade400),
                  SizedBox(height: 12.h),
                  Text('No Promotion Plans Available',
                      style: GoogleFonts.poppins(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy)),
                  SizedBox(height: 6.h),
                  Text(
                      'No active property promotion plans were found from the server.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                          fontSize: 12.sp, color: Colors.grey.shade600)),
                  SizedBox(height: 16.h),
                  ElevatedButton(
                    onPressed: () => _controller.loadPropertyPlans(),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _teal, foregroundColor: Colors.white),
                    child: const Text('Refresh Plans'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      final selectedPlan =
      plans[_selectedPropertyPlanIndex.clamp(0, plans.length - 1)];

      return Scaffold(
        backgroundColor: PartnerColors.canvas,
        body: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              _controller.loadPropertyPlans(),
              _controller.loadCredits(),
              _controller.loadProperties(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPropertySummaryCard(),
                SizedBox(height: 10.h),
                _buildWalletBalanceCard(),
                SizedBox(height: 16.h),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose a Property Boost Plan',
                      style: GoogleFonts.poppins(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Row(
                      children: [
                        Icon(Icons.trending_up_rounded,
                            size: 14.sp, color: _mintText),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            'Get more visibility, more enquiries, and sell your property faster.',
                            softWrap: true,
                            style: GoogleFonts.poppins(
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF5B6B7C),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                ...List.generate(
                  plans.length,
                      (i) => _buildPlanCard(
                    plans[i],
                    isSelected: _selectedPropertyPlanIndex == i,
                    onTap: () =>
                        setState(() => _selectedPropertyPlanIndex = i),
                  ),
                ),
                SizedBox(height: 8.h),
                _buildFeatureComparisonAccordion(
                  plans: plans,
                  selectedIndex: _selectedPropertyPlanIndex,
                  onSelectPlan: (idx) =>
                      setState(() => _selectedPropertyPlanIndex = idx),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomContinueBar(
          title: 'Continue with ${selectedPlan.title}',
          buttonColor: selectedPlan.accentColor,
          isSubmitting: _isSubmitting,
          onPressed: _isSubmitting ? null : _handlePropertyBoostSubmit,
        ),
      );
    });
  }

  Widget _buildPropertySummaryCard() {
    final effectiveProperty = _selectedProperty ??
        (_controller.properties.isNotEmpty ? _controller.properties.first : null);
    final title = effectiveProperty?.title ?? '3 BHK House, Model Town';
    final location = effectiveProperty?.city.isNotEmpty == true
        ? effectiveProperty!.city
        : (effectiveProperty?.address.isNotEmpty == true
        ? effectiveProperty!.address
        : 'Ambala, Haryana');
    final imgUrl = effectiveProperty?.imageUrl ?? '';

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE3E8ED)),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12.r),
            child: SizedBox(
              width: 70.w,
              height: 66.w,
              child: imgUrl.isNotEmpty
                  ? ImageCase(
                      url: imgUrl,
                      width: 70.w,
                      height: 66.w,
                      fit: BoxFit.cover,
                    )
                  : _propertyImagePlaceholder(),
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        softWrap: true,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                    ),
                    if (_controller.properties.length > 1)
                      InkWell(
                        onTap: _showPropertyPickerSheet,
                        borderRadius: BorderRadius.circular(6.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 7.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F5EE),
                            borderRadius: BorderRadius.circular(6.r),
                            border: Border.all(
                                color: _mintText.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.swap_horiz_rounded,
                                  size: 14.sp, color: _mintText),
                              SizedBox(width: 3.w),
                              Text(
                                'Change',
                                style: GoogleFonts.poppins(
                                  fontSize: 9.5.sp,
                                  fontWeight: FontWeight.bold,
                                  color: _mintText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 3.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F5EE),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.home_outlined, size: 10.sp, color: _mintText),
                      SizedBox(width: 3.w),
                      Text(
                        'Active Listing',
                        style: GoogleFonts.poppins(
                          fontSize: 9.sp,
                          fontWeight: FontWeight.w600,
                          color: _mintText,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 3.h),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        size: 11.sp, color: const Color(0xFF5B6B7C)),
                    SizedBox(width: 2.w),
                    Expanded(
                      child: Text(
                        location,
                        softWrap: true,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5.sp,
                          color: const Color(0xFF5B6B7C),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _propertyImagePlaceholder() {
    return Container(
      color: const Color(0xFFE3E8ED),
      child: Center(
        child: Icon(Icons.apartment_rounded,
            color: const Color(0xFF8493A3), size: 28.sp),
      ),
    );
  }

  Widget _buildWalletBalanceCard() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE3E8ED)),
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.account_balance_wallet_outlined,
              color: _mintText, size: 19.sp),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              'Wallet Balance',
              softWrap: true,
              style: GoogleFonts.poppins(
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF4B5B6C),
              ),
            ),
          ),
          SizedBox(width: 6.w),
          Obx(
                () => Text(
              '${_controller.creditBalance.value} Credits',
              style: GoogleFonts.poppins(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.bold,
                color: _mintText,
              ),
            ),
          ),
          SizedBox(width: 8.w),
          InkWell(
            onTap: () => showTopUpCreditsSheet(context),
            borderRadius: BorderRadius.circular(8.r),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: _mintText, width: 1.1),
              ),
              child: Text(
                '+ Add Credits',
                style: GoogleFonts.poppins(
                  fontSize: 10.sp,
                  fontWeight: FontWeight.bold,
                  color: _mintText,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(_UiPlanItem plan,
      {required bool isSelected, required VoidCallback onTap}) {
    final bgColor = isSelected ? plan.tintBg : Colors.white;
    final borderColor =
    isSelected ? plan.accentColor : const Color(0xFFE3E8ED);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.only(bottom: 10.h),
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: borderColor, width: isSelected ? 1.6 : 1.0),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? plan.accentColor.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: isSelected ? 12 : 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Badges Row: Admin Required (Always visible on every plan) + Most Popular
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  padding:
                  EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(6.r),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_user_outlined,
                          size: 10.5.sp, color: const Color(0xFFB91C1C)),
                      SizedBox(width: 3.w),
                      Text(
                        'ADMIN REQUIRED',
                        style: GoogleFonts.poppins(
                          fontSize: 8.sp,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFB91C1C),
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (plan.isRecommended) ...[
                  SizedBox(width: 6.w),
                  Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      'MOST POPULAR',
                      style: GoogleFonts.poppins(
                        fontSize: 8.sp,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFB45309),
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: 8.h),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20.w,
                  height: 20.w,
                  margin: EdgeInsets.only(top: 4.h, right: 10.w),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? plan.accentColor
                          : const Color(0xFF8493A3),
                      width: isSelected ? 6.w : 1.5,
                    ),
                    color: Colors.white,
                  ),
                ),
                Container(
                  width: 38.w,
                  height: 38.w,
                  margin: EdgeInsets.only(right: 10.w),
                  decoration: BoxDecoration(
                    color: plan.iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child:
                    Icon(plan.icon, color: plan.accentColor, size: 20.sp),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6.w,
                        runSpacing: 4.h,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            plan.title,
                            softWrap: true,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: plan.iconBg,
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              plan.daysBadge,
                              style: GoogleFonts.poppins(
                                fontSize: 9.sp,
                                fontWeight: FontWeight.bold,
                                color: plan.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        plan.description,
                        softWrap: true,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5.sp,
                          color: const Color(0xFF5B6B7C),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  plan.priceLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: _navy,
                  ),
                ),
              ],
            ),
            if (plan.featureTags.isNotEmpty) ...[
              SizedBox(height: 10.h),
              Padding(
                padding: EdgeInsets.only(left: 30.w),
                child: Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: plan.featureTags.map((tag) {
                    return Container(
                      padding:
                      EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(tag.icon, size: 11.5.sp, color: plan.accentColor),
                          SizedBox(width: 4.w),
                          Text(
                            tag.text,
                            softWrap: true,
                            style: GoogleFonts.poppins(
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF33475B),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // "What's included in each plan?" Accordion + Horizontal Scroll + Full Text
  // ---------------------------------------------------------------------------
  Widget _buildFeatureComparisonAccordion({
    required List<_UiPlanItem> plans,
    required int selectedIndex,
    required ValueChanged<int> onSelectPlan,
  }) {
    if (plans.isEmpty) return const SizedBox.shrink();

    const List<({IconData icon, String title, List<String> aliases})>
    masterFeatures = [
      (
      icon: Icons.star_rounded,
      title: 'Recommended for You',
      aliases: ['recommended', 'recommended for you']
      ),
      (
      icon: Icons.location_on_outlined,
      title: 'Popular Near Your Location',
      aliases: [
        'popular',
        'popular near location',
        'popular near your location',
        'locality'
      ]
      ),
      (
      icon: Icons.psychology_rounded,
      title: 'Niwas AI Suggested Properties',
      aliases: [
        'ai suggested',
        'niwas ai suggested properties',
        'ai suggested properties',
        'ai matching'
      ]
      ),
      (
      icon: Icons.description_outlined,
      title: 'Property Stories',
      aliases: ['property stories', 'stories']
      ),
      (
      icon: Icons.campaign_rounded,
      title: '7 Days Meta Ads',
      aliases: ['meta ads', '7 days meta ads', 'facebook ads']
      ),
      (
      icon: Icons.videocam_outlined,
      title: 'Professional Videography',
      aliases: ['videography', 'professional videography', 'video shoot']
      ),
      (
      icon: Icons.event_available_rounded,
      title: 'Appointment / Site Visit Help',
      aliases: [
        'appointment',
        'site visit help',
        'appointment / site visit help'
      ]
      ),
      (
      icon: Icons.shield_outlined,
      title: 'Priority Placement',
      aliases: ['priority', 'priority placement', 'top placement']
      ),
      (
      icon: Icons.settings_outlined,
      title: 'Custom Meta Services',
      aliases: ['custom meta services', 'custom ads']
      ),
      (
      icon: Icons.assignment_turned_in_outlined,
      title: 'Admin Approval Required',
      aliases: ['admin approval', 'admin approval required', 'verification']
      ),
    ];

    bool checkFeatureHasIt(
        _UiPlanItem plan, ({IconData icon, String title, List<String> aliases}) feat) {
      // Admin Approval Required is ALWAYS true for every plan
      if (feat.title == 'Admin Approval Required') {
        return true;
      }
      for (final rf in plan.rawFeatures) {
        final lower = rf.toLowerCase().trim();
        if (feat.aliases.any((a) => lower.contains(a) || a.contains(lower))) {
          return true;
        }
      }
      for (final tag in plan.featureTags) {
        final lower = tag.text.toLowerCase().trim();
        if (feat.aliases.any((a) => lower.contains(a) || a.contains(lower))) {
          return true;
        }
      }
      final code = plan.code.toUpperCase();
      if (feat.title == 'Recommended for You' ||
          feat.title == 'Popular Near Your Location') {
        return true;
      }
      if (feat.title == 'Niwas AI Suggested Properties' ||
          feat.title == 'Property Stories') {
        return code.contains('AI') ||
            code.contains('FEATURED') ||
            code.contains('LOCALITY') ||
            code.contains('PREMIUM') ||
            code.contains('PLATINUM') ||
            plan.days >= 15;
      }
      if (feat.title == '7 Days Meta Ads' ||
          feat.title == 'Professional Videography' ||
          feat.title == 'Appointment / Site Visit Help') {
        return code.contains('PREMIUM') ||
            code.contains('LOCALITY') ||
            code.contains('PLATINUM') ||
            code.contains('PACKAGE');
      }
      if (feat.title == 'Priority Placement' ||
          feat.title == 'Custom Meta Services') {
        return code.contains('PLATINUM') ||
            code.contains('VIP') ||
            code.contains('TOP');
      }
      return false;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _isAccordionExpanded = !_isAccordionExpanded),
            borderRadius: BorderRadius.circular(16.r),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(5.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F5EE),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Icon(Icons.format_list_bulleted_rounded,
                        color: _mintText, size: 16.sp),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      "What's included in each plan?",
                      softWrap: true,
                      style: GoogleFonts.poppins(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ),
                  if (_isAccordionExpanded)
                    Container(
                      margin: EdgeInsets.only(right: 6.w),
                      padding:
                      EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.swipe_rounded,
                              size: 12.sp, color: _mintText),
                          SizedBox(width: 3.w),
                          Text(
                            'Swipe',
                            style: GoogleFonts.poppins(
                              fontSize: 9.sp,
                              fontWeight: FontWeight.w700,
                              color: _mintText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: EdgeInsets.all(4.w),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEF2F5),
                      shape: BoxShape.circle,
                    ),
                    child: AnimatedRotation(
                      turns: _isAccordionExpanded ? 0.0 : 0.5,
                      duration: const Duration(milliseconds: 250),
                      child: Icon(
                        Icons.keyboard_arrow_up_rounded,
                        color: _navy,
                        size: 20.sp,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            crossFadeState: _isAccordionExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 280),
            sizeCurve: Curves.easeInOut,
            firstChild: Column(
              children: [
            const Divider(height: 1, color: Color(0xFFEEF2F5)),
            Scrollbar(
              controller: _tableHorizontalScrollController,
              thumbVisibility: true,
              trackVisibility: true,
              thickness: 4.h,
              radius: Radius.circular(8.r),
              child: SingleChildScrollView(
                controller: _tableHorizontalScrollController,
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 12.h),
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  border: TableBorder(
                    horizontalInside: BorderSide(
                        color: const Color(0xFFF1F5F9), width: 1.h),
                  ),
                  children: [
                    // Header Row with FULL unwrapped plan titles (Zero "...")
                    TableRow(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.all(Radius.circular(10)),
                      ),
                      children: [
                        Container(
                          width: 155.w,
                          padding: EdgeInsets.symmetric(
                              horizontal: 10.w, vertical: 10.h),
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Features',
                            style: GoogleFonts.poppins(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                color: _navy),
                          ),
                        ),
                        ...List.generate(plans.length, (idx) {
                          final p = plans[idx];
                          final isColSelected = idx == selectedIndex;
                          return GestureDetector(
                            onTap: () => onSelectPlan(idx),
                            child: Container(
                              width: 116.w,
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.w, vertical: 8.h),
                              decoration: BoxDecoration(
                                color: isColSelected
                                    ? p.tintBg
                                    : Colors.transparent,
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(10.r)),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(5.w),
                                    decoration: BoxDecoration(
                                      color: p.iconBg,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(p.icon,
                                        size: 14.sp, color: p.accentColor),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    p.title,
                                    textAlign: TextAlign.center,
                                    softWrap: true,
                                    style: GoogleFonts.poppins(
                                      fontSize: 10.sp,
                                      fontWeight: FontWeight.bold,
                                      color: isColSelected
                                          ? p.accentColor
                                          : _navy,
                                      height: 1.2,
                                    ),
                                  ),
                                  SizedBox(height: 2.h),
                                  Text(
                                    p.daysBadge,
                                    style: GoogleFonts.poppins(
                                      fontSize: 8.5.sp,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    // Feature Rows with FULL unwrapped feature names (Zero "...")
                    ...masterFeatures.map((feat) {
                      return TableRow(
                        children: [
                          Container(
                            width: 155.w,
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.w, vertical: 9.h),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(top: 1.5.h),
                                  child: Icon(feat.icon,
                                      size: 13.sp,
                                      color: feat.title ==
                                          'Admin Approval Required'
                                          ? const Color(0xFFB91C1C)
                                          : const Color(0xFF5B6B7C)),
                                ),
                                SizedBox(width: 6.w),
                                Expanded(
                                  child: Text(
                                    feat.title,
                                    softWrap: true,
                                    style: GoogleFonts.poppins(
                                      fontSize: 10.sp,
                                      fontWeight: feat.title ==
                                          'Admin Approval Required'
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: feat.title ==
                                          'Admin Approval Required'
                                          ? const Color(0xFFB91C1C)
                                          : const Color(0xFF33475B),
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...List.generate(plans.length, (idx) {
                            final p = plans[idx];
                            final hasIt = checkFeatureHasIt(p, feat);
                            final isColSelected = idx == selectedIndex;
                            return GestureDetector(
                              onTap: () => onSelectPlan(idx),
                              child: Container(
                                width: 116.w,
                                padding: EdgeInsets.symmetric(vertical: 9.h),
                                color: isColSelected
                                    ? p.tintBg.withValues(alpha: 0.65)
                                    : Colors.transparent,
                                child: Center(
                                  child: hasIt
                                      ? Container(
                                    width: 22.w,
                                    height: 22.w,
                                    decoration: BoxDecoration(
                                      color: p.iconBg,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.check_rounded,
                                        size: 14.sp,
                                        color: p.accentColor),
                                  )
                                      : Text('—',
                                      style: GoogleFonts.poppins(
                                          fontSize: 12.sp,
                                          color:
                                          const Color(0xFFCBD5E1))),
                                ),
                              ),
                            );
                          }),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 12.h),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 14.sp, color: const Color(0xFF12805C)),
                  SizedBox(width: 6.w),
                  Expanded(
                    child: Text(
                      'All promotion plans require Admin approval before going live.',
                      softWrap: true,
                      style: GoogleFonts.poppins(
                          fontSize: 10.sp, color: const Color(0xFF5B6B7C)),
                    ),
                  ),
                ],
              ),
            ),
              ],
            ),
            secondChild: const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CLEAN BOTTOM CONTINUE BAR (NO CREDITS TEXT, NO "...", COMPACT GAP)
  // ---------------------------------------------------------------------------
  Widget _buildBottomContinueBar({
    required String title,
    required Color buttonColor,
    required bool isSubmitting,
    required VoidCallback? onPressed,
  }) {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE3E8ED))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 48.h,
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonColor,
              disabledBackgroundColor: buttonColor.withValues(alpha: 0.6),
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r)),
              elevation: 0,
            ),
            child: isSubmitting
                ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                  color: Colors.white, strokeWidth: 2.5),
            )
                : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    color: Colors.white, size: 17.sp),
                SizedBox(width: 8.w),
                Flexible(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: GoogleFonts.poppins(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Icon(Icons.arrow_forward_rounded,
                    color: Colors.white, size: 17.sp),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: PROFILE BOOST TAB
  // ===========================================================================
  Widget _buildProfileBoostTab() {
    return Obx(() {
      final plans = _getEffectiveProfilePlans();
      if (_controller.profilePlansLoading.value) {
        return const Scaffold(
          backgroundColor: PartnerColors.canvas,
          body: Center(
            child: CircularProgressIndicator(color: _teal),
          ),
        );
      }
      if (plans.isEmpty) {
        return Scaffold(
          backgroundColor: PartnerColors.canvas,
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.stars_outlined,
                      size: 54.w, color: Colors.grey.shade400),
                  SizedBox(height: 12.h),
                  Text('No Profile Plans Available',
                      style: GoogleFonts.poppins(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy)),
                  SizedBox(height: 6.h),
                  Text(
                      'No active partner profile boost plans were found from the server.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                          fontSize: 12.sp, color: Colors.grey.shade600)),
                  SizedBox(height: 16.h),
                  ElevatedButton(
                    onPressed: () => _controller.loadProfilePlans(),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _teal, foregroundColor: Colors.white),
                    child: const Text('Refresh Plans'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      final selectedPlan =
      plans[_selectedProfilePlanIndex.clamp(0, plans.length - 1)];
      final partner = _controller.partnerProfile.value;
      final partnerName = _controller.partnerName.value.isNotEmpty
          ? _controller.partnerName.value
          : (partner?.name.isNotEmpty == true
          ? partner!.name
          : 'Partner Profile');
      final partnerPhone = _controller.partnerPhone.value.isNotEmpty
          ? _controller.partnerPhone.value
          : (partner?.phone.isNotEmpty == true
          ? partner!.phone
          : 'Verified Real Estate Advisor');
      final formattedId = _controller.partnerDisplayId.value.isNotEmpty
          ? _controller.partnerDisplayId.value
          : (partner?.partnerCode.isNotEmpty == true ? partner!.partnerCode : '—');
      final profilePic = _controller.partnerProfilePic.value;
      final activePromotion = _controller.myPromotions.firstWhereOrNull(
            (p) =>
        (p.targetType == 'PARTNER' || p.propertyId.isEmpty) &&
            (p.isActive || p.isPending),
      );

      return Scaffold(
        backgroundColor: PartnerColors.canvas,
        body: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              _controller.loadProfilePlans(),
              _controller.loadCredits(),
              _controller.loadMyPromotions(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0B1B2E), Color(0xFF0A5C4A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18.r),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0B1B2E).withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26.r,
                        backgroundColor: Colors.white24,
                        backgroundImage: profilePic.isNotEmpty
                            ? CachedNetworkImageProvider(profilePic)
                            : null,
                        child: profilePic.isEmpty
                            ? Text(
                          partnerName.isNotEmpty
                              ? partnerName[0].toUpperCase()
                              : 'P',
                          style: GoogleFonts.poppins(
                            fontSize: 22.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        )
                            : null,
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6.w,
                              runSpacing: 4.h,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  partnerName,
                                  softWrap: true,
                                  style: GoogleFonts.poppins(
                                    fontSize: 15.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 6.w, vertical: 2.h),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD9961F),
                                    borderRadius: BorderRadius.circular(6.r),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.verified_rounded,
                                          size: 10, color: Colors.white),
                                      SizedBox(width: 2.w),
                                      Text('TOP PARTNER',
                                          style: GoogleFonts.poppins(
                                              fontSize: 8.5.sp,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              '$formattedId • $partnerPhone',
                              softWrap: true,
                              style: GoogleFonts.poppins(
                                  fontSize: 11.sp, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (activePromotion != null) ...[
                  SizedBox(height: 10.h),
                  Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: activePromotion.isActive
                          ? const Color(0xFFE6F5EE)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: activePromotion.isActive
                            ? const Color(0xFF12805C).withValues(alpha: 0.3)
                            : const Color(0xFFF59E0B).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          activePromotion.isActive
                              ? Icons.check_circle_rounded
                              : Icons.hourglass_top_rounded,
                          color: activePromotion.isActive
                              ? const Color(0xFF12805C)
                              : const Color(0xFFD97706),
                          size: 18.sp,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activePromotion.isActive
                                    ? 'Active Boost: ${activePromotion.promotionType.replaceAll('_', ' ')}'
                                    : 'Profile Boost: ${activePromotion.promotionType.replaceAll('_', ' ')} (In Review)',
                                softWrap: true,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5.sp,
                                  fontWeight: FontWeight.bold,
                                  color: activePromotion.isActive
                                      ? const Color(0xFF0F5132)
                                      : const Color(0xFF92400E),
                                ),
                              ),
                              Text(
                                activePromotion.isActive
                                    ? 'Your partner profile is currently featured & receiving priority.'
                                    : 'Submitted to Admin. Your Top Partner badge will go live upon approval.',
                                softWrap: true,
                                style: GoogleFonts.poppins(
                                  fontSize: 10.sp,
                                  color: const Color(0xFF5B6B7C),
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => _tabController.animateTo(3),
                          style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(40, 24)),
                          child: Text(
                            'View',
                            style: GoogleFonts.poppins(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                color: _teal),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: 10.h),
                _buildWalletBalanceCard(),
                SizedBox(height: 14.h),
                Text(
                  'Choose a Profile Promotion Plan',
                  style: GoogleFonts.poppins(
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.bold,
                      color: _navy),
                ),
                SizedBox(height: 10.h),
                ...List.generate(
                  plans.length,
                      (i) => _buildPlanCard(
                    plans[i],
                    isSelected: _selectedProfilePlanIndex == i,
                    onTap: () =>
                        setState(() => _selectedProfilePlanIndex = i),
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomContinueBar(
          title: 'Continue with ${selectedPlan.title}',
          buttonColor: selectedPlan.accentColor,
          isSubmitting: _isSubmitting,
          onPressed: _isSubmitting ? null : _handleProfileBoostSubmit,
        ),
      );
    });
  }

  // ===========================================================================
  // TAB 3: SELLER REQUESTS TAB
  // ===========================================================================
  Widget _buildSellerRequestsTab() {
    return Obx(() {
      final list = _controller.incomingSellerRequests;
      if (_controller.sellerRequestsLoading.value && list.isEmpty) {
        return AppSkeleton.propertyList(count: 3, cardHeight: 110.h);
      }
      if (list.isEmpty) {
        return RefreshIndicator(
          color: _teal,
          onRefresh: () => _controller.loadIncomingSellerRequests(),
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.inbox_outlined,
                            size: 48.sp, color: const Color(0xFF8493A3)),
                        SizedBox(height: 12.h),
                        Text('No Seller Requests Yet',
                            style: GoogleFonts.poppins(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.bold,
                                color: _navy)),
                        SizedBox(height: 6.h),
                        Text(
                            'When property sellers request promotion assistance, they will appear here.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                                fontSize: 12.sp, color: const Color(0xFF5B6B7C))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
      return RefreshIndicator(
        color: _teal,
        onRefresh: () => _controller.loadIncomingSellerRequests(),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(16.w),
          itemCount: list.length,
          separatorBuilder: (_, __) => SizedBox(height: 12.h),
          itemBuilder: (_, idx) => _buildSellerRequestCard(list[idx]),
        ),
      );
    });
  }

  Future<void> _fetchMissingPropertyImage(String propertyId) async {
    if (propertyId.isEmpty ||
        _fetchedSellerReqImages.containsKey(propertyId) ||
        !_fetchingSellerReqIds.add(propertyId)) {
      return;
    }
    try {
      final res = await ApiService.instance.get('/v1/properties/$propertyId');
      final data = res.data;
      if (data is Map) {
        final obj = data['data'] is Map
            ? (data['data']['property'] is Map ? data['data']['property'] : data['data'])
            : (data['property'] is Map ? data['property'] : data);
        if (obj is Map) {
          final parsed = PartnerProperty(Map<String, dynamic>.from(obj));
          final url = (parsed.imageUrl ?? '').isNotEmpty
              ? parsed.imageUrl!
              : (parsed.images.isNotEmpty ? parsed.images.first : '');
          if (url.isNotEmpty && mounted) {
            setState(() => _fetchedSellerReqImages[propertyId] = url);
            return;
          }
        }
      }
      if (mounted) _fetchedSellerReqImages[propertyId] = '';
    } catch (_) {
      _fetchedSellerReqImages[propertyId] = '';
    } finally {
      _fetchingSellerReqIds.remove(propertyId);
    }
  }

  Widget _buildSellerRequestCard(SellerBoostRequestModel req) {
    final hasPhone = req.sellerPhone.trim().isNotEmpty;
    final cleanPhone = req.sellerPhone.replaceAll(RegExp(r'[^0-9+]'), '');

    final candidateIds = <String>{
      if (req.propertyId.isNotEmpty) req.propertyId,
      if (req.raw['propertyMongoId'] != null) req.raw['propertyMongoId'].toString(),
      if (req.raw['propertyCode'] != null) req.raw['propertyCode'].toString(),
    };
    final reqTitleLower = req.propertyTitle.trim().toLowerCase();
    final allProps = [..._controller.properties, ..._controller.teamProperties];

    final matchedProp = allProps.firstWhereOrNull((p) =>
        candidateIds.contains(p.id) ||
        (p.raw['_id'] != null && candidateIds.contains(p.raw['_id'].toString())) ||
        (p.raw['propertyId'] != null &&
            candidateIds.contains(p.raw['propertyId'].toString())) ||
        (p.raw['propertyCode'] != null &&
            candidateIds.contains(p.raw['propertyCode'].toString())) ||
        (reqTitleLower.isNotEmpty &&
            reqTitleLower != 'property' &&
            p.title.trim().toLowerCase() == reqTitleLower));

    final propTitle =
    (req.propertyTitle.isNotEmpty && req.propertyTitle != 'Property')
        ? req.propertyTitle
        : (matchedProp?.title.isNotEmpty == true
        ? matchedProp!.title
        : 'Boost Request Property');

    String propImage = req.propertyImage.isNotEmpty
        ? req.propertyImage
        : ((matchedProp != null &&
        matchedProp.imageUrl != null &&
        matchedProp.imageUrl!.isNotEmpty)
        ? matchedProp.imageUrl!
        : (matchedProp?.images.isNotEmpty == true
        ? matchedProp!.images.first
        : ''));

    if (propImage.isEmpty && req.propertyId.isNotEmpty) {
      final cached = _fetchedSellerReqImages[req.propertyId];
      if (cached != null && cached.isNotEmpty) {
        propImage = cached;
      } else if (cached == null) {
        _fetchMissingPropertyImage(req.propertyId);
      }
    }

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE3E8ED)),
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10.r),
                child: SizedBox(
                  width: 58.w,
                  height: 58.w,
                  child: ImageCase(
                    url: propImage,
                    width: 58.w,
                    height: 58.w,
                    fit: BoxFit.cover,
                    fallbackIcon: Icons.apartment_rounded,
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            propTitle,
                            softWrap: true,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 7.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F3EF),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(
                            req.promotionType.replaceAll('_', ' '),
                            style: GoogleFonts.poppins(
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w700,
                              color: _teal,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (req.propertyLocation.isNotEmpty) ...[
                      SizedBox(height: 2.h),
                      Text(
                        req.propertyLocation,
                        softWrap: true,
                        style: GoogleFonts.poppins(
                            fontSize: 11.sp, color: const Color(0xFF5B6B7C)),
                      ),
                    ],
                    if (req.propertyPrice.isNotEmpty) ...[
                      SizedBox(height: 2.h),
                      Text(
                        req.propertyPrice,
                        style: GoogleFonts.poppins(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            color: _teal),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: const Color(0xFFEEF2F6)),
            ),
            child: Row(
              children: [
                Icon(Icons.person_pin_circle_outlined,
                    size: 14.sp, color: const Color(0xFF64748B)),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    'Seller: ${req.sellerName}${hasPhone ? ' ($cleanPhone)' : ''}',
                    softWrap: true,
                    style: GoogleFonts.poppins(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF334155)),
                  ),
                ),
                if (hasPhone) ...[
                  InkWell(
                    onTap: () {
                      final uri = Uri.parse('tel:$cleanPhone');
                      launchUrl(uri, mode: LaunchMode.externalApplication);
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4.w),
                      child: Icon(Icons.call, size: 15.sp, color: _teal),
                    ),
                  ),
                  SizedBox(width: 6.w),
                  InkWell(
                    onTap: () {
                      final uri = Uri.parse(
                          'https://wa.me/$cleanPhone?text=${Uri.encodeComponent('Hi ${req.sellerName}, I received your boost request for ${req.propertyTitle}.')}');
                      launchUrl(uri, mode: LaunchMode.externalApplication);
                    },
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4.w),
                      child: Icon(Icons.chat_bubble_outline_rounded,
                          size: 15.sp, color: const Color(0xFF25D366)),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (req.message.isNotEmpty) ...[
            SizedBox(height: 8.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Text(
                '"${req.message}"',
                softWrap: true,
                style: GoogleFonts.poppins(
                    fontSize: 11.sp,
                    fontStyle: FontStyle.italic,
                    color: const Color(0xFF92400E)),
              ),
            ),
          ],
          SizedBox(height: 10.h),
          Obx(() {
            final requiredCredits = _controller.getRequiredCreditsForPromotionType(req.promotionType);
            final availableCredits = _controller.creditBalance.value;
            final hasInsufficientCredits = requiredCredits != null && availableCredits < requiredCredits;
            if (req.isPending && requiredCredits != null) {
              return Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: hasInsufficientCredits
                        ? const Color(0xFFFEF3C7)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: hasInsufficientCredits
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        hasInsufficientCredits
                            ? Icons.warning_amber_rounded
                            : Icons.account_balance_wallet_outlined,
                        size: 14.sp,
                        color: hasInsufficientCredits
                            ? const Color(0xFFB45309)
                            : const Color(0xFF475569),
                      ),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Text(
                          hasInsufficientCredits
                              ? 'Requires $requiredCredits credits • Available: $availableCredits'
                              : 'Cost: $requiredCredits credits • Available: $availableCredits',
                          style: GoogleFonts.poppins(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            color: hasInsufficientCredits
                                ? const Color(0xFF92400E)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          }),
          Obx(() {
            final isProcessing = _controller.processingSellerRequestIds.contains(req.id);
            if (!req.isPending) {
              final isApproved = req.isApproved;
              final statusLabel = req.status.toLowerCase().contains('active')
                  ? 'Campaign Active'
                  : (isApproved
                      ? 'Approved by you • Admin Review Pending'
                      : req.status.replaceAll('_', ' '));
              return Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: isApproved
                      ? const Color(0xFFE8F3EF)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: isApproved
                        ? const Color(0xFF99D6C3)
                        : const Color(0xFFFCA5A5),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isApproved
                          ? Icons.check_circle_outline_rounded
                          : Icons.info_outline_rounded,
                      size: 16.sp,
                      color: isApproved ? _teal : const Color(0xFFC73A3A),
                    ),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        statusLabel,
                        style: GoogleFonts.poppins(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: isApproved ? _teal : const Color(0xFFC73A3A),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return Row(
              children: [
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: isProcessing
                        ? null
                        : () async {
                            final reasonCtrl = TextEditingController();
                            final confirm = await Get.dialog<bool>(
                              AlertDialog(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16.r)),
                                title: Text('Decline Request?',
                                    style: GoogleFonts.poppins(
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.bold,
                                        color: _navy)),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        'Are you sure you want to decline the boost request for "$propTitle"?',
                                        style: GoogleFonts.poppins(
                                            fontSize: 12.sp,
                                            color: const Color(0xFF5B6B7C))),
                                    SizedBox(height: 12.h),
                                    TextField(
                                      controller: reasonCtrl,
                                      maxLines: 2,
                                      style: GoogleFonts.poppins(fontSize: 12.sp),
                                      decoration: InputDecoration(
                                        hintText: 'Reason (optional)',
                                        hintStyle: GoogleFonts.poppins(
                                            fontSize: 11.5.sp,
                                            color: const Color(0xFF94A3B8)),
                                        contentPadding: EdgeInsets.symmetric(
                                            horizontal: 10.w, vertical: 8.h),
                                        border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(8.r)),
                                      ),
                                    ),
                                  ],
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Get.back(result: false),
                                    child: Text('Cancel',
                                        style: GoogleFonts.poppins(
                                            fontSize: 12.sp, color: _navy)),
                                  ),
                                  ElevatedButton(
                                    onPressed: () => Get.back(result: true),
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFC73A3A),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8.r))),
                                    child: Text('Decline',
                                        style: GoogleFonts.poppins(
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white)),
                                  ),
                                ],
                              ),
                            );
                            final customReason = reasonCtrl.text.trim();
                            reasonCtrl.dispose();
                            if (confirm == true) {
                              await _controller.rejectSellerRequest(
                                req.id,
                                reason: customReason.isNotEmpty
                                    ? customReason
                                    : 'Declined by Partner',
                              );
                            }
                          },
                    icon: const Icon(Icons.close_rounded,
                        size: 15, color: Color(0xFFC73A3A)),
                    label: Text('Decline',
                        style: GoogleFonts.poppins(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFC73A3A))),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r)),
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: isProcessing
                        ? null
                        : () async {
                            if (req.id.startsWith('req_')) {
                              try {
                                await _controller.directBoostProperty(
                                  propertyId: req.propertyId,
                                  promotionType: req.promotionType,
                                );
                                AppToast.showSuccess(
                                    'Seller boost approved and campaign started!');
                              } catch (e) {
                                AppToast.showError(e.toString());
                              }
                            } else {
                              await _controller.approveSellerRequest(req.id);
                            }
                          },
                    icon: isProcessing
                        ? SizedBox(
                            width: 14.w,
                            height: 14.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.rocket_launch_rounded,
                            size: 16, color: Colors.white),
                    label: Text(
                        isProcessing ? 'Processing...' : 'Accept & Boost',
                        style: GoogleFonts.poppins(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _teal,
                      elevation: 0,
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r)),
                    ),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 4: MY CAMPAIGNS TAB
  // ===========================================================================
  Widget _buildMyCampaignsTab() {
    return Obx(() {
      final list = _controller.myPromotions.toList()
        ..sort((a, b) {
          int rank(PartnerPromotionItem p) {
            if (p.isActive) return 0;
            if (!p.isExpired && !p.isRejected) return 1; // pending
            if (p.isExpired) return 2;
            return 3; // rejected
          }
          return rank(a).compareTo(rank(b));
        });
      if (_controller.myPromotionsLoading.value && list.isEmpty) {
        return AppSkeleton.propertyList(count: 3, cardHeight: 125.h);
      }
      if (list.isEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.campaign_outlined,
                    size: 48.sp, color: const Color(0xFF8493A3)),
                SizedBox(height: 12.h),
                Text('No Campaigns Yet',
                    style: GoogleFonts.poppins(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy)),
                SizedBox(height: 6.h),
                Text(
                    'Boost your properties to track your campaign performances here.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                        fontSize: 12.sp, color: const Color(0xFF5B6B7C))),
              ],
            ),
          ),
        );
      }
      return ListView.separated(
        padding: EdgeInsets.fromLTRB(
          16.w,
          16.h,
          16.w,
          MediaQuery.of(context).padding.bottom + 20.h,
        ),
        itemCount: list.length,
        separatorBuilder: (_, __) => SizedBox(height: 12.h),
        itemBuilder: (_, idx) => _buildCampaignCard(list[idx]),
      );
    });
  }

  Widget _buildCampaignCard(PartnerPromotionItem item) {
    Color statusBg = const Color(0xFFFEF3C7);
    Color statusColor = const Color(0xFFB45309);
    String statusLabel = 'PENDING ADMIN APPROVAL';
    IconData statusIcon = Icons.hourglass_top_rounded;

    if (item.isActive) {
      statusBg = const Color(0xFFD3EEDF);
      statusColor = const Color(0xFF047857);
      statusLabel = 'ACTIVE';
      statusIcon = Icons.check_circle_rounded;
    } else if (item.isRejected) {
      statusBg = const Color(0xFFFEE2E2);
      statusColor = const Color(0xFFB91C1C);
      statusLabel = 'REJECTED';
      statusIcon = Icons.cancel_outlined;
    } else if (item.isExpired) {
      statusBg = const Color(0xFFF1F5F9);
      statusColor = const Color(0xFF64748B);
      statusLabel = 'EXPIRED';
      statusIcon = Icons.schedule_rounded;
    }

    final expiry = item.expiryDateTime;

    final isProfileBoost = item.isPartnerPromotion ||
        item.targetType.toUpperCase() == 'PARTNER' ||
        item.targetType.toUpperCase() == 'PROFILE' ||
        item.promotionType.toUpperCase().contains('PARTNER') ||
        item.promotionType.toUpperCase().contains('TOP_PARTNER');

    if (isProfileBoost) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(color: const Color(0xFFD1FAE5), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A5C4A).withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0A5C4A), Color(0xFF147A64)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26.r,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    backgroundImage: _controller
                        .partnerProfilePic.value.isNotEmpty &&
                        _controller.partnerProfilePic.value
                            .startsWith('http')
                        ? CachedNetworkImageProvider(_controller.partnerProfilePic.value)
                        : null,
                    child: _controller.partnerProfilePic.value.isEmpty
                        ? Text(
                      _controller.partnerName.value.isNotEmpty
                          ? _controller.partnerName.value[0].toUpperCase()
                          : 'P',
                      style: GoogleFonts.poppins(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    )
                        : null,
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 7.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.workspace_premium_rounded,
                                  size: 11.sp, color: const Color(0xFFB45309)),
                              SizedBox(width: 3.w),
                              Text(
                                'PROFILE BOOST CAMPAIGN',
                                style: GoogleFonts.poppins(
                                  fontSize: 8.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFB45309),
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          _controller.partnerName.value.isNotEmpty
                              ? _controller.partnerName.value
                              : 'Verified Partner Profile',
                          style: GoogleFonts.poppins(
                            fontSize: 14.5.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                          softWrap: true,
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          'ID: ${_controller.partnerDisplayId.value.isNotEmpty ? _controller.partnerDisplayId.value : (_controller.partnerProfile.value?.partnerCode.isNotEmpty == true ? _controller.partnerProfile.value!.partnerCode : "—")} • Verified Partner',
                          style: GoogleFonts.poppins(
                            fontSize: 10.5.sp,
                            color: Colors.white.withValues(alpha: 0.85),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(6.r)),
                    child: Text(
                      statusLabel,
                      style: GoogleFonts.poppins(
                          fontSize: 8.5.sp,
                          fontWeight: FontWeight.bold,
                          color: statusColor),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 11.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(Icons.verified_user_rounded,
                                  size: 15.sp, color: _teal),
                              SizedBox(width: 4.w),
                              Expanded(
                                child: Text(
                                  item.displayTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5.sp,
                                    fontWeight: FontWeight.w600,
                                    color: _navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 7.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6.r),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.bolt_rounded,
                                  size: 13.sp, color: const Color(0xFFD97706)),
                              SizedBox(width: 2.w),
                              Text(
                                '${item.credits} Credits',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                    decoration: BoxDecoration(
                      color: item.isActive
                          ? const Color(0xFFECFDF5)
                          : item.isRejected
                          ? const Color(0xFFFEF2F2)
                          : item.isExpired
                          ? const Color(0xFFF1F5F9)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(
                        color: item.isActive
                            ? const Color(0xFFA7F3D0)
                            : item.isRejected
                            ? const Color(0xFFFECACA)
                            : item.isExpired
                            ? const Color(0xFFCBD5E1)
                            : const Color(0xFFFDE68A),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item.isActive
                              ? Icons.timer_outlined
                              : item.isRejected
                              ? Icons.cancel_outlined
                              : item.isExpired
                              ? Icons.history_rounded
                              : Icons.hourglass_top_rounded,
                          size: 14.sp,
                          color: item.isActive
                              ? const Color(0xFF047857)
                              : item.isRejected
                              ? const Color(0xFFB91C1C)
                              : item.isExpired
                              ? const Color(0xFF475569)
                              : const Color(0xFFB45309),
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: Text(
                            item.isActive
                                ? 'Remaining: ${item.remainingTimeLabel}${expiry != null ? ' (Till ${DateFormat('d MMM yyyy').format(expiry)})' : ''}'
                                : item.isRejected
                                ? (item.rejectionReason.isNotEmpty
                                ? 'Rejected: ${item.rejectionReason} (Credits Refunded)'
                                : 'Campaign Rejected • Credits Refunded')
                                : item.isExpired
                                ? (expiry != null
                                ? 'Expired on ${DateFormat('d MMM yyyy').format(expiry)}'
                                : 'Campaign Expired')
                                : 'Status: ${item.remainingTimeLabel}',
                            softWrap: true,
                            style: GoogleFonts.poppins(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w600,
                              color: item.isActive
                                  ? const Color(0xFF047857)
                                  : item.isRejected
                                  ? const Color(0xFFB91C1C)
                                  : item.isExpired
                                  ? const Color(0xFF475569)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.isExpired) ...[
                    SizedBox(height: 10.h),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _tabController.animateTo(1),
                        icon: Icon(Icons.refresh_rounded, size: 16.sp),
                        label: Text(
                          'Renew Profile Boost',
                          style: GoogleFonts.poppins(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _teal,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    final matchedProp = _controller.properties.firstWhereOrNull((p) =>
    p.id == item.propertyId ||
        (p.raw['propertyCode'] != null &&
            p.raw['propertyCode'].toString() == item.propertyId) ||
        (p.raw['_id'] != null && p.raw['_id'].toString() == item.propertyId) ||
        (p.raw['propertyId'] != null &&
            p.raw['propertyId'].toString() == item.propertyId) ||
        (item.propertyTitle.isNotEmpty &&
            p.title.toLowerCase().trim() ==
                item.propertyTitle.toLowerCase().trim()));

    final propTitle = item.propertyTitle.isNotEmpty &&
        item.propertyTitle != 'Boosted Property'
        ? item.propertyTitle
        : (matchedProp?.title.isNotEmpty == true
        ? matchedProp!.title
        : 'Boosted Property');

    final propImage = item.propertyImage.isNotEmpty
        ? item.propertyImage
        : ((matchedProp != null &&
        matchedProp.imageUrl != null &&
        matchedProp.imageUrl!.isNotEmpty)
        ? matchedProp.imageUrl!
        : (matchedProp?.images.isNotEmpty == true
        ? matchedProp!.images.first
        : ''));
    final propLocation = item.propertyLocation.isNotEmpty
        ? item.propertyLocation
        : (matchedProp?.address.isNotEmpty == true
        ? matchedProp!.address
        : (matchedProp?.city.isNotEmpty == true
        ? matchedProp!.city
        : 'Location on request'));
    final propPrice = item.propertyPrice.isNotEmpty
        ? item.propertyPrice
        : (matchedProp?.priceLabel ?? '');
    final propType = (matchedProp?.propertyType.isNotEmpty == true)
        ? matchedProp!.propertyType
        : (item.propertyType.isNotEmpty ? item.propertyType : 'Residential');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ImageCase(
                url: propImage,
                width: double.infinity,
                height: 155.h,
                fit: BoxFit.cover,
                fallbackIcon: Icons.apartment_rounded,
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.35),
                          Colors.transparent,
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.55),
                        ],
                        stops: const [0, 0.3, 0.65, 1],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10.h,
                left: 10.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 12.sp, color: statusColor),
                      SizedBox(width: 4.w),
                      Text(
                        statusLabel,
                        style: GoogleFonts.poppins(
                          fontSize: 9.sp,
                          fontWeight: FontWeight.w800,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 10.h,
                right: 10.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: _teal,
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt_rounded, size: 12.sp, color: Colors.white),
                      SizedBox(width: 3.w),
                      Text(
                        item.displayTitle,
                        style: GoogleFonts.poppins(
                          fontSize: 9.5.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (propPrice.isNotEmpty)
                Positioned(
                  left: 12.w,
                  bottom: 10.h,
                  child: Text(
                    propPrice,
                    style: GoogleFonts.poppins(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.3,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.6),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              if (propType.isNotEmpty)
                Positioned(
                  right: 12.w,
                  bottom: 10.h,
                  child: Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(6.r),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 0.6),
                    ),
                    child: Text(
                      propType.toUpperCase(),
                      style: GoogleFonts.poppins(
                        fontSize: 8.5.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: EdgeInsets.all(14.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  propTitle,
                  softWrap: true,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w700,
                    color: _navy,
                    height: 1.25,
                  ),
                ),
                SizedBox(height: 5.h),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        size: 14.sp, color: const Color(0xFF64748B)),
                    SizedBox(width: 3.w),
                    Expanded(
                      child: Text(
                        propLocation,
                        softWrap: true,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5.sp,
                          color: const Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                Container(
                  padding:
                  EdgeInsets.symmetric(horizontal: 11.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.stars_rounded, size: 15.sp, color: _teal),
                          SizedBox(width: 4.w),
                          Text(
                            item.displayTitle,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w600,
                              color: _navy,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 7.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded,
                                size: 13.sp, color: const Color(0xFFD97706)),
                            SizedBox(width: 2.w),
                            Text(
                              '${item.credits} Credits',
                              style: GoogleFonts.poppins(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 8.h),
                Container(
                  padding:
                  EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                  decoration: BoxDecoration(
                    color: item.isActive
                        ? const Color(0xFFECFDF5)
                        : item.isRejected
                        ? const Color(0xFFFEF2F2)
                        : item.isExpired
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: item.isActive
                          ? const Color(0xFFA7F3D0)
                          : item.isRejected
                          ? const Color(0xFFFECACA)
                          : item.isExpired
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFFFDE68A),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.isActive
                            ? Icons.timer_outlined
                            : item.isRejected
                            ? Icons.cancel_outlined
                            : item.isExpired
                            ? Icons.history_rounded
                            : Icons.hourglass_top_rounded,
                        size: 14.sp,
                        color: item.isActive
                            ? const Color(0xFF047857)
                            : item.isRejected
                            ? const Color(0xFFB91C1C)
                            : item.isExpired
                            ? const Color(0xFF475569)
                            : const Color(0xFFB45309),
                      ),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Text(
                          item.isActive
                              ? 'Remaining: ${item.remainingTimeLabel}${expiry != null ? ' (Till ${DateFormat('d MMM yyyy').format(expiry)})' : ''}'
                              : item.isRejected
                              ? (item.rejectionReason.isNotEmpty
                              ? 'Rejected: ${item.rejectionReason} (Credits Refunded)'
                              : 'Campaign Rejected • Credits Refunded')
                              : item.isExpired
                              ? (expiry != null
                              ? 'Expired on ${DateFormat('d MMM yyyy').format(expiry)}'
                              : 'Campaign Expired')
                              : 'Status: ${item.remainingTimeLabel}',
                          softWrap: true,
                          style: GoogleFonts.poppins(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            color: item.isActive
                                ? const Color(0xFF047857)
                                : item.isRejected
                                ? const Color(0xFFB91C1C)
                                : item.isExpired
                                ? const Color(0xFF475569)
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.isExpired) ...[
                  SizedBox(height: 10.h),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        if (matchedProp != null) {
                          setState(() => _selectedProperty = matchedProp);
                        }
                        _tabController.animateTo(0);
                      },
                      icon: Icon(Icons.refresh_rounded, size: 16.sp),
                      label: Text(
                        'Renew Boost',
                        style: GoogleFonts.poppins(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _teal,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showPropertyPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Select Property to Boost',
                style: GoogleFonts.poppins(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: _navy)),
            SizedBox(height: 12.h),
            Expanded(
              child: ListView.separated(
                itemCount: _controller.properties.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  final prop = _controller.properties[idx];
                  return ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8.r),
                      child: SizedBox(
                        width: 45.w,
                        height: 45.w,
                        child: prop.imageUrl != null &&
                            prop.imageUrl!.isNotEmpty
                            ? ImageCase(
                                url: prop.imageUrl,
                                width: 45.w,
                                height: 45.w,
                                fit: BoxFit.cover,
                                fallbackIcon: Icons.apartment_rounded,
                              )
                            : const Icon(Icons.apartment_rounded),
                      ),
                    ),
                    title: Text(prop.title,
                        softWrap: true,
                        style: GoogleFonts.poppins(
                            fontSize: 13.sp, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        prop.city.isNotEmpty ? prop.city : prop.priceLabel,
                        style: GoogleFonts.poppins(fontSize: 11.sp)),
                    onTap: () {
                      setState(() => _selectedProperty = prop);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}