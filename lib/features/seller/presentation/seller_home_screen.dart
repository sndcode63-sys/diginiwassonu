import 'dart:async';
import 'package:diginiwas/features/seller/presentation/seller_insights.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/routes/app_transitions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';
import '../controllers/seller_controller.dart';
import '../models/seller_home_feed_model.dart';
import '../../buyer/controllers/buyer_home_controller.dart';
import '../../buyer/presentation/widgets/service_stories_section.dart';
import 'add_property_flow_screen.dart';
import 'my_partner.dart';
import 'my_property_seller.dart';
import 'seller_notifications_screen.dart';
import 'seller_profile_screen.dart';
import 'seller_view_listing.dart';

enum _ListingStatus { live, draft, sold, review }

class SellerHomeScreen extends StatefulWidget {
  const SellerHomeScreen({super.key});

  @override
  State<SellerHomeScreen> createState() => _SellerHomeScreenState();
}

class _SellerHomeScreenState extends State<SellerHomeScreen> {
  int _currentIndex = 0;

  late final SellerController _controller;
  late final BuyerHomeController _buyerHomeController;
  late final List<Widget> _screens;

  final ValueNotifier<String?> _propertiesTabRequest = ValueNotifier<String?>(null);

  static const Color _navy = Color(0xFF0C233B);
  static const Color _mintBg = Color(0xFFF3FBF7);
  static const Color _mintBorder = Color(0xFFD5EEE2);
  static const Color _green = Color(0xFF0B7A4B);
  static const Color _darkGreen = Color(0xFF065F46);

  static const List<int> _navScreenIndex = [0, 1, 3, 4];
  final Set<int> _visitedTabs = {0};

