import '../../../core/config/app_config.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:diginiwas/features/buyer/presentation/save_properties_screen.dart';
import 'package:diginiwas/features/buyer/presentation/buyer_profile_screen.dart';
import 'package:diginiwas/features/buyer/presentation/notification_screen.dart';
import 'package:diginiwas/features/buyer/presentation/widgets/property_story_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';
import '../controllers/buyer_home_controller.dart';
import '../data/view_all_repository.dart';
import '../models/property_model.dart';
import '../models/testimonial_model.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/routes/app_transitions.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/utils/map_marker_icon_helper.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/empty_state_view.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'explore_map_screen.dart' hide ComparePropertiesScreen;
import 'buyer_map_screen.dart';
import 'projects_screen.dart';
import 'compare_properties_screen.dart';
import 'niwas_ai_screen.dart';
import 'view_all_screen.dart';
import 'select_city_screen.dart';
import 'widgets/service_stories_section.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../core/widgets/app_toast.dart';

// ================================================================
//  DESIGN TOKENS
// ================================================================
const Color _green = Color(0xFF0A5C4A);
const Color _deepGreen = Color(0xFF063B30);
const Color _ink = Color(0xFF0B1B2E);
const Color _navy = Color(0xFF0B1B2E);
const Color _muted = Color(0xFF5B6B7C);
const Color _softGreen = Color(0xFFE8F3EF);
const Color _line = Color(0xFFECEFF2);
const Color _border = Color(0xFFE6ECF0);
const Color _mint = Color(0xFF14A383);
const Color _chipGrey = Color(0xFFF2F8F6);

const String _logoAsset = 'assets/images/diginiwas_logo.png';
const String _aiFindHomeAsset = 'assets/images/discovery_find_home.png';
const String _aiCompareAsset = 'assets/images/discovery_compare_homes.png';
const String _aiLocalityAsset = 'assets/images/discovery_explore_locality.png';
const String _aiPriceAsset = 'assets/images/discovery_price_trends.png';

List<BoxShadow> get _softShadow => const [
  BoxShadow(
    color: Color(0x140A5C4A),
    blurRadius: 20,
    spreadRadius: -3,
    offset: Offset(0, 8),
  ),
  BoxShadow(
    color: Color(0x080B1B2E),
    blurRadius: 8,
    offset: Offset(0, 2),
  ),
];

List<BoxShadow> get _cardShadow => const [
  BoxShadow(
    color: Color(0x1A0A5C4A),
    blurRadius: 24,
    spreadRadius: -4,
    offset: Offset(0, 10),
  ),
  BoxShadow(
    color: Color(0x0B0B1B2E),
    blurRadius: 10,
    offset: Offset(0, 3),
  ),
];

List<BoxShadow> get _floatShadow => const [
  BoxShadow(
    color: Color(0x240A5C4A),
    blurRadius: 28,
    spreadRadius: -4,
    offset: Offset(0, 12),
  ),
  BoxShadow(
    color: Color(0x100B1B2E),
    blurRadius: 12,
    offset: Offset(0, 4),
  ),
];

TextStyle _t(double size, FontWeight w, Color c, {double? h, double? ls}) =>
    TextStyle(
      fontSize: size.sp,
      fontWeight: w,
      color: c,
      height: h,
      letterSpacing: ls,
    );

BoxDecoration _card({double r = 22, List<BoxShadow>? shadow, Color? borderColor}) =>
    BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(r.r),
      border: Border.all(color: borderColor ?? _border, width: 1),
      boxShadow: shadow ?? _softShadow,
    );

Color amenityColor(String? markerType) {
  switch (markerType) {
    case 'EDUCATION':
      return const Color(0xFF3B82F6);
    case 'HEALTHCARE':
      return const Color(0xFFEF4444);
    case 'FOOD':
      return const Color(0xFFEAB308);
    default:
      return const Color(0xFF64748B);
  }
}

IconData amenityIcon(String? markerType) {
  switch (markerType) {
    case 'EDUCATION':
      return Icons.school_outlined;
    case 'HEALTHCARE':
      return Icons.local_hospital_outlined;
    case 'FOOD':
      return Icons.restaurant_outlined;
    default:
      return Icons.place_outlined;
  }
}

String _amenityLabel(String? markerType) {
  switch (markerType) {
    case 'EDUCATION':
      return 'School';
    case 'HEALTHCARE':
      return 'Hospital';
    case 'FOOD':
      return 'Restaurant';
    default:
      return 'Place';
  }
}

Future<void> _toggleSave(
    BuyerHomeController controller, String? propertyId) async {
  try {
    String? buyerId = await StorageService.instance.buyerId;
    if (buyerId == null || buyerId.isEmpty) {
      buyerId = await StorageService.instance.userId;
    }
    if (buyerId == null || buyerId.isEmpty) {
      final userJson = await SecureStorageService.instance.getUserData();
      if (userJson != null && userJson.isNotEmpty) {
        try {
          final m = jsonDecode(userJson) as Map<String, dynamic>;
          buyerId = m['id']?.toString() ??
              m['_id']?.toString() ??
              m['buyerId']?.toString();
        } catch (_) {}
      }
    }
    if (buyerId != null && buyerId.isNotEmpty && propertyId != null) {
      await controller.toggleSaveProperty(buyerId, propertyId);
    }
  } catch (e) {
    debugPrint('HEART EXCEPTION: $e');
  }
}

class _SaveHeart extends StatelessWidget {
  final BuyerHomeController controller;
  final String? propertyId;
  const _SaveHeart({required this.controller, required this.propertyId});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _toggleSave(controller, propertyId),
      child: Obx(() {
        final saved = propertyId != null &&
            controller.savedPropertyIds.contains(propertyId);
        return Container(
          width: 34.w,
          height: 34.w,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF10222B).withValues(alpha: 0.16),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutBack,
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              key: ValueKey(saved),
              size: 18.sp,
              color: saved ? const Color(0xFFE53935) : _ink,
            ),
          ),
        );
      }),
    );
  }
}

class _ImageBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color accentColor;
  const _ImageBadge({
    required this.label,
    required this.icon,
    this.accentColor = _green,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10222B).withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: accentColor),
          SizedBox(width: 4.w),
          Text(label, style: _t(10.5, FontWeight.w800, accentColor)),
        ],
      ),
    );
  }
}

// ================================================================
//  HEADER BACKGROUND SLIDER
// ================================================================
class HeaderBackgroundSlider extends StatefulWidget {
  final Widget child;
  final List<String> imageUrls;
  const HeaderBackgroundSlider({
    super.key,
    required this.child,
    this.imageUrls = const [],
  });

  @override
  State<HeaderBackgroundSlider> createState() => _HeaderBackgroundSliderState();
}

