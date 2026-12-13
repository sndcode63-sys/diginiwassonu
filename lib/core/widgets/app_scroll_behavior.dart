import 'package:flutter/material.dart';

/// Global iOS-grade scroll behavior that enforces [BouncingScrollPhysics]
/// across all scrollable lists, grids, and single-child views, eliminating
/// abrupt clamping and harsh overscroll glows.
class AppBouncingScrollBehavior extends MaterialScrollBehavior {
  const AppBouncingScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // Disable Android stretch / ripple glow to keep the clean iOS bounce feel.
    return child;
  }
}
