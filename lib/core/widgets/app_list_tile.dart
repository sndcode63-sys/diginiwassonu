import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import 'app_bounceable.dart';

/// An iOS-grade grouped list tile with subtle bounce, icon container,
/// title, subtitle, trailing badge/chevron.
class AppListTile extends StatelessWidget {
  const AppListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.leadingIcon,
    this.leadingBgColor,
    this.leadingIconColor,
    this.trailing,
    this.trailingText,
    this.showChevron = true,
    this.onTap,
    this.padding,
    this.backgroundColor = Colors.white,
    this.borderRadius,
    this.border,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final IconData? leadingIcon;
  final Color? leadingBgColor;
  final Color? leadingIconColor;
  final Widget? trailing;
  final String? trailingText;
  final bool showChevron;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final Color backgroundColor;
  final BorderRadius? borderRadius;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? BorderRadius.circular(16.r);

    Widget content = Container(
      padding: padding ?? EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: effectiveRadius,
        border: border ?? Border.all(color: const Color(0xFFF1F5F9), width: 1.0),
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
          if (leading != null) ...[
            leading!,
            SizedBox(width: 14.w),
          ] else if (leadingIcon != null) ...[
            Container(
              width: 42.w,
              height: 42.w,
              decoration: BoxDecoration(
                color: leadingBgColor ?? const Color(0xFFEAF7F1),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                leadingIcon,
                size: 20.sp,
                color: leadingIconColor ?? const Color(0xFF007A5E),
              ),
            ),
            SizedBox(width: 14.w),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0F2544),
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  SizedBox(height: 3.h),
                  Text(
                    subtitle!,
                    style: GoogleFonts.poppins(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailingText != null) ...[
            Text(
              trailingText!,
              style: GoogleFonts.poppins(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(width: 6.w),
          ],
          if (trailing != null) ...[
            trailing!,
          ] else if (showChevron) ...[
            Icon(
              Icons.chevron_right_rounded,
              size: 20.sp,
              color: const Color(0xFF94A3B8),
            ),
          ],
        ],
      ),
    );

    if (onTap != null) {
      return AppBounceable(
        onTap: onTap,
        scaleFactor: 0.98,
        child: content,
      );
    }

    return content;
  }
}