class _HeaderBackgroundSliderState extends State<HeaderBackgroundSlider> {
  final PageController _pageCtrl = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant HeaderBackgroundSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrls.length != widget.imageUrls.length) {
      _index = 0;
      if (_pageCtrl.hasClients) _pageCtrl.jumpToPage(0);
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    if (widget.imageUrls.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (!mounted || !_pageCtrl.hasClients) return;
        _index = (_index + 1) % widget.imageUrls.length;
        _pageCtrl.animateToPage(
          _index,
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOut,
        );
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls;
    return ClipRRect(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(30.r)),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/home_header_bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF063B30), Color(0xFF0A5C4A), Color(0xFF0F766E)],
                  ),
                ),
              ),
            ),
          ),
          if (urls.isNotEmpty)
            Positioned.fill(
              child: PageView.builder(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: urls.length,
                itemBuilder: (_, i) => ImageCase(
                  url: urls[i],
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _deepGreen.withValues(alpha: urls.isEmpty ? 0.45 : 0.72),
                    Colors.black.withValues(alpha: urls.isEmpty ? 0.20 : 0.42),
                    _deepGreen.withValues(alpha: urls.isEmpty ? 0.55 : 0.80),
                  ],
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

// ================================================================
//  HOME SCREEN
// ================================================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BuyerHomeController controller = Get.isRegistered<BuyerHomeController>()
      ? Get.find<BuyerHomeController>()
      : Get.put(BuyerHomeController(), permanent: true);

  final ScrollController _scroll = ScrollController();
  final Set<int> _visitedTabs = {0};
  final ValueNotifier<bool> _showCompact = ValueNotifier<bool>(false);
  BitmapDescriptor? _pinIcon;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final show = _scroll.hasClients && _scroll.offset > 225;
      if (show != _showCompact.value) _showCompact.value = show;
    });
    _loadPinIcon();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _showCompact.dispose();
    super.dispose();
  }

  Future<void> _loadPinIcon() async {
    try {
      final icon = await MapMarkerIconHelper.getPropertyMarkerIcon(size: 86);
      if (!mounted) return;
      setState(() => _pinIcon = icon);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final bool isHomeTab = controller.bottomNavIndex.value == 0;
      final bool showInitialShimmer =
          controller.isLoading.value && controller.homeFeed.value == null;

      return PopScope(
        canPop: isHomeTab,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && controller.bottomNavIndex.value != 0) {
            controller.changeBottomNavIndex(0);
          }
        },
        child: Scaffold(
          extendBody: true,
          backgroundColor: const Color(0xFFF8FAFB),
          body: SafeArea(
            top: false,
            bottom: false,
            child: showInitialShimmer
                ? const HomeShimmer()
                : SmoothEntrance(
              duration: const Duration(milliseconds: 350),
              child: _buildBody(context),
            ),
          ),
          bottomNavigationBar:
          (showInitialShimmer || controller.bottomNavIndex.value == 1)
              ? null
              : _buildBottomNav(),
        ),
      );
    });
  }

  Widget _sectionLoader({double height = 120, double? cardWidth}) =>
      HorizontalPropertyShimmer(height: height.h, cardWidth: cardWidth ?? 230.w);

  Widget _cachedImage(
      String? url, {
        required double width,
        required double height,
        BoxFit fit = BoxFit.cover,
        IconData fallbackIcon = Icons.home_work_rounded,
        BorderRadius? borderRadius,
      }) {
    return ImageCase(
      url: url,
      width: width,
      height: height,
      fit: fit,
      fallbackIcon: fallbackIcon,
      borderRadius: borderRadius,
    );
  }

  Widget _buildBody(BuildContext context) {
    final activeIndex = controller.bottomNavIndex.value.clamp(0, 4);
    _visitedTabs.add(activeIndex);
    return IndexedStack(
      index: activeIndex,
      children: [
        Stack(
          children: [
            SafeArea(top: false, bottom: false, child: _buildContent(context)),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: _showCompact,
                builder: (_, show, __) => IgnorePointer(
                  ignoring: !show,
                  child: AnimatedOpacity(
                    opacity: show ? 1 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: _buildCompactBar(context),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16.w,
              right: 16.w,
              bottom: MediaQuery.of(context).padding.bottom + 96.h,
              child: Obx(() {
                final count = controller.comparePropertyIds.length;
                if (count == 0) return const SizedBox.shrink();
                return Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 22,
                        offset: const Offset(0, 6),
                      ),
                    ],
                    border: Border.all(color: _green.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(6.w),
                        decoration: BoxDecoration(
                          color: _green.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.balance_rounded, color: _green, size: 16.sp),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '$count Selected',
                        style: _t(12.5, FontWeight.w700, _ink),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => controller.comparePropertyIds.clear(),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(horizontal: 8.w),
                          minimumSize: const Size(0, 32),
                        ),
                        child: Text(
                          'Clear',
                          style: _t(11.5, FontWeight.w600, _muted),
                        ),
                      ),
                      SizedBox(width: 4.w),
                      ElevatedButton(
                        onPressed: count >= 2
                            ? () {
                                final items = controller.getSelectedCompareProperties();
                                if (items.length < 2) {
                                  AppToast.showInfo('Select at least 2 properties to compare.');
                                  return;
                                }
                                Get.to(() => ComparePropertiesScreen(comparedProperties: items));
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _green,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFF94A3B8),
                          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 9.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          'Compare',
                          style: _t(12.5, FontWeight.w700, Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
        _visitedTabs.contains(1) ? const ExproleName() : const SizedBox.shrink(),
        _visitedTabs.contains(2) ? const NiwasAiScreen() : const SizedBox.shrink(),
        _visitedTabs.contains(3) ? SavedPropertiesScreen() : const SizedBox.shrink(),
        _visitedTabs.contains(4) ? const ProfileScreen() : const SizedBox.shrink(),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    final sections = _sections(context);
    return RefreshIndicator(
      onRefresh: controller.refreshAll,
      color: _green,
      child: CustomScrollView(
        controller: _scroll,
        physics:
        const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        slivers: [
          SliverToBoxAdapter(child: _buildHeaderBlock(context)),
          SliverList(
            delegate: SliverChildBuilderDelegate(
                  (context, i) {
                return _Reveal(
                  key: ValueKey('home_section_$i'),
                  child: sections[i],
                );
              },
              childCount: sections.length,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _sections(BuildContext context) {
    Widget rx(Widget Function() b) => Obx(() => b());
    return [
      rx(() => controller.error.value != null
          ? _buildFeedErrorBanner()
          : const SizedBox.shrink()),
      rx(() => controller.isShowingFallbackFeed.value
          ? _buildLocationFallbackBanner(context)
          : const SizedBox.shrink()),
      Padding(
          padding: EdgeInsets.only(top: 16.h), child: rx(_buildCategoryChips)),
      Padding(
        padding: EdgeInsets.only(top: 18.h),
        child: rx(() {
          final selectedTab = controller.selectedCategoryTab.value;
          if (selectedTab == null) {
            return _buildQuickAiSection();
          }
          final title = '$selectedTab Properties';
          final raw = controller.categoryFilterData.value?.properties ?? [];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle(
                title,
                showViewAll: true,
                onViewAll: () {
                  Get.to(() => ViewAllScreen(
                    title: title,
                    type: ViewAllType.property,
                    propertyItems: _mapPropertyLikeList(raw),
                    controller: controller,
                  ));
                },
              ),
              _buildRecommendedCards(),
            ],
          );
        }),
      ),
      Padding(
        padding: EdgeInsets.only(top: 22.h),
        child: rx(() {
          final selectedTab = controller.selectedCategoryTab.value;
          if (selectedTab != null) {
            return _buildQuickAiSection();
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle(
                'Recommended For You',
                showViewAll: true,
                onViewAll: () {
                  final raw =
                      controller.homeFeed.value?.recommendedProperties ?? [];
                  Get.to(() => ViewAllScreen(
                    title: 'Recommended For You',
                    type: ViewAllType.property,
                    section: ViewAllSection.recommended,
                    propertyItems: _mapPropertyLikeList(raw),
                    controller: controller,
                  ));
                },
              ),
              _buildRecommendedCards(),
            ],
          );
        }),
      ),
      rx(() {
        final list = controller.homeFeed.value?.popularNearLocation ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        final city = controller.homeFeed.value?.location?.city ?? '';
        final heading = city.isNotEmpty
            ? 'Popular Properties in $city'
            : 'Popular Near Your Location';
        return Padding(
          padding: EdgeInsets.only(top: 22.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle(
                heading,
                leadingIcon: Icons.location_on_outlined,
                showViewAll: true,
                onViewAll: () => Get.to(() => ViewAllScreen(
                  title: heading,
                  type: ViewAllType.property,
                  section: ViewAllSection.recommended,
                  propertyItems: _mapPropertyLikeList(list),
                  controller: controller,
                )),
              ),
              _buildPropertyListRow(list),
            ],
          ),
        );
      }),
      rx(() {
        final list =
            controller.homeFeed.value?.niwasAiSuggestedProperties ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsets.only(top: 22.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle(
                'Niwas AI Suggested',
                leadingIcon: Icons.auto_awesome_rounded,
                showViewAll: true,
                onViewAll: () => Get.to(() => ViewAllScreen(
                  title: 'Niwas AI Suggested',
                  type: ViewAllType.property,
                  section: ViewAllSection.recommended,
                  propertyItems: _mapPropertyLikeList(list),
                  controller: controller,
                )),
              ),
              _buildPropertyListRow(list),
            ],
          ),
        );
      }),
      Padding(
          padding: EdgeInsets.only(top: 22.h), child: rx(_buildBoostedSection)),
      Padding(
        padding: EdgeInsets.only(top: 22.h),
        child: rx(() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle('Explore Near You'),
            _buildExploreMap(context),
            if ((controller.exploreNearby.value?.map?.markers ?? [])
                .isNotEmpty) ...[
              SizedBox(height: 16.h),
              _buildMapAmenitiesList(),
            ],
          ],
        )),
      ),
      Padding(
          padding: EdgeInsets.only(top: 22.h),
          child: ServiceStoriesSection(controller: controller)),
      rx(() {
        final hasNew =
            (controller.homeFeed.value?.newListings ?? []).isNotEmpty;
        if (!hasNew && !controller.isLoading.value) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: EdgeInsets.only(top: 22.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle(
                'New Listings',
                leadingIcon: Icons.auto_awesome_outlined,
                showViewAll: true,
                onViewAll: () => Get.to(() => ViewAllScreen(
                  title: 'New Listings',
                  type: ViewAllType.property,
                  section: ViewAllSection.newListings,
                  controller: controller,
                  badgeLabel: 'New',
                  badgeColor: _green,
                )),
              ),
              _buildNewListings(),
            ],
          ),
        );
      }),
      rx(() => (controller.homeFeed.value?.projects ?? []).isEmpty
          ? const SizedBox.shrink()
          : Padding(
        padding: EdgeInsets.only(top: 22.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle(
              'Projects Near You',
              leadingIcon: Icons.apartment_rounded,
              showViewAll: true,
              onViewAll: _openProjectsViewAll,
            ),
            _buildProjectsSection(),
          ],
        ),
      )),
      rx(() => (controller.homeFeed.value?.agents ?? []).isEmpty &&
          !controller.isLoading.value
          ? const SizedBox.shrink()
          : Padding(
        padding: EdgeInsets.only(top: 22.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle(
              'Verified Agents Near You',
              showViewAll: true,
              onViewAll: () => Get.to(() => ViewAllScreen(
                title: 'Verified Agents Near You',
                type: ViewAllType.agent,
                agentItems: controller.homeFeed.value?.agents ?? [],
                onAgentTap: _showAgentProfileBottomSheet,
              )),
            ),
            _buildVerifiedAgent(),
          ],
        ),
      )),
      Padding(
          padding: EdgeInsets.only(top: 22.h),
          child: const FutureEcosystemWidget()),
      Padding(
          padding: EdgeInsets.only(top: 22.h),
          child: _buildCommunityTestimonialsSection(context)),
      Padding(padding: EdgeInsets.only(top: 22.h), child: _buildFollowUsCard()),
      Padding(
          padding: EdgeInsets.only(top: 22.h),
          child: _buildQuickActions(context)),
      Builder(
        builder: (ctx) =>
            SizedBox(height: AppLayout.tabShellBottom(ctx)),
      ),
    ];
  }

  void _openProjectsViewAll() {
    final projects = controller.homeFeed.value?.projects ?? [];
    Get.to(() => ProjectsListScreen(
      initialProjects: projects,
      controller: controller,
      title: 'Projects Near You',
    ));
  }

  List<Map<String, dynamic>> _mapPropertyLikeList(List items) {
    return items.map<Map<String, dynamic>>((p) {
      final imgs = _extractPropertyImages(p);
      return {
        'title': p.title,
        'locality': p.locality,
        'city': p.city,
        'bedrooms': p.bedrooms,
        'furnishing': p.furnishing,
        'price': p.price,
        'images': imgs,
        'json': p.toJson(),
      };
    }).toList();
  }

  Widget _buildLocationFallbackBanner(BuildContext context) {
    final requestedCity = controller.fallbackRequestedCity.value.trim();
    final cityLabel = requestedCity.isNotEmpty ? requestedCity : 'this area';
    final activeCities = controller.fallbackActiveCities;

    return Container(
      margin: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 0),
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
                  color: _green,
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
                      style: _t(13, FontWeight.w700, const Color(0xFF0F172A)),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      'Showing top listings from active cities below.',
                      style: _t(11, FontWeight.w500, const Color(0xFF475569)),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              GestureDetector(
                onTap: () async {
                  final city =
                      await Get.to<String>(() => const SelectCityScreen());
                  if (city != null) {
                    await controller.switchToLocationSelection(city);
                  }
                },
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: _green,
                    borderRadius: BorderRadius.circular(18.r),
                  ),
                  child: Text(
                    'Change',
                    style: _t(11, FontWeight.w700, Colors.white),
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
                  _fallbackCityChip('All Cities'),
                  ...activeCities.map((c) => Padding(
                        padding: EdgeInsets.only(left: 8.w),
                        child: _fallbackCityChip(c),
                      )),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fallbackCityChip(String city) {
    return GestureDetector(
      onTap: () => controller.switchToLocationSelection(city),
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
            Icon(Icons.location_on_outlined, size: 13.sp, color: _green),
            SizedBox(width: 4.w),
            Text(
              city,
              style: _t(11.5, FontWeight.w600, const Color(0xFF0F172A)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedErrorBanner() {
    return Container(
      margin: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 0),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFF5B5B5)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded,
              color: const Color(0xFFC62828), size: 18.sp),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              controller.error.value ?? 'Could not load home feed.',
              style: _t(11.5, FontWeight.w400, const Color(0xFFC62828)),
            ),
          ),
          TextButton(
            onPressed: controller.loadHomeFeed,
            child: Text('Retry',
                style: _t(11.5, FontWeight.w700, const Color(0xFFC62828))),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  //  HEADER BLOCK
  // ---------------------------------------------------------------
  void _openSearch() => Get.to(() => const ExproleName());

  Widget _buildHeaderBlock(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: 26.h),
              child: _buildHeroHeader(context),
            ),
            Positioned(
              left: 20.w,
              right: 20.w,
              bottom: 0,
              child: _buildSearchBar(),
            ),
          ],
        ),
        SizedBox(height: 14.h),
        PropertyStoriesSection(controller: controller),
      ],
    );
  }

  Widget _buildHeroHeader(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return SizedBox(
      height: 188.h + topPad,
      child: HeaderBackgroundSlider(
        child: Padding(
            padding: EdgeInsets.fromLTRB(20.w, topPad + 10.h, 20.w, 34.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          final city = await Get.to<String>(
                                  () => const SelectCityScreen());
                          if (city != null) {
                            await controller.switchToLocationSelection(city);
                          }
                        },
                        child: _locationRow(
                          fontSize: 13.5,
                          weight: FontWeight.w700,
                          color: Colors.white,
                          pinColor: const Color(0xFF7FE0C8),
                          pinSize: 18,
                          chevronSize: 16,
                          showChevron: true,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    _bell(onDark: true),
                    SizedBox(width: 8.w),
                    _avatar(solid: true),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${controller.greetingByTime()},',
                      style: _t(18, FontWeight.w600,
                          Colors.white.withValues(alpha: 0.90),
                          h: 1.1),
                    ),
                    SizedBox(height: 2.h),
                    Builder(builder: (_) {
                      final name = (controller.buyerName.value.isNotEmpty &&
                          controller.buyerName.value != 'DG')
                          ? controller.buyerName.value
                          : 'Guest';
                      return Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _t(23, FontWeight.w800, Colors.white, h: 1.1),
                      );
                    }),
                    SizedBox(height: 7.h),
                    Container(
                      padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_rounded,
                              size: 14.sp, color: const Color(0xFF7FE0C8)),
                          SizedBox(width: 5.w),
                          Flexible(
                            child: Text(
                              'Verified homes match your preferences',
                              style: _t(11.5, FontWeight.w700, Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
  }

  Widget _buildSearchBar() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openSearch,
      child: Container(
        height: 52.h,
        padding: EdgeInsets.fromLTRB(16.w, 6.h, 6.w, 6.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28.r),
          border: Border.all(color: const Color(0xFFE6ECF0)),
          boxShadow: _floatShadow,
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded,
                color: const Color(0xFF94A3B8), size: 20.sp),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                'Search locality, property or price range',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _t(12.5, FontWeight.w500, const Color(0xFF94A3B8)),
              ),
            ),
            SizedBox(width: 10.w),
            GestureDetector(
              onTap: () async {
                final city =
                await Get.to<String>(() => const SelectCityScreen());
                if (city != null) {
                  await controller.switchToLocationSelection(city);
                  Get.to(() => const ExproleName());
                }
              },
              child: Container(
                width: 40.w,
                height: 40.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F3EF),
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: Icon(Icons.tune_rounded, color: _green, size: 20.sp),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _locationRow({
    required double fontSize,
    FontWeight weight = FontWeight.w500,
    Color color = _navy,
    Color pinColor = _green,
    double? pinSize,
    double? chevronSize,
    bool showChevron = false,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.location_on_rounded,
            color: pinColor, size: (pinSize ?? fontSize + 4).sp),
        SizedBox(width: 4.w),
        Flexible(
          child: Obx(() {
            final loc = controller.userCurrentLocation.value;
            final text =
            (loc.isNotEmpty && !loc.toLowerCase().contains('fetching'))
                ? loc
                : 'Select Location';
            return Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(fontSize, weight, color),
            );
          }),
        ),
        if (showChevron) ...[
          SizedBox(width: 3.w),
          Icon(Icons.keyboard_arrow_down_rounded,
              color: color.withValues(alpha: 0.85),
              size: (chevronSize ?? 16).sp),
        ],
      ],
    );
  }

  Widget _bell({bool onDark = false}) {
    return InkWell(
      onTap: () async {
        await Get.to(() => const NotificationScreen());
        controller.fetchNotifications();
      },
      borderRadius: BorderRadius.circular(24.r),
      child: Obx(() {
        final unread = controller.unreadNotificationsCount.value;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color: onDark
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.white,
                shape: BoxShape.circle,
                boxShadow: onDark
                    ? null
                    : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(Icons.notifications_none_rounded,
                  color: onDark ? Colors.white : _navy, size: 20.sp),
            ),
            if (unread > 0)
              Positioned(
                top: 9.w,
                right: 10.w,
                child: Container(
                  width: 9.w,
                  height: 9.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _avatar({required bool solid}) {
    return Obx(() {
      final localPath = controller.userAvatarLocalPath.value;
      final networkUrl = controller.userAvatarNetworkUrl.value.isNotEmpty
          ? controller.userAvatarNetworkUrl.value
          : (controller.dashboardHeader.value?.user?.avatar ?? '');
      final hasLocal = localPath.isNotEmpty && File(localPath).existsSync();
      final hasNetwork = networkUrl.isNotEmpty;
      final name = controller.buyerName.value;
      final initials = name.isNotEmpty
          ? name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase()
          : 'DG';

      return InkWell(
        onTap: () => controller.changeBottomNavIndex(4),
        borderRadius: BorderRadius.circular(24.r),
        child: Container(
          width: 40.w,
          height: 40.w,
          decoration: BoxDecoration(
            color: solid ? _green : const Color(0xFFE3F6EE),
            shape: BoxShape.circle,
            border: solid
                ? Border.all(
                color: Colors.white.withValues(alpha: 0.35), width: 1.5)
                : Border.all(color: const Color(0xFF38C79A), width: 1.5),
            image: hasLocal
                ? DecorationImage(
                image: FileImage(File(localPath)), fit: BoxFit.cover)
                : (hasNetwork
                ? DecorationImage(
                image: NetworkImage(networkUrl), fit: BoxFit.cover)
                : null),
          ),
          alignment: Alignment.center,
          child: (!hasLocal && !hasNetwork)
              ? Text(initials,
              style: _t(
                  14, FontWeight.w700, solid ? Colors.white : _deepGreen))
              : null,
        ),
      );
    });
  }

  Widget _brandLogo() {
    return Image.asset(
      _logoAsset,
      height: 32.h,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/images/app_logo.png',
        height: 32.h,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _buildCompactBar(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;

    return Container(
      padding: EdgeInsets.fromLTRB(20.w, topPad + 8.h, 20.w, 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          bottom: BorderSide(color: Color(0xFFF0F0F0), width: 0.6),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _brandLogo(),
                SizedBox(height: 4.h),
                _locationRow(fontSize: 12),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          _bell(),
          SizedBox(width: 12.w),
          _avatar(solid: false),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  //  CATEGORY CARD
  // ---------------------------------------------------------------
  Widget _buildCategoryChips() {
    final items = [
      (Icons.home_outlined, 'Buy', _green, _softGreen),
      (
      Icons.key_rounded,
      'Rent',
      const Color(0xFF2563EB),
      const Color(0xFFE8F0FE)
      ),
      (
      Icons.location_on_outlined,
      'Plot',
      const Color(0xFF16A34A),
      const Color(0xFFE6F6EA)
      ),
      (
      Icons.apartment_rounded,
      'Commercial',
      const Color(0xFF7C3AED),
      const Color(0xFFF0EAFE)
      ),
    ];
    final apiCategories = controller.categoryFilterData.value?.categories ?? [];
    int? countFor(String label) {
      for (final c in apiCategories) {
        if ((c.name ?? '').toLowerCase() == label.toLowerCase()) return c.count;
      }
      return null;
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 14.h),
        decoration: _card(r: 22),
        child: IntrinsicHeight(
          child: Row(
            children: List.generate(items.length * 2 - 1, (i) {
              if (i.isOdd) {
                return const VerticalDivider(
                    width: 1, thickness: 1, color: _line);
              }
              final (icon, label, color, bg) = items[i ~/ 2];
              final selected = controller.selectedCategoryTab.value == label;
              final count = countFor(label);
              return Expanded(
                child: FluidSpringTap(
                  onTap: () => controller.onCategoryChipTap(label),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: EdgeInsets.symmetric(horizontal: 3.w),
                    padding: EdgeInsets.symmetric(vertical: 4.h),
                    decoration: BoxDecoration(
                      color: selected
                          ? bg.withValues(alpha: 0.45)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: 48.w,
                          height: 48.w,
                          decoration: BoxDecoration(
                            color: bg,
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(color: color, width: 2.0)
                                : null,
                          ),
                          child: Icon(icon, color: color, size: 24.sp),
                        ),
                        SizedBox(height: 7.h),
                        Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _t(
                                12,
                                selected ? FontWeight.w800 : FontWeight.w600,
                                selected ? color : _ink)),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  SECTION TITLE
  // ---------------------------------------------------------------
  Widget _buildSectionTitle(
      String title, {
        bool showViewAll = false,
        VoidCallback? onViewAll,
        IconData? leadingIcon,
      }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 12.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                if (leadingIcon != null) ...[
                  Icon(leadingIcon, size: 18.sp, color: _green),
                  SizedBox(width: 6.w),
                ],
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _t(16.5, FontWeight.w800, _ink),
                  ),
                ),
              ],
            ),
          ),
          if (showViewAll)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onViewAll,
              child: Text('View All', style: _t(13, FontWeight.w700, _green)),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  //  QUICK AI DISCOVERY
  // ---------------------------------------------------------------
  Widget _buildQuickAiSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 12.h),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Quick AI Discovery', style: _t(16.5, FontWeight.w800, _ink)),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Get.to(() => const NiwasAiScreen()),
                child: Container(
                  padding:
                  EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                  decoration: BoxDecoration(
                    color: _softGreen,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome_rounded,
                          size: 13.sp, color: _green),
                      SizedBox(width: 4.w),
                      Text('Niwas AI', style: _t(11.5, FontWeight.w800, _green)),
                      SizedBox(width: 2.w),
                      Icon(Icons.chevron_right_rounded,
                          size: 15.sp, color: _green),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildQuickAiGrid(),
      ],
    );
  }

  Widget _buildQuickAiGrid() {
    final cards = [
      (
      title: 'Find My Home',
      subtitle: 'AI-matched properties',
      mode: 'find_home',
      asset: _aiFindHomeAsset,
      ),
      (
      title: 'Compare Homes',
      subtitle: 'Side-by-side comparison',
      mode: 'compare_homes',
      asset: _aiCompareAsset,
      ),
      (
      title: 'Explore Locality',
      subtitle: 'Area insights & amenities',
      mode: 'explore_locality',
      asset: _aiLocalityAsset,
      ),
      (
      title: 'Price Trends',
      subtitle: 'Market insights & growth',
      mode: 'price_trends',
      asset: _aiPriceAsset,
      ),
    ];

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: cards.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12.w,
          mainAxisSpacing: 12.h,
          mainAxisExtent: 144.h,
        ),
        itemBuilder: (context, i) {
          final c = cards[i];
          return FluidSpringTap(
            onTap: () =>
                Get.to(() => const NiwasAiScreen(), arguments: {'mode': c.mode}),
            child: Container(
              decoration: _card(r: 20, shadow: _cardShadow),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(19.r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 84.h,
                      width: double.infinity,
                      child: Image.asset(
                        c.asset,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            Container(color: _softGreen),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(12.w, 9.h, 12.w, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _t(13.5, FontWeight.w700, _ink)),
                          Text(c.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _t(11.5, FontWeight.w400, _muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------
  //  RECOMMENDED
  // ---------------------------------------------------------------
  Widget _buildRecommendedCards() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      child: KeyedSubtree(
        key: ValueKey(controller.selectedCategoryTab.value ?? 'all'),
        child: _buildRecommendedCardsInner(),
      ),
    );
  }

  static List<String> _extractPropertyImages(dynamic item) {
    if (item == null) return const [];
    if (item is PropertyModel && item.images.isNotEmpty) return item.images;

    final List<String> list = [];

    void addUrl(dynamic raw) {
      if (raw == null) return;
      final clean = ImageCase.sanitizeUrl(raw.toString());
      if (clean != null && clean.isNotEmpty && !list.contains(clean)) {
        list.add(clean);
      }
    }

    void extractFromObj(dynamic obj) {
      if (obj == null) return;
      if (obj is String) {
        addUrl(obj);
        return;
      }
      if (obj is Map) {
        addUrl(obj['url'] ??
            obj['secure_url'] ??
            obj['imageUrl'] ??
            obj['image'] ??
            obj['path'] ??
            obj['src'] ??
            obj['location'] ??
            obj['downloadUrl'] ??
            obj['file'] ??
            obj['uri']);
        return;
      }
      String? val;
      try {
        val = (obj as dynamic).url?.toString();
      } catch (_) {}
      try {
        val ??= (obj as dynamic).secure_url?.toString();
      } catch (_) {}
      try {
        val ??= (obj as dynamic).imageUrl?.toString();
      } catch (_) {}
      try {
        val ??= (obj as dynamic).image?.toString();
      } catch (_) {}
      try {
        val ??= (obj as dynamic).location?.toString();
      } catch (_) {}
      try {
        val ??= (obj as dynamic).downloadUrl?.toString();
      } catch (_) {}
      try {
        val ??= (obj as dynamic).path?.toString();
      } catch (_) {}
      if (val != null) addUrl(val);
    }

    try {
      final pm = PropertyModel.fromDynamic(item);
      if (pm.images.isNotEmpty) {
        for (final img in pm.images) {
          addUrl(img);
        }
      }
    } catch (_) {}

    if (list.isEmpty) {
      try {
        final dynamic imgs = (item as dynamic).images;
        if (imgs is List && imgs.isNotEmpty) {
          for (final img in imgs) {
            extractFromObj(img);
          }
        }
      } catch (_) {}
    }

    if (list.isEmpty) {
      try {
        final dynamic media = (item as dynamic).media;
        if (media is Map) {
          final mImgs = media['images'] ?? media['photos'];
          if (mImgs is List) {
            for (final m in mImgs) {
              extractFromObj(m);
            }
          }
        }
      } catch (_) {}
    }

    if (list.isEmpty) {
      try {
        final dynamic single = (item as dynamic).image;
        extractFromObj(single);
      } catch (_) {}
    }

    if (list.isEmpty) {
      Map<String, dynamic> json = {};
      if (item is Map<String, dynamic>) {
        json = item;
      } else if (item is Map) {
        json = Map<String, dynamic>.from(item);
      } else {
        try {
          final dynamic j = (item as dynamic).toJson();
          if (j is Map) json = Map<String, dynamic>.from(j);
        } catch (_) {}
      }

      if (json.isNotEmpty) {
        dynamic raw = json['images'];
        if (raw is! List || raw.isEmpty) {
          if (json['media'] is Map) {
            final m = json['media'] as Map;
            raw = m['images'] ?? m['photos'];
          }
        }
        if (raw is! List || raw.isEmpty) {
          raw = json['photos'] ?? json['gallery'];
        }

        if (raw is List) {
          for (final it in raw) {
            extractFromObj(it);
          }
        }
        if (list.isEmpty) {
          for (final k in [
            'image',
            'imageUrl',
            'coverImage',
            'thumbnail',
            'photo',
            'cover',
            'featuredImage',
            'mainImage'
          ]) {
            final val = json[k];
            if (val != null) {
              addUrl(val);
              if (list.isNotEmpty) break;
            }
          }
        }
      }
    }

    if (list.isEmpty && Get.isRegistered<BuyerHomeController>()) {
      String targetId = '';
      if (item is Map) {
        targetId =
            (item['_id'] ?? item['id'] ?? item['propertyId'] ?? '').toString();
      } else {
        try {
          targetId = ((item as dynamic).id ??
              (item as dynamic).sId ??
              (item as dynamic).propertyId ??
              '')
              .toString();
        } catch (_) {}
      }
      if (targetId.isNotEmpty) {
        final knownProps =
        Get.find<BuyerHomeController>().getAllKnownProperties();
        for (final known in knownProps) {
          final kId = (known['_id'] ?? known['id'] ?? '').toString();
          final kPropId = (known['propertyId'] ?? '').toString();
          if (kId == targetId || (kPropId.isNotEmpty && kPropId == targetId)) {
            final knownMedia = known['media'];
            final rawImgs = (knownMedia is Map
                ? (knownMedia['images'] ?? knownMedia['photos'])
                : null) ??
                known['images'] ??
                known['photos'];
            if (rawImgs is List) {
              for (final img in rawImgs) {
                extractFromObj(img);
              }
            }
            if (list.isNotEmpty) break;
          }
        }
      }
    }

    return list;
  }

  Widget _buildRecommendedCardsInner() {
    if (controller.selectedCategoryTab.value != null) {
      if (controller.categoryFilterLoading.value) {
        return _sectionLoader(height: 260);
      }
      final filtered = controller.categoryFilterData.value?.properties ?? [];
      if (filtered.isEmpty) {
        return _buildEmptySectionMessage(
          'No ${controller.selectedCategoryTab.value!} properties found near your selected location.',
          title: 'No ${controller.selectedCategoryTab.value!} Properties',
          type: controller.selectedCategoryTab.value?.toLowerCase() ==
              'commercial'
              ? EmptyStateType.commercial
              : EmptyStateType.property,
          actionLabel: 'Explore All',
          onAction: () => controller.changeBottomNavIndex(1),
        );
      }
      return _recommendedCardsList(
        count: filtered.length,
        titleAt: (i) => filtered[i].title,
        localityAt: (i) => filtered[i].locality,
        cityAt: (i) => filtered[i].city,
        bedroomsAt: (i) {
          final p = filtered[i];
          final cat = (p.category ?? '').toLowerCase();
          final pType = (p.propertyType ?? '').toLowerCase();
          final title = (p.title ?? '').toLowerCase();
          if (cat.contains('plot') ||
              cat.contains('land') ||
              pType.contains('plot') ||
              pType.contains('land') ||
              title.contains('plot') ||
              title.contains('land')) {
            return 'Plot';
          }
          return p.bedrooms;
        },
        furnishingAt: (i) {
          final p = filtered[i];
          final cat = (p.category ?? '').toLowerCase();
          final pType = (p.propertyType ?? '').toLowerCase();
          final title = (p.title ?? '').toLowerCase();
          if (cat.contains('plot') ||
              cat.contains('land') ||
              pType.contains('plot') ||
              pType.contains('land') ||
              title.contains('plot') ||
              title.contains('land')) {
            return '';
          }
          return p.furnishing;
        },
        priceAt: (i) => filtered[i].price,
        imageUrlsAt: (i) => _extractPropertyImages(filtered[i]),
        jsonAt: (i) => filtered[i].toJson(),
      );
    }

    final properties = controller.homeFeed.value?.recommendedProperties ?? [];
    if (properties.isEmpty) {
      return _buildEmptySectionMessage(
        'No recommended properties available right now. Tap Explore to browse all listings.',
        title: 'No Properties Available',
        type: EmptyStateType.property,
        actionLabel: 'Explore All',
        onAction: () => controller.changeBottomNavIndex(1),
      );
    }
    return _buildPropertyListRow(properties);
  }

  Widget _buildPropertyListRow(List properties) {
    return _recommendedCardsList(
      count: properties.length,
      titleAt: (i) => properties[i].title,
      localityAt: (i) => properties[i].locality,
      cityAt: (i) => properties[i].city,
      bedroomsAt: (i) {
        final p = properties[i];
        final cat = (p.category ?? '').toLowerCase();
        final pType = (p.propertyType ?? '').toLowerCase();
        final title = (p.title ?? '').toLowerCase();
        if (cat.contains('plot') ||
            cat.contains('land') ||
            pType.contains('plot') ||
            pType.contains('land') ||
            title.contains('plot') ||
            title.contains('land')) {
          return 'Plot';
        }
        return p.bedrooms;
      },
      furnishingAt: (i) {
        final p = properties[i];
        final cat = (p.category ?? '').toLowerCase();
        final pType = (p.propertyType ?? '').toLowerCase();
        final title = (p.title ?? '').toLowerCase();
        if (cat.contains('plot') ||
            cat.contains('land') ||
            pType.contains('plot') ||
            pType.contains('land') ||
            title.contains('plot') ||
            title.contains('land')) {
          return '';
        }
        return p.furnishing;
      },
      priceAt: (i) => properties[i].price,
      imageUrlsAt: (i) => _extractPropertyImages(properties[i]),
      jsonAt: (i) => properties[i].toJson(),
    );
  }

  Widget _recommendedCardsList({
    required int count,
    required String? Function(int) titleAt,
    required String? Function(int) localityAt,
    required String? Function(int) cityAt,
    required String? Function(int) bedroomsAt,
    required String? Function(int) furnishingAt,
    required int? Function(int) priceAt,
    required List<String> Function(int) imageUrlsAt,
    required Map<String, dynamic> Function(int) jsonAt,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      clipBehavior: Clip.none,
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(count, (i) {
          return Padding(
            padding: EdgeInsets.only(right: i == count - 1 ? 0 : 12.w),
            child: RecommendedPropertyCard(
              revealDelay: (i > 5 ? 5 : i) * 70,
              propertyJson: jsonAt(i),
              title: titleAt(i),
              locality: localityAt(i),
              city: cityAt(i),
              bedrooms: bedroomsAt(i),
              furnishing: furnishingAt(i),
              price: priceAt(i),
              imageUrls: imageUrlsAt(i),
              controller: controller,
              cachedImageBuilder: _cachedImage,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildEmptySectionMessage(
      String message, {
        String? title,
        EmptyStateType type = EmptyStateType.property,
        String? actionLabel,
        VoidCallback? onAction,
        String? customSvgPath,
      }) {
    final effectiveTitle = title ?? type.defaultTitle;
    final isPropertySection = (type == EmptyStateType.property ||
        type == EmptyStateType.boosted ||
        type == EmptyStateType.noListings ||
        type == EmptyStateType.forSale ||
        type == EmptyStateType.commercial);
    final effectiveSvg = customSvgPath ??
        (isPropertySection
            ? 'assets/images/empty_states/diginiwas-empty-state-vibrant.svg'
            : (type.svgPath.isNotEmpty
            ? type.svgPath
            : 'assets/images/empty_states/diginiwas-empty-state-vibrant.svg'));
    final isSvg = effectiveSvg.endsWith('.svg');

    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            isSvg
                ? SvgPicture.asset(effectiveSvg,
                width: 120.w, height: 85.h, fit: BoxFit.contain)
                : Image.asset(effectiveSvg,
                width: 85.w, height: 85.w, fit: BoxFit.contain),
            SizedBox(height: 8.h),
            Text(effectiveTitle,
                textAlign: TextAlign.center,
                style: _t(13.5, FontWeight.w600, _ink)),
            SizedBox(height: 3.h),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 290.w),
              child: Text(message,
                  textAlign: TextAlign.center,
                  style: _t(11, FontWeight.w400, _muted, h: 1.35)),
            ),
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: 8.h),
              _Tap(
                onTap: onAction,
                child: Container(
                  padding:
                  EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(color: _green, width: 1.2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(actionLabel, style: _t(11, FontWeight.w600, _green)),
                      SizedBox(width: 4.w),
                      Icon(Icons.arrow_forward_rounded,
                          size: 12.sp, color: _green),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  FEATURED / BOOSTED PROPERTIES
  // ---------------------------------------------------------------
  Widget _buildBoostedSection() {
    if (controller.isLoading.value || controller.boostedLoading.value) {
      return _sectionLoader(height: 190, cardWidth: 250.w);
    }
    final feedProps = controller.homeFeed.value?.boostedProperties ?? [];
    final standaloneProps =
        controller.boostedPropertiesData.value?.properties ?? [];
    final hasFeed = feedProps.isNotEmpty;

    if (!hasFeed && standaloneProps.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Ai Suggested Properties',
              leadingIcon: Icons.auto_awesome_outlined),
          _buildEmptySectionMessage(
            'Ai Suggested high-visibility properties will appear here when promoted.',
            title: 'No Ai Suggested Properties Yet',
            type: EmptyStateType.boosted,
            actionLabel: 'Explore All',
            onAction: () => controller.changeBottomNavIndex(1),
          ),
        ],
      );
    }

    final count = hasFeed ? feedProps.length : standaloneProps.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Trending Properties',
          leadingIcon: Icons.bolt_outlined,
          showViewAll: true,
          onViewAll: () => Get.to(() => ViewAllScreen(
            title: 'Trending Properties',
            type: ViewAllType.property,
            section: ViewAllSection.boosted,
            controller: controller,
            badgeLabel: 'Trending',
            badgeColor: const Color(0xFFE5A000),
          )),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          clipBehavior: Clip.none,
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(count, (index) {
              final dynamic item =
              hasFeed ? feedProps[index] : standaloneProps[index];
              final urls = _extractPropertyImages(item);
              final Map<String, dynamic> propertyJson = item.toJson();
              final id = propertyJson['_id']?.toString() ??
                  propertyJson['propertyId']?.toString();
              final heroTag = 'prop_trending_${id ?? index}_$index';
              return Padding(
                padding: EdgeInsets.only(right: index == count - 1 ? 0 : 12.w),
                child: SizedBox(
                  width: 255.w,
                  child: _PropertyCard(
                    revealDelay: (index > 5 ? 5 : index) * 70,
                    imageUrls: urls,
                    imageHeight: 135,
                    badgeLabel: 'Trending',
                    badgeIcon: Icons.bolt_rounded,
                    badgeColor: const Color(0xFFD97706),
                    borderColor: const Color(0xFFFDE68A),
                    title: item.title ?? 'Property',
                    subtitle: formatPropertyLocation(
                      locality: item.locality,
                      city: item.city,
                      address: item.address,
                      distanceKm: item.distanceKm,
                      sameCity: item.sameCity,
                    ),
                    typeText: _formatCardPropertyType(propertyJson),
                    priceText: formatPrice(item.price),
                    propertyId: id,
                    heroTag: heroTag,
                    controller: controller,
                    onTap: () => Get.toNamed(AppRoutes.propertyDetails,
                        arguments: {
                          'property': propertyJson,
                          'heroTag': heroTag,
                        }),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------
  //  EXPLORE MAP
  // ---------------------------------------------------------------
  Widget _buildExploreMap(BuildContext context) {
    if (controller.exploreLoading.value && controller.homeFeed.value == null) {
      return Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: _sectionLoader(height: 200));
    }

    final feed = controller.homeFeed.value;
    final Set<Marker> markers = {};
    LatLng? firstPropertyLocation;
    final pin = _pinIcon ??
        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);

    void addPropertyMarker(String id, double lat, double lng) {
      if (lat == 0.0 && lng == 0.0) return;
      firstPropertyLocation ??= LatLng(lat, lng);
      markers.add(Marker(
        markerId: MarkerId('prop_$id'),
        position: LatLng(lat, lng),
        icon: pin,
        anchor: const Offset(0.5, 0.5),
      ));
    }

    for (final p in (feed?.recommendedProperties ?? [])) {
      if (p.latitude != null && p.longitude != null) {
        addPropertyMarker(
            p.id ?? p.propertyId ?? '${p.latitude}_${p.longitude}',
            p.latitude!,
            p.longitude!);
      }
    }
    for (final p in (feed?.boostedProperties ?? [])) {
      if (p.latitude != null && p.longitude != null) {
        addPropertyMarker(
            p.id ?? p.propertyId ?? '${p.latitude}_${p.longitude}',
            p.latitude!,
            p.longitude!);
      }
    }

    LatLng center;
    if (controller.userCoordinates.value != null) {
      center = controller.userCoordinates.value!;
    } else if (feed?.location?.latitude != null &&
        feed?.location?.longitude != null) {
      final lat = double.tryParse(feed!.location!.latitude.toString()) ?? 0.0;
      final lng = double.tryParse(feed.location!.longitude.toString()) ?? 0.0;
      center = (lat != 0.0 && lng != 0.0)
          ? LatLng(lat, lng)
          : (firstPropertyLocation ?? const LatLng(28.6139, 77.2090));
    } else {
      center = firstPropertyLocation ?? const LatLng(28.6139, 77.2090);
    }

    final loc = controller.userCurrentLocation.value;
    final String title = loc.isNotEmpty &&
        loc != 'India' &&
        loc != 'Fetching location...'
        ? 'Properties near $loc'
        : (feed?.location?.city != null && feed!.location!.city!.isNotEmpty
        ? 'Properties near ${feed.location!.city}'
        : 'Properties Near You');

    void openMap() => Get.toNamed(AppRoutes.mapView);

    return _KeepAliveBox(
      child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Container(
        height: 205.h,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22.r),
          border: Border.all(color: _border),
          boxShadow: _cardShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21.r),
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: openMap,
                  child: AbsorbPointer(
                    child: GoogleMap(
                      initialCameraPosition:
                      CameraPosition(target: center, zoom: 13.0),
                      mapType: MapType.normal,
                      markers: markers,
                      myLocationEnabled: false,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      mapToolbarEnabled: false,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12.w,
                right: 12.w,
                bottom: 12.h,
                child: Container(
                  padding:
                  EdgeInsets.symmetric(horizontal: 14.w, vertical: 11.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10222B).withValues(alpha: 0.18),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _t(13, FontWeight.w700, _ink)),
                            Text(
                              markers.isNotEmpty
                                  ? '${markers.length} properties available on map'
                                  : 'Explore properties near your location',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _t(11, FontWeight.w400, _muted),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 10.w),
                      FluidSpringTap(
                        onTap: openMap,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 13.w, vertical: 8.h),
                          decoration: BoxDecoration(
                              color: _green,
                              borderRadius: BorderRadius.circular(11.r)),
                          child: Text('View Map',
                              style: _t(12, FontWeight.w700, Colors.white)),
                        ),
                      ),
                    ],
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

  String? _markerDistance(dynamic m) {
    try {
      final d = m.distanceKm ?? m.distance;
      if (d == null) return null;
      if (d is num) return '${d.toStringAsFixed(1)} km';
      final s = d.toString();
      return s.isEmpty ? null : (s.toLowerCase().contains('km') ? s : '$s km');
    } catch (_) {
      return null;
    }
  }

  Widget _buildMapAmenitiesList() {
    final markers = controller.exploreNearby.value?.map?.markers ?? [];
    if (markers.isEmpty) return const SizedBox.shrink();
    final shown = markers.take(3).toList();

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Container(
        padding: EdgeInsets.all(16.r),
        decoration: _card(r: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: 4.h),
              child: Text('Nearby Places & Amenities',
                  style: _t(14, FontWeight.w800, _ink)),
            ),
            ...List.generate(shown.length, (i) {
              final m = shown[i];
              final type = m.markerType ?? 'PLACE';
              final dist = _markerDistance(m);
              return Container(
                padding: EdgeInsets.symmetric(vertical: 11.h),
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : const Border(top: BorderSide(color: _line)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38.w,
                      height: 38.w,
                      decoration: BoxDecoration(
                        color: _softGreen,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child:
                      Icon(amenityIcon(type), size: 20.sp, color: _green),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.name ?? 'Location',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _t(13, FontWeight.w700, _ink)),
                          Text(_amenityLabel(type),
                              style: _t(11, FontWeight.w400, _muted)),
                        ],
                      ),
                    ),
                    if (dist != null)
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 8.w, vertical: 3.h),
                        decoration: BoxDecoration(
                          color: _softGreen,
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child:
                        Text(dist, style: _t(11, FontWeight.w700, _green)),
                      ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  NEW LISTINGS
  // ---------------------------------------------------------------
  Widget _buildNewListings() {
    if (controller.isLoading.value) return _sectionLoader(height: 240);
    final listings = controller.homeFeed.value?.newListings ?? [];
    if (listings.isEmpty) {
      return _buildEmptySectionMessage(
        'New properties are added daily. Tap below to browse all properties.',
        title: 'No New Listings Yet',
        type: EmptyStateType.noListings,
        actionLabel: 'Browse All',
        onAction: () => controller.changeBottomNavIndex(1),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      clipBehavior: Clip.none,
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(listings.length, (i) {
          final item = listings[i];
          final raw = item.toJson();
          final id = raw['_id']?.toString() ?? raw['propertyId']?.toString();
          final heroTag = 'prop_new_${id ?? i}_$i';
          return Padding(
            padding: EdgeInsets.only(right: i == listings.length - 1 ? 0 : 12.w),
            child: SizedBox(
              width: 250.w,
              child: NewListingCard(
                revealDelay: (i > 5 ? 5 : i) * 70,
                item: item,
                heroTag: heroTag,
                controller: controller,
                onTap: () => Get.toNamed(AppRoutes.propertyDetails,
                    arguments: {
                      'property': raw,
                      'heroTag': heroTag,
                    }),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  PROJECTS
  // ---------------------------------------------------------------
  Widget _popularCardShell({
    required Widget background,
    required String title,
    required String count,
    required VoidCallback onTap,
    int delay = 0,
  }) {
    return FluidSpringTap(
      onTap: onTap,
      child: Container(
        width: 235.w,
        height: 162.h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22.r),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10222B).withValues(alpha: 0.16),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22.r),
          child: Stack(
            children: [
              Positioned.fill(child: background),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.12),
                        const Color(0xFF10222B).withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 14.w,
                right: 14.w,
                bottom: 12.h,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _t(15, FontWeight.w800, Colors.white)),
                    Text(
                      count.isNotEmpty ? count : 'View project',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(
                          11.5, FontWeight.w400, Colors.white.withValues(alpha: 0.9)),
                    ),
                    SizedBox(height: 3.h),
                    Text('Explore all properties →',
                        style: _t(11, FontWeight.w700, _mint)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProjectsSection() {
    if (controller.isLoading.value) return _sectionLoader(height: 160);
    final projects = controller.homeFeed.value?.projects ?? [];
    if (projects.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      clipBehavior: Clip.none,
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        children: List.generate(projects.length, (idx) {
          final project = projects[idx];
          final propCount = project.propertyCount ?? 0;
          final countLabel =
              '$propCount ${propCount == 1 ? 'Property' : 'Properties'}';
          final loc = project.displayLocation;
          final subtitle = loc.isNotEmpty ? '$countLabel • $loc' : countLabel;

          return Padding(
            padding:
            EdgeInsets.only(right: idx == projects.length - 1 ? 0 : 12.w),
            child: _popularCardShell(
              background: _cachedImage(
                project.image,
                width: 235.w,
                height: 162.h,
                fallbackIcon: Icons.apartment_rounded,
              ),
              delay: (idx > 5 ? 5 : idx) * 70,
              title: project.title?.trim().isNotEmpty == true
                  ? project.title!.trim()
                  : 'Project',
              count: subtitle,
              onTap: () {
                final navId = project.navIdentifier;
                if (navId.isEmpty) {
                  _openProjectsViewAll();
                  return;
                }
                Get.to(() => ProjectDetailsScreen(
                  projectId: navId,
                  initialProject: project,
                  controller: controller,
                ));
              },
            ),
          );
        }),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  VERIFIED AGENTS
  // ---------------------------------------------------------------
  Widget _buildVerifiedAgent() {
    if (controller.isLoading.value) return _sectionLoader(height: 150);
    final agents = controller.homeFeed.value?.agents ?? [];
    if (agents.isEmpty) {
      return _buildEmptySectionMessage(
        'No registered agents found in this area yet.',
        title: 'No Verified Agents',
        type: EmptyStateType.agent,
      );
    }
    return _VerifiedAgentsList(
      agents: agents,
      cachedImageBuilder: _cachedImage,
      onProfileTap: _showAgentProfileBottomSheet,
      onWhatsApp: (agent) {
        final phone = (agent.contact?.phone ?? agent.phone ?? '').toString();
        _launchAgentWhatsApp(phone, (agent.name ?? 'Agent').toString());
      },
      onCall: (agent) {
        final phone = (agent.contact?.phone ?? agent.phone ?? '').toString();
        if (phone.isNotEmpty) _makeAgentCall(phone);
      },
    );
  }

  void _showAgentProfileBottomSheet(BuildContext context, dynamic agent) {
    final name = agent.name ?? 'Agent';
    final initial = name.trim().isNotEmpty
        ? name.trim().substring(0, 1).toUpperCase()
        : 'A';
    final avatar = agent.avatar;
    final businessName = agent.business?.businessName;
    final businessType = agent.business?.businessType;
    final gstin = agent.business?.gstin;
    final officeAddress = agent.business?.officeAddress;
    final role = agent.role ?? agent.accountType ?? '';
    final subtitle =
    (businessName != null && businessName.isNotEmpty) ? businessName : role;
    final distance = agent.distanceKm;
    final isVerified = agent.isVerified == true;
    final phone = agent.contact?.phone ?? agent.phone ?? '';
    final canCall = agent.contact?.canCall == true || phone.isNotEmpty;
    final reraStatus = agent.rera?.verificationStatus;
    final reraNumber = agent.rera?.registrationNumber;
    final serviceLocalities = agent.location?.serviceLocalities ?? [];

    Widget sectionLabel(String t) => Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(t, style: _t(13, FontWeight.w700, _ink)),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          minChildSize: 0.4,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 12.h, 16.w, 8.h),
                    child: Column(
                      children: [
                        Container(
                          width: 40.w,
                          height: 4.h,
                          decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(2.r)),
                        ),
                        SizedBox(height: 10.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Agent Profile Details',
                                style: _t(16, FontWeight.w700, _ink)),
                            IconButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              icon: Icon(Icons.close_rounded,
                                  size: 22.sp, color: _muted),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                      height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      physics: const ClampingScrollPhysics(),
                      padding: EdgeInsets.symmetric(
                          horizontal: 20.w, vertical: 16.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Column(
                              children: [
                                Stack(
                                  alignment: Alignment.bottomRight,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(40.r),
                                      child: (avatar != null &&
                                          avatar.isNotEmpty)
                                          ? Image.network(avatar,
                                          width: 80.w,
                                          height: 80.w,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              _largeInitialAvatar(initial))
                                          : _largeInitialAvatar(initial),
                                    ),
                                    if (isVerified)
                                      Container(
                                        width: 22.w,
                                        height: 22.w,
                                        decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle),
                                        child: Icon(Icons.verified_rounded,
                                            color: const Color(0xFF00A884),
                                            size: 20.sp),
                                      ),
                                  ],
                                ),
                                SizedBox(height: 12.h),
                                Text(name,
                                    style: _t(18, FontWeight.w700, _ink)),
                                SizedBox(height: 3.h),
                                Text(subtitle,
                                    textAlign: TextAlign.center,
                                    style: _t(11.5, FontWeight.w500, _muted)),
                                if (isVerified) ...[
                                  SizedBox(height: 10.h),
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 12.w, vertical: 5.h),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F7F2),
                                      borderRadius: BorderRadius.circular(20.r),
                                      border: Border.all(
                                          color: const Color(0xFFBCE7DA),
                                          width: 0.8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.verified_user_outlined,
                                            size: 13.sp, color: _green),
                                        SizedBox(width: 5.w),
                                        Text('DigiNiwas Verified Partner',
                                            style: _t(
                                                11, FontWeight.w600, _green)),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(height: 20.h),
                          Wrap(
                            spacing: 8.w,
                            runSpacing: 8.h,
                            alignment: WrapAlignment.center,
                            children: [
                              if (distance != null)
                                _tagBadge(
                                    '${distance is double ? distance.toStringAsFixed(1) : distance} km away'),
                              if (reraStatus != null)
                                _tagBadge('RERA: $reraStatus'),
                            ],
                          ),
                          if (businessName != null ||
                              businessType != null ||
                              (gstin != null && gstin.isNotEmpty) ||
                              (officeAddress != null &&
                                  officeAddress.isNotEmpty)) ...[
                            SizedBox(height: 18.h),
                            sectionLabel('Business Details'),
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8F9FA),
                                borderRadius: BorderRadius.circular(14.r),
                                border:
                                Border.all(color: const Color(0xFFEDF2F7)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (businessName != null &&
                                      businessName.isNotEmpty)
                                    Padding(
                                      padding: EdgeInsets.only(bottom: 4.h),
                                      child: Text('Company: $businessName',
                                          style:
                                          _t(11.5, FontWeight.w600, _ink)),
                                    ),
                                  if (businessType != null &&
                                      businessType.isNotEmpty)
                                    Padding(
                                      padding: EdgeInsets.only(bottom: 4.h),
                                      child: Text('Type: $businessType',
                                          style:
                                          _t(11, FontWeight.w400, _muted)),
                                    ),
                                  if (gstin != null && gstin.isNotEmpty)
                                    Padding(
                                      padding: EdgeInsets.only(bottom: 4.h),
                                      child: Text('GSTIN: $gstin',
                                          style:
                                          _t(11, FontWeight.w400, _muted)),
                                    ),
                                  if (officeAddress != null &&
                                      officeAddress.isNotEmpty)
                                    Text('Office: $officeAddress',
                                        style: _t(11, FontWeight.w400, _muted)),
                                ],
                              ),
                            ),
                          ],
                          if (reraNumber != null && reraNumber.isNotEmpty) ...[
                            SizedBox(height: 16.h),
                            sectionLabel('RERA Registration'),
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8F9FA),
                                borderRadius: BorderRadius.circular(14.r),
                                border:
                                Border.all(color: const Color(0xFFEDF2F7)),
                              ),
                              child: Text('Reg No: $reraNumber',
                                  style: _t(11.5, FontWeight.w600, _ink)),
                            ),
                          ],
                          if (serviceLocalities.isNotEmpty) ...[
                            SizedBox(height: 16.h),
                            sectionLabel('Service Localities'),
                            Wrap(
                              spacing: 8.w,
                              runSpacing: 8.h,
                              children: serviceLocalities
                                  .map<Widget>((l) => _tagBadge('$l'))
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    bottom: true,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 12.h),
                      color: Colors.white,
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(sheetContext).pop();
                                _launchAgentWhatsApp(phone, name);
                              },
                              icon: SvgPicture.asset(
                                'assets/icons/whatsapp.svg',
                                width: 18.sp,
                                height: 18.sp,
                              ),
                              label: Text('WhatsApp',
                                  style: _t(14, FontWeight.w700, _green)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _green,
                                side:
                                const BorderSide(color: _green, width: 1.5),
                                minimumSize: Size.fromHeight(42.h),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14.r)),
                              ),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: canCall && phone.isNotEmpty
                                  ? () {
                                Navigator.of(sheetContext).pop();
                                _makeAgentCall(phone);
                              }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _green,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                minimumSize: Size.fromHeight(42.h),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14.r)),
                              ),
                              icon: Icon(Icons.call_outlined, size: 18.sp),
                              label: Text('Call Agent',
                                  style:
                                  _t(14, FontWeight.w700, Colors.white)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _largeInitialAvatar(String initial) {
    return Container(
      width: 80.w,
      height: 80.w,
      decoration: const BoxDecoration(
          color: Color(0xFFA8E6CF), shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(initial, style: _t(26, FontWeight.w700, _navy)),
    );
  }

  Future<void> _makeAgentCall(String phone) async {
    final Uri url = Uri.parse('tel:$phone');
    if (await canLaunchUrl(url)) await launchUrl(url);
  }

  Future<void> _launchAgentWhatsApp(String phone, String name) async {
    final String clean = phone.replaceAll(RegExp(r'\D'), '');
    final Uri url = Uri.parse(
        'https://wa.me/$clean?text=Hello $name, I found your profile on DigiNiwas and want to connect.');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Widget _tagBadge(String label) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20.r)),
      child: Text(label,
          style: _t(10.5, FontWeight.w500, const Color(0xFF475569))),
    );
  }

  // ---------------------------------------------------------------
  //  FLOATING GLASS BOTTOM NAV
  // ---------------------------------------------------------------
  Widget _buildBottomNav() {
    return SafeArea(
      top: false,
      bottom: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14.w, 0, 14.w, 10.h),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              height: 66.h,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28.r),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10222B).withValues(alpha: 0.10),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28.r),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(28.r),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.90),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _navItem(
                            icon: Icons.home_rounded, label: 'Home', index: 0),
                        _navItem(
                            icon: Icons.explore_outlined,
                            label: 'Explore',
                            index: 1),
                        SizedBox(width: 62.w),
                        _navItem(
                            icon: Icons.favorite_border_rounded,
                            label: 'Saved',
                            index: 3),
                        _navItem(
                            icon: Icons.person_outline_rounded,
                            label: 'Profile',
                            index: 4),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: -22.h,
              child: _AiFab(onTap: () => controller.changeBottomNavIndex(2)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(
      {required IconData icon, required String label, required int index}) {
    final selected = controller.bottomNavIndex.value == index;
    const inactive = Color(0xFF5E7076);
    final color = selected ? _green : inactive;

    return InkWell(
      onTap: () => controller.changeBottomNavIndex(index),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: selected ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Icon(icon, color: color, size: 22.sp),
            ),
            SizedBox(height: 3.h),
            Text(
              label,
              style: _t(
                  11, selected ? FontWeight.w700 : FontWeight.w600, color),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  //  TESTIMONIALS
  // ---------------------------------------------------------------
  Widget _buildCommunityTestimonialsSection(BuildContext context) {
    return Obx(() {
      final items = controller.testimonials.toList();
      if (items.isEmpty) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('What Our Clients Say',
                    style: _t(16.5, FontWeight.w800, _ink)),
                Padding(
                  padding: EdgeInsets.only(top: 4.h, bottom: 12.h),
                  child: Text(
                    'Real experiences from people using DigiNiwas to discover, compare and move closer to their next property.',
                    style: _t(12, FontWeight.w400, _muted, h: 1.5),
                  ),
                ),
              ],
            ),
          ),
          TestimonialCarousel(items: items),
        ],
      );
    });
  }

  // ---------------------------------------------------------------
  //  FOLLOW US
  // ---------------------------------------------------------------
  Widget _buildFollowUsCard() {
    Widget social(String assetPath, String url) {
      return FluidSpringTap(
        onTap: () async {
          if (url.trim().isEmpty) return;
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        },
        child: Container(
          width: 40.w,
          height: 40.w,
          margin: EdgeInsets.only(left: 10.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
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
        : (AppConfig.hasSupportPhone
        ? 'https://wa.me/${AppConfig.supportPhone}'
        : 'https://wa.me/');
    final String igUrl = AppConfig.instagramUrl.isNotEmpty
        ? AppConfig.instagramUrl
        : 'https://instagram.com/diginiwas';
    final String liUrl = AppConfig.linkedinUrl.isNotEmpty
        ? AppConfig.linkedinUrl
        : 'https://linkedin.com/company/diginiwas';

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Container(
        padding: EdgeInsets.all(18.r),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B1B2E), Color(0xFF132D46)],
          ),
          borderRadius: BorderRadius.circular(22.r),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF10222B).withValues(alpha: 0.24),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Follow Us',
                    style: _t(12, FontWeight.w400,
                        Colors.white.withValues(alpha: 0.7))),
                SizedBox(height: 2.h),
                Text(
                    AppConfig.socialHandle.isNotEmpty
                        ? AppConfig.socialHandle
                        : '@diginiwas',
                    style: _t(17, FontWeight.w800, Colors.white)),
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
      ),
    );
  }

  // ---------------------------------------------------------------
  //  QUICK ACTIONS
  // ---------------------------------------------------------------
  Widget _buildQuickActions(BuildContext context) {
    Widget action(IconData icon, String title, String sub, VoidCallback onTap) {
      return FluidSpringTap(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(14.r),
          decoration: _card(r: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38.w,
                height: 38.w,
                decoration: BoxDecoration(
                    color: _softGreen,
                    borderRadius: BorderRadius.circular(12.r)),
                child: Icon(icon, color: _green, size: 22.sp),
              ),
              SizedBox(height: 10.h),
              Text(title, style: _t(13, FontWeight.w700, _ink)),
              Text(sub, style: _t(11, FontWeight.w400, _muted)),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 12.h),
          child: Text('Quick Actions', style: _t(16.5, FontWeight.w800, _ink)),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: GridView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12.w,
              mainAxisSpacing: 12.h,
              mainAxisExtent: 112.h,
            ),
            children: [
              action(Icons.chat_bubble_outline_rounded, 'Feedback',
                  'Share your thoughts', () => _showFeedbackDialog(context)),
              action(Icons.star_outline_rounded, 'Rate Us',
                  'Rate on Play Store', () => _showRateUsDialog(context)),
              action(Icons.share_outlined, 'Share', 'Invite your friends',
                      () async {
                    // ignore: deprecated_member_use
                    await Share.share(
                      'Find verified properties and connect with trusted partners on DigiNiwas! Download now: ${AppConfig.websiteUrl}',
                      subject: 'DigiNiwas Property Search',
                    );
                  }),
              action(Icons.headset_mic_outlined, 'Raise Support',
                  "We're here to help", () => _showSupportDialog(context)),
            ],
          ),
        ),
      ],
    );
  }

  void _showFeedbackDialog(BuildContext context) {
    int rating = 5;
    final textController = TextEditingController();

    Get.dialog(
      StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r)),
            title: Row(
              children: [
                Icon(Icons.rate_review_outlined, color: _green, size: 22.sp),
                SizedBox(width: 8.w),
                Text('Share Feedback', style: _t(16, FontWeight.w700, _navy)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How was your experience using DigiNiwas?',
                      style: _t(12, FontWeight.w400, Colors.grey.shade700)),
                  SizedBox(height: 12.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (i) {
                      return IconButton(
                        iconSize: 30.sp,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          i < rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: const Color(0xFFFFB800),
                        ),
                        onPressed: () => setState(() => rating = i + 1),
                      );
                    }),
                  ),
                  SizedBox(height: 12.h),
                  TextField(
                    controller: textController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Tell us how we can improve...',
                      hintStyle:
                      _t(11.5, FontWeight.w400, Colors.grey.shade400),
                      filled: true,
                      fillColor: const Color(0xFFF8F9FA),
                      contentPadding: EdgeInsets.all(12.w),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide:
                          const BorderSide(color: Color(0xFFE2E8F0))),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide:
                          const BorderSide(color: Color(0xFFE2E8F0))),
                      focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide:
                          const BorderSide(color: _green, width: 1.5)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(),
                child: Text('Cancel',
                    style: _t(14, FontWeight.w500, Colors.grey.shade600)),
              ),
              ElevatedButton(
                onPressed: () {
                  Get.back();
                  Get.snackbar(
                    'Feedback Received',
                    'Thank you for helping us improve DigiNiwas!',
                    snackPosition: SnackPosition.TOP,
                    backgroundColor: _green,
                    colorText: Colors.white,
                    margin: EdgeInsets.all(16.w),
                    borderRadius: 12.r,
                    duration: const Duration(seconds: 3),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r)),
                  padding:
                  EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                ),
                child: Text('Submit',
                    style: _t(14, FontWeight.w600, Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showRateUsDialog(BuildContext context) {
    Get.dialog(
      AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Column(
          children: [
            Icon(Icons.stars_rounded,
                color: const Color(0xFFFFB800), size: 48.sp),
            SizedBox(height: 8.h),
            Text('Enjoying DigiNiwas?', style: _t(16, FontWeight.w700, _navy)),
          ],
        ),
        content: Text(
          'Your ratings inspire us to provide verified properties and seamless services. Please take a moment to rate us!',
          textAlign: TextAlign.center,
          style: _t(12, FontWeight.w400, Colors.grey.shade700),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('Later',
                style: _t(14, FontWeight.w500, Colors.grey.shade600)),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              Get.snackbar(
                'Thank You!',
                'We truly appreciate your support and rating!',
                snackPosition: SnackPosition.TOP,
                backgroundColor: _green,
                colorText: Colors.white,
                margin: EdgeInsets.all(16.w),
                borderRadius: 12.r,
                duration: const Duration(seconds: 3),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _green,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r)),
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
            ),
            child: Text('Rate 5 Stars',
                style: _t(14, FontWeight.w600, Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showSupportDialog(BuildContext context) {
    Widget tile(IconData icon, Color fg, Color bg, String title, String sub,
        VoidCallback onTap) {
      return ListTile(
        leading: Container(
          padding: EdgeInsets.all(10.w),
          decoration: BoxDecoration(
              color: bg, borderRadius: BorderRadius.circular(12.r)),
          child: Icon(icon, color: fg, size: 20.sp),
        ),
        title: Text(title, style: _t(13, FontWeight.w600, _ink)),
        subtitle:
        Text(sub, style: _t(11, FontWeight.w400, Colors.grey.shade600)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
        onTap: onTap,
      );
    }

    Get.bottomSheet(
      Container(
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.headset_mic_rounded, color: _green, size: 24.sp),
                SizedBox(width: 10.w),
                Text('DigiNiwas Support', style: _t(16, FontWeight.w700, _navy)),
                const Spacer(),
                IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Get.back()),
              ],
            ),
            SizedBox(height: 14.h),
            Text('How would you like to connect with our support desk?',
                style: _t(12, FontWeight.w400, Colors.grey.shade600)),
            SizedBox(height: 18.h),
            if (AppConfig.supportEmail.isNotEmpty)
              tile(Icons.email_outlined, _green, const Color(0xFFE6F4EA),
                  'Email Support', AppConfig.supportEmail, () async {
                    Get.back();
                    final uri = Uri.parse(
                        'mailto:${AppConfig.supportEmail}?subject=Support%20Request%20-%20DigiNiwas');
                    if (await canLaunchUrl(uri)) await launchUrl(uri);
                  }),
            if (AppConfig.hasSupportPhone) ...[
              SizedBox(height: 8.h),
              tile(
                  Icons.phone_in_talk_outlined,
                  const Color(0xFF0284C7),
                  const Color(0xFFE0F2FE),
                  'Call Support Helpline',
                  AppConfig.supportHours.isNotEmpty
                      ? '+${AppConfig.supportPhone} (${AppConfig.supportHours})'
                      : '+${AppConfig.supportPhone}', () async {
                Get.back();
                final uri = Uri.parse('tel:+${AppConfig.supportPhone}');
                if (await canLaunchUrl(uri)) await launchUrl(uri);
              }),
            ],
            SizedBox(height: 12.h),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }
}

// ================================================================
//  EXPLORE MAP WRAPPER
// ================================================================
class ExploreMapViewScreen extends StatelessWidget {
  const ExploreMapViewScreen({super.key});

  @override
  Widget build(BuildContext context) => const BuyerMapScreen();
}

// ================================================================
//  SHARED PROPERTY CARD
// ================================================================
String _formatCardPropertyType(Map<String, dynamic> json, {String? bhk}) {
  final parts = <String>[];
  void addPart(dynamic raw) {
    final val = (raw ?? '').toString().trim();
    if (val.isEmpty || val.toLowerCase() == 'null') return;
    if (parts.any((p) => p.toLowerCase() == val.toLowerCase())) return;
    parts.add(val);
  }

  addPart(json['transactionType'] ?? json['transaction_type']);
  addPart(json['propertyType'] ??
      json['property_type'] ??
      json['subCategory'] ??
      json['type']);
  if (parts.length < 2) {
    addPart(json['category'] ?? json['propertyCategory']);
  }
  if (parts.length < 2 && bhk != null && bhk.trim().isNotEmpty) {
    addPart(bhk);
  }
  return parts.take(2).join(' · ');
}

class _PropertyCard extends StatefulWidget {
  final List<String> imageUrls;
  final double imageHeight;
  final String badgeLabel;
  final IconData badgeIcon;
  final Color badgeColor;
  final Color? borderColor;
  final String title;
  final String subtitle;
  final String? typeText;
  final String priceText;
  final String? propertyId;
  final BuyerHomeController controller;
  final VoidCallback onTap;
  final bool showButton;
  final int revealDelay;
  final String? heroTag;

  const _PropertyCard({
    required this.imageUrls,
    required this.imageHeight,
    required this.badgeLabel,
    required this.badgeIcon,
    this.badgeColor = _green,
    this.borderColor,
    required this.title,
    required this.subtitle,
    this.typeText,
    required this.priceText,
    required this.propertyId,
    required this.controller,
    required this.onTap,
    this.showButton = false,
    this.revealDelay = 0,
    this.heroTag,
  });

  @override
  State<_PropertyCard> createState() => _PropertyCardState();
}

class _PropertyCardState extends State<_PropertyCard>
    with WidgetsBindingObserver {
  late PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController();
    _startTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
    }
  }

  @override
  void didUpdateWidget(covariant _PropertyCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrls != widget.imageUrls) {
      _timer?.cancel();
      _currentPage = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.imageUrls.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (_pageController.hasClients) {
          _currentPage = (_currentPage + 1) % widget.imageUrls.length;
          _pageController.animateToPage(_currentPage,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOut);
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Widget _image(String? url) {
    final radius = BorderRadius.circular(16.r);
    return ImageCase(
      url: url,
      width: double.infinity,
      height: widget.imageHeight.h,
      fit: BoxFit.cover,
      fallbackIcon: Icons.home_work_rounded,
      borderRadius: radius,
    );
  }

  @override
  Widget build(BuildContext context) =>
      _Reveal(delay: widget.revealDelay, child: _buildCard());

  Widget _buildCard() {
    final urls = widget.imageUrls;
    return FluidSpringTap(
      onTap: widget.onTap,
      child: Container(
        padding: EdgeInsets.all(10.r),
        decoration: _card(
          r: 22,
          shadow: _cardShadow,
          borderColor: widget.borderColor,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16.r),
                  child: SizedBox(
                    height: widget.imageHeight.h,
                    width: double.infinity,
                    child: () {
                      final gallery = urls.isEmpty
                          ? _image(null)
                          : (urls.length == 1
                              ? _image(urls.first)
                              : PageView.builder(
                                  controller: _pageController,
                                  itemCount: urls.length,
                                  onPageChanged: (i) =>
                                      setState(() => _currentPage = i),
                                  itemBuilder: (context, i) => _image(urls[i]),
                                ));
                      if (widget.heroTag == null || widget.heroTag!.isEmpty) {
                        return gallery;
                      }
                      return Hero(
                        tag: widget.heroTag!,
                        flightShuttleBuilder:
                            AppPageTransitions.propertyHeroFlightShuttle,
                        child: gallery,
                      );
                    }(),
                  ),
                ),
                Positioned(
                  left: 10.w,
                  top: 10.h,
                  child: _ImageBadge(
                    label: widget.badgeLabel,
                    icon: widget.badgeIcon,
                    accentColor: widget.badgeColor,
                  ),
                ),
                Positioned(
                  right: 10.w,
                  top: 10.h,
                  child: _SaveHeart(
                      controller: widget.controller,
                      propertyId: widget.propertyId),
                ),
                Positioned(
                  right: 10.w,
                  bottom: 10.h,
                  child: Obx(() {
                    final propId = widget.propertyId ?? '';
                    final selected =
                    widget.controller.isCompareSelected(propId);
                    return GestureDetector(
                      onTap: () =>
                          widget.controller.toggleCompareProperty(propId),
                      child: Container(
                        padding: EdgeInsets.all(5.r),
                        decoration: BoxDecoration(
                          color: selected
                              ? _green
                              : Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(
                            color: selected
                                ? _green
                                : const Color(0xFFCBD5E1),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          selected
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                          size: 16.sp,
                          color: selected ? Colors.white : _ink,
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(4.w, 10.h, 4.w, 2.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(widget.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _t(14.5, FontWeight.w700, _ink, h: 1.25)),
                      ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(widget.priceText,
                          style: _t(17, FontWeight.w800, _green)),
                      if ((widget.typeText ?? '').trim().isNotEmpty) ...[
                        SizedBox(width: 6.w),
                        Flexible(
                          child: Text(widget.typeText!,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.fade,
                              style: _t(11.5, FontWeight.w600, _muted)),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 13.sp, color: _muted),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Text(widget.subtitle,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            style: _t(12, FontWeight.w500, _muted)),
                      ),
                    ],
                  ),
                  if (widget.showButton) ...[
                    SizedBox(height: 10.h),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(10.r),
                      decoration: BoxDecoration(
                        color: _green,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('VIEW DETAILS',
                              style: _t(12, FontWeight.w800, Colors.white)),
                          SizedBox(width: 6.w),
                          Icon(Icons.arrow_forward_ios_rounded,
                              size: 12.sp, color: Colors.white),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================
//  NEW LISTING CARD
// ================================================================
class NewListingCard extends StatelessWidget {
  final dynamic item;
  final BuyerHomeController controller;
  final VoidCallback onTap;
  final int revealDelay;
  final String? heroTag;

  const NewListingCard({
    super.key,
    this.revealDelay = 0,
    required this.item,
    required this.controller,
    required this.onTap,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final List<String> imageUrls =
    _HomeScreenState._extractPropertyImages(item);
    String? propertyId;
    Map<String, dynamic> rawJson = {};
    try {
      rawJson = item.toJson() as Map<String, dynamic>;
      propertyId =
          rawJson['_id']?.toString() ?? rawJson['propertyId']?.toString();
    } catch (_) {}

    return _PropertyCard(
      revealDelay: revealDelay,
      imageUrls: imageUrls,
      imageHeight: 140,
      badgeLabel: 'New',
      badgeIcon: Icons.auto_awesome_outlined,
      title: item.title ?? 'Property',
      subtitle: formatPropertyLocation(
        locality: item.locality,
        city: item.city,
        address: item.address,
        distanceKm: item.distanceKm,
        sameCity: item.sameCity,
      ),
      typeText: _formatCardPropertyType(rawJson),
      priceText: formatPrice(item.price),
      propertyId: propertyId,
      heroTag: heroTag,
      controller: controller,
      onTap: onTap,
    );
  }
}

// ================================================================
//  RECOMMENDED PROPERTY CARD
// ================================================================
class RecommendedPropertyCard extends StatelessWidget {
  final Map<String, dynamic> propertyJson;
  final String? title;
  final String? locality;
  final String? city;
  final String? bedrooms;
  final String? furnishing;
  final int? price;
  final List<String> imageUrls;
  final BuyerHomeController controller;
  final int revealDelay;
  final Widget Function(String? url,
      {required double width,
      required double height,
      BoxFit fit,
      IconData fallbackIcon,
      BorderRadius? borderRadius}) cachedImageBuilder;

  const RecommendedPropertyCard({
    super.key,
    this.revealDelay = 0,
    required this.propertyJson,
    required this.title,
    required this.locality,
    required this.city,
    required this.bedrooms,
    required this.furnishing,
    required this.price,
    required this.imageUrls,
    required this.controller,
    required this.cachedImageBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final propertyId = propertyJson['_id']?.toString() ??
        propertyJson['propertyId']?.toString();
    final loc = formatPropertyLocation(
      locality: locality,
      city: city,
      address: propertyJson['address']?.toString(),
      distanceKm: propertyJson['distanceKm'],
      sameCity: propertyJson['sameCity'] as bool?,
    );
    final pType = (propertyJson['propertyType'] ??
        propertyJson['type'] ??
        propertyJson['subCategory'] ??
        '')
        .toString()
        .toLowerCase();
    final cat = (propertyJson['category'] ?? '').toString().toLowerCase();
    final t = (title ?? propertyJson['title'] ?? '').toString().toLowerCase();
    final isPlot = cat.contains('plot') ||
        cat.contains('land') ||
        pType.contains('plot') ||
        pType.contains('land') ||
        t.contains('plot') ||
        t.contains('land');

    final bhk = isPlot
        ? ''
        : formatBedrooms(
      bedrooms,
      category: propertyJson['category']?.toString(),
      bathrooms: propertyJson['bathrooms'],
      propertyType: propertyJson['propertyType']?.toString(),
      title: title ?? propertyJson['title']?.toString(),
    );
    final effectiveImages = imageUrls.isNotEmpty
        ? imageUrls
        : _HomeScreenState._extractPropertyImages(propertyJson);

    return SizedBox(
      width: 255.w,
      child: _PropertyCard(
        revealDelay: revealDelay,
        imageUrls: effectiveImages,
        imageHeight: 150,
        badgeLabel: 'Verified',
        badgeIcon: Icons.check_rounded,
        title: title ?? '',
        subtitle: loc,
        typeText: _formatCardPropertyType(propertyJson, bhk: bhk),
        priceText: formatPrice(price),
        propertyId: propertyId,
        heroTag: propertyId != null && propertyId.isNotEmpty
            ? 'prop_rec_$propertyId'
            : null,
        controller: controller,
        showButton: false,
        onTap: () => Get.toNamed(AppRoutes.propertyDetails,
            arguments: {
              'property': propertyJson,
              if (propertyId != null && propertyId.isNotEmpty)
                'heroTag': 'prop_rec_$propertyId',
            }),
      ),
    );
  }
}

// ================================================================
//  VERIFIED AGENT CARD
// ================================================================
class AutoSlideAgentCard extends StatelessWidget {
  final dynamic agent;
  final String initial;
  final Widget Function(String? url,
      {required double width,
      required double height,
      BoxFit fit,
      IconData fallbackIcon,
      BorderRadius? borderRadius}) cachedImageBuilder;
  final Function(BuildContext, dynamic) onProfileTap;
  final VoidCallback? onWhatsApp;
  final VoidCallback? onCall;
  final int revealDelay;

  const AutoSlideAgentCard({
    super.key,
    this.revealDelay = 0,
    required this.agent,
    required this.initial,
    required this.cachedImageBuilder,
    required this.onProfileTap,
    this.onWhatsApp,
    this.onCall,
  });

  dynamic _read(dynamic Function() f) {
    try {
      return f();
    } catch (_) {
      return null;
    }
  }

  Widget _pill(String text, Color bg, Color fg) => Container(
    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
    decoration: BoxDecoration(
        color: bg, borderRadius: BorderRadius.circular(999)),
    child: Text(text, maxLines: 1, style: _t(10, FontWeight.w700, fg)),
  );

  Widget _btn({
    required BuildContext context,
    IconData? icon,
    String? svgAsset,
    required String label,
    required bool filled,
    required VoidCallback onTap,
  }) {
    final fg = filled ? Colors.white : _green;
    return Expanded(
      child: FluidSpringTap(
        onTap: onTap,
        child: Container(
          height: 42.h,
          decoration: BoxDecoration(
            color: filled ? _green : Colors.white,
            borderRadius: BorderRadius.circular(14.r),
            border: filled ? null : Border.all(color: _green, width: 1.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (svgAsset != null)
                SvgPicture.asset(
                  svgAsset,
                  width: 18.sp,
                  height: 18.sp,
                )
              else if (icon != null)
                Icon(icon, size: 18.sp, color: fg),
              SizedBox(width: 8.w),
              Text(label, style: _t(14, FontWeight.w700, fg)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final distance = _read(() => agent.distanceKm);
    final rera = _read(() => agent.rera?.verificationStatus);
    final hasAvatar = (agent.avatar?.isNotEmpty == true);
    final distText = distance == null
        ? null
        : '${distance is num ? distance.toStringAsFixed(1) : distance} km away';

    return FluidSpringTap(
      onTap: () => onProfileTap(context, agent),
      child: Container(
        width: 300.w,
        padding: EdgeInsets.all(14.r),
        decoration: _card(r: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ClipOval(
                  child: hasAvatar
                      ? cachedImageBuilder(agent.avatar,
                      width: 52.w,
                      height: 52.w,
                      fallbackIcon: Icons.person)
                      : Container(
                    width: 52.w,
                    height: 52.w,
                    color: const Color(0xFFCFE4DD),
                    alignment: Alignment.center,
                    child: Icon(Icons.person_outline_rounded,
                        size: 26.sp, color: _green),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(agent.name ?? 'Agent',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _t(15, FontWeight.w700, _ink)),
                      if (agent.isVerified == true) ...[
                        SizedBox(height: 3.h),
                        Row(
                          children: [
                            Icon(Icons.verified_user_outlined,
                                size: 14.sp, color: _green),
                            SizedBox(width: 4.w),
                            Flexible(
                              child: Text('DigiNiwas Verified Partner',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _t(11, FontWeight.w700, _green)),
                            ),
                          ],
                        ),
                      ],
                      if (distText != null || rera != null) ...[
                        SizedBox(height: 6.h),
                        Wrap(
                          spacing: 6.w,
                          runSpacing: 4.h,
                          children: [
                            if (distText != null)
                              _pill(distText, _chipGrey,
                                  const Color(0xFF41555B)),
                            if (rera != null)
                              _pill('RERA: $rera', _softGreen, _green),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            Row(
              children: [
                _btn(
                  context: context,
                  svgAsset: 'assets/icons/whatsapp.svg',
                  label: 'WhatsApp',
                  filled: false,
                  onTap: onWhatsApp ?? () => onProfileTap(context, agent),
                ),
                SizedBox(width: 10.w),
                _btn(
                  context: context,
                  icon: Icons.call_outlined,
                  label: 'Call Agent',
                  filled: true,
                  onTap: onCall ?? () => onProfileTap(context, agent),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VerifiedAgentsList extends StatelessWidget {
  const _VerifiedAgentsList({
    required this.agents,
    required this.cachedImageBuilder,
    required this.onProfileTap,
    this.onWhatsApp,
    this.onCall,
  });

  final List<dynamic> agents;
  final Widget Function(String? url,
      {required double width,
      required double height,
      BoxFit fit,
      IconData fallbackIcon,
      BorderRadius? borderRadius}) cachedImageBuilder;
  final void Function(BuildContext, dynamic) onProfileTap;
  final void Function(dynamic agent)? onWhatsApp;
  final void Function(dynamic agent)? onCall;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      clipBehavior: Clip.none,
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(agents.length, (i) {
          final agent = agents[i];
          final initial = (agent.name?.trim().isNotEmpty == true)
              ? agent.name!.trim().substring(0, 1).toUpperCase()
              : 'A';
          return Padding(
            padding: EdgeInsets.only(right: i == agents.length - 1 ? 0 : 12.w),
            child: AutoSlideAgentCard(
              revealDelay: (i > 5 ? 5 : i) * 70,
              agent: agent,
              initial: initial,
              cachedImageBuilder: cachedImageBuilder,
              onProfileTap: (ctx, ag) => onProfileTap(ctx, ag),
              onWhatsApp: onWhatsApp == null ? null : () => onWhatsApp!(agent),
              onCall: onCall == null ? null : () => onCall!(agent),
            ),
          );
        }),
      ),
    );
  }
}

// ================================================================
//  FUTURE ECOSYSTEM
// ================================================================
class FutureEcosystemWidget extends StatelessWidget {
  const FutureEcosystemWidget({super.key});

  static const _services = [
    (
    Icons.apartment_outlined,
    'Property Mgmt',
    'End-to-end property management services.',
    false
    ),
    (
    Icons.build_outlined,
    'Maintenance',
    'Reliable maintenance services at your doorstep.',
    false
    ),
    (
    Icons.groups_outlined,
    'Tenant Support',
    'Quick tenant support and issue resolution.',
    false
    ),
    (
    Icons.currency_rupee_rounded,
    'Rent Collection',
    'Hassle-free rent collection and tracking.',
    true
    ),
    (
    Icons.shopping_cart_outlined,
    'Groceries',
    'Daily groceries delivered to your home.',
    false
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Container(
        padding: EdgeInsets.all(18.r),
        decoration: _card(r: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                  color: _green, borderRadius: BorderRadius.circular(999)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.hub_outlined, size: 14.sp, color: Colors.white),
                  SizedBox(width: 6.w),
                  Text('FUTURE ECOSYSTEM',
                      style: _t(10, FontWeight.w800, Colors.white, ls: 0.6)),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            Text('Beyond Properties, Endless Possibilities.',
                style: _t(19, FontWeight.w800, _ink, h: 1.25)),
            Padding(
              padding: EdgeInsets.only(top: 8.h, bottom: 6.h),
              child: Text(
                'DigiNiwas is building an ecosystem that makes life easier for customers and helps businesses grow together.',
                style: _t(12, FontWeight.w400, _muted, h: 1.5),
              ),
            ),
            ..._services.map((s) {
              final (icon, title, desc, filled) = s;
              return Container(
                padding: EdgeInsets.symmetric(vertical: 12.h),
                decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: _line))),
                child: Row(
                  children: [
                    Container(
                      width: 40.w,
                      height: 40.w,
                      decoration: BoxDecoration(
                          color: _softGreen,
                          borderRadius: BorderRadius.circular(12.r)),
                      child: Icon(icon, color: _green, size: 22.sp),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: _t(13, FontWeight.w700, _ink)),
                          Text(desc,
                              style: _t(11, FontWeight.w400, _muted, h: 1.4)),
                        ],
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Container(
                      padding:
                      EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: filled ? _green : _chipGrey,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('Coming Soon',
                          style: _t(10, FontWeight.w700,
                              filled ? Colors.white : _muted)),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ================================================================
//  TESTIMONIALS
// ================================================================
class TestimonialCarousel extends StatelessWidget {
  final List<TestimonialModel> items;
  const TestimonialCarousel({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      clipBehavior: Clip.none,
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(items.length, (i) {
          final t = items[i];
          return Padding(
            padding: EdgeInsets.only(right: i == items.length - 1 ? 0 : 12.w),
            child: FluidSpringTap(
              child: Container(
                width: 290.w,
                padding: EdgeInsets.all(16.r),
                decoration: _card(r: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        5,
                            (_) => Padding(
                          padding: EdgeInsets.only(right: 3.w),
                          child: Icon(Icons.star_rounded,
                              size: 14.sp, color: const Color(0xFFF2A33A)),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                      child: Text(t.review,
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                          style: _t(13, FontWeight.w400, _ink, h: 1.5)),
                    ),
                    Text(t.name, style: _t(13, FontWeight.w700, _ink)),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ================================================================
//  MOTION & FAB HELPERS
// ================================================================
class _Reveal extends StatefulWidget {
  final Widget child;
  final int delay;
  final double dy;
  const _Reveal({super.key, required this.child, this.delay = 0, this.dy = 22});

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 480));
  late final Animation<double> _a =
  CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _timer;
  ScrollableState? _sc;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    if (widget.delay <= 0) {
      _c.forward();
    } else {
      _timer = Timer(Duration(milliseconds: widget.delay), () {
        if (mounted && !_hidden) _c.forward();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final n = Scrollable.maybeOf(context);
    if (!identical(n, _sc)) {
      _sc?.position.removeListener(_check);
      _sc = n;
      _sc?.position.addListener(_check);
    }
  }

  @override
  void deactivate() {
    _sc?.position.removeListener(_check);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _sc?.position.addListener(_check);
  }

  void _check() {
    if (!mounted || _sc == null) return;
    try {
      if (!context.mounted) return;
      final ro = context.findRenderObject();
      final scContext = _sc?.context;
      if (scContext == null || !scContext.mounted) return;
      final vo = scContext.findRenderObject();
      if (ro is! RenderBox || vo is! RenderBox) return;
      if (!ro.attached || !vo.attached || !ro.hasSize || !vo.hasSize) return;
      final item = ro.localToGlobal(Offset.zero) & ro.size;
      final view = vo.localToGlobal(Offset.zero) & vo.size;
      final far = !item.overlaps(view.inflate(60));
      final near = item.overlaps(view.deflate(30));
      if (far && !_hidden) {
        _hidden = true;
        _timer?.cancel();
        _c.value = 0;
      } else if (_hidden && near) {
        _hidden = false;
        _c.forward(from: 0);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _sc?.position.removeListener(_check);
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _a.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - _a.value) * widget.dy),
          child: child,
        ),
      ),
    );
  }
}

class _Tap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double hoverScale;
  const _Tap({
    required this.child,
    this.onTap,
    this.hoverScale = 1.02,
  });

  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
  static const double _pressScale = 0.97;
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final scale = _down ? _pressScale : (_hover ? widget.hoverScale : 1.0);
    return MouseRegion(
      cursor:
      widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

class _AiFab extends StatelessWidget {
  final VoidCallback onTap;
  const _AiFab({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final size = 62.w;
    return _Tap(
      onTap: onTap,
      hoverScale: 1.04,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A5C4A).withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
          border: Border.all(color: _green.withValues(alpha: 0.18), width: 1.5),
        ),
        child: Center(
          child: Image.asset(
            'assets/images/niwas_ai_icon.png',
            width: 42.w,
            height: 32.h,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

class _KeepAliveBox extends StatefulWidget {
  final Widget child;

  const _KeepAliveBox({required this.child});

  @override
  State<_KeepAliveBox> createState() => _KeepAliveBoxState();
}

class _KeepAliveBoxState extends State<_KeepAliveBox>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}