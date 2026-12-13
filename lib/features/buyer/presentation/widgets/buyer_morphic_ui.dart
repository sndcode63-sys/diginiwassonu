import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/utils/animation_utils.dart';

/// Shared v3 Flagship Morphic & Pure-White Design System for all Buyer screens.
class BuyerMorphicTheme {
  BuyerMorphicTheme._();

  static const Color primaryGreen = Color(0xFF0A5C4A);
  static const Color mintAccent = Color(0xFF14A383);
  static const Color softMint = Color(0xFFE8F3EF);
  static const Color pureWhite = Colors.white;
  static const Color cardBorder = Color(0xFFEAF0EE);
  static const Color ink = Color(0xFF0B1B2E);
  static const Color muted = Color(0xFF5B6B7C);

  static List<BoxShadow> get morphicShadows => const [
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

  static BoxDecoration cardDecoration({
    double radius = 18,
    Color? borderColor,
    bool elevated = true,
  }) {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, Color(0xFFFAFDFC)],
      ),
      borderRadius: BorderRadius.circular(radius.r),
      border: Border.all(
        color: borderColor ?? cardBorder,
        width: 1.0,
      ),
      boxShadow: elevated ? morphicShadows : null,
    );
  }
}

/// Pure-white morphic elevated card with optional spring-press animation.
class BuyerMorphicCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Color? borderColor;
  final bool elevated;

  const BuyerMorphicCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.borderRadius = 18,
    this.borderColor,
    this.elevated = true,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BuyerMorphicTheme.cardDecoration(
        radius: borderRadius,
        borderColor: borderColor,
        elevated: elevated,
      ),
      child: child,
    );

    if (onTap == null) return box;
    return ScaleTap(
      onTap: onTap,
      pressedScale: 0.975,
      child: box,
    );
  }
}

/// Frosted glassmorphic pill for overlays (Verified, RERA, photo counter, etc.).
class BuyerGlassPill extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final VoidCallback? onTap;

  const BuyerGlassPill({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 999,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pill = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: padding ?? EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.84),
            borderRadius: BorderRadius.circular(borderRadius.r),
            border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x140B1B2E),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );

    if (onTap == null) return pill;
    return ScaleTap(onTap: onTap, pressedScale: 0.93, child: pill);
  }
}

/// Subtle animated radar pulse dot for live status indicators (AI, Map, Visits).
class BuyerPulseDot extends StatefulWidget {
  final Color color;
  final double size;

  const BuyerPulseDot({
    super.key,
    this.color = BuyerMorphicTheme.mintAccent,
    this.size = 8,
  });

  @override
  State<BuyerPulseDot> createState() => _BuyerPulseDotState();
}

class _BuyerPulseDotState extends State<BuyerPulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size * 2.2,
      height: widget.size * 2.2,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ctrl,
            builder: (_, __) {
              final scale = 0.8 + (_ctrl.value * 1.1);
              final opacity = (1.0 - _ctrl.value).clamp(0.0, 1.0) * 0.65;
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: opacity),
                  ),
                ),
              );
            },
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Smooth left-to-right shining light sweep animation for section headings.
class BuyerShiningText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final int maxLines;
  final TextOverflow overflow;
  final Color shineColor;

  const BuyerShiningText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.shineColor = BuyerMorphicTheme.mintAccent,
  });

  @override
  State<BuyerShiningText> createState() => _BuyerShiningTextState();
}

class _BuyerShiningTextState extends State<BuyerShiningText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.style.color ?? BuyerMorphicTheme.ink;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) {
        final slide = -1.0 + (_ctrl.value * 3.0);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(slide - 0.5, 0),
              end: Alignment(slide + 0.5, 0),
              colors: [
                baseColor,
                widget.shineColor,
                Colors.white.withValues(alpha: 0.92),
                widget.shineColor,
                baseColor,
              ],
              stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: Text(
        widget.text,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
        style: widget.style,
      ),
    );
  }
}
