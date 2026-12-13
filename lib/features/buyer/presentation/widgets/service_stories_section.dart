import 'dart:async';

import 'package:diginiwas/features/buyer/presentation/widgets/servies_story_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../controllers/buyer_home_controller.dart';
import '../../models/cms_service_model.dart';
import '../../../../core/utils/animation_utils.dart';
import '../../../../core/widgets/app_image.dart';
import '../view_all_screen.dart';
import 'buyer_morphic_ui.dart';

// Same tokens as Partner / Home UI design
const Color _green = Color(0xFF0A5C4A);
const Color _ink = Color(0xFF0B1B2E);
const Color _muted = Color(0xFF5B6B7C);
const Color _border = Color(0xFFECEFF2);

/// Left & right gutter (same as every other Home section).
const double _kGutter = 20;

List<BoxShadow> get _softShadow => const [
  BoxShadow(
    color: Color(0x1A0A5C4A),
    blurRadius: 24,
    spreadRadius: -4,
    offset: Offset(0, 10),
  ),
  BoxShadow(
    color: Color(0x0C0B1B2E),
    blurRadius: 10,
    offset: Offset(0, 3),
  ),
];

TextStyle _t(double size, FontWeight w, Color c, {double? h}) =>
    GoogleFonts.plusJakartaSans(fontSize: size.sp, fontWeight: w, color: c, height: h);

class ServiceStoriesSection extends StatelessWidget {
  final BuyerHomeController? controller;
  final RxList<CmsServiceModel>? servicesList;
  final double horizontalPadding;

  const ServiceStoriesSection({
    super.key,
    this.controller,
    this.servicesList,
    this.horizontalPadding = _kGutter,
  });

  IconData _iconFor(String icon) {
    switch (icon.toLowerCase()) {
      case 'shield':
      case 'insurance':
      case 'health':
        return Icons.health_and_safety_outlined;
      case 'home':
      case 'loan':
      case 'homeloan':
        return Icons.home_work_outlined;
      case 'currency':
      case 'money':
      case 'personalloan':
        return Icons.account_balance_wallet_outlined;
      case 'utility':
      case 'electric':
      case 'solar':
        return Icons.bolt_outlined;
      default:
        return Icons.campaign_outlined;
    }
  }