  @override
  void initState() {
    super.initState();
    final initialTab = (Get.arguments is Map && Get.arguments['tab'] != null)
        ? (Get.arguments['tab'] as int)
        : 0;
    _currentIndex = initialTab;
    _visitedTabs.add(initialTab);
    _controller = Get.isRegistered<SellerController>(tag: 'sellerHome')
        ? Get.find<SellerController>(tag: 'sellerHome')
        : Get.put(SellerController(), tag: 'sellerHome');
    _buyerHomeController = Get.isRegistered<BuyerHomeController>()
        ? Get.find<BuyerHomeController>()
        : Get.put(BuyerHomeController(), permanent: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.properties.isEmpty) {
        _controller.loadSellerHome();
      }
      if (mounted) {
        _buyerHomeController.loadCmsServices();
        if ((_buyerHomeController.homeFeed.value?.banners ?? []).isEmpty) {
          _buyerHomeController.loadHomeFeed();
        }
      }
    });

    _screens = [
      _buildHomeBodyContent(),
      MyPropertiesScreen(
        tabRequest: _propertiesTabRequest,
        onNavigateTab: _goToTab,
      ),
      MyPartnerScreen(
        onNavigateTab: (index) => setState(() => _currentIndex = index),
      ),
      SellerInsightsScreen(onNavigateTab: _goToTab),
      SellerProfileScreen(
        onNavigateTab: (index) => setState(() => _currentIndex = index),
      ),
    ];
  }

  @override
  void dispose() {
    _propertiesTabRequest.dispose();
    Get.delete<SellerController>(tag: 'sellerHome');
    super.dispose();
  }

  void _goToTab(int index) {
    _visitedTabs.add(index);
    setState(() => _currentIndex = index);
  }

  void _openPropertiesFiltered(String tabKey) {
    _visitedTabs.add(1);
    setState(() => _currentIndex = 1);
    _propertiesTabRequest.value = null;
    _propertiesTabRequest.value = tabKey;
  }

  // ---------------------------------------------------------------------
  // WHATSAPP ADD PROPERTY BOTTOM SHEET
  // ---------------------------------------------------------------------
  void _showAddPropertySheet() {
    Get.bottomSheet(
      Container(
        constraints: BoxConstraints(maxHeight: Get.height * 0.92),
        decoration: BoxDecoration(
          color: _mintBg,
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
                _sheetButton(
                  label: 'Continue on WhatsApp',
                  icon: Icons.chat_rounded,
                  filled: true,
                  onTap: () async {
                    Get.back();
                    await _openListingWhatsApp();
                  },
                ),
                SizedBox(height: 10.h),
                _sheetButton(
                  label: 'Add Manually Instead',
                  icon: Icons.edit_outlined,
                  filled: false,
                  onTap: () {
                    Get.back();
                    Get.toNamed(AppRoutes.addProperty);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
    );
  }

  Widget _sheetButton({
    required String label,
    required IconData icon,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 48.h,
      child: ElevatedButton.icon(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: filled ? _green : Colors.white,
          foregroundColor: filled ? Colors.white : _navy,
          elevation: filled ? 2 : 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14.r),
            side: filled
                ? BorderSide.none
                : const BorderSide(color: _mintBorder, width: 1.2),
          ),
        ),
        icon: Icon(icon, size: 18.sp),
        label: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12.5.sp,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Future<void> _openListingWhatsApp() async {
    const phone = '919785322270';
    final uri = Uri.parse(
        'https://wa.me/$phone?text=Hello%20DigiNiwas,%20I%20want%20to%20list%20my%20property.%20Here%20are%20the%20details:');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      AppToast.error(context, 'Could not open WhatsApp.');
    }
  }

  // ---------------------------------------------------------------------
  // PROPERTY PREVIEW BOTTOM SHEET (Home Card Tap -> View Listing Sheet)
  // ---------------------------------------------------------------------
  void _showPropertyPreviewSheet(
      Map p,
      SellerPropertyBrief? brief,
      _ListingStatus status,
      String? rawStatus,
      ) {
    final title = (brief?.title.isNotEmpty ?? false)
        ? brief!.title
        : _firstString(p, ['title', 'propertyTitle', 'name']) ?? 'Untitled property';
    final location = _locationOf(p);
    final price = _formatPrice(_extractPriceValue(p, brief));
    final views = (brief != null && brief.views > 0)
        ? brief.views
        : _count(p, ['views', 'viewCount', 'viewsCount']);
    final inquiries = _count(
        p, ['inquiries', 'inquiryCount', 'inquiriesCount', 'leadsCount', 'leads']);
    final likes = (brief != null && brief.saves > 0)
        ? brief.saves
        : _count(p, [
      'likes',
      'likesCount',
      'favorites',
      'favourites',
      'favouritesCount',
      'saves'
    ]);
    final imageUrl = brief?.imageUrl ?? _firstImage(p);
    final area = brief?.area ?? _firstString(p, ['area', 'builtUpArea', 'carpetArea']);
    final bhk = brief?.bhkLabel ?? _firstString(p, ['bhkLabel', 'bhk', 'bedrooms']);

    final String? assignedPartner = (brief?.partnerName != null &&
            brief!.partnerName!.trim().isNotEmpty &&
            brief.partnerName != 'DigiNiwas Partner')
        ? brief.partnerName!.trim()
        : (_firstString(p, ['partnerName', 'agentName']) ??
            (p['partner'] is Map
                ? _firstString(p['partner'] as Map, ['name', 'fullName', 'firmName'])
                : null) ??
            (p['assignedPartner'] is Map
                ? _firstString(p['assignedPartner'] as Map, ['name', 'fullName', 'firmName'])
                : null));
    final bool hasAssignedPartner = assignedPartner != null && assignedPartner.isNotEmpty;

    Get.bottomSheet(
      Container(
        constraints: BoxConstraints(maxHeight: Get.height * 0.85),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
          border: Border.all(color: _mintBorder, width: 1.2),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 20.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40.w,
                    height: 4.h,
                    margin: EdgeInsets.only(bottom: 14.h),
                    decoration: BoxDecoration(
                      color: _mintBorder,
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                ),
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18.r),
                      child: ImageCase(
                        url: imageUrl,
                        width: double.infinity,
                        height: 175.h,
                        fit: BoxFit.cover,
                        fallbackIcon: Icons.apartment_rounded,
                      ),
                    ),
                    Positioned(
                      top: 10.h,
                      left: 10.w,
                      child: _statusChip(status, rawStatus: rawStatus),
                    ),
                    Positioned(
                      top: 8.h,
                      right: 8.w,
                      child: GestureDetector(
                        onTap: () => Get.back(),
                        child: Container(
                          padding: EdgeInsets.all(6.r),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.close_rounded,
                              color: Colors.white, size: 18.sp),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 14.h),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 16.5.sp,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                          height: 1.25,
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Text(
                      price,
                      style: GoogleFonts.poppins(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w800,
                        color: _green,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 5.h),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        size: 14.sp, color: AppColors.textSecondary),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        location,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                if ((bhk != null && bhk.isNotEmpty) ||
                    (area != null && area.isNotEmpty)) ...[
                  SizedBox(height: 6.h),
                  Text(
                    [if (bhk != null && bhk.isNotEmpty) bhk, if (area != null && area.isNotEmpty) area].join(' • '),
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: _darkGreen,
                    ),
                  ),
                ],
                SizedBox(height: 10.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: hasAssignedPartner ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14.r),
                    border: Border.all(
                      color: hasAssignedPartner ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(7.r),
                        decoration: BoxDecoration(
                          color: hasAssignedPartner ? const Color(0xFFDCFCE7) : const Color(0xFFEDF2F7),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          hasAssignedPartner ? Icons.handshake_rounded : Icons.person_search_rounded,
                          size: 15.sp,
                          color: hasAssignedPartner ? const Color(0xFF15803D) : const Color(0xFF64748B),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Assigned DigiNiwas Partner',
                              style: GoogleFonts.poppins(
                                fontSize: 9.5.sp,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            Text(
                              hasAssignedPartner ? assignedPartner : 'Not assigned yet (Matching in progress)',
                              style: GoogleFonts.poppins(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                                color: hasAssignedPartner ? const Color(0xFF15803D) : _navy,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 14.h),
                Container(
                  padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 10.w),
                  decoration: BoxDecoration(
                    color: _mintBg,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: _mintBorder, width: 1.0),
                  ),
                  child: Row(
                    children: [
                      _sheetStatBox(Icons.remove_red_eye_outlined, '$views', 'Views'),
                      _sheetVerticalDivider(),
                      _sheetStatBox(Icons.chat_bubble_outline_rounded, '$inquiries', 'Enquiries'),
                      _sheetVerticalDivider(),
                      _sheetStatBox(Icons.favorite_border_rounded, '$likes', 'Saves'),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44.h,
                        child: OutlinedButton(
                          onPressed: () {
                            Get.back();
                            _openPropertiesFiltered('all');
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: _darkGreen, width: 1.3),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22.r),
                            ),
                          ),
                          child: Text(
                            'Manage Listing',
                            style: GoogleFonts.poppins(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w700,
                              color: _darkGreen,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: SizedBox(
                        height: 44.h,
                        child: ElevatedButton(
                          onPressed: () {
                            Get.back();
                            if (brief != null) {
                              _openSellerPropertyDetails(
                                  brief.raw ?? const {}, brief);
                            } else {
                              _openPropertiesFiltered('all');
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _darkGreen,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22.r),
                            ),
                          ),
                          child: Text(
                            'View Full Details',
                            style: GoogleFonts.poppins(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
    );
  }

  Widget _sheetStatBox(IconData icon, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15.sp, color: _darkGreen),
              SizedBox(width: 5.w),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
            ],
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheetVerticalDivider() => Container(
    width: 1,
    height: 26.h,
    color: _mintBorder,
  );

  @override
  Widget build(BuildContext context) {
    _visitedTabs.add(_currentIndex);
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: [
          for (var i = 0; i < _screens.length; i++)
            _visitedTabs.contains(i) ? _screens[i] : const SizedBox.shrink(),
        ],
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton(
              heroTag: 'seller_home_fab',
              backgroundColor: _darkGreen,
              foregroundColor: Colors.white,
              elevation: 4,
              shape: const CircleBorder(),
              onPressed: _showQuickActionMenu,
              child: Icon(Icons.add_rounded, size: 28.sp),
            )
          : null,
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  // ---------------------------------------------------------------------
  // HOME BODY (No search bar; deeper curved header with Greeting inside)
  // ---------------------------------------------------------------------
  Widget _buildHomeBodyContent() {
    return Obx(() {
      final isFirstLoad =
          _controller.isHomeLoading.value && _controller.sellerProfile.value == null;

      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          await Future.wait([
            _controller.loadSellerHome(silent: true),
            _buyerHomeController.loadCmsServices(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          padding: EdgeInsets.only(bottom: AppLayout.tabShellBottom(context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Deeper Curved Emerald Header with Logo, Bell & Greeting inside
              SellerWaveHeader(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 34.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeaderRow(),
                      SizedBox(height: 16.h),
                      _buildHeaderGreeting(),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 12.h),

              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: isFirstLoad
                    ? _buildHomeSkeleton()
                    : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_controller.homeError.value.isNotEmpty) ...[
                      _buildErrorBanner(),
                      SizedBox(height: 14.h),
                    ],
                    StaggeredSlideEntrance(
                      index: 0,
                      child: _buildHeroBanner(),
                    ),
                    SizedBox(height: 16.h),
                    StaggeredSlideEntrance(
                      index: 1,
                      child: _buildStatRow(),
                    ),
                    SizedBox(height: 16.h),
                    ServiceStoriesSection(
                      controller: _buyerHomeController,
                      horizontalPadding: 0,
                    ),
                    SizedBox(height: 16.h),
                    StaggeredSlideEntrance(
                      index: 2,
                      child: _buildMyPropertiesSection(),
                    ),
                    SizedBox(height: 10.h),
                    StaggeredSlideEntrance(
                      index: 3,
                      child: _buildExplorePropertiesFullButton(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildHeaderRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const DigiNiwasWhiteBrandLogo(height: 36),
        GestureDetector(
          onTap: () async {
            await Get.to(() => const SellerNotificationsScreen());
            _controller.fetchNotifications(silent: true);
          },
          child: Obx(() {
            final unread = _controller.unreadNotificationsCount.value;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 38.w,
                  height: 38.w,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(Icons.notifications_rounded, color: _navy, size: 20.sp),
                ),
                if (unread > 0)
                  Positioned(
                    top: -3.h,
                    right: -2.w,
                    child: Container(
                      constraints: BoxConstraints(minWidth: 17.w, minHeight: 17.w),
                      padding: EdgeInsets.symmetric(horizontal: 4.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ],
    );
  }

  String _greetingWord() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  // Greeting placed cleanly inside the curved emerald header
  Widget _buildHeaderGreeting() {
    final fullName = (_controller.sellerProfile.value?.name ?? '').trim();
    final first = fullName.isEmpty ? '' : fullName.split(RegExp(r'\s+')).first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          first.isEmpty ? '${_greetingWord()} 👋' : '${_greetingWord()}, $first 👋',
          style: GoogleFonts.poppins(
            fontSize: 20.sp,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.2,
          ),
        ),
        SizedBox(height: 3.h),
        Text(
          "Here's how your properties are doing today",
          style: GoogleFonts.poppins(
            fontSize: 11.5.sp,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFD1FAE5),
          ),
        ),
      ],
    );
  }

  void _showQuickActionMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
          child: Container(
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  leading: Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F3EF),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(Icons.rocket_launch_rounded, color: _darkGreen, size: 22.sp),
                  ),
                  title: Text(
                    'Promote your property',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                  subtitle: Text(
                    'Request your partner to promote the property',
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _currentIndex = 1);
                  },
                ),
                Divider(height: 8.h, color: const Color(0xFFE2E8F0)),
                ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  leading: Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F3EF),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(Icons.add_home_work_rounded, color: _darkGreen, size: 22.sp),
                  ),
                  title: Text(
                    'Add a property',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                  subtitle: Text(
                    'List a new property',
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    Get.to(() => const AddPropertyFlowScreen());
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // HERO BANNER: Uses rotating banner API images with assets/images/img.png fallback
  // ---------------------------------------------------------------------
  Widget _buildHeroBanner() {
    return Obx(() {
      final feedBanners = (_buyerHomeController.homeFeed.value?.banners ?? const [])
          .map((b) => ImageCase.sanitizeUrl(b.image?.trim() ?? '') ?? (b.image?.trim() ?? ''))
          .where((u) => u.isNotEmpty)
          .toList();
      final adBanners = _buyerHomeController.cmsServices
          .map((s) => ImageCase.sanitizeUrl(s.heroImage.trim()) ?? s.heroImage.trim())
          .where((u) => u.isNotEmpty && !u.toLowerCase().endsWith('.mp4'))
          .toList();
      final bannerUrls = <String>{...feedBanners, ...adBanners}.toList();

      return Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22.r),
          color: const Color(0xFF0A4D3C),
          boxShadow: [
            BoxShadow(
              color: _darkGreen.withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: _SellerBannerSlider(imageUrls: bannerUrls),
            ),
          // Left-to-right gradient scrim so left text is crisp and right house shows clearly
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    const Color(0xFF053B2E).withValues(alpha: 0.94),
                    const Color(0xFF0A5C46).withValues(alpha: 0.78),
                    const Color(0xFF0E7A5B).withValues(alpha: 0.25),
                  ],
                  stops: const [0.0, 0.56, 1.0],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20.r),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded,
                          color: const Color(0xFF6EE7B7), size: 13.sp),
                      SizedBox(width: 5.w),
                      Text(
                        'Verified Partners',
                        style: GoogleFonts.poppins(
                          fontSize: 9.5.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 10.h),
                Text(
                  'Manage Your\nProperties',
                  style: GoogleFonts.poppins(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.15,
                  ),
                ),
                SizedBox(height: 6.h),
                SizedBox(
                  width: 0.56.sw,
                  child: Text(
                    'List, track and grow with verified partners across your city.',
                    style: GoogleFonts.poppins(
                      fontSize: 10.sp,
                      height: 1.38,
                      fontWeight: FontWeight.w400,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ),
                SizedBox(height: 14.h),
                ElevatedButton.icon(
                  onPressed: _showAddPropertySheet,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    elevation: 2,
                    shadowColor: Colors.black.withValues(alpha: 0.22),
                    minimumSize: Size(0, 38.h),
                    padding: EdgeInsets.symmetric(horizontal: 14.w),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20.r)),
                  ),
                  icon: Icon(Icons.add_rounded, color: _darkGreen, size: 17.sp),
                  label: Text(
                    'Add Property',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    });
  }

  // ---------------------------------------------------------------------
  // STAT ROW: 4 Multi-Color Animated Border Stat Cards
  // ---------------------------------------------------------------------
  Widget _buildStatRow() {
    final all = _controller.properties;
    int draft = 0, partnerReview = 0, active = 0;
    for (final p in all) {
      if (p.rawStatus.toLowerCase().contains('draft')) {
        draft++;
        continue;
      }
      switch (p.stage) {
        case SellerPropertyStage.live:
          active++;
          break;
        case SellerPropertyStage.partnerReview:
        case SellerPropertyStage.verified:
          partnerReview++;
          break;
        case SellerPropertyStage.submitted:
          partnerReview++;
          break;
      }
    }
    if (all.isEmpty && _controller.sellerProperties.isNotEmpty) {
      for (final p in _controller.sellerProperties) {
        if (p is! Map) continue;
        final rawSt = (p['status'] ?? '').toString().toLowerCase();
        if (rawSt.contains('live') || rawSt.contains('active')) {
          active++;
        } else if (rawSt.contains('review') ||
            rawSt.contains('progress') ||
            rawSt.contains('verified') ||
            rawSt.contains('submitted')) {
          partnerReview++;
        } else if (rawSt.contains('draft')) {
          draft++;
        } else {
          partnerReview++;
        }
      }
    }
    final hasLocalDraft = _controller.localDraft.value != null &&
        _controller.localDraft.value!.isNotEmpty;
    if (hasLocalDraft) {
      draft += 1;
    }
    final total = _controller.myListingsCount.value > 0
        ? _controller.myListingsCount.value
        : (active + draft + partnerReview);

    return Row(
      children: [
        _statCard(
          icon: Icons.home_rounded,
          count: '$total',
          label: 'Total\nProperties',
          accent: const Color(0xFF0B7A4B),
          tint: const Color(0xFFE3F6EC),
          borderColors: SellerStatPalettes.palette1,
          phaseOffset: 0.0,
          onTap: () => _openPropertiesFiltered('all'),
        ),
        SizedBox(width: 7.w),
        _statCard(
          icon: Icons.check_circle_rounded,
          count: '$active',
          label: 'Active\nListings',
          accent: const Color(0xFF16A34A),
          tint: const Color(0xFFDCFCE7),
          borderColors: SellerStatPalettes.palette2,
          phaseOffset: 0.25,
          onTap: () => _openPropertiesFiltered('live'),
        ),
        SizedBox(width: 7.w),
        _statCard(
          icon: Icons.edit_note_rounded,
          count: '$draft',
          label: 'Draft\nListings',
          accent: const Color(0xFF0284C7),
          tint: const Color(0xFFE0F2FE),
          borderColors: SellerStatPalettes.palette3,
          phaseOffset: 0.50,
          onTap: () => _openPropertiesFiltered('draft'),
        ),
        SizedBox(width: 7.w),
        _statCard(
          icon: Icons.star_rounded,
          count: '$partnerReview',
          label: 'Partner\nReview',
          accent: const Color(0xFFD97706),
          tint: const Color(0xFFFEF3C7),
          borderColors: SellerStatPalettes.palette4,
          phaseOffset: 0.75,
          onTap: () => _openPropertiesFiltered('review'),
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required String count,
    required String label,
    required Color accent,
    required Color tint,
    required List<Color> borderColors,
    required double phaseOffset,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: MultiColorAnimatedBorderCard(
        colors: borderColors,
        phaseOffset: phaseOffset,
        borderRadius: 18,
        borderWidth: 2.0,
        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 11.h),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32.w,
              height: 32.w,
              decoration: BoxDecoration(
                color: tint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: accent, size: 17.sp),
            ),
            SizedBox(height: 8.h),
            Text(
              count,
              style: GoogleFonts.poppins(
                fontSize: 19.sp,
                fontWeight: FontWeight.w800,
                color: _navy,
                height: 1.05,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: GoogleFonts.poppins(
                fontSize: 8.8.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // MY PROPERTIES COMPACT LIST (Tap opens View Listing Bottom Sheet)
  // ---------------------------------------------------------------------
  Widget _buildMyPropertiesSection() {
    final raw = _controller.sellerProperties.whereType().toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'My Properties',
              style: GoogleFonts.poppins(
                fontSize: 16.5.sp,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => _currentIndex = 1),
              child: Row(
                children: [
                  Text(
                    'View All',
                    style: GoogleFonts.poppins(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: _green,
                    ),
                  ),
                  SizedBox(width: 2.w),
                  Icon(Icons.arrow_forward_rounded, color: _green, size: 16.sp),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        if (raw.isEmpty)
          _buildNoPropertiesCard()
        else
          for (int i = 0; i < raw.length; i++) ...[
            _buildCompactPropertyCard(raw[i]),
            if (i != raw.length - 1) SizedBox(height: 10.h),
          ],
      ],
    );
  }

  void _openSellerPropertyDetails(
    Map p,
    SellerPropertyBrief? brief, {
    String? heroTag,
  }) {
    final rawMap = (brief?.raw != null && brief!.raw!.isNotEmpty)
        ? brief.raw!
        : Map<String, dynamic>.from(p);
    final id = (brief?.mongoId.isNotEmpty ?? false)
        ? brief!.mongoId
        : (rawMap['_id'] ?? rawMap['id'] ?? rawMap['propertyId'] ?? '').toString();
    Get.toNamed(
      AppRoutes.propertyDetails,
      arguments: {
        'viewOnly': true,
        'isSellerView': true,
        'role': 'seller',
        if (heroTag != null && heroTag.isNotEmpty) 'heroTag': heroTag,
        'property': rawMap,
        'propertyId': id,
      },
    );
  }

  Widget _buildCompactPropertyCard(Map p) {
    final brief = _briefFor(p);
    final status = _statusOf(p, brief);
    final rawStatus =
    (p['status'] ?? p['listingStatus'] ?? p['approvalStatus'])?.toString();

    final title = (brief?.title.isNotEmpty ?? false)
        ? brief!.title
        : _firstString(p, ['title', 'propertyTitle', 'name']) ?? 'Untitled property';
    final location = _locationOf(p);
    final price = _formatPrice(_extractPriceValue(p, brief));
    final imageUrl = brief?.imageUrl ?? _firstImage(p);

    // Resolve assigned partner name for this property
    final String? assignedPartner = (brief?.partnerName != null &&
            brief!.partnerName!.trim().isNotEmpty &&
            brief.partnerName != 'DigiNiwas Partner')
        ? brief.partnerName!.trim()
        : (_firstString(p, ['partnerName', 'agentName']) ??
            (p['partner'] is Map
                ? _firstString(p['partner'] as Map, ['name', 'fullName', 'firmName'])
                : null) ??
            (p['assignedPartner'] is Map
                ? _firstString(p['assignedPartner'] as Map, ['name', 'fullName', 'firmName'])
                : null));
    final bool hasAssignedPartner = assignedPartner != null && assignedPartner.isNotEmpty;

    final propId = (brief?.mongoId.isNotEmpty ?? false)
        ? brief!.mongoId
        : (p['_id'] ?? p['id'] ?? p['propertyId'] ?? '').toString();
    final heroTag =
        propId.isNotEmpty ? 'prop_seller_home_$propId' : null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: const Color(0xFFE6EFEA), width: 1.0),
        boxShadow: AppDecorations.cardShadow,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18.r),
        onTap: () => _openSellerPropertyDetails(p, brief, heroTag: heroTag),
        child: Padding(
          padding: EdgeInsets.all(10.r),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: heroTag != null
                    ? Hero(
                        tag: heroTag,
                        flightShuttleBuilder:
                            AppPageTransitions.propertyHeroFlightShuttle,
                        child: ImageCase(
                          url: imageUrl,
                          width: 82.w,
                          height: 78.h,
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.apartment_rounded,
                        ),
                      )
                    : ImageCase(
                        url: imageUrl,
                        width: 82.w,
                        height: 78.h,
                        fit: BoxFit.cover,
                        fallbackIcon: Icons.apartment_rounded,
                      ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _statusChip(status, rawStatus: rawStatus),
                        if (hasAssignedPartner)
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(color: const Color(0xFFA5D6A7), width: 0.8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.handshake_rounded, size: 10.5.sp, color: const Color(0xFF1B5E20)),
                                SizedBox(width: 3.w),
                                ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: 95.w),
                                  child: Text(
                                    assignedPartner,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 9.sp,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1B5E20),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(color: const Color(0xFFE2E8F0), width: 0.8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.person_search_rounded, size: 10.5.sp, color: const Color(0xFF64748B)),
                                SizedBox(width: 3.w),
                                Text(
                                  'Unassigned',
                                  style: GoogleFonts.poppins(
                                    fontSize: 8.5.sp,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 12.sp, color: AppColors.textSecondary),
                        SizedBox(width: 2.w),
                        Expanded(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w400,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 3.h),
                    Row(
                      children: [
                        Icon(
                          hasAssignedPartner ? Icons.handshake_rounded : Icons.person_search_rounded,
                          size: 11.5.sp,
                          color: hasAssignedPartner ? const Color(0xFF0B7A4B) : AppColors.textSecondary,
                        ),
                        SizedBox(width: 3.w),
                        Expanded(
                          child: Text(
                            hasAssignedPartner ? 'Partner: $assignedPartner' : 'Partner: Not assigned yet',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w600,
                              color: hasAssignedPartner ? const Color(0xFF0B7A4B) : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      price,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w800,
                        color: status == _ListingStatus.review
                            ? const Color(0xFFD97706)
                            : _green,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 4.w),
              Icon(Icons.chevron_right_rounded, color: _navy, size: 22.sp),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExplorePropertiesFullButton() {
    return SizedBox(
      width: double.infinity,
      height: 46.h,
      child: ElevatedButton(
        onPressed: () => Get.toNamed(
          AppRoutes.registration,
          arguments: {'role': 'Buyer', 'loginOnly': true},
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _darkGreen,
          elevation: 2,
          shadowColor: _darkGreen.withValues(alpha: 0.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24.r),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Explore Properties',
              style: GoogleFonts.poppins(
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            SizedBox(width: 8.w),
            Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18.sp),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(_ListingStatus s, {String? rawStatus}) {
    late final String label;
    late final Color bg;
    late final Color fg;
    final cleanRaw = rawStatus?.trim();
    switch (s) {
      case _ListingStatus.live:
        label = (cleanRaw != null &&
            cleanRaw.isNotEmpty &&
            !cleanRaw.toLowerCase().contains('review'))
            ? (cleanRaw[0].toUpperCase() + cleanRaw.substring(1))
            : 'Active';
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        break;
      case _ListingStatus.draft:
        label = (cleanRaw != null && cleanRaw.isNotEmpty)
            ? (cleanRaw[0].toUpperCase() + cleanRaw.substring(1))
            : 'Draft';
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        break;
      case _ListingStatus.sold:
        label = 'Sold';
        bg = const Color(0xFFDBEAFE);
        fg = const Color(0xFF1D4ED8);
        break;
      case _ListingStatus.review:
        label = (cleanRaw != null && cleanRaw.isNotEmpty)
            ? (cleanRaw[0].toUpperCase() + cleanRaw.substring(1))
            : 'Submitted';
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFD97706);
        break;
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.5.h),
      decoration:
      BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10.r)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5.5.w,
            height: 5.5.w,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          SizedBox(width: 4.w),
          Text(
            label,
            style: GoogleFonts.poppins(
                fontSize: 9.5.sp, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }

  Widget _buildNoPropertiesCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: _mintBorder, width: 1.2),
      ),
      child: Column(
        children: [
          Icon(Icons.apartment_rounded, size: 32.sp, color: _green),
          SizedBox(height: 10.h),
          Text(
            'No properties yet',
            style: GoogleFonts.poppins(
                fontSize: 14.sp, fontWeight: FontWeight.w800, color: _navy),
          ),
          SizedBox(height: 4.h),
          Text(
            'Add your first property to get matched with a DigiNiwas Partner.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F0),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18.sp),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              _controller.homeError.value,
              style: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.redAccent),
            ),
          ),
          TextButton(
            onPressed: () => _controller.loadSellerHome(),
            child: Text(
              'Retry',
              style: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w800,
                  color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShimmerWidget.box(
            width: double.infinity, height: 155.h, borderRadius: 20.r),
        SizedBox(height: 14.h),
        Row(
          children: [
            for (int i = 0; i < 4; i++) ...[
              Expanded(child: ShimmerWidget.box(height: 92.h, borderRadius: 16.r)),
              if (i != 3) SizedBox(width: 8.w),
            ],
          ],
        ),
        SizedBox(height: 20.h),
        ShimmerWidget.box(
            width: double.infinity, height: 96.h, borderRadius: 16.r),
        SizedBox(height: 10.h),
        ShimmerWidget.box(
            width: double.infinity, height: 96.h, borderRadius: 16.r),
      ],
    );
  }

  SellerPropertyBrief? _briefFor(Map p) {
    final id = (p['_id'] ?? p['id'] ?? '').toString();
    if (id.isEmpty) return null;
    for (final b in _controller.properties) {
      if (b.id == id) return b;
    }
    return null;
  }

  _ListingStatus _statusOf(Map p, SellerPropertyBrief? brief) {
    final raw = (p['status'] ?? p['listingStatus'] ?? p['approvalStatus'] ?? '')
        .toString()
        .toLowerCase();
    if (raw.contains('sold')) return _ListingStatus.sold;
    if (raw.contains('draft')) return _ListingStatus.draft;
    if (raw.contains('review') ||
        raw.contains('pending') ||
        raw.contains('submitted') ||
        raw.contains('verification') ||
        brief?.stage == SellerPropertyStage.submitted ||
        brief?.stage == SellerPropertyStage.partnerReview) {
      return _ListingStatus.review;
    }
    if (raw == 'live' ||
        raw == 'active' ||
        raw.contains('approved') ||
        raw.contains('published') ||
        p['isLive'] == true ||
        brief?.stage == SellerPropertyStage.live) {
      return _ListingStatus.live;
    }
    return _ListingStatus.review;
  }

  dynamic _firstValue(Map p, List<String> keys) {
    for (final k in keys) {
      final v = p[k];
      if (v != null && v.toString().trim().isNotEmpty) return v;
    }
    return null;
  }

  String? _firstString(Map p, List<String> keys) =>
      _firstValue(p, keys)?.toString();

  int _count(Map p, List<String> keys) {
    final v = _firstValue(p, keys);
    if (v is List) return v.length;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  String? _firstImage(Map p) {
    String? pick(dynamic v) {
      if (v == null) return null;
      if (v is String) {
        final s = v.trim();
        return (s.isNotEmpty && s.toLowerCase() != 'null') ? s : null;
      }
      if (v is Map) {
        for (final k in ['url', 'secure_url', 'imageUrl', 'path', 'src']) {
          final s = v[k]?.toString().trim() ?? '';
          if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
        }
      }
      return null;
    }

    final candidates = [
      p['images'],
      if (p['media'] is Map) (p['media'] as Map)['images'],
      if (p['media'] is List) p['media'],
      p['photos'],
      p['imageUrls'],
    ];
    for (final imgs in candidates) {
      if (imgs is List && imgs.isNotEmpty) {
        for (final f in imgs) {
          final picked = pick(f);
          if (picked != null) return picked;
        }
      }
    }
    return pick(p['image']) ??
        pick(p['imageUrl']) ??
        pick(p['coverImage']) ??
        pick(p['thumbnail']) ??
        pick(p['photo']);
  }

  String _locationOf(Map p) {
    final loc = p['location'];
    String locality = '', city = '', state = '';
    if (loc is Map) {
      locality =
          (loc['locality'] ?? loc['sector'] ?? loc['area'] ?? '').toString();
      city = (loc['city'] ?? '').toString();
      state = (loc['state'] ?? '').toString();
    }
    if (locality.isEmpty) {
      locality = (p['locality'] ?? p['sector'] ?? '').toString();
    }
    if (city.isEmpty) city = (p['city'] ?? '').toString();
    if (state.isEmpty) state = (p['state'] ?? '').toString();

    final parts =
    [locality, city, state].where((e) => e.trim().isNotEmpty).toList();
    if (parts.isNotEmpty) return parts.join(', ');
    final addr = _firstString(p, ['address', 'fullAddress']);
    return addr ?? 'Location not available';
  }

  num? _unwrapNumericPrice(dynamic v) {
    if (v == null) return null;
    if (v is num) return v > 0 ? v : null;
    if (v is Map) {
      final candidate = v['amount'] ??
          v['price'] ??
          v['value'] ??
          v['total'] ??
          v['totalPrice'] ??
          v['expectedPrice'] ??
          v['askingPrice'];
      return _unwrapNumericPrice(candidate);
    }
    final cleaned = v.toString().replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final direct = double.tryParse(cleaned);
    if (direct != null) return direct > 0 ? direct : null;
    final match = RegExp(r'[0-9]+(?:\.[0-9]+)?').firstMatch(cleaned);
    if (match == null) return null;
    final parsed = double.tryParse(match.group(0)!);
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  dynamic _extractPriceValue(Map p, SellerPropertyBrief? brief) {
    if (brief?.price != null && brief!.price! > 0) {
      return brief.price;
    }
    for (final key in [
      'price',
      'rent',
      'pricing',
      'priceDetails',
      'expectedPrice',
      'askingPrice',
      'monthlyRent',
      'rentAmount',
      'expectedRent',
      'totalPrice',
      'salePrice',
      'amount',
    ]) {
      final parsed = _unwrapNumericPrice(p[key]);
      if (parsed != null && parsed > 0) return parsed;
    }
    if (p['property'] is Map) {
      return _extractPriceValue(p['property'] as Map, null);
    }
    if (p['details'] is Map) {
      return _extractPriceValue(p['details'] as Map, null);
    }
    return null;
  }

  String _formatPrice(dynamic v) {
    final num? n = _unwrapNumericPrice(v);
    if (n == null || n <= 0) return 'Price on request';
    String trim(double x) =>
        x.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    if (n >= 10000000) return '₹ ${trim(n / 10000000)} Cr';
    if (n >= 100000) return '₹ ${trim(n / 100000)} Lakh';
    return '₹ ${n.toStringAsFixed(0)}';
  }

  Widget _buildBottomNavigationBar() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
        child: Container(
          height: 64.h,
          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26.r),
            border: Border.all(color: _mintBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0C233B).withValues(alpha: 0.12),
                blurRadius: 24,
                spreadRadius: 1,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              _navItem(Icons.home_rounded, Icons.home_outlined, 'Home', 0),
              _navItem(Icons.home_work_rounded, Icons.home_work_outlined,
                  'My Properties', 1),
              _navItem(
                  Icons.insights_rounded, Icons.insights_outlined, 'Insights', 2),
              _navItem(Icons.person_rounded, Icons.person_outline_rounded,
                  'Profile', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(IconData activeIcon, IconData icon, String label, int slot) {
    final screenIndex = _navScreenIndex[slot];
    final isSelected =
        _currentIndex == screenIndex || (slot == 3 && _currentIndex == 2);
    final color = isSelected ? _green : const Color(0xFF64748B);

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _currentIndex = screenIndex),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: isSelected
                ? _green.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(18.r),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.1 : 1.0,
                duration: const Duration(milliseconds: 200),
                child: Icon(isSelected ? activeIcon : icon,
                    color: color, size: 22.sp),
              ),
              SizedBox(height: 2.h),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: GoogleFonts.poppins(
                    color: color,
                    fontSize: 10.sp,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SellerBannerSlider extends StatefulWidget {
  const _SellerBannerSlider({required this.imageUrls});
  final List<String> imageUrls;

  @override
  State<_SellerBannerSlider> createState() => _SellerBannerSliderState();
}

class _SellerBannerSliderState extends State<_SellerBannerSlider> {
  final PageController _pageController = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant _SellerBannerSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrls.length != widget.imageUrls.length) {
      _index = 0;
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      _restartTimer();
    }
  }

  void _restartTimer() {
    _timer?.cancel();
    if (widget.imageUrls.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (!mounted || !_pageController.hasClients) return;
        _index = (_index + 1) % widget.imageUrls.length;
        _pageController.animateToPage(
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
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      'assets/images/img.png',
      fit: BoxFit.cover,
      alignment: Alignment.centerRight,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );

    if (widget.imageUrls.isEmpty) {
      return fallback;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        fallback,
        PageView.builder(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.imageUrls.length,
          itemBuilder: (_, i) => ImageCase(
            url: widget.imageUrls[i],
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
            fallbackIcon: Icons.apartment_rounded,
          ),
        ),
      ],
    );
  }
}