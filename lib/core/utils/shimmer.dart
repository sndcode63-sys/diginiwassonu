import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../theme/app_colors.dart';

class ShimmerWidget extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Color baseColor;
  final Color highlightColor;

  const ShimmerWidget({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1550),
    this.baseColor = const Color(0xFFE7EFEC),
    this.highlightColor = const Color(0xFFFFFFFF),
  });

  factory ShimmerWidget.box({
    Key? key,
    double? width,
    double height = 16,
    double borderRadius = 8,
  }) {
    return ShimmerWidget(
      key: key,
      child: ShimmerBox(width: width, height: height, borderRadius: borderRadius),
    );
  }

  @override
  State<ShimmerWidget> createState() => _ShimmerWidgetState();
}

class _ShimmerWidgetState extends State<ShimmerWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final double eased = Curves.easeInOutSine.transform(_controller.value);
          final double slide = eased * 2 - 1; // -1 to 1
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) {
              return LinearGradient(
                begin: Alignment(-1.7 + slide * 2.1, -0.18),
                end: Alignment(1.7 + slide * 2.1, 0.18),
                colors: [
                  widget.baseColor,
                  widget.highlightColor,
                  widget.baseColor,
                ],
                stops: const [0.22, 0.50, 0.78],
              ).createShader(bounds);
            },
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Solid rounded-rect placeholder block — wrap in [ShimmerWidget] or use
/// inside a shared [ShimmerWidget] tree (only ONE ShaderMask animator is
/// needed to shimmer many boxes at once — see [ShimmerGroup]).
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double height;
  final double borderRadius;
  final Color color;

  const ShimmerBox({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 8,
    this.color = const Color(0xFFE1EAE7),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

class ShimmerCircle extends StatelessWidget {
  final double size;
  final Color color;

  const ShimmerCircle({
    super.key,
    this.size = 40,
    this.color = const Color(0xFFE1EAE7),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}


class ShimmerGroup extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const ShimmerGroup({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1600),
  });

  @override
  Widget build(BuildContext context) {
    return ShimmerWidget(
      duration: duration,
      baseColor: AppColors.background,
      highlightColor: Colors.white,
      child: child,
    );
  }
}


class ShimmerGroupDark extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const ShimmerGroupDark({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1600),
  });

  @override
  Widget build(BuildContext context) {
    return ShimmerWidget(
      duration: duration,
      baseColor: const Color(0xFF0E3A5C),
      highlightColor: AppColors.turquoise.withValues(alpha: 0.55),
      child: child,
    );
  }
}