  void _openDetailModal(BuildContext context, CmsServiceModel service, List<CmsServiceModel> services, int index) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ServiceDetailBottomSheet(
        service: service,
        services: services,
        index: index,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final services = servicesList ?? controller?.cmsServices ?? <CmsServiceModel>[];
      if (services.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ---------- section title (same as other Home sections) ----------
          _Reveal(
            dy: 14,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding.w),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _Breathe(child: Icon(Icons.campaign_outlined, size: 18.sp, color: _green)),
                            SizedBox(width: 6.w),
                            Flexible(
                              child: BuyerShiningText(
                                'Service Stories & Offers',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _t(16, FontWeight.w800, _ink),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          'Curated services and offers just for you',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _t(11, FontWeight.w400, _muted),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8.w),
                  _Tap(
                    onTap: () {
                      Get.to(() => ViewAllScreen(
                        title: 'Service Store Offers',
                        type: ViewAllType.service,
                        serviceItems: services,
                      ));
                    },
                    pressScale: 0.94,
                    hoverScale: 1.04,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 4.h),
                      child: Text('View All', style: _t(13, FontWeight.w700, _green)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 12.h),

          // ---------- horizontal cards (simplified property-card style) ----------
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            clipBehavior: Clip.none,
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding.w),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(services.length, (index) {
                final service = services[index];
                final heroImg = service.heroImage.isNotEmpty
                    ? service.heroImage
                    : (service.imageTags.isNotEmpty ? service.imageTags.first : '');
                return Padding(
                  padding: EdgeInsets.only(right: index == services.length - 1 ? 0 : 12.w),
                  child: AutoFloatWidget(
                    distance: 1.8,
                    phaseShift: (index % 4) * 0.25,
                    duration: Duration(milliseconds: 3200 + (index % 3) * 200),
                    child: _Reveal(
                      delay: 80 + (index > 5 ? 5 : index) * 70,
                      dy: 18,
                      child: _ServiceCard(
                        service: service,
                        heroImg: heroImg,
                        icon: _iconFor(service.icon),
                        showNew: service.isNew || index == 0,
                        onTap: () => _openDetailModal(context, service, services, index),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      );
    });
  }
}

// ================================================================
//  SIMPLIFIED SERVICE CARD  (Property-style compact home card)
// ================================================================
class _ServiceCard extends StatelessWidget {
  final CmsServiceModel service;
  final String heroImg;
  final IconData icon;
  final bool showNew;
  final VoidCallback onTap;

  const _ServiceCard({
    required this.service,
    required this.heroImg,
    required this.icon,
    required this.showNew,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasVideo = (service.videoUrl != null && service.videoUrl!.trim().isNotEmpty) ||
        heroImg.toLowerCase().endsWith('.mp4') ||
        heroImg.toLowerCase().endsWith('.mov') ||
        heroImg.toLowerCase().endsWith('.webm');
    final isVideoHero = heroImg.toLowerCase().endsWith('.mp4') ||
        heroImg.toLowerCase().endsWith('.mov') ||
        heroImg.toLowerCase().endsWith('.webm');
    final effectiveImg = isVideoHero
        ? (service.imageTags.where((t) => !t.toLowerCase().endsWith('.mp4')).isNotEmpty
            ? service.imageTags.firstWhere((t) => !t.toLowerCase().endsWith('.mp4'))
            : null)
        : heroImg;

    return FluidSpringTap(
      onTap: onTap,
      child: Container(
        width: 260.w,
        padding: EdgeInsets.all(10.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22.r),
          border: Border.all(color: _border, width: 1),
          boxShadow: _softShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. TOP HERO IMAGE BANNER (Property Card Style)
            ClipRRect(
              borderRadius: BorderRadius.circular(16.r),
              child: SizedBox(
                height: 140.h,
                width: double.infinity,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ImageCase(
                        url: effectiveImg,
                        width: double.infinity,
                        height: 140.h,
                        fit: BoxFit.cover,
                        fallbackIcon: hasVideo ? Icons.play_circle_fill_rounded : Icons.campaign_rounded,
                      ),
                    ),
                    // Gradient Overlay
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.25),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.45),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Top-Left Badge
                    Positioned(
                      top: 10.h,
                      left: 10.w,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: _green,
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 12.sp, color: Colors.white),
                            SizedBox(width: 4.w),
                            Text(
                              showNew ? 'NEW OFFER' : 'FEATURED',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 9.sp,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Bottom-Right Verified Shield Icon
                    Positioned(
                      bottom: 10.h,
                      right: 10.w,
                      child: Container(
                        padding: EdgeInsets.all(6.r),
                        decoration: const BoxDecoration(
                          color: _green,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
                          ],
                        ),
                        child: Icon(
                          Icons.verified_user_rounded,
                          color: Colors.white,
                          size: 16.sp,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 10.h),

            // 2. TITLE & SUBTITLE
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 2.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _t(14, FontWeight.w800, _ink),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    service.heading.isNotEmpty
                        ? service.heading
                        : (service.shortDescription.isNotEmpty
                            ? service.shortDescription
                            : 'Explore special service offer'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _t(11, FontWeight.w400, _muted),
                  ),
                ],
              ),
            ),
            SizedBox(height: 10.h),

            // 3. SLEEK VIEW DETAILS BUTTON
            SizedBox(
              width: double.infinity,
              height: 36.h,
              child: ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'View Details',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 4.w),
                    Icon(Icons.chevron_right_rounded, size: 16.sp, color: Colors.white),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================
//  SERVICE DETAIL BOTTOM SHEET  (The Full Circled Rich Layout)
// ================================================================
class _ServiceDetailBottomSheet extends StatelessWidget {
  final CmsServiceModel service;
  final List<CmsServiceModel> services;
  final int index;

  const _ServiceDetailBottomSheet({
    required this.service,
    required this.services,
    required this.index,
  });

  void _openStoryScreen(BuildContext context) {
    Navigator.of(context).pop();
    Get.to(
      () => ServiceStoryScreen(services: services, initialIndex: index),
      transition: Transition.fadeIn,
    );
  }

  @override
  Widget build(BuildContext context) {
    final heroImg = service.heroImage.isNotEmpty
        ? service.heroImage
        : (service.imageTags.isNotEmpty ? service.imageTags.first : '');
    final hasVideo = (service.videoUrl != null && service.videoUrl!.trim().isNotEmpty) ||
        heroImg.toLowerCase().endsWith('.mp4') ||
        heroImg.toLowerCase().endsWith('.mov') ||
        heroImg.toLowerCase().endsWith('.webm');
    final isVideoHero = heroImg.toLowerCase().endsWith('.mp4') ||
        heroImg.toLowerCase().endsWith('.mov') ||
        heroImg.toLowerCase().endsWith('.webm');
    final effectiveImg = isVideoHero
        ? (service.imageTags.where((t) => !t.toLowerCase().endsWith('.mp4')).isNotEmpty
            ? service.imageTags.firstWhere((t) => !t.toLowerCase().endsWith('.mp4'))
            : null)
        : heroImg;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle & Header Row
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 6.h),
            child: Column(
              children: [
                Container(
                  width: 36.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Service & Offer Details',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, size: 22.sp, color: _muted),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),

          // Scrollable Content (Yellow Circled Layout)
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. TOP LARGE HERO BANNER IMAGE CARD (Matching Screenshot)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18.r),
                    child: SizedBox(
                      height: 160.h,
                      width: double.infinity,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ImageCase(
                              url: effectiveImg,
                              width: double.infinity,
                              height: 160.h,
                              fit: BoxFit.cover,
                              fallbackIcon: hasVideo ? Icons.play_circle_fill_rounded : Icons.campaign_rounded,
                            ),
                          ),
                          // Dark Gradient Overlay for text contrast
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.35),
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.50),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // Top-Left Heading Overlay
                          Positioned(
                            top: 14.h,
                            left: 14.w,
                            right: 60.w,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  service.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    height: 1.15,
                                  ),
                                ),
                                if (service.heading.isNotEmpty && service.heading != service.title) ...[
                                  SizedBox(height: 3.h),
                                  Text(
                                    service.heading,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.sp,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          // Bottom-Right Shield / Badge Icon
                          Positioned(
                            bottom: 12.h,
                            right: 12.w,
                            child: Container(
                              padding: EdgeInsets.all(8.r),
                              decoration: BoxDecoration(
                                color: _green,
                                borderRadius: BorderRadius.circular(12.r),
                                boxShadow: const [
                                  BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
                                ],
                              ),
                              child: Icon(
                                Icons.verified_user_rounded,
                                color: Colors.white,
                                size: 20.sp,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 14.h),

                  // 2. ADVERTISEMENT DESCRIPTION TEXT
                  Text(
                    service.shortDescription.isNotEmpty
                        ? service.shortDescription
                        : (service.description.isNotEmpty
                            ? service.description
                            : 'Your advertisement description will appear here.'),
                    style: _t(12.5, FontWeight.w400, _muted, h: 1.4),
                  ),
                  SizedBox(height: 14.h),

                  // 3. 4 FEATURE MICRO-BADGES GRID (Matching Screenshot)
                  Container(
                    padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(color: const Color(0xFFF1F5F9)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _featureBadge(Icons.verified_outlined, 'Verified\nListings'),
                        _featureBadge(Icons.people_outline_rounded, 'Trusted\nOwners'),
                        _featureBadge(Icons.sell_outlined, 'Best\nDeals'),
                        _featureBadge(Icons.headset_mic_outlined, '24/7\nSupport'),
                      ],
                    ),
                  ),
                  SizedBox(height: 14.h),

                  // 4. PRIMARY ACTION BUTTON ("View Details ›")
                  SizedBox(
                    width: double.infinity,
                    height: 44.h,
                    child: ElevatedButton(
                      onPressed: () => _openStoryScreen(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'View Details',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Icon(Icons.chevron_right_rounded, size: 18.sp, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 14.h),

                  // 5. MEDIA PREVIEW BOX (Photo & Video Thumbnails - Matching Screenshot)
                  Container(
                    padding: EdgeInsets.all(12.r),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: const Color(0xFFEEF2F5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Media Preview',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            // Photo Preview Card
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _openStoryScreen(context),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10.r),
                                      child: SizedBox(
                                        height: 70.h,
                                        width: double.infinity,
                                        child: ImageCase(
                                          url: effectiveImg,
                                          width: double.infinity,
                                          height: 70.h,
                                          fit: BoxFit.cover,
                                          fallbackIcon: Icons.image_rounded,
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      'Photo',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.sp,
                                        color: _muted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            // Video Preview Card (Opens Fullscreen Auto-Playing Video Story)
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _openStoryScreen(context),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10.r),
                                      child: SizedBox(
                                        height: 70.h,
                                        width: double.infinity,
                                        child: Stack(
                                          children: [
                                            Positioned.fill(
                                              child: ImageCase(
                                                url: (service.videoUrl != null && service.videoUrl!.isNotEmpty)
                                                    ? service.videoUrl
                                                    : effectiveImg,
                                                width: double.infinity,
                                                height: 70.h,
                                                fit: BoxFit.cover,
                                                fallbackIcon: Icons.play_circle_fill_rounded,
                                              ),
                                            ),
                                            Positioned.fill(
                                              child: Container(
                                                color: Colors.black.withValues(alpha: 0.35),
                                                child: Center(
                                                  child: Icon(
                                                    Icons.play_circle_fill_rounded,
                                                    color: Colors.white,
                                                    size: 26.sp,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            // Progress bar overlay matching screenshot
                                            Positioned(
                                              left: 8.w,
                                              right: 8.w,
                                              bottom: 12.h,
                                              child: Container(
                                                height: 3.h,
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius: BorderRadius.circular(2.r),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      'Video',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 10.sp,
                                        color: _muted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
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
          ),
        ],
      ),
    );
  }

  Widget _featureBadge(IconData icon, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18.sp, color: _green),
        SizedBox(height: 3.h),
        Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 9.sp,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF475569),
            height: 1.15,
          ),
        ),
      ],
    );
  }
}

// ================================================================
//  MOTION HELPERS  (same behaviour as Home's _Reveal / _Tap / _Breathe)
// ================================================================

/// Fade + slide-up. Plays when first built AND again every time the item
/// leaves the scroll viewport and comes back.
class _Reveal extends StatefulWidget {
  final Widget child;
  final int delay;
  final double dy;
  const _Reveal({required this.child, this.delay = 0, this.dy = 26});

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
  AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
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
        _c.value = 0; // silently reset while offscreen
      } else if (_hidden && near) {
        _hidden = false;
        _c.forward(from: 0); // play again as it scrolls back in
      }
    } catch (_) {
      // Element may be inactive or unmounted during fast scroll
    }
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

/// Tap target with press-down shrink and (web/desktop/stylus) hover lift.
class _Tap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double hoverScale;
  final double pressScale;
  const _Tap({
    required this.child,
    this.onTap,
    this.hoverScale = 1.02,
    this.pressScale = 0.97,
  });

  @override
  State<_Tap> createState() => _TapState();
}

class _TapState extends State<_Tap> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final scale = _down ? widget.pressScale : (_hover ? widget.hoverScale : 1.0);
    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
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

/// Gentle looping scale "breathing" for the small accent icon.
class _Breathe extends StatefulWidget {
  final Widget child;
  const _Breathe({required this.child});

  @override
  State<_Breathe> createState() => _BreatheState();
}

class _BreatheState extends State<_Breathe> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
  AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Transform.scale(
        scale: 0.92 + 0.2 * Curves.easeInOut.transform(_c.value),
        child: child,
      ),
    );
  }
}
