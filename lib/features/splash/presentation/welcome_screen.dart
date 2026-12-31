import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/routes/app_routes.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  static const String prefKeyHasSeenWelcome = 'has_seen_welcome_v1';

  static Future<bool> hasSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefKeyHasSeenWelcome) ?? false;
  }

  static Future<void> markSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefKeyHasSeenWelcome, true);
  }

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _OnboardingSlideData {
  final String headline;
  final String? scriptPrefix;
  final String scriptHighlight;
  final String subtitle;
  final String imagePath;
  final String roleTitle;
  final String roleDescription;
  final IconData roleIcon;
  final List<({IconData icon, String label})> chips;
  final bool chipsAtBottom;

  const _OnboardingSlideData({
    required this.headline,
    this.scriptPrefix,
    required this.scriptHighlight,
    required this.subtitle,
    required this.imagePath,
    required this.roleTitle,
    required this.roleDescription,
    required this.roleIcon,
    required this.chips,
    this.chipsAtBottom = false,
  });
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static const Color _navy = Color(0xFF062B49);
  static const Color _emerald = Color(0xFF0A5C4A);
  static const Color _turquoise = Color(0xFF13B99A);
  static const Color _aiPurple = Color(0xFF6B5CE7);
  static const Color _subtitleColor = Color(0xFF3E556B);
  static const Color _bodyMuted = Color(0xFF526679);

  late final PageController _pageController;
  double _pageOffset = 0.0;
  int _currentIndex = 0;

  static const List<_OnboardingSlideData> _slides = [
    _OnboardingSlideData(
      headline: 'Find Your\nRight Home',
      scriptHighlight: 'Smarter',
      subtitle: 'Search  |  Compare  |  Get Insights',
      imagePath: 'assets/images/onboarding/onboarding_buyer_full.jpg',
      roleTitle: 'For Buyers',
      roleDescription:
          'Discover verified properties with Niwas AI recommendations and make confident decisions.',
      roleIcon: Icons.home_outlined,
      chipsAtBottom: true,
      chips: [
        (icon: Icons.search_rounded, label: 'Search\nProperties'),
        (icon: Icons.balance_rounded, label: 'Compare\nHomes'),
        (icon: Icons.bar_chart_rounded, label: 'Price\nTrends'),
        (icon: Icons.location_on_outlined, label: 'Explore\nLocality'),
      ],
    ),
    _OnboardingSlideData(
      headline: 'List, Promote &\nSell Your Property',
      scriptHighlight: 'Faster',
      subtitle: 'Create Listing  |  Get Suggestions  |  Reach Buyers',
      imagePath: 'assets/images/onboarding/onboarding_seller_full.jpg',
      roleTitle: 'For Sellers',
      roleDescription:
          'Add your property, get Niwas AI listing suggestions, and reach the right buyers faster.',
      roleIcon: Icons.home_work_outlined,
      chips: [
        (icon: Icons.description_outlined, label: 'AI Listing\nDescription'),
        (icon: Icons.campaign_outlined, label: 'Boost\nVisibility'),
        (icon: Icons.groups_outlined, label: 'Reach\nSerious Buyers'),
      ],
    ),
    _OnboardingSlideData(
      headline: 'Grow Your\nReal Estate Business',
      scriptPrefix: 'with ',
      scriptHighlight: 'DigiNiwas',
      subtitle: 'Leads  |  Property Assignments  |  Business Growth',
      imagePath: 'assets/images/onboarding/onboarding_partner_full.jpg',
      roleTitle: 'For DigiNiwas Partners',
      roleDescription:
          'Manage assigned properties, convert leads faster, and grow your business with Niwas AI insights.',
      roleIcon: Icons.handshake_outlined,
      chips: [
        (icon: Icons.people_alt_outlined, label: 'Get Quality\nLeads'),
        (icon: Icons.layers_outlined, label: 'Manage\nAssignments'),
        (icon: Icons.campaign_outlined, label: 'Run Promotions'),
        (icon: Icons.trending_up_rounded, label: 'Track &\nGrow Performance'),
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
    _pageController = PageController()
      ..addListener(() {
        if (_pageController.hasClients && _pageController.page != null) {
          setState(() => _pageOffset = _pageController.page!);
        }
      });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    HapticFeedback.selectionClick();
    await WelcomeScreen.markSeen();
    Get.offAllNamed(AppRoutes.chooseRole);
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_currentIndex < _slides.length - 1) {
      _pageController.animateToPage(
        _currentIndex + 1,
        duration: const Duration(milliseconds: 480),
        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      );
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentIndex == _slides.length - 1;
    final activeSlide = _slides[_currentIndex];
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF7F2),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Full-bleed edge-to-edge swipable slides
          PageView.builder(
            controller: _pageController,
            itemCount: _slides.length,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (i) => setState(() => _currentIndex = i),
            itemBuilder: (context, index) {
              final delta = (index - _pageOffset).clamp(-1.0, 1.0);
              return _buildFullBleedSlide(
                _slides[index],
                delta,
                bottomPadding,
              );
            },
          ),

          // 2. Fixed Brand Logo + "Built for Local" Header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/diginiwas_logo.png',
                        height: 40.h,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Text(
                          'DigiNiwas',
                          style: GoogleFonts.poppins(
                            fontSize: 22.sp,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 24.w,
                            height: 1.0,
                            color: _navy.withValues(alpha: 0.45),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6.w),
                            child: Text(
                              'Built for Local',
                              style: GoogleFonts.poppins(
                                fontSize: 9.5.sp,
                                fontWeight: FontWeight.w600,
                                color: _navy,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                          Container(
                            width: 24.w,
                            height: 1.0,
                            color: _navy.withValues(alpha: 0.45),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Curved White Bottom Sheet + Dots + Skip / Next Footer
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20.w,
                20.h,
                20.w,
                bottomPadding > 0 ? bottomPadding + 10.h : 18.h,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(30.r),
                ),
                boxShadow: [
                  BoxShadow(
                    color: _navy.withValues(alpha: 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Role Icon + Title + Description (smooth crossfade)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.04, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: Row(
                      key: ValueKey(activeSlide.roleTitle),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48.w,
                          height: 48.w,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6F7F2),
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                          child: Icon(
                            activeSlide.roleIcon,
                            color: _emerald,
                            size: 24.sp,
                          ),
                        ),
                        SizedBox(width: 14.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activeSlide.roleTitle,
                                style: GoogleFonts.poppins(
                                  fontSize: 16.5.sp,
                                  fontWeight: FontWeight.w800,
                                  color: _navy,
                                  height: 1.15,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                activeSlide.roleDescription,
                                style: GoogleFonts.poppins(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w400,
                                  color: _bodyMuted,
                                  height: 1.38,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 18.h),

                  // Animated pill dot indicator
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_slides.length, (i) {
                      final active = i == _currentIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                        margin: EdgeInsets.symmetric(horizontal: 4.w),
                        width: active ? 22.w : 8.w,
                        height: 8.w,
                        decoration: BoxDecoration(
                          color: active ? _turquoise : const Color(0xFFCBD8D5),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),

                  SizedBox(height: 14.h),

                  // Skip + Next / Get Started CTA Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: _finish,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10.w,
                            vertical: 8.h,
                          ),
                        ),
                        child: Text(
                          'Skip',
                          style: GoogleFonts.poppins(
                            fontSize: 14.5.sp,
                            fontWeight: FontWeight.w600,
                            color: _subtitleColor,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _next,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          padding: EdgeInsets.symmetric(
                            horizontal: isLast ? 24.w : 28.w,
                            vertical: 12.5.h,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [_emerald, _turquoise],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(99),
                            boxShadow: [
                              BoxShadow(
                                color: _turquoise.withValues(alpha: 0.34),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isLast ? 'Get Started' : 'Next',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 6.w),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.white,
                                size: 18.sp,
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
          ),
        ],
      ),
    );
  }

  Widget _buildFullBleedSlide(
    _OnboardingSlideData slide,
    double delta,
    double bottomPadding,
  ) {
    final imgParallax = delta * 32;
    final textParallax = delta * 18;
    final sheetReservedHeight = (bottomPadding > 0 ? bottomPadding : 8.h) + 216.h;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-bleed background illustration / photo
        ClipRect(
          child: Transform.scale(
            scale: 1.06,
            child: Transform.translate(
              offset: Offset(imgParallax, 0),
              child: Image.asset(
                slide.imagePath,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
          ),
        ),

        // Subtle airy top veil so logo & headline always stay crisp
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFFE7F8F3).withValues(alpha: 0.65),
                  const Color(0xFFF0FAF7).withValues(alpha: 0.25),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.24, 0.42],
              ),
            ),
          ),
        ),

        // Foreground text & floating frosted feature chips
        SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: sheetReservedHeight),
            child: Column(
              children: [
                // Space reserved for fixed DigiNiwas logo header
                SizedBox(height: 68.h),

                // Headline + Brush-Script Accent + AI Badge + Subtitle
                Transform.translate(
                  offset: Offset(textParallax, 0),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Text(
                            slide.headline,
                            textAlign: TextAlign.left,
                            style: GoogleFonts.poppins(
                              fontSize: 24.5.sp,
                              fontWeight: FontWeight.w800,
                              color: _navy,
                              height: 1.12,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        SizedBox(height: 1.h),
                        // Optional prefix ("with ") + Expressive Brush-Script Highlight
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            if (slide.scriptPrefix != null)
                              Text(
                                slide.scriptPrefix!,
                                style: GoogleFonts.poppins(
                                  fontSize: 24.sp,
                                  fontWeight: FontWeight.w800,
                                  color: _navy,
                                  height: 1.05,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ShaderMask(
                              shaderCallback: (bounds) => const LinearGradient(
                                colors: [_emerald, _turquoise],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ).createShader(bounds),
                              child: Text(
                                slide.scriptHighlight,
                                style: GoogleFonts.kaushanScript(
                                  fontSize: 31.sp,
                                  fontWeight: FontWeight.w400,
                                  color: Colors.white,
                                  height: 1.06,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),

                        // Centered "Niwas AI Powered" pill badge with subtle gradient border
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(1.4),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [_aiPurple, _turquoise],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: [
                                BoxShadow(
                                  color: _turquoise.withValues(alpha: 0.16),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16.w,
                                vertical: 5.h,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.94),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ShaderMask(
                                    shaderCallback: (bounds) =>
                                        const LinearGradient(
                                      colors: [_aiPurple, _turquoise],
                                    ).createShader(bounds),
                                    child: Icon(
                                      Icons.auto_awesome_rounded,
                                      size: 15.sp,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 6.w),
                                  Text(
                                    'Niwas AI Powered',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w700,
                                      color: _navy,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 7.h),
                        Center(
                          child: Text(
                            slide.subtitle,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 10.8.sp,
                              fontWeight: FontWeight.w600,
                              color: _subtitleColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Buyer's 4 quick-action tiles placed directly below the subtitle
                if (slide.chipsAtBottom)
                  Padding(
                    padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 0),
                    child: Row(
                      children: slide.chips.map((c) {
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 3.5.w),
                            child: _frostedIconTile(c.icon, c.label),
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                const Spacer(),

                // Floating Frosted Feature Chips positioned over the scene (Sellers & Partners)
                if (!slide.chipsAtBottom)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: EdgeInsets.only(right: 12.w, bottom: 16.h),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: slide.chips
                            .map((c) => Padding(
                                  padding: EdgeInsets.only(bottom: 9.h),
                                  child: _frostedPillChip(c.icon, c.label),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _frostedIconTile(IconData icon, String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 9.h, horizontal: 4.w),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.95),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: _navy.withValues(alpha: 0.10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22.sp, color: _emerald),
              SizedBox(height: 4.h),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: GoogleFonts.poppins(
                  fontSize: 8.8.sp,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _frostedPillChip(IconData icon, String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 7.h),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.95),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: _navy.withValues(alpha: 0.10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17.sp, color: _emerald),
              SizedBox(width: 7.w),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 9.8.sp,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
