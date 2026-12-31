import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/routes/app_transitions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/utils/shimmer.dart';
import '../../../features/partner/controllers/partner_home_controller.dart';
import '../../../features/partner/models/partner_models.dart';
import '../../buyer/presentation/widgets/service_stories_section.dart';
import 'agent_lead_screen.dart';
import 'agent_profile.dart';
import 'agent_property.dart';
import 'boost_property_screen.dart';
import 'partner_bottom_sheets.dart';
import 'partner_transaction_history_screen.dart';
import 'task_screen.dart';
import 'widgets/partner_ui.dart';

const Color _primaryTeal = Color(0xFF065F46);
const Color _deepNavy = Color(0xFF0C233B);
const Color _ink = Color(0xFF0C233B);
const Color _muted = Color(0xFF5B6B7C);
const Color _softGreen = Color(0xFFE8F3EF);
const Color _mintBorder = Color(0xFFD5EEE2);

TextStyle _t(double size, FontWeight w, Color c, {double? h, double? ls}) =>
    TextStyle(
      fontSize: size.sp,
      fontWeight: w,
      color: c,
      height: h,
      letterSpacing: ls,
    );

class PartnerDashboardScreen extends StatefulWidget {
  const PartnerDashboardScreen({super.key});

  @override
  State<PartnerDashboardScreen> createState() => _PartnerDashboardScreenState();
}

class _PartnerDashboardScreenState extends State<PartnerDashboardScreen> {
  int _currentIndex = 0;
  late final PartnerHomeController c;
  Worker? _tabWorker;

  final PageController _bannerController = PageController();
  int _bannerCurrentIndex = 0;
  Timer? _bannerTimer;
  final Set<int> _visitedTabs = {0};

  String _selectedWeekFilter = 'This Week';
  int? _selectedChartDayIndex;
  bool _isQuickAddOpen = false;