class HomeShimmer extends StatelessWidget {
  const HomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _headerShimmer(),
            SizedBox(height: 20.h),
            _categoryChipsShimmer(),
            SizedBox(height: 24.h),
            _sectionTitleShimmer(),
            SizedBox(height: 12.h),
            _quickAiGridShimmer(),
            SizedBox(height: 24.h),
            _sectionTitleShimmer(showViewAll: true),
            SizedBox(height: 12.h),
            _recommendedCardsShimmer(),
            SizedBox(height: 24.h),
            _sectionTitleShimmer(),
            SizedBox(height: 12.h),
            _exploreMapShimmer(),
            SizedBox(height: 24.h),
            _sectionTitleShimmer(showViewAll: true),
            SizedBox(height: 12.h),
            _newListingsShimmer(),
            SizedBox(height: 24.h),
            _sectionTitleShimmer(),
            SizedBox(height: 12.h),
            _popularAreasShimmer(),
            SizedBox(height: 24.h),
            _sectionTitleShimmer(),
            SizedBox(height: 12.h),
            _agentShimmer(),
            SizedBox(height: 28.h),
            _ecosystemShimmer(),
            SizedBox(height: 100.h),
          ],
        ),
      ),
    );
  }

  // ---- Header --------------------------------------------------------
  Widget _headerShimmer() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 28.h),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28.r),
          bottomRight: Radius.circular(28.r),
        ),
      ),
      child: ShimmerGroupDark(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ShimmerBox(width: 110.w, height: 14.h, borderRadius: 4, color: Colors.white24),
                const Spacer(),
                ShimmerCircle(size: 30.w, color: Colors.white24),
                SizedBox(width: 10.w),
                ShimmerCircle(size: 32.w, color: Colors.white24),
              ],
            ),
            SizedBox(height: 16.h),
            ShimmerBox(width: 180.w, height: 22.h, borderRadius: 6, color: Colors.white24),
            SizedBox(height: 8.h),
            ShimmerBox(width: 220.w, height: 12.h, borderRadius: 4, color: Colors.white24),
            SizedBox(height: 18.h),
            ShimmerBox(width: double.infinity, height: 46.h, borderRadius: 16, color: Colors.white24),
          ],
        ),
      ),
    );
  }

  // ---- Category chips --------------------------------------------------
  Widget _categoryChipsShimmer() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: ShimmerGroup(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(4, (_) {
            return Column(
              children: [
                ShimmerBox(width: 56.w, height: 56.w, borderRadius: 16),
                SizedBox(height: 6.h),
                ShimmerBox(width: 40.w, height: 10.h, borderRadius: 4),
              ],
            );
          }),
        ),
      ),
    );
  }

  // ---- Generic section title -------------------------------------------
  Widget _sectionTitleShimmer({bool showViewAll = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: ShimmerGroup(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ShimmerBox(width: 150.w, height: 16.h, borderRadius: 4),
            if (showViewAll) ShimmerBox(width: 50.w, height: 12.h, borderRadius: 4),
          ],
        ),
      ),
    );
  }

  // ---- Quick AI discovery grid -------------------------------------------
  Widget _quickAiGridShimmer() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: ShimmerGroup(
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12.w,
            mainAxisSpacing: 12.h,
            childAspectRatio: 2.3,
          ),
          itemBuilder: (context, index) {
            return const ShimmerBox(borderRadius: 14, height: double.infinity);
          },
        ),
      ),
    );
  }

  // ---- Recommended property cards -------------------------------------------
  Widget _recommendedCardsShimmer() {
    return SizedBox(
      height: 270.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        itemCount: 2,
        separatorBuilder: (_, __) => SizedBox(width: 12.w),
        itemBuilder: (context, index) {
          return ShimmerGroup(
            child: Container(
              width: 240.w,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16.r)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(height: 120.h, borderRadius: 0, width: double.infinity),
                  Padding(
                    padding: EdgeInsets.all(10.r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 140.w, height: 14.h, borderRadius: 4),
                        SizedBox(height: 6.h),
                        ShimmerBox(width: 100.w, height: 10.h, borderRadius: 4),
                        SizedBox(height: 10.h),
                        ShimmerBox(width: 160.w, height: 10.h, borderRadius: 4),
                        SizedBox(height: 8.h),
                        ShimmerBox(width: 90.w, height: 16.h, borderRadius: 4),
                        SizedBox(height: 10.h),
                        ShimmerBox(width: double.infinity, height: 32.h, borderRadius: 10),
                      ],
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

  // ---- Explore map -------------------------------------------
  Widget _exploreMapShimmer() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: ShimmerGroup(
        child: Column(
          children: [
            ShimmerBox(width: double.infinity, height: 150.h, borderRadius: 16),
            SizedBox(height: 10.h),
            Row(
              children: [
                ShimmerBox(width: 200.w, height: 12.h, borderRadius: 4),
              ],
            ),
            SizedBox(height: 10.h),
            Row(
              children: [
                ShimmerBox(width: 90.w, height: 26.h, borderRadius: 20),
                SizedBox(width: 10.w),
                ShimmerBox(width: 100.w, height: 26.h, borderRadius: 20),
                SizedBox(width: 10.w),
                ShimmerBox(width: 80.w, height: 26.h, borderRadius: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---- New listings -------------------------------------------
  Widget _newListingsShimmer() {
    return SizedBox(
      height: 150.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        itemCount: 2,
        separatorBuilder: (_, __) => SizedBox(width: 12.w),
        itemBuilder: (context, index) {
          return ShimmerGroup(
            child: Container(
              width: 160.w,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14.r)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(height: 90.h, borderRadius: 0, width: double.infinity),
                  Padding(
                    padding: EdgeInsets.all(8.r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 100.w, height: 12.h, borderRadius: 4),
                        SizedBox(height: 6.h),
                        ShimmerBox(width: 70.w, height: 10.h, borderRadius: 4),
                      ],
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

  // ---- Popular areas -------------------------------------------
  Widget _popularAreasShimmer() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: ShimmerGroup(
        child: Row(
          children: [
            Expanded(child: ShimmerBox(height: 70.h, borderRadius: 14)),
            SizedBox(width: 12.w),
            Expanded(child: ShimmerBox(height: 70.h, borderRadius: 14)),
          ],
        ),
      ),
    );
  }

  // ---- Verified agent -------------------------------------------
  Widget _agentShimmer() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: ShimmerGroup(
        child: Container(
          padding: EdgeInsets.all(12.r),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14.r)),
          child: Row(
            children: [
              ShimmerCircle(size: 44.r),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 100.w, height: 12.h, borderRadius: 4),
                    SizedBox(height: 6.h),
                    ShimmerBox(width: 80.w, height: 10.h, borderRadius: 4),
                  ],
                ),
              ),
              ShimmerBox(width: 70.w, height: 28.h, borderRadius: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Future ecosystem (dark section) -------------------------------------------
  Widget _ecosystemShimmer() {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(horizontal: 20.w),
      padding: EdgeInsets.all(20.r),
      decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(24.r)),
      child: ShimmerGroupDark(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerBox(width: 140.w, height: 20.h, borderRadius: 8, color: Colors.white24),
            SizedBox(height: 16.h),
            ShimmerBox(width: double.infinity, height: 20.h, borderRadius: 4, color: Colors.white24),
            SizedBox(height: 8.h),
            ShimmerBox(width: 220.w, height: 20.h, borderRadius: 4, color: Colors.white24),
            SizedBox(height: 10.h),
            ShimmerBox(width: double.infinity, height: 12.h, borderRadius: 4, color: Colors.white24),
            SizedBox(height: 6.h),
            ShimmerBox(width: 250.w, height: 12.h, borderRadius: 4, color: Colors.white24),
            SizedBox(height: 18.h),
            SizedBox(
              height: 160.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                separatorBuilder: (_, __) => SizedBox(width: 12.w),
                itemBuilder: (context, index) {
                  return ShimmerBox(width: 150.w, height: double.infinity, borderRadius: 16, color: Colors.white24);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal carousel shimmer for Boosted Properties, New Listings, or Recommendations
class HorizontalPropertyShimmer extends StatelessWidget {
  const HorizontalPropertyShimmer({
    super.key,
    this.height,
    this.cardWidth,
    this.itemCount = 3,
  });

  final double? height;
  final double? cardWidth;
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final effectiveHeight = height ?? 260.h;
    final effectiveWidth = cardWidth ?? 260.w;

    return SizedBox(
      height: effectiveHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20.w),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, __) => SizedBox(width: 14.w),
        itemBuilder: (context, index) {
          return ShimmerGroup(
            child: Container(
              width: effectiveWidth,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                border: Border.all(color: Colors.black12, width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBox(
                    width: double.infinity,
                    height: (effectiveHeight * 0.52).clamp(100.0, 160.0),
                    borderRadius: 16,
                  ),
                  Padding(
                    padding: EdgeInsets.all(12.r),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 160.w, height: 14.h, borderRadius: 4),
                        SizedBox(height: 8.h),
                        ShimmerBox(width: 110.w, height: 10.h, borderRadius: 4),
                        SizedBox(height: 12.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ShimmerBox(width: 80.w, height: 16.h, borderRadius: 4),
                            ShimmerBox(width: 50.w, height: 22.h, borderRadius: 6),
                          ],
                        ),
                      ],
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
}

/// Shimmer skeleton for saved/favorite properties screen
class SavedPropertyShimmer extends StatelessWidget {
  const SavedPropertyShimmer({
    super.key,
    this.itemCount = 4,
  });

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
      itemCount: itemCount,
      separatorBuilder: (_, __) => SizedBox(height: 14.h),
      itemBuilder: (context, index) {
        return ShimmerGroup(
          child: Container(
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: Colors.black12, width: 0.8),
            ),
            child: Row(
              children: [
                ShimmerBox(width: 100.w, height: 90.h, borderRadius: 12),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: 130.w, height: 14.h, borderRadius: 4),
                      SizedBox(height: 8.h),
                      ShimmerBox(width: 90.w, height: 10.h, borderRadius: 4),
                      SizedBox(height: 12.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ShimmerBox(width: 70.w, height: 14.h, borderRadius: 4),
                          ShimmerCircle(size: 26.r),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shimmer skeleton for notification list screen
class NotificationShimmer extends StatelessWidget {
  const NotificationShimmer({
    super.key,
    this.itemCount = 6,
  });

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
      itemCount: itemCount,
      separatorBuilder: (_, __) => SizedBox(height: 12.h),
      itemBuilder: (context, index) {
        return ShimmerGroup(
          child: Container(
            padding: EdgeInsets.all(14.r),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14.r),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerCircle(size: 40.r),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: double.infinity, height: 13.h, borderRadius: 4),
                      SizedBox(height: 6.h),
                      ShimmerBox(width: 180.w, height: 10.h, borderRadius: 4),
                      SizedBox(height: 8.h),
                      ShimmerBox(width: 60.w, height: 9.h, borderRadius: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Full property card listing shimmer for view-all / search screen
class PropertyListShimmer extends StatelessWidget {
  const PropertyListShimmer({
    super.key,
    this.itemCount = 3,
  });

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
      itemCount: itemCount,
      separatorBuilder: (_, __) => SizedBox(height: 16.h),
      itemBuilder: (context, index) {
        return ShimmerGroup(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18.r),
              border: Border.all(color: Colors.black12, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerBox(width: double.infinity, height: 160.h, borderRadius: 18),
                Padding(
                  padding: EdgeInsets.all(14.r),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ShimmerBox(width: 160.w, height: 16.h, borderRadius: 4),
                          ShimmerBox(width: 70.w, height: 16.h, borderRadius: 4),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      ShimmerBox(width: 120.w, height: 12.h, borderRadius: 4),
                      SizedBox(height: 14.h),
                      Row(
                        children: [
                          ShimmerBox(width: 60.w, height: 18.h, borderRadius: 4),
                          SizedBox(width: 12.w),
                          ShimmerBox(width: 60.w, height: 18.h, borderRadius: 4),
                          SizedBox(width: 12.w),
                          ShimmerBox(width: 60.w, height: 18.h, borderRadius: 4),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ============================================================================
// CLEAN ARCHITECTURE SMOOTH TRANSITION & STAGGERED ENTRANCE
// Inspired by high-end modern web & mobile fluid motion (cubic-bezier ease-out)
// ============================================================================

/// Ultra-smooth slide-up and fade-in entrance animation for freshly loaded
/// content, eliminating jarring layout pops.
class SmoothEntrance extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final double slideOffset;

  const SmoothEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 450),
    this.slideOffset = 14.0,
  });

  @override
  State<SmoothEntrance> createState() => _SmoothEntranceState();
}

class _SmoothEntranceState extends State<SmoothEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.slideOffset / 100),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

/// Helper that wraps children in a staggered cascading entrance animation.
class StaggeredEntrance extends StatelessWidget {
  final List<Widget> children;
  final Duration baseDelay;
  final Duration stepDelay;
  final double slideOffset;

  const StaggeredEntrance({
    super.key,
    required this.children,
    this.baseDelay = Duration.zero,
    this.stepDelay = const Duration(milliseconds: 40),
    this.slideOffset = 14.0,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(children.length, (index) {
        return SmoothEntrance(
          delay: baseDelay + (stepDelay * index),
          slideOffset: slideOffset,
          child: children[index],
        );
      }),
    );
  }
}

// ============================================================================
// CLEAN ARCHITECTURE REUSABLE DESIGN SYSTEM SKELETONS (AppSkeleton)
// Configured with exact DigiNiwas Theme Colors & High-Efficiency Layouts
// ============================================================================

class AppSkeleton {
  AppSkeleton._();

  /// Reusable list row skeleton: Icon / Avatar + Title + Subtitle + Action Pill
  /// (Uses lightweight [ShimmerBox] so wrapping in a single [ShimmerGroup] runs
  /// ONE synchronized GPU shader wave across all rows.)
  static Widget row({
    double? height,
    double borderRadius = 18,
    EdgeInsetsGeometry? margin,
  }) {
    return Container(
      margin: margin ?? EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius.r),
        border: Border.all(color: const Color(0xFFEAF2EF)),
      ),
      child: Row(
        children: [
          ShimmerBox(width: 44.r, height: 44.r, borderRadius: 14.r),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ShimmerBox(width: 130.w, height: 14.h, borderRadius: 5.r),
                SizedBox(height: 6.h),
                ShimmerBox(width: 180.w, height: 11.h, borderRadius: 5.r),
              ],
            ),
          ),
          SizedBox(width: 10.w),
          ShimmerBox(width: 54.w, height: 22.h, borderRadius: 11.r),
        ],
      ),
    );
  }

  /// Synchronized scrollable list skeleton using a single shared shimmer wave.
  static Widget list({
    int count = 5,
    EdgeInsetsGeometry? padding,
    double borderRadius = 18,
  }) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding ?? EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
      itemCount: count,
      itemBuilder: (_, __) => ShimmerGroup(
        child: row(borderRadius: borderRadius),
      ),
    );
  }

  /// Synchronized property / campaign card list skeleton.
  static Widget propertyList({
    int count = 3,
    double? cardHeight,
    EdgeInsetsGeometry? padding,
  }) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding ?? EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 24.h),
      itemCount: count,
      itemBuilder: (_, __) => ShimmerGroup(
        child: propertyCard(
          height: cardHeight ?? 140.h,
          margin: EdgeInsets.only(bottom: 14.h),
        ),
      ),
    );
  }

  /// 4-column quick actions grid skeleton
  static Widget grid4({EdgeInsetsGeometry? padding}) {
    return ShimmerGroup(
      child: Padding(
        padding: padding ?? EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(4, (_) {
            return Expanded(
              child: Container(
                margin: EdgeInsets.symmetric(horizontal: 4.w),
                padding: EdgeInsets.symmetric(vertical: 12.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFFEAF2EF)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ShimmerBox(width: 28.r, height: 28.r, borderRadius: 10.r),
                    SizedBox(height: 8.h),
                    ShimmerBox(width: 46.w, height: 10.h, borderRadius: 4.r),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  /// 2-column metrics cards skeleton
  static Widget grid2({EdgeInsetsGeometry? padding}) {
    return ShimmerGroup(
      child: Padding(
        padding: padding ?? EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        child: Row(
          children: [
            Expanded(child: metricCard()),
            SizedBox(width: 12.w),
            Expanded(child: metricCard()),
          ],
        ),
      ),
    );
  }

  /// Single metric box skeleton
  static Widget metricCard() {
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: const Color(0xFFEAF2EF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ShimmerBox(width: 65.w, height: 11.h, borderRadius: 4.r),
          SizedBox(height: 8.h),
          ShimmerBox(width: 90.w, height: 22.h, borderRadius: 6.r),
          SizedBox(height: 6.h),
          ShimmerBox(width: 50.w, height: 12.h, borderRadius: 5.r),
        ],
      ),
    );
  }

  /// Full-width rounded promo / announcement banner skeleton
  static Widget banner({double? height, EdgeInsetsGeometry? margin}) {
    return ShimmerGroup(
      child: Container(
        height: height ?? 120.h,
        margin: margin ?? EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22.r),
          border: Border.all(color: const Color(0xFFEAF2EF)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ShimmerBox(width: 80.w, height: 16.h, borderRadius: 6.r),
                  SizedBox(height: 10.h),
                  ShimmerBox(width: 140.w, height: 20.h, borderRadius: 6.r),
                  SizedBox(height: 8.h),
                  ShimmerBox(width: 90.w, height: 26.h, borderRadius: 12.r),
                ],
              ),
            ),
            ShimmerBox(width: 60.r, height: 60.r, borderRadius: 18.r),
          ],
        ),
      ),
    );
  }

  /// Full property listing card skeleton (single shared wave via ShimmerGroup)
  static Widget propertyCard({
    double? width,
    double? height,
    EdgeInsetsGeometry? margin,
  }) {
    return Container(
      width: width ?? double.infinity,
      margin: margin ?? EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: const Color(0xFFEAF2EF)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ShimmerBox(
            width: double.infinity,
            height: height ?? 140.h,
            borderRadius: 20.r,
          ),
          Padding(
            padding: EdgeInsets.all(14.r),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ShimmerBox(width: 140.w, height: 16.h, borderRadius: 5.r),
                    ShimmerBox(width: 70.w, height: 16.h, borderRadius: 5.r),
                  ],
                ),
                SizedBox(height: 8.h),
                ShimmerBox(width: 100.w, height: 12.h, borderRadius: 4.r),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    ShimmerBox(width: 60.w, height: 20.h, borderRadius: 7.r),
                    SizedBox(width: 8.w),
                    ShimmerBox(width: 60.w, height: 20.h, borderRadius: 7.r),
                    const Spacer(),
                    ShimmerBox(width: 75.w, height: 26.h, borderRadius: 10.r),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}