import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

enum AppBadgeVariant {
  success,
  warning,
  error,
  info,
  neutral,
  teal,
  navy,
}

/// An iOS-grade pill badge for tags, statuses, verification, and lead states.
class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    required this.label,
    this.variant = AppBadgeVariant.neutral,
    this.icon,
    this.showDot = false,
    this.customBgColor,
    this.customTextColor,
    this.fontSize,
    this.padding,
    this.borderRadius,
  });

  final String label;
  final AppBadgeVariant variant;
  final IconData? icon;
  final bool showDot;
  final Color? customBgColor;
  final Color? customTextColor;
  final double? fontSize;
  final EdgeInsetsGeometry? padding;
  final double? borderRadius;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = _getColors();

    final effectiveBg = customBgColor ?? bg;
    final effectiveFg = customTextColor ?? fg;

    return Container(
      padding: padding ?? EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.circular(borderRadius ?? 20.r),
        border: border != null ? Border.all(color: border, width: 0.8) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showDot) ...[
            Container(
              width: 5.5.w,
              height: 5.5.w,
              decoration: BoxDecoration(
                color: effectiveFg,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: 5.w),
          ] else if (icon != null) ...[
            Icon(icon, size: (fontSize ?? 11.sp) + 2.sp, color: effectiveFg),
            SizedBox(width: 4.w),
          ],
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: fontSize ?? 11.sp,
              fontWeight: FontWeight.w600,
              color: effectiveFg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  (Color bg, Color fg, Color? border) _getColors() {
    switch (variant) {
      case AppBadgeVariant.success:
        return (
          const Color(0xFFEAF7F1),
          const Color(0xFF007A5E),
          const Color(0xFFBBE5D5),
        );
      case AppBadgeVariant.warning:
        return (
          const Color(0xFFFFF7ED),
          const Color(0xFFC26100),
          const Color(0xFFFFD8A8),
        );
      case AppBadgeVariant.error:
        return (
          const Color(0xFFFEF2F2),
          const Color(0xFFDC2626),
          const Color(0xFFFECACA),
        );
      case AppBadgeVariant.info:
        return (
          const Color(0xFFEFF6FF),
          const Color(0xFF1D4ED8),
          const Color(0xFFBFDBFE),
        );
      case AppBadgeVariant.teal:
        return (
          const Color(0xFF007A5E),
          Colors.white,
          null,
        );
      case AppBadgeVariant.navy:
        return (
          const Color(0xFF0C233B),
          Colors.white,
          null,
        );
      case AppBadgeVariant.neutral:
        return (
          const Color(0xFFF1F5F9),
          const Color(0xFF475569),
          const Color(0xFFE2E8F0),
        );
    }
  }
}