  @override
  void initState() {
    super.initState();
    c = ensurePartnerHomeController();
    final argTab = (Get.arguments is Map && Get.arguments['initialTab'] is int)
        ? Get.arguments['initialTab'] as int
        : null;
    final pendingTab = c.requestedTab.value ?? argTab;
    if (pendingTab != null && pendingTab >= 0 && pendingTab <= 4) {
      _currentIndex = pendingTab;
      _visitedTabs.add(pendingTab);
      c.requestedTab.value = null;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        c.loadCmsServices();
        if (pendingTab != null && pendingTab >= 0 && pendingTab <= 4) {
          c.loadTabOnDemand(pendingTab);
        }
      }
    });
    _startBannerAutoSlide();
    _tabWorker = ever(c.requestedTab, (int? index) {
      if (index == null || !mounted) return;
      if (index >= 0 && index <= 4) {
        setState(() {
          _currentIndex = index;
          _visitedTabs.add(index);
        });
      }
      c.requestedTab.value = null;
    });
  }

  void _startBannerAutoSlide() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_bannerController.hasClients) return;
      final count = c.dynamicBanners.isNotEmpty ? c.dynamicBanners.length : 3;
      final next = (_bannerCurrentIndex + 1) % count;
      _bannerController.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    _tabWorker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // 1. If user is on a sub-tab (Leads, Properties, Tasks, Profile), switch back to Home Tab 0
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
          return;
        }

        // 2. If user is on Home Tab 0, double back tap to exit app with toast message
        _handleDoubleBackToExit(context);
      },
      child: Scaffold(
        extendBody: false,
        backgroundColor: const Color(0xFFF6FAF8),
        body: Column(
          children: [
            _buildCurvedEmeraldAppBar(context),
            Expanded(child: _buildCurrentTabContent()),
          ],
        ),
        floatingActionButton: _buildWhatsAppFloatingButton(context),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  // ---------------------------------------------------------------
  // CURVED EMERALD WAVE APP BAR (Matches Seller & Buyer Portals)
  // ---------------------------------------------------------------
  Widget _buildCurvedEmeraldAppBar(BuildContext context) {
    return SellerWaveHeader(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 34.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  if (_currentIndex != 0) ...[
                    InkWell(
                      onTap: () => setState(() => _currentIndex = 0),
                      borderRadius: BorderRadius.circular(20.r),
                      child: Container(
                        padding: EdgeInsets.all(7.r),
                        margin: EdgeInsets.only(right: 10.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          size: 19.sp,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                  Obx(() {
                    final pic = c.partnerProfilePic.value;
                    final initials = c.partnerName.value.trim().isNotEmpty
                        ? c.partnerName.value.trim().substring(0, 1).toUpperCase()
                        : 'P';
                    ImageProvider? imageProvider;
                    if (pic.isNotEmpty) {
                      if (pic.startsWith('http')) {
                        imageProvider = CachedNetworkImageProvider(pic);
                      } else {
                        imageProvider = FileImage(File(pic));
                      }
                    }
                    return Container(
                      padding: EdgeInsets.all(2.w),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.8),
                      ),
                      child: Container(
                        width: 38.w,
                        height: 38.w,
                        decoration: BoxDecoration(
                          color: const Color(0xFF044A38),
                          shape: BoxShape.circle,
                          image: imageProvider != null
                              ? DecorationImage(
                            image: imageProvider,
                            fit: BoxFit.cover,
                          )
                              : null,
                        ),
                        child: imageProvider == null
                            ? Center(
                          child: Text(
                            initials,
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        )
                            : null,
                      ),
                    );
                  }),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Obx(
                              () => Text(
                            c.partnerName.value.isNotEmpty
                                ? c.partnerName.value
                                : 'DigiNiwas Partner',
                            softWrap: true,
                            style: _t(15, FontWeight.w800, Colors.white, ls: -0.2),
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Row(
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              size: 12.sp,
                              color: const Color(0xFF6EE7B7),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              'Partner Workspace',
                              style: _t(
                                10.5,
                                FontWeight.w500,
                                const Color(0xFFD1FAE5),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            Row(
              children: [
                GestureDetector(
                  onTap: () async {
                    await Get.toNamed(AppRoutes.partnerNotifications);
                    c.fetchNotifications(silent: true);
                  },
                  child: Obx(() {
                    final unread = c.unreadNotificationsCount.value;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 38.w,
                          height: 38.w,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(13.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.notifications_none_rounded,
                            size: 20.sp,
                            color: _ink,
                          ),
                        ),
                        if (unread > 0)
                          Positioned(
                            right: -3.w,
                            top: -3.h,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4.w,
                                vertical: 1.h,
                              ),
                              constraints: BoxConstraints(
                                minWidth: 16.w,
                                minHeight: 16.w,
                              ),
                              decoration: BoxDecoration(
                                color: PartnerColors.danger,
                                borderRadius: BorderRadius.circular(10.r),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                unread > 99 ? '99+' : '$unread',
                                style: TextStyle(
                                  fontSize: 8.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  }),
                ),
                SizedBox(width: 8.w),
                GestureDetector(
                  onTap: () => Get.toNamed(AppRoutes.partnerDigitalCard),
                  child: Container(
                    width: 38.w,
                    height: 38.w,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(13.r),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(
                      Icons.qr_code_2_rounded,
                      size: 20.sp,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentTabContent() {
    _visitedTabs.add(_currentIndex);
    return IndexedStack(
      index: _currentIndex,
      children: [
        _buildHomeTab(),
        _visitedTabs.contains(1) ? const AgentLeadsScreen() : const SizedBox.shrink(),
        _visitedTabs.contains(2) ? const AgentPropertiesScreen() : const SizedBox.shrink(),
        _visitedTabs.contains(3) ? const TaskScreen() : const SizedBox.shrink(),
        _visitedTabs.contains(4) ? const AgentProfileScreen() : const SizedBox.shrink(),
      ],
    );
  }

  Widget _buildHomeSkeleton() {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, AppLayout.tabShellBottom(context)),
      child: ShimmerGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(height: 130.h, width: double.infinity, borderRadius: 20.r),
            SizedBox(height: 14.h),
            ShimmerBox(height: 120.h, width: double.infinity, borderRadius: 20.r),
            SizedBox(height: 18.h),
            ShimmerBox(height: 16.h, width: 120.w, borderRadius: 4.r),
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(child: ShimmerBox(height: 64.h, borderRadius: 16.r)),
                SizedBox(width: 8.w),
                Expanded(child: ShimmerBox(height: 64.h, borderRadius: 16.r)),
                SizedBox(width: 8.w),
                Expanded(child: ShimmerBox(height: 64.h, borderRadius: 16.r)),
              ],
            ),
            SizedBox(height: 18.h),
            ShimmerBox(height: 180.h, width: double.infinity, borderRadius: 18.r),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeTab() {
    return Obx(() {
      if (c.isBootstrapping.value) {
        return _buildHomeSkeleton();
      }
      if (c.error.value != null && c.partnerId.value.isEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  c.error.value ?? 'Failed to load',
                  textAlign: TextAlign.center,
                  style: _t(13, FontWeight.w500, _muted),
                ),
                SizedBox(height: 12.h),
                ElevatedButton(
                  onPressed: c.refreshAll,
                  style: ElevatedButton.styleFrom(backgroundColor: _primaryTeal),
                  child: Text(
                    'Retry',
                    style: _t(13, FontWeight.w700, Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            c.refreshAll(),
            c.loadCmsServices(),
          ]);
        },
        color: _primaryTeal,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, AppLayout.tabShellBottom(context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. TOP SLIDING BANNER CAROUSEL
              StaggeredSlideEntrance(
                index: 0,
                child: _buildTopBannerCarousel(),
              ),

              // 2. DIGICREDITS BALANCE CARD
              StaggeredSlideEntrance(
                index: 1,
                child: _buildCreditBalanceCard(context),
              ),

              SizedBox(height: 18.h),

              // 3. TOP PRIORITY SCHEDULE (3 Multi-Color Animated Cards)
              StaggeredSlideEntrance(
                index: 2,
                child: _buildTopPriorityScheduleSection(),
              ),

              SizedBox(height: 20.h),

              // 4. PERFORMANCE ACTIVITY (4 Multi-Color Animated Cards)
              StaggeredSlideEntrance(
                index: 3,
                child: _buildPerformanceActivitySection(context),
              ),

              SizedBox(height: 20.h),

              // 5. WEEKLY PERFORMANCE DYNAMIC GRAPH
              StaggeredSlideEntrance(
                index: 4,
                child: _buildWeeklyPerformanceGraphSection(),
              ),

              SizedBox(height: 20.h),

              // 6. TODAY'S PRIORITY SCHEDULE TIMELINE
              StaggeredSlideEntrance(
                index: 5,
                child: _buildTodayPriorityScheduleSection(),
              ),

              SizedBox(height: 20.h),

              // 7. TRENDING PROPERTIES CAROUSEL
              _buildTrendingPropertiesSection(),

              SizedBox(height: 20.h),

              // SERVICE STORIES & PROMO OFFERS
              ServiceStoriesSection(
                servicesList: c.cmsServices,
                horizontalPadding: 0,
              ),

              SizedBox(height: 16.h),

              // SOCIAL MEDIA CONNECT CARD
              _buildFollowUsSection(),

            ],
          ),
        ),
      );
    });
  }

  // ---------------------------------------------------------------
  // 1. TOP BANNER CAROUSEL SLIDER (Auto-Sliding PageView)
  // ---------------------------------------------------------------
  Widget _buildTopBannerCarousel() {
    final defaultBanners = [
      (
        asset: 'assets/images/partner/home_banner_promote.png',
        fallbackAsset: 'assets/images/img_3.png',
        title: 'Promote Your Listed Property',
        subtitle:
            'Get more enquiries, views and site visits for your active listing.',
        buttonText: 'Promote Property',
        badgeIcon: Icons.workspace_premium_rounded,
        gradientColors: const [
          Color(0xFF044A38),
          Color(0xFF075E45),
          Color(0xFF0C7858),
        ],
        action: () {
          if (c.properties.isNotEmpty) {
            Get.to(() => BoostPropertyScreen(property: c.properties.first));
          } else {
            Get.toNamed(AppRoutes.boostProperty);
          }
        },
      ),
      (
        asset: 'assets/images/partner/home_banner_boost.png',
        fallbackAsset: 'assets/images/img_1.png',
        title: 'Boost Your Post',
        subtitle:
            'Increase reach and showcase your post to more genuine buyers.',
        buttonText: 'Boost Now',
        badgeIcon: Icons.campaign_rounded,
        gradientColors: const [
          Color(0xFF065F54),
          Color(0xFF0A7C6E),
          Color(0xFF149C8C),
        ],
        action: () {
          Get.toNamed(
            AppRoutes.boostProperty,
            arguments: {'initialTabIndex': 0},
          );
        },
      ),
      (
        asset: 'assets/images/partner/home_banner_top_partner.png',
        fallbackAsset: 'assets/images/img_2.png',
        title: 'Become a Top Performing Partner',
        subtitle:
            'Get higher visibility, more leads and premium support.',
        buttonText: 'Explore Benefits',
        badgeIcon: Icons.military_tech_rounded,
        gradientColors: const [
          Color(0xFF033E32),
          Color(0xFF065947),
          Color(0xFF0A765E),
        ],
        action: () {
          Get.to(() => const BoostPropertyScreen(initialTabIndex: 1));
        },
      ),
    ];

    return Column(
      children: [
        SizedBox(
          height: 172.h,
          child: PageView.builder(
            controller: _bannerController,
            itemCount: defaultBanners.length,
            onPageChanged: (i) => setState(() => _bannerCurrentIndex = i),
            itemBuilder: (context, index) {
              final item = defaultBanners[index % defaultBanners.length];
              return GestureDetector(
                onTap: item.action,
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: 2.w),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18.r),
                    boxShadow: [
                      BoxShadow(
                        color:
                            const Color(0xFF044A38).withValues(alpha: 0.12),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18.r),
                    child: Image.asset(
                      item.asset,
                      fit: BoxFit.fill,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (_, __, ___) => _buildCodeBannerCard(
                        title: item.title,
                        subtitle: item.subtitle,
                        buttonText: item.buttonText,
                        fallbackAsset: item.fallbackAsset,
                        badgeIcon: item.badgeIcon,
                        gradientColors: item.gradientColors,
                        onTap: item.action,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SizedBox(height: 9.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(defaultBanners.length, (i) {
            final isSel = _bannerCurrentIndex == i;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: EdgeInsets.symmetric(horizontal: 3.w),
              width: isSel ? 22.w : 6.w,
              height: 5.h,
              decoration: BoxDecoration(
                color: isSel ? _primaryTeal : const Color(0xFFC9D2DB),
                borderRadius: BorderRadius.circular(3.r),
              ),
            );
          }),
        ),
        SizedBox(height: 14.h),
      ],
    );
  }

  Widget _buildCodeBannerCard({
    required String title,
    required String subtitle,
    required String buttonText,
    required String fallbackAsset,
    required IconData badgeIcon,
    required List<Color> gradientColors,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18.r),
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: gradientColors,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -10.w,
              top: 0,
              bottom: 0,
              width: 170.w,
              child: Opacity(
                opacity: 0.9,
                child: Image.asset(
                  fallbackAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.55, 1.0],
                    colors: [
                      gradientColors.first,
                      gradientColors.first.withValues(alpha: 0.85),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(5.r),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          badgeIcon,
                          color: const Color(0xFFFBBF24),
                          size: 16.sp,
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        'DigiNiwas Partner',
                        style:
                            _t(10.5, FontWeight.w600, const Color(0xFF6EE7B7)),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        style: _t(15, FontWeight.w800, Colors.white, h: 1.15),
                      ),
                      SizedBox(height: 3.h),
                      Text(
                        subtitle,
                        softWrap: true,
                        style: _t(
                          10.5,
                          FontWeight.w400,
                          Colors.white.withValues(alpha: 0.88),
                          h: 1.25,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          buttonText,
                          style: _t(11, FontWeight.w700, gradientColors.first),
                        ),
                        SizedBox(width: 4.w),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 14.sp,
                          color: gradientColors.first,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // 2. DIGICREDITS BALANCE CARD
  // ---------------------------------------------------------------
  Widget _buildCreditBalanceCard(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF044A38), Color(0xFF065F46), Color(0xFF0D7A5B)],
        ),
        borderRadius: BorderRadius.circular(22.r),
        boxShadow: [
          BoxShadow(
            color: _primaryTeal.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22.r),
        child: Stack(
          children: [
            Positioned(
              right: -40.w,
              top: -50.h,
              child: Container(
                width: 160.w,
                height: 160.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 26.w,
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(18.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28.w,
                            height: 28.w,
                            decoration: BoxDecoration(
                              color: PartnerColors.gold.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(9.r),
                              border: Border.all(
                                color: PartnerColors.gold.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 15.sp,
                              color: const Color(0xFFE9C46A),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Text(
                            'DigiCredits Balance',
                            style: _t(12, FontWeight.w600, Colors.white70),
                          ),
                        ],
                      ),
                      GestureDetector(
                        onTap: () => Get.toNamed(AppRoutes.creditGuidelines),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 9.w,
                            vertical: 5.h,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.20),
                            ),
                          ),
                          child: Row(
                            children: [
                              Obx(
                                () => Text(
                                  c.creditRateLabel,
                                  style: _t(10, FontWeight.w700, Colors.white),
                                ),
                              ),
                              SizedBox(width: 4.w),
                              Icon(
                                Icons.info_outline_rounded,
                                size: 11.sp,
                                color: Colors.white70,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Obx(
                            () => Text(
                          _fmt(c.creditBalance.value),
                          style: _t(
                            32,
                            FontWeight.w800,
                            Colors.white,
                            ls: -0.8,
                            h: 1.0,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Padding(
                        padding: EdgeInsets.only(bottom: 4.h),
                        child: Text(
                          'Credits',
                          style: _t(13.5, FontWeight.w600, Colors.white70),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 12.sp,
                        color: const Color(0xFFE9C46A),
                      ),
                      SizedBox(width: 4.w),
                      Obx(
                            () => Text(
                          '${c.creditValidityText} • 100% Refundable',
                          style: _t(10.5, FontWeight.w500, Colors.white60),
                        ),
                      ),
                    ],
                  ),
                  Obx(() {
                    if (!c.isLowCreditBalance.value) return const SizedBox.shrink();
                    final msg = c.lowCreditMessage.value.isNotEmpty
                        ? c.lowCreditMessage.value
                        : 'Low credit balance (<= ${c.lowCreditThreshold.value}). Add credits to avoid interruptions.';
                    return Container(
                      margin: EdgeInsets.only(top: 10.h),
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(
                          color: const Color(0xFFFBBF24).withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, size: 15.sp, color: const Color(0xFFFDE68A)),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              msg,
                              style: _t(10.5, FontWeight.w600, const Color(0xFFFEF3C7)),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  SizedBox(height: 16.h),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => showTopUpCreditsSheet(context),
                          icon: Icon(
                            Icons.add_rounded,
                            size: 16.sp,
                            color: _deepNavy,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 11.h),
                          ),
                          label: Text(
                            'Top Up Credits',
                            style: _t(12, FontWeight.w800, _deepNavy),
                          ),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.push(
                            context,
                            AppPageTransitions.smoothRoute(
                              const PartnerTransactionHistoryScreen(),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                            padding: EdgeInsets.symmetric(vertical: 11.h),
                          ),
                          child: Text(
                            'View Usage',
                            style: _t(12, FontWeight.w800, Colors.white),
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
      ),
    );
  }

  // ---------------------------------------------------------------
  // 3. TOP PRIORITY SCHEDULE (3 Multi-Color Animated Cards)
  // ---------------------------------------------------------------
  Widget _buildTopPriorityScheduleSection() {
    return Obx(() {
      final dash = c.leadsDashboard.value;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final localTodayLeads = c.leads
          .where((l) => l.createdAt != null && _isSameDay(l.createdAt!.toLocal(), today))
          .length;
      final apiTodayLeads = dash != null
          ? (asInt(dash.raw['todayLeads']) ?? asInt(dash.raw['today']))
          : null;
      final todayLeads = apiTodayLeads ?? localTodayLeads;
      final siteVisits = c.partnerScheduledVisitsCount > 0
          ? c.partnerScheduledVisitsCount
          : c.visits.length;
      final localUnlocked = c.leads.where((l) => l.isUnlocked).length;
      final unlockedLeads =
          (dash != null && dash.unlocked > 0) ? dash.unlocked : localUnlocked;
      final activeCampaigns =
          c.myPromotions.where((p) => !p.isExpired).length;

      final items = [
        (
          icon: Icons.person_rounded,
          color: const Color(0xFF2457A6),
          background: const Color(0xFFE9F0FB),
          value: '$todayLeads',
          label: "Today's Leads",
          colors: SellerStatPalettes.palette1,
          phase: 0.0,
          onTap: () => setState(() => _currentIndex = 1),
        ),
        (
          icon: Icons.calendar_month_rounded,
          color: const Color(0xFF12805C),
          background: const Color(0xFFE6F5EE),
          value: '$siteVisits',
          label: 'Site Visits',
          colors: SellerStatPalettes.palette2,
          phase: 0.25,
          onTap: () => setState(() => _currentIndex = 3),
        ),
        (
          icon: Icons.lock_open_rounded,
          color: const Color(0xFFD97706),
          background: const Color(0xFFFEF3C7),
          value: '$unlockedLeads',
          label: 'Unlocked Leads',
          colors: SellerStatPalettes.palette3,
          phase: 0.50,
          onTap: () {
            c.leadsTab.value = 'Unlocked';
            setState(() => _currentIndex = 1);
            c.loadTabOnDemand(1);
          },
        ),
        (
          icon: Icons.rocket_launch_rounded,
          color: const Color(0xFF7C3AED),
          background: const Color(0xFFEDE9FE),
          value: '$activeCampaigns',
          label: 'My Campaigns',
          colors: SellerStatPalettes.palette4,
          phase: 0.75,
          onTap: () => Get.toNamed(
            AppRoutes.boostProperty,
            arguments: {'initialTabIndex': 3},
          ),
        ),
      ];

      Widget buildCard(({
        IconData icon,
        Color color,
        Color background,
        String value,
        String label,
        List<Color> colors,
        double phase,
        VoidCallback onTap,
      }) itm) {
        return MultiColorAnimatedBorderCard(
          colors: itm.colors,
          phaseOffset: itm.phase,
          borderRadius: 16,
          borderWidth: 1.8,
          padding: EdgeInsets.symmetric(
            horizontal: 10.w,
            vertical: 12.h,
          ),
          onTap: itm.onTap,
          child: Row(
            children: [
              PartnerIconChip(
                icon: itm.icon,
                color: itm.color,
                background: itm.background,
                size: 32,
                iconSize: 16,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      itm.value,
                      style: _t(
                        16.5,
                        FontWeight.w800,
                        _ink,
                        ls: -0.3,
                        h: 1.1,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      itm.label,
                      softWrap: true,
                      style: _t(10.5, FontWeight.w600, _muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Top Priority Schedule',
            onViewAll: () => setState(() => _currentIndex = 3),
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(child: buildCard(items[0])),
              SizedBox(width: 9.w),
              Expanded(child: buildCard(items[1])),
            ],
          ),
          SizedBox(height: 9.h),
          Row(
            children: [
              Expanded(child: buildCard(items[2])),
              SizedBox(width: 9.w),
              Expanded(child: buildCard(items[3])),
            ],
          ),
        ],
      );
    });
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  List<double> _sparklineHeights(List<int> counts) {
    final maxVal =
    counts.fold<int>(0, (prev, elem) => elem > prev ? elem : prev);
    if (maxVal == 0) {
      return const [8.0, 8.0, 8.0];
    }
    return counts.map((cnt) {
      return (8.0 + (cnt / maxVal) * 16.0).clamp(8.0, 24.0);
    }).toList();
  }

  // ---------------------------------------------------------------
  // 4. PERFORMANCE ACTIVITY (4 Multi-Color Animated White Cards)
  // ---------------------------------------------------------------
  Widget _buildPerformanceActivitySection(BuildContext context) {
    return Obx(() {
      final dash = c.leadsDashboard.value;
      final apiTotal = dash?.totalLeads ?? 0;
      final totalLeads = apiTotal > c.leads.length ? apiTotal : c.leads.length;
      final availableLocal = c.leads.where((l) => !l.isUnlocked).length;
      final availableCount = (dash != null && dash.available > 0)
          ? dash.available
          : availableLocal;
      final leadViewedCount = c.leads
          .where((l) =>
              l.status.toLowerCase().contains('view') ||
              l.raw['status']?.toString().toLowerCase() == 'lead_viewed')
          .length;
      final contacted = leadViewedCount;
      final siteVisits = c.partnerCompletedVisitsCount > 0
          ? c.partnerCompletedVisitsCount
          : c.visits.length;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final day1 = today.subtract(const Duration(days: 2));
      final day2 = today.subtract(const Duration(days: 1));
      final day3 = today;

      final thisWeekStart = today.subtract(const Duration(days: 7));
      final lastWeekStart = today.subtract(const Duration(days: 14));

      final leadsThisWeek = c.leads
          .where((l) => l.createdAt != null && l.createdAt!.isAfter(thisWeekStart))
          .length;
      final leadsLastWeek = c.leads
          .where((l) =>
      l.createdAt != null &&
          l.createdAt!.isAfter(lastWeekStart) &&
          l.createdAt!.isBefore(thisWeekStart))
          .length;
      final leadsDay1 = c.leads
          .where((l) => l.createdAt != null && _isSameDay(l.createdAt!, day1))
          .length;
      final leadsDay2 = c.leads
          .where((l) => l.createdAt != null && _isSameDay(l.createdAt!, day2))
          .length;
      final leadsDay3 = c.leads
          .where((l) => l.createdAt != null && _isSameDay(l.createdAt!, day3))
          .length;
      final leadsHeights = _sparklineHeights([leadsDay1, leadsDay2, leadsDay3]);

      String? leadsTrend;
      Color? leadsTrendColor;
      if (totalLeads > 0) {
        if (leadsLastWeek > 0) {
          final diff =
          (((leadsThisWeek - leadsLastWeek) / leadsLastWeek) * 100).round();
          if (diff > 0) {
            leadsTrend = '↑ $diff%';
            leadsTrendColor = const Color(0xFF129B6C);
          } else if (diff < 0) {
            leadsTrend = '↓ ${diff.abs()}%';
            leadsTrendColor = const Color(0xFFE53935);
          } else {
            leadsTrend = '0%';
            leadsTrendColor = const Color(0xFF6B7280);
          }
        } else if (leadsThisWeek > 0) {
          leadsTrend = '+$leadsThisWeek new';
          leadsTrendColor = const Color(0xFF129B6C);
        } else {
          leadsTrend = '0%';
          leadsTrendColor = const Color(0xFF6B7280);
        }
      }

      final contactedDay1 = c.leads
          .where((l) =>
      l.isUnlocked &&
          l.createdAt != null &&
          _isSameDay(l.createdAt!, day1))
          .length;
      final contactedDay2 = c.leads
          .where((l) =>
      l.isUnlocked &&
          l.createdAt != null &&
          _isSameDay(l.createdAt!, day2))
          .length;
      final contactedDay3 = c.leads
          .where((l) =>
      l.isUnlocked &&
          l.createdAt != null &&
          _isSameDay(l.createdAt!, day3))
          .length;
      final contactedHeights =
      _sparklineHeights([contactedDay1, contactedDay2, contactedDay3]);

      String? contactedTrend;
      Color? contactedTrendColor;
      if (totalLeads > 0) {
        final contactRate = ((contacted / totalLeads) * 100).round();
        contactedTrend = '$contactRate%';
        contactedTrendColor = const Color(0xFF5B57C9);
      }

      DateTime? parseVisitDate(PartnerVisit v) {
        return DateTime.tryParse(v.scheduledAt) ??
            DateTime.tryParse(v.raw['createdAt']?.toString() ?? '');
      }

      final visitsDay1 = c.visits.where((v) {
        final dt = parseVisitDate(v);
        return dt != null && _isSameDay(dt, day1);
      }).length;
      final visitsDay2 = c.visits.where((v) {
        final dt = parseVisitDate(v);
        return dt != null && _isSameDay(dt, day2);
      }).length;
      final visitsDay3 = c.visits.where((v) {
        final dt = parseVisitDate(v);
        return dt != null && _isSameDay(dt, day3);
      }).length;
      final visitsHeights =
      _sparklineHeights([visitsDay1, visitsDay2, visitsDay3]);

      String? visitsTrend;
      Color? visitsTrendColor;
      if (c.visits.isNotEmpty) {
        final completed = c.partnerCompletedVisitsCount;
        final completionRate = ((completed / c.visits.length) * 100).round();
        visitsTrend = '$completionRate%';
        visitsTrendColor = const Color(0xFF12805C);
      }

      final sellerReqCount = c.incomingSellerRequests.length;
      final reqDay1 = c.incomingSellerRequests
          .where(
              (r) => r.createdDateTime != null && _isSameDay(r.createdDateTime!, day1))
          .length;
      final reqDay2 = c.incomingSellerRequests
          .where(
              (r) => r.createdDateTime != null && _isSameDay(r.createdDateTime!, day2))
          .length;
      final reqDay3 = c.incomingSellerRequests
          .where(
              (r) => r.createdDateTime != null && _isSameDay(r.createdDateTime!, day3))
          .length;
      final reqHeights = _sparklineHeights([reqDay1, reqDay2, reqDay3]);

      final reqTrend =
      sellerReqCount > 0 ? '$sellerReqCount Pending' : '0 Pending';
      final reqTrendColor = sellerReqCount > 0
          ? const Color(0xFFC2410C)
          : const Color(0xFF718096);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Performance Activity',
            onViewAll: () => setState(() => _currentIndex = 1),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: _animatedMetricCard(
                  title: 'Available Leads',
                  value: '$availableCount',
                  trend: leadsTrend,
                  trendColor: leadsTrendColor,
                  icon: Icons.person_search_rounded,
                  iconColor: const Color(0xFF2457A6),
                  iconBg: const Color(0xFFD6E4F8),
                  chartHeights: leadsHeights,
                  borderColors: SellerStatPalettes.palette1,
                  phaseOffset: 0.0,
                  onTap: () {
                    c.leadsTab.value = 'Available';
                    setState(() => _currentIndex = 1);
                    c.loadTabOnDemand(1);
                  },
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: _animatedMetricCard(
                  title: 'Lead Viewed',
                  value: '$leadViewedCount',
                  trend: contactedTrend,
                  trendColor: contactedTrendColor,
                  icon: Icons.visibility_rounded,
                  iconColor: const Color(0xFF5B57C9),
                  iconBg: const Color(0xFFE8E6FA),
                  chartHeights: contactedHeights,
                  borderColors: SellerStatPalettes.palette2,
                  phaseOffset: 0.25,
                  onTap: () {
                    c.leadsTab.value = 'Lead Viewed';
                    setState(() => _currentIndex = 1);
                    c.loadTabOnDemand(1);
                  },
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(
                child: _animatedMetricCard(
                  title: 'Site Visits',
                  value: '$siteVisits',
                  trend: visitsTrend,
                  trendColor: visitsTrendColor,
                  icon: Icons.calendar_month_rounded,
                  iconColor: const Color(0xFF12805C),
                  iconBg: const Color(0xFFDAF1E4),
                  chartHeights: visitsHeights,
                  borderColors: SellerStatPalettes.palette3,
                  phaseOffset: 0.50,
                  onTap: () {
                    c.leadsTab.value = 'Visit Planned';
                    setState(() => _currentIndex = 1);
                  },
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: _animatedMetricCard(
                  title: 'Seller Requests',
                  value: '$sellerReqCount',
                  trend: reqTrend,
                  trendColor: reqTrendColor,
                  icon: Icons.campaign_rounded,
                  iconColor: const Color(0xFFC2410C),
                  iconBg: const Color(0xFFFFEDD5),
                  chartHeights: reqHeights,
                  borderColors: SellerStatPalettes.palette4,
                  phaseOffset: 0.75,
                  onTap: () => Get.toNamed(
                    AppRoutes.boostProperty,
                    arguments: {'initialTabIndex': 2},
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    });
  }

  Widget _animatedMetricCard({
    required String title,
    required String value,
    String? trend,
    Color? trendColor,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required List<double> chartHeights,
    List<Color>? borderColors,
    double? phaseOffset,
    VoidCallback? onTap,
  }) {
    final effectiveTrendColor = trendColor ?? iconColor;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: const Color(0xFFE5E7EB), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(18.r),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(13.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    PartnerIconChip(
                      icon: icon,
                      color: iconColor,
                      background: iconBg,
                      size: 32,
                      iconSize: 17,
                    ),
                    if (trend != null && trend.isNotEmpty)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: effectiveTrendColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          trend,
                          style: _t(10, FontWeight.w800, effectiveTrendColor),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 11.h),
                Text(title, style: _t(11, FontWeight.w600, _muted)),
                SizedBox(height: 4.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      value,
                      style: _t(24, FontWeight.w800, _ink, ls: -0.6, h: 1.0),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: chartHeights.map((h) {
                        return Container(
                          margin: EdgeInsets.only(left: 3.w),
                          width: 4.5.w,
                          height: h.h,
                          decoration: BoxDecoration(
                            color: iconColor.withValues(alpha: 0.32),
                            borderRadius: BorderRadius.circular(2.r),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // 5. WEEKLY PERFORMANCE DYNAMIC GRAPH
  // ---------------------------------------------------------------
  Widget _buildWeeklyPerformanceGraphSection() {
    return Obx(() {
      final now = DateTime.now();
      final mondayOffset = (now.weekday - 1) % 7;
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: mondayOffset));
      final weekStart = _selectedWeekFilter == 'Last Week'
          ? monday.subtract(const Duration(days: 7))
          : monday;

      const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final List<({String day, int given, int contacted})> weekData = [];

      for (int i = 0; i < 7; i++) {
        final targetDay = weekStart.add(Duration(days: i));
        final dayStr = dayNames[i];

        int givenCount = 0;
        int contactedCount = 0;

        for (final l in c.leads) {
          final dt = l.createdAt?.toLocal();
          if (dt != null &&
              dt.year == targetDay.year &&
              dt.month == targetDay.month &&
              dt.day == targetDay.day) {
            givenCount++;
            if (l.isUnlocked) contactedCount++;
          }
        }

        if (c.leads.isNotEmpty &&
            givenCount == 0 &&
            targetDay.day == now.day &&
            _selectedWeekFilter == 'This Week') {
          givenCount = c.leads.length;
          contactedCount = c.leads.where((l) => l.isUnlocked).length;
        }

        weekData.add((day: dayStr, given: givenCount, contacted: contactedCount));
      }

      int maxVal = 0;
      for (final w in weekData) {
        if (w.given > maxVal) maxVal = w.given;
        if (w.contacted > maxVal) maxVal = w.contacted;
      }
      final double maxScale = maxVal > 0
          ? (maxVal <= 5
          ? 5
          : (maxVal <= 10 ? 10 : (maxVal <= 20 ? 20 : maxVal.toDouble())))
          : 10.0;

      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          border: Border.all(color: _mintBorder, width: 1.1),
          color: Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          boxShadow: PartnerShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Weekly Performance',
                  style: _t(14.5, FontWeight.w800, _ink),
                ),
                PopupMenuButton<String>(
                  onSelected: (val) =>
                      setState(() => _selectedWeekFilter = val),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'This Week',
                      child: Text('This Week'),
                    ),
                    const PopupMenuItem(
                      value: 'Last Week',
                      child: Text('Last Week'),
                    ),
                    const PopupMenuItem(
                      value: 'This Month',
                      child: Text('This Month'),
                    ),
                  ],
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 4.h,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(color: _mintBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _selectedWeekFilter,
                          style: _t(
                            10.5,
                            FontWeight.w600,
                            const Color(0xFF4B5B6C),
                          ),
                        ),
                        SizedBox(width: 4.w),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14.sp,
                          color: const Color(0xFF4B5B6C),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            Row(
              children: [
                Container(
                  width: 8.w,
                  height: 8.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFF6FD8BD),
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(width: 6.w),
                Text('Leads Given', style: _t(10, FontWeight.w500, _muted)),
                SizedBox(width: 16.w),
                Container(
                  width: 8.w,
                  height: 8.w,
                  decoration: BoxDecoration(
                    color: _primaryTeal,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(width: 6.w),
                Text('Leads Contacted', style: _t(10, FontWeight.w500, _muted)),
              ],
            ),
            SizedBox(height: 16.h),
            SizedBox(
              height: 125.h,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22.w,
                    height: 100.h,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${maxScale.toInt()}',
                          style: _t(9, FontWeight.w500, const Color(0xFF8493A3)),
                        ),
                        Text(
                          '${(maxScale * 0.75).toInt()}',
                          style: _t(9, FontWeight.w500, const Color(0xFF8493A3)),
                        ),
                        Text(
                          '${(maxScale * 0.5).toInt()}',
                          style: _t(9, FontWeight.w500, const Color(0xFF8493A3)),
                        ),
                        Text(
                          '${(maxScale * 0.25).toInt()}',
                          style: _t(9, FontWeight.w500, const Color(0xFF8493A3)),
                        ),
                        Text(
                          '0',
                          style: _t(9, FontWeight.w500, const Color(0xFF8493A3)),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 4.w),
                  Expanded(
                    child: Column(
                      children: [
                        SizedBox(
                          height: 100.h,
                          child: Stack(
                            children: [
                              Column(
                                mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                                children: List.generate(
                                  5,
                                      (_) => Container(
                                    height: 1,
                                    color: const Color(0xFFEEF2F5),
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisAlignment:
                                MainAxisAlignment.spaceAround,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children:
                                List.generate(weekData.length, (idx) {
                                  final item = weekData[idx];
                                  final isSelected =
                                      _selectedChartDayIndex == idx;

                                  return GestureDetector(
                                    onTap: () => setState(() {
                                      _selectedChartDayIndex =
                                      isSelected ? null : idx;
                                    }),
                                    child: Row(
                                      crossAxisAlignment:
                                      CrossAxisAlignment.end,
                                      children: [
                                        AnimatedContainer(
                                          duration:
                                          const Duration(milliseconds: 300),
                                          width: 6.5.w,
                                          height: item.given > 0
                                              ? (item.given / maxScale)
                                              .clamp(0.08, 1.0) *
                                              92.h
                                              : 2.h,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF6FD8BD),
                                            borderRadius:
                                            BorderRadius.vertical(
                                              top: Radius.circular(3.r),
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 2.5.w),
                                        AnimatedContainer(
                                          duration:
                                          const Duration(milliseconds: 300),
                                          width: 6.5.w,
                                          height: item.contacted > 0
                                              ? (item.contacted / maxScale)
                                              .clamp(0.08, 1.0) *
                                              92.h
                                              : 2.h,
                                          decoration: BoxDecoration(
                                            color: _primaryTeal,
                                            borderRadius:
                                            BorderRadius.vertical(
                                              top: Radius.circular(3.r),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: List.generate(weekData.length, (idx) {
                            final item = weekData[idx];
                            final isSelected = _selectedChartDayIndex == idx;
                            return Text(
                              item.day,
                              style: _t(
                                9.5,
                                isSelected ? FontWeight.w800 : FontWeight.w500,
                                isSelected
                                    ? _primaryTeal
                                    : const Color(0xFF5B6B7C),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_selectedChartDayIndex != null) ...[
              SizedBox(height: 8.h),
              Center(
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    color: _softGreen,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    '${weekData[_selectedChartDayIndex!].day}: ${weekData[_selectedChartDayIndex!].given} Given • ${weekData[_selectedChartDayIndex!].contacted} Contacted',
                    style: _t(10.5, FontWeight.w700, _primaryTeal),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------
  // 6. PRIORITY SCHEDULE (TODAY & YESTERDAY TIMELINE)
  // ---------------------------------------------------------------
  Widget _buildTodayPriorityScheduleSection() {
    return Obx(() {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));

      DateTime? parseScheduleDate(dynamic rawValue) {
        if (rawValue == null) return null;
        if (rawValue is DateTime) return rawValue;
        final s = rawValue.toString().trim();
        if (s.isEmpty) return null;
        final lower = s.toLowerCase();
        if (lower == 'today') return today;
        if (lower == 'yesterday') return yesterday;
        final iso = DateTime.tryParse(s);
        if (iso != null) return iso;
        final match =
            RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$').firstMatch(s);
        if (match != null) {
          final d = int.tryParse(match.group(1)!);
          final m = int.tryParse(match.group(2)!);
          final y = int.tryParse(match.group(3)!);
          if (d != null && m != null && y != null) {
            return DateTime(y, m, d);
          }
        }
        return null;
      }

      String? resolveDayLabel(DateTime? dt) {
        if (dt == null) return null;
        if (_isSameDay(dt, today)) return 'Today';
        if (_isSameDay(dt, yesterday)) return 'Yesterday';
        return null;
      }

      final List<Map<String, dynamic>> scheduleItems = [];

      for (final v in c.visits) {
        final visitDt = parseScheduleDate(v.scheduledAt) ??
            (v.scheduledAt.trim().isEmpty
                ? (parseScheduleDate(v.raw['updatedAt']) ??
                    parseScheduleDate(v.raw['updated_at']) ??
                    parseScheduleDate(v.raw['createdAt']) ??
                    parseScheduleDate(v.raw['created_at']))
                : null);

        final dayLabel = resolveDayLabel(visitDt);
        if (dayLabel == null || visitDt == null) continue;

        final statusLower = v.status.toLowerCase();
        final isCompleted = statusLower.contains('complet');
        final isCancelled = statusLower.contains('cancel');
        final isConfirmed = statusLower.contains('confirm') ||
            statusLower.contains('schedul') ||
            statusLower.contains('accept');
        final statusBg = isCompleted
            ? const Color(0xFFE6F5EE)
            : isCancelled
                ? const Color(0xFFFEE2E2)
                : isConfirmed
                    ? const Color(0xFFE9F0FB)
                    : const Color(0xFFFEF3C7);
        final statusFg = isCompleted
            ? const Color(0xFF0A5C4A)
            : isCancelled
                ? const Color(0xFFB91C1C)
                : isConfirmed
                    ? const Color(0xFF2457A6)
                    : const Color(0xFFB45309);
        final statusIcon = isCompleted
            ? Icons.check_circle_outline_rounded
            : isCancelled
                ? Icons.cancel_outlined
                : isConfirmed
                    ? Icons.event_available_rounded
                    : Icons.hourglass_bottom_rounded;

        String timeStr = dayLabel;
        if (v.scheduledAt.trim().length > 10) {
          final localDt = visitDt.toLocal();
          final hour = localDt.hour == 0
              ? 12
              : (localDt.hour > 12 ? localDt.hour - 12 : localDt.hour);
          final amPm = localDt.hour >= 12 ? 'PM' : 'AM';
          final min = localDt.minute.toString().padLeft(2, '0');
          timeStr = '$hour:$min $amPm';
        }

        scheduleItems.add({
          'type': 'visit',
          'visit': v,
          'sortDate': visitDt.toLocal(),
          'time1': timeStr,
          'title': v.propertyTitle.isNotEmpty
              ? v.propertyTitle
              : 'Site Visit: ${v.buyerName}',
          'subtitle': v.buyerName.isNotEmpty
              ? 'Buyer: ${v.buyerName}'
              : 'Site Visit Appointment',
          'statusLabel': v.status.isNotEmpty ? v.status : 'Requested',
          'statusBg': statusBg,
          'statusFg': statusFg,
          'statusIcon': statusIcon,
          'imageUrl': c.resolveVisitPropertyImage(v),
        });
      }

      for (final l in c.leads.where((l) =>
          l.status.toLowerCase().contains('follow') ||
          l.status.toLowerCase().contains('contact'))) {
        if (l.raw['source'] == 'Site Visit' &&
            l.id.isNotEmpty &&
            c.visits.any((v) => v.id == l.id)) {
          continue;
        }

        final leadDt = parseScheduleDate(l.raw['followUpAt']) ??
            parseScheduleDate(l.raw['followUpDate']) ??
            parseScheduleDate(l.raw['nextFollowUpAt']) ??
            parseScheduleDate(l.raw['nextFollowUpDate']) ??
            parseScheduleDate(l.raw['scheduledAt']) ??
            parseScheduleDate(l.raw['updatedAt']) ??
            parseScheduleDate(l.raw['updated_at']) ??
            l.createdAt;

        final dayLabel = resolveDayLabel(leadDt);
        if (dayLabel == null || leadDt == null) continue;

        scheduleItems.add({
          'type': 'lead',
          'lead': l,
          'sortDate': leadDt.toLocal(),
          'time1': 'Follow Up',
          'title': 'Follow Up - ${l.name}',
          'subtitle':
              'Budget: ${l.budget.isNotEmpty ? l.budget : "Flexible"}${l.location.isNotEmpty ? " • ${l.location}" : ""}',
          'statusLabel': l.propertyType.isNotEmpty ? l.propertyType : 'Follow Up',
          'statusBg': const Color(0xFFFFFBEB),
          'statusFg': const Color(0xFFB7791F),
          'statusIcon': Icons.schedule_rounded,
          'imageUrl': '',
        });
      }

      scheduleItems.sort((a, b) =>
          (b['sortDate'] as DateTime).compareTo(a['sortDate'] as DateTime));

      if (scheduleItems.isEmpty) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader(
              "Today's Priority Schedule",
              onViewAll: () => setState(() => _currentIndex = 3),
            ),
            SizedBox(height: 12.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
              decoration: BoxDecoration(
                border: Border.all(color: _mintBorder),
                color: Colors.white,
                borderRadius: BorderRadius.circular(18.r),
                boxShadow: PartnerShadows.card,
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 34.sp,
                    color: _primaryTeal,
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'No scheduled tasks for today or yesterday',
                    style: _t(13, FontWeight.w700, _ink),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    "You are all caught up! Today's and yesterday's site visits and follow-ups will appear here.",
                    textAlign: TextAlign.center,
                    style: _t(11, FontWeight.w400, _muted),
                  ),
                ],
              ),
            ),
          ],
        );
      }

      Widget actionPill({
        required String label,
        required IconData icon,
        required VoidCallback onTap,
        bool filled = false,
      }) {
        return Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20.r),
            child: Container(
              height: 30.h,
              padding: EdgeInsets.symmetric(horizontal: 6.w),
              decoration: BoxDecoration(
                color: filled ? const Color(0xFF0A5C4A) : Colors.white,
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(
                  color: const Color(0xFF0A5C4A),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 13.sp,
                    color: filled ? Colors.white : const Color(0xFF0A5C4A),
                  ),
                  SizedBox(width: 4.w),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(
                        10,
                        FontWeight.w700,
                        filled ? Colors.white : const Color(0xFF0A5C4A),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            "Today's Priority Schedule",
            onViewAll: () => setState(() => _currentIndex = 3),
          ),
          SizedBox(height: 12.h),
          ...List.generate(scheduleItems.length, (index) {
            final item = scheduleItems[index];
            final isVisit = item['type'] == 'visit';
            final PartnerVisit? visit = isVisit ? item['visit'] as PartnerVisit : null;
            final String imgUrl = (item['imageUrl'] as String? ?? '').trim();

            return GestureDetector(
              onTap: () => setState(() => _currentIndex = 3),
              child: Container(
                margin: EdgeInsets.only(bottom: 12.h),
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  border: Border.all(color: _mintBorder),
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  boxShadow: PartnerShadows.card,
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left: Property Image + Time Pill
                        SizedBox(
                          width: 88.w,
                          child: Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10.r),
                                child: ImageCase(
                                  url: imgUrl.isNotEmpty ? imgUrl : null,
                                  width: 88.w,
                                  height: 58.h,
                                  fit: BoxFit.cover,
                                  fallbackIcon: isVisit
                                      ? Icons.home_work_rounded
                                      : Icons.support_agent_rounded,
                                ),
                              ),
                              SizedBox(height: 6.h),
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0F7F4),
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.calendar_today_rounded,
                                      size: 11.sp,
                                      color: const Color(0xFF0A5C4A),
                                    ),
                                    SizedBox(width: 4.w),
                                    Flexible(
                                      child: Text(
                                        item['time1'] as String,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _t(10, FontWeight.w700, _ink),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 10.w),
                        // Right: Title, Status, Buyer, Chip + Action buttons
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      item['title'] as String,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: _t(12, FontWeight.w800, _ink, h: 1.2),
                                    ),
                                  ),
                                  SizedBox(width: 6.w),
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                                    decoration: BoxDecoration(
                                      color: item['statusBg'] as Color,
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          item['statusIcon'] as IconData,
                                          size: 11.sp,
                                          color: item['statusFg'] as Color,
                                        ),
                                        SizedBox(width: 3.w),
                                        Text(
                                          item['statusLabel'] as String,
                                          style: _t(9.5, FontWeight.w700, item['statusFg'] as Color),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 2.w),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: const Color(0xFF475569),
                                    size: 17.sp,
                                  ),
                                ],
                              ),
                              SizedBox(height: 4.h),
                              Row(
                                children: [
                                  Icon(Icons.person_outline_rounded, size: 12.sp, color: _muted),
                                  SizedBox(width: 4.w),
                                  Expanded(
                                    child: Text(
                                      item['subtitle'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _t(10.5, FontWeight.w500, _muted),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 5.h),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE9F0FB),
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isVisit
                                          ? Icons.location_on_outlined
                                          : Icons.phone_callback_rounded,
                                      size: 11.sp,
                                      color: const Color(0xFF2457A6),
                                    ),
                                    SizedBox(width: 3.w),
                                    Text(
                                      isVisit ? 'Site Visit' : 'Follow Up',
                                      style: _t(9.5, FontWeight.w600, const Color(0xFF2457A6)),
                                    ),
                                  ],
                                ),
                              ),
                              if (isVisit && visit != null) ...[
                                SizedBox(height: 8.h),
                                Row(
                                  children: [
                                    actionPill(
                                      label: 'Call Buyer',
                                      icon: Icons.call_rounded,
                                      filled: true,
                                      onTap: () {
                                        final phone = visit.buyerPhone.replaceAll(RegExp(r'[^0-9+]'), '');
                                        if (phone.isEmpty) {
                                          AppToast.showInfo('Buyer phone number not available.');
                                          return;
                                        }
                                        launchUrl(Uri.parse('tel:$phone'));
                                      },
                                    ),
                                    SizedBox(width: 8.w),
                                    actionPill(
                                      label: 'Reschedule Visit',
                                      icon: Icons.calendar_month_rounded,
                                      onTap: () => showRescheduleVisitSheet(context, visit: visit),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      );
    });
  }

  // ---------------------------------------------------------------
  // 7. TRENDING PROPERTIES CAROUSEL
  // ---------------------------------------------------------------
  Widget _buildTrendingPropertiesSection() {
    return Obx(() {
      final List realList = [];
      if (c.trendingProperties.isNotEmpty) {
        for (final item in c.trendingProperties.take(6)) {
          Map prop = asMap(item['propertyId']);
          if (prop.isEmpty) prop = asMap(item['property']);
          if (prop.isEmpty) prop = asMap(item['propertySnapshot']);
          if (prop.isEmpty) prop = item;

          final title = asString(prop['title']) ??
              asString(prop['name']) ??
              asString(item['title']) ??
              '';
          final address = asString(prop['address']) ??
              asString(prop['locality']) ??
              asString(prop['city']) ??
              asString(asMap(prop['location'])['city']) ??
              asString(asMap(prop['location'])['address']) ??
              asString(item['address']) ??
              '';

          final rawPrice = prop['price'] ??
              item['price'] ??
              prop['expectedPrice'] ??
              prop['priceLabel'] ??
              item['priceLabel'];
          final price = formatRealEstatePrice(
            rawPrice,
            title: title,
            isRent: title.toLowerCase().contains('rent') ||
                title.toLowerCase().contains('lease') ||
                address.toLowerCase().contains('rent'),
          );

          String imgUrl = asString(prop['imageUrl']) ??
              asString(prop['image']) ??
              asString(prop['heroImage']) ??
              asString(item['imageUrl']) ??
              asString(item['image']) ??
              '';
          if (imgUrl.isEmpty) {
            final photos = prop['photos'] ??
                prop['images'] ??
                prop['media'] ??
                item['photos'] ??
                item['images'];
            if (photos is List && photos.isNotEmpty) {
              final first = photos.first;
              if (first is String && first.isNotEmpty) {
                imgUrl = first;
              } else if (first is Map) {
                imgUrl =
                    asString(first['url']) ?? asString(first['secure_url']) ?? '';
              }
            }
          }

          if (title.isNotEmpty && title.toLowerCase() != 'property') {
            realList.add((
            title: title,
            address: address,
            price: price.isNotEmpty ? price : '₹ Negotiable',
            imageUrl: imgUrl,
            ));
          }
        }
      }

      if (realList.isEmpty && c.properties.isNotEmpty) {
        final boostedProps = c.properties.where((p) => p.isBoosted).toList();
        final listToUse = boostedProps.isNotEmpty
            ? boostedProps
            : c.properties.where((p) => p.isLive).toList();
        final finalList = listToUse.isNotEmpty ? listToUse : c.properties;
        for (final p in finalList.take(6)) {
          final address = p.address.isNotEmpty ? p.address : p.city;
          final price = p.priceLabel.isNotEmpty ? p.priceLabel : '₹ Negotiable';
          final imgUrl =
          (p.imageUrl != null && p.imageUrl!.isNotEmpty) ? p.imageUrl! : '';
          realList.add(
            (title: p.title, address: address, price: price, imageUrl: imgUrl),
          );
        }
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            'Trending Properties',
            onViewAll: () => setState(() => _currentIndex = 2),
          ),
          SizedBox(height: 12.h),
          if (realList.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
              decoration: BoxDecoration(
                border: Border.all(color: _mintBorder),
                color: Colors.white,
                borderRadius: BorderRadius.circular(18.r),
                boxShadow: PartnerShadows.card,
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.rocket_launch_rounded,
                    size: 34.sp,
                    color: _primaryTeal,
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'No Boosted Properties Yet',
                    style: _t(13, FontWeight.w700, _ink),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    'Boost your properties to feature them in the trending section and get higher visibility.',
                    textAlign: TextAlign.center,
                    style: _t(11, FontWeight.w400, _muted),
                  ),
                  SizedBox(height: 10.h),
                  ElevatedButton.icon(
                    onPressed: () => Get.toNamed(AppRoutes.boostProperty),
                    icon: const Icon(
                      Icons.rocket_launch_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    label: Text(
                      'Boost Property Now',
                      style: _t(12, FontWeight.w700, Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryTeal,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: Row(
                children: realList.map((rawItem) {
                  final item = rawItem as ({
                  String title,
                  String address,
                  String price,
                  String imageUrl,
                  });
                  final String title = item.title;
                  final String address =
                  item.address.isNotEmpty ? item.address : '';
                  final String price =
                  item.price.isNotEmpty ? item.price : '₹ Negotiable';
                  final String imgUrl = item.imageUrl;

                  return Padding(
                    padding: EdgeInsets.only(right: 12.w),
                    child: Container(
                      width: 240.w,
                      padding: EdgeInsets.all(10.r),
                      decoration: BoxDecoration(
                        border: Border.all(color: _mintBorder),
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18.r),
                        boxShadow: PartnerShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14.r),
                                child: ImageCase(
                                  url: imgUrl.isNotEmpty
                                      ? imgUrl
                                      : 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?q=80&w=600&auto=format&fit=crop',
                                  height: 110.h,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  fallbackIcon: Icons.apartment_rounded,
                                ),
                              ),
                              Positioned(
                                top: 8.h,
                                left: 8.w,
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8.w,
                                    vertical: 3.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20.r),
                                  ),
                                  child: Text(
                                    '⚡ BOOSTED',
                                    style: _t(
                                      9.5,
                                      FontWeight.w800,
                                      _primaryTeal,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            title,
                            softWrap: true,
                            style: _t(13, FontWeight.w800, _ink),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            address,
                            softWrap: true,
                            style: _t(11, FontWeight.w400, _muted),
                          ),
                          SizedBox(height: 8.h),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                price,
                                style: _t(14, FontWeight.w800, _primaryTeal),
                              ),
                              ElevatedButton(
                                onPressed: () =>
                                    setState(() => _currentIndex = 1),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _primaryTeal,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 6.h,
                                  ),
                                ),
                                child: Text(
                                  'View Leads',
                                  style: _t(10.5, FontWeight.w800, Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      );
    });
  }

  // ---------------------------------------------------------------




  // ---------------------------------------------------------------
  // 9. SOCIAL MEDIA CONNECT CARD (Follow Us)
  // ---------------------------------------------------------------
  Widget _buildFollowUsSection() {
    Widget social(String assetPath, String url) {
      return InkWell(
        onTap: () async {
          if (url.trim().isEmpty) return;
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        },
        borderRadius: BorderRadius.circular(11.r),
        child: Container(
          width: 38.w,
          height: 38.w,
          margin: EdgeInsets.only(left: 8.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11.r),
            child: SvgPicture.asset(
              assetPath,
              fit: BoxFit.cover,
            ),
          ),
        ),
      );
    }

    final String waUrl = AppConfig.whatsappUrl.isNotEmpty
        ? AppConfig.whatsappUrl
        : (AppConfig.hasSupportPhone ? 'https://wa.me/${AppConfig.supportPhone}' : 'https://wa.me/');
    final String igUrl =
        AppConfig.instagramUrl.isNotEmpty ? AppConfig.instagramUrl : 'https://instagram.com/diginiwas';
    final String liUrl =
        AppConfig.linkedinUrl.isNotEmpty ? AppConfig.linkedinUrl : 'https://linkedin.com/company/diginiwas';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: _deepNavy,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: PartnerShadows.card,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Follow DigiNiwas',
                style: _t(11.5, FontWeight.w500, Colors.white70),
              ),
              SizedBox(height: 2.h),
              Text(
                AppConfig.socialHandle.isNotEmpty ? AppConfig.socialHandle : '@diginiwas',
                style: _t(16, FontWeight.w800, Colors.white),
              ),
            ],
          ),
          Row(
            children: [
              social('assets/icons/whatsapp.svg', waUrl),
              social('assets/icons/instagram.svg', igUrl),
              social('assets/icons/linkedin.svg', liUrl),
            ],
          ),
        ],
      ),
    );
  }

  DateTime? _lastBackPressTime;

  void _handleDoubleBackToExit(BuildContext context) {
    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      AppToast.showSnack(
        title: 'Exit App',
        message: 'Press back again to exit DigiNiwas Partner',
        type: AppToastType.info,
      );
    } else {
      SystemNavigator.pop();
    }
  }

  // ---------------------------------------------------------------
  // HELPER WIDGETS
  // ---------------------------------------------------------------
  Widget _sectionHeader(String title, {VoidCallback? onViewAll}) {
    return PartnerSectionHeader(title: title, onAction: onViewAll);
  }

  String _fmt(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  Widget _buildBottomNav() {
    return SafeArea(
      top: false,
      bottom: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
        child: Container(
          height: 66.h,
          padding: EdgeInsets.symmetric(horizontal: 6.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: _mintBorder, width: 1.2),
            boxShadow: PartnerShadows.floating,
          ),
          child: Row(
            children: [
              _navItem(
                icon: Icons.home_rounded,
                outline: Icons.home_outlined,
                label: 'Home',
                index: 0,
              ),
              _navItem(
                icon: Icons.people_alt_rounded,
                outline: Icons.people_alt_outlined,
                label: 'Leads',
                index: 1,
              ),
              _navItem(
                icon: Icons.apartment_rounded,
                outline: Icons.apartment_outlined,
                label: 'Properties',
                index: 2,
              ),
              _navItem(
                icon: Icons.assignment_rounded,
                outline: Icons.assignment_outlined,
                label: 'Tasks',
                index: 3,
              ),
              _navItem(
                icon: Icons.person_rounded,
                outline: Icons.person_outline_rounded,
                label: 'Profile',
                index: 4,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem({
    required IconData icon,
    required IconData outline,
    required String label,
    required int index,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _currentIndex = index);
          c.loadTabOnDemand(index);
        },
        borderRadius: BorderRadius.circular(18.r),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 7.h),
            decoration: BoxDecoration(
              color: isSelected
                  ? _primaryTeal.withValues(alpha: 0.10)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isSelected ? icon : outline,
                  color: isSelected ? _primaryTeal : PartnerColors.textTertiary,
                  size: 22.sp,
                ),
                SizedBox(height: 2.h),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: _t(
                      9.5,
                      isSelected ? FontWeight.w800 : FontWeight.w600,
                      isSelected ? _primaryTeal : PartnerColors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // WHATSAPP FLOATING ACTION BUTTON & BOTTOM SHEET (Matching Image 3)
  // ---------------------------------------------------------------
  Widget _buildWhatsAppFloatingButton(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 4.h, right: 4.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.2),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: _isQuickAddOpen
                ? Padding(
                    key: const ValueKey('quick_add_options'),
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _quickAddOptionTile(
                          icon: Icons.rocket_launch_rounded,
                          label: 'Boost Property',
                          color: const Color(0xFF0A7C5E),
                          onTap: () {
                            setState(() => _isQuickAddOpen = false);
                            if (c.properties.isNotEmpty) {
                              Get.to(() => BoostPropertyScreen(
                                    property: c.properties.first,
                                  ));
                            } else {
                              Get.toNamed(AppRoutes.boostProperty);
                            }
                          },
                        ),
                        SizedBox(height: 10.h),
                        _quickAddOptionTile(
                          icon: Icons.add_home_work_rounded,
                          label: 'Add Property',
                          color: const Color(0xFF005B48),
                          onTap: () {
                            setState(() => _isQuickAddOpen = false);
                            _showAddPropertyWhatsAppSheet(context);
                          },
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('quick_add_closed')),
          ),
          FloatingActionButton(
            heroTag: 'partner_whatsapp_fab',
            onPressed: () => setState(() => _isQuickAddOpen = !_isQuickAddOpen),
            backgroundColor: const Color(0xFF005B48),
            elevation: 6,
            shape: const CircleBorder(),
            child: AnimatedRotation(
              turns: _isQuickAddOpen ? 0.125 : 0.0,
              duration: const Duration(milliseconds: 220),
              child: Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 28.sp,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickAddOptionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F2544),
                ),
              ),
              SizedBox(width: 10.w),
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 17.sp),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddPropertyWhatsAppSheet(BuildContext context) {
    Get.bottomSheet(
      Container(
        constraints: BoxConstraints(maxHeight: Get.height * 0.92),
        decoration: BoxDecoration(
          color: const Color(0xFFF2FBF7),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26.r)),
          border: Border.all(color: _mintBorder, width: 1.2),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 18.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38.w,
                    height: 4.h,
                    margin: EdgeInsets.only(bottom: 14.h),
                    decoration: BoxDecoration(
                      color: _mintBorder,
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Send your details\non WhatsApp',
                            style: GoogleFonts.poppins(
                              fontSize: 20.sp,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F2544),
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            'Just share your property details, photos and location on WhatsApp. DigiNiwas will help you create your listing quickly.',
                            style: GoogleFonts.poppins(
                              fontSize: 11.sp,
                              height: 1.45,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Container(
                      width: 54.w,
                      height: 54.w,
                      decoration: BoxDecoration(
                        color: const Color(0xFF25D366).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(Icons.chat_rounded,
                            color: const Color(0xFF25D366), size: 28.sp),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
                _sheetWhatsAppButton(
                  label: 'Continue on WhatsApp',
                  icon: Icons.chat_rounded,
                  filled: true,
                  onTap: () async {
                    Get.back();
                    await _openListingWhatsApp();
                  },
                ),
                SizedBox(height: 10.h),
                _sheetWhatsAppButton(
                  label: 'Add Manually Instead',
                  icon: Icons.edit_outlined,
                  filled: false,
                  onTap: () {
                    Get.back();
                    Get.toNamed(AppRoutes.agentAddProperty);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _sheetWhatsAppButton({
    required String label,
    required IconData icon,
    required bool filled,
    required VoidCallback onTap,
  }) {
    final bgColor = filled ? const Color(0xFF005B48) : Colors.white;
    final fgColor = filled ? Colors.white : const Color(0xFF0F2544);
    final borderColor = filled ? const Color(0xFF005B48) : _mintBorder;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          width: double.infinity,
          height: 48.h,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: filled ? PartnerShadows.card : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fgColor, size: 18.sp),
              SizedBox(width: 8.w),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openListingWhatsApp() async {
    const phone = '919785322270';
    final url = 'https://wa.me/$phone?text=${Uri.encodeComponent("Hello DigiNiwas, I want to list my property. Here are my details:")}';
    try {
      final uri = Uri.parse(url);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) AppToast.showError('Could not open WhatsApp.');
    } catch (_) {
      AppToast.showError('Could not open WhatsApp.');
    }
  }
}