import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

/// Distinct multi-color palettes for the 4-side animated glowing borders
class SellerStatPalettes {
  static const List<Color> palette1 = [
    Color(0xFF00C985),
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF00C985),
  ];

  static const List<Color> palette2 = [
    Color(0xFF10B981),
    Color(0xFF06B6D4),
    Color(0xFF6366F1),
    Color(0xFF14B8A6),
    Color(0xFF10B981),
  ];

  static const List<Color> palette3 = [
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
    Color(0xFFF59E0B),
  ];

  static const List<Color> palette4 = [
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFF97316),
    Color(0xFF06B6D4),
    Color(0xFF8B5CF6),
  ];

  static const List<Color> palette5 = [
    Color(0xFF06B6D4),
    Color(0xFF10B981),
    Color(0xFFEAB308),
    Color(0xFF3B82F6),
    Color(0xFF06B6D4),
  ];
}

/// 4-Side Continuous Multi-Color Rotating Glowing Border Card
class MultiColorAnimatedBorderCard extends StatefulWidget {
  const MultiColorAnimatedBorderCard({
    super.key,
    required this.child,
    required this.colors,
    this.borderRadius = 18,
    this.borderWidth = 2.0,
    this.phaseOffset = 0.0,
    this.duration = const Duration(milliseconds: 3400),
    this.backgroundColor = Colors.white,
    this.padding,
    this.onTap,
    this.showGlow = false,
    this.showShadow = false,
  });

  final Widget child;
  final List<Color> colors;
  final double borderRadius;
  final double borderWidth;
  final double phaseOffset; // 0.0 to 1.0 so adjacent cards shift colors asynchronously
  final Duration duration;
  final Color backgroundColor;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final bool showGlow;
  final bool showShadow;

  @override
  State<MultiColorAnimatedBorderCard> createState() =>
      _MultiColorAnimatedBorderCardState();
}

class _MultiColorAnimatedBorderCardState
    extends State<MultiColorAnimatedBorderCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius.r;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = (_controller.value + widget.phaseOffset) % 1.0;
          final angle = progress * 2 * math.pi;

          return CustomPaint(
            painter: _MultiColorSweepBorderPainter(
              angle: angle,
              colors: widget.colors,
              borderRadius: radius,
              strokeWidth: widget.borderWidth,
              showGlow: widget.showGlow,
            ),
            child: Container(
              margin: EdgeInsets.all(widget.borderWidth),
              padding: widget.padding,
              decoration: BoxDecoration(
                color: widget.backgroundColor,
                borderRadius: BorderRadius.circular(
                  math.max(0, radius - widget.borderWidth),
                ),
                boxShadow: widget.showShadow
                    ? [
                        BoxShadow(
                          color: widget.colors.first.withValues(alpha: 0.12),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: child,
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _MultiColorSweepBorderPainter extends CustomPainter {
  _MultiColorSweepBorderPainter({
    required this.angle,
    required this.colors,
    required this.borderRadius,
    required this.strokeWidth,
    this.showGlow = false,
  });

  final double angle;
  final List<Color> colors;
  final double borderRadius;
  final double strokeWidth;
  final bool showGlow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(borderRadius),
    );

    final sweepShader = SweepGradient(
      colors: colors,
      transform: GradientRotation(angle),
    ).createShader(rect);

    if (showGlow) {
      // Soft outer ambient glow
      final glowPaint = Paint()
        ..shader = sweepShader
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 1.8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
      canvas.drawRRect(rrect, glowPaint);
    }

    // Crisp 4-side animated border
    final borderPaint = Paint()
      ..shader = sweepShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawRRect(rrect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _MultiColorSweepBorderPainter oldDelegate) {
    return oldDelegate.angle != angle ||
        oldDelegate.colors != colors ||
        oldDelegate.showGlow != showGlow;
  }
}

/// Curved Emerald Top Header matching the DigiNiwas Seller design
class SellerWaveHeader extends StatelessWidget {
  const SellerWaveHeader({
    super.key,
    required this.child,
    this.height,
  });

  final Widget child;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _BottomWaveClipper(),
      child: Container(
        width: double.infinity,
        height: height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF044A38),
              Color(0xFF086B4E),
              Color(0xFF0E8F63),
            ],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Stack(
          children: [
            // Soft radial highlight top-right
            Positioned(
              right: -30.w,
              top: -30.h,
              child: Container(
                width: 170.w,
                height: 170.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF5EEAD4).withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Soft decorative circle bottom-left
            Positioned(
              left: -40.w,
              bottom: 10.h,
              child: Container(
                width: 130.w,
                height: 130.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 24.h);

    final firstControlPoint = Offset(size.width * 0.25, size.height);
    final firstEndPoint = Offset(size.width * 0.52, size.height - 14.h);
    path.quadraticBezierTo(
      firstControlPoint.dx,
      firstControlPoint.dy,
      firstEndPoint.dx,
      firstEndPoint.dy,
    );

    final secondControlPoint = Offset(size.width * 0.80, size.height - 28.h);
    final secondEndPoint = Offset(size.width, size.height - 10.h);
    path.quadraticBezierTo(
      secondControlPoint.dx,
      secondControlPoint.dy,
      secondEndPoint.dx,
      secondEndPoint.dy,
    );

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Smooth staggered slide-up + fade entrance for cards
class StaggeredSlideEntrance extends StatefulWidget {
  const StaggeredSlideEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 420),
  });

  final Widget child;
  final int index;
  final Duration duration;

  @override
  State<StaggeredSlideEntrance> createState() => _StaggeredSlideEntranceState();
}

class _StaggeredSlideEntranceState extends State<StaggeredSlideEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    Future.delayed(Duration(milliseconds: (widget.index * 55).clamp(0, 350)), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: widget.child,
      ),
    );
  }
}

/// White DigiNiwas Logo Lockup for the Emerald Wave Header
class DigiNiwasWhiteBrandLogo extends StatelessWidget {
  const DigiNiwasWhiteBrandLogo({super.key, this.height = 34});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/app_logo_light.png',
      height: height.h,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(6.r),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(Icons.home_work_rounded, color: Colors.white, size: 22.sp),
          ),
          SizedBox(width: 8.w),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'DigiNiwas',
                style: GoogleFonts.poppins(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.05,
                ),
              ),
              Text(
                'Buy • Sell • Rent',
                style: GoogleFonts.poppins(
                  fontSize: 8.5.sp,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFFA7F3D0),
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}