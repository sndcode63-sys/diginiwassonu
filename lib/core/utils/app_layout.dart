import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Shared bottom spacing so every screen keeps the same visual margin.
class AppLayout {
  AppLayout._();

  /// Breathing gap above the floating bottom nav bar. In a `Scaffold` with
  /// `extendBody: true` and `bottomNavigationBar`, `MediaQuery.padding.bottom`
  /// already includes the nav bar height, so only a small gap is needed.
  static double get tabNavClearance => 14.h;

  /// Space above the system bottom inset on pushed screens without a bottom
  /// bar (use together with `SafeArea(bottom: true)`).
  static double get pageBottom => 20.h;

  /// Full bottom padding for scroll content inside a home tab shell where the
  /// scroll view reaches the screen edge (no inner SafeArea).
  static double tabShellBottom(BuildContext context) =>
      MediaQuery.of(context).padding.bottom + tabNavClearance;
}
