import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Shared page transition timings & curves for DigiNiwas.
class AppPageTransitions {
  AppPageTransitions._();

  /// Smooth deceleration curve used across DigiNiwas transitions.
  static const Curve smoothCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  /// Slightly snappier spring-like curve for bottom-up sheets.
  static const Curve sheetCurve = Cubic(0.16, 1.0, 0.3, 1.0);

  /// Normal speed for property details container-transform expansion.
  static const Duration heroExpandDuration = Duration(milliseconds: 460);

  /// Normal speed for standard push/pop screen transitions across the app.
  static const Duration parallaxDuration = Duration(milliseconds: 380);

  /// Normal speed for full-screen creation / AI / modal flows.
  static const Duration sheetDuration = Duration(milliseconds: 420);

  /// Normal speed for splash, role picker, and dashboard switches.
  static const Duration fadeDuration = Duration(milliseconds: 360);

  /// Legacy alias kept for compatibility.
  static const Duration defaultDuration = parallaxDuration;

  /// Builds a rounded-to-sharp smooth flight shuttle for property image Hero transitions.
  static Widget propertyHeroFlightShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final targetHero = flightDirection == HeroFlightDirection.push
        ? toHeroContext.widget as Hero
        : fromHeroContext.widget as Hero;

    final curved = CurvedAnimation(
      parent: animation,
      curve: smoothCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final radiusTween = flightDirection == HeroFlightDirection.push
        ? Tween<double>(begin: 16.0, end: 0.0)
        : Tween<double>(begin: 0.0, end: 16.0);

    return AnimatedBuilder(
      animation: curved,
      child: targetHero.child,
      builder: (context, child) {
        final radius = radiusTween.evaluate(curved);
        return ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: child,
        );
      },
    );
  }

  /// Reusable smooth parallax route for direct `Navigator.push(...)` calls.
  static Route<T> smoothRoute<T>(Widget page) {
    return PageRouteBuilder<T>(
      transitionDuration: parallaxDuration,
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          SharedAxisParallaxTransition().buildTransition(
        context,
        smoothCurve,
        Alignment.center,
        animation,
        secondaryAnimation,
        child,
      ),
    );
  }

  /// Reusable smooth fade + subtle scale route for full-screen media viewers.
  static Route<T> mediaRoute<T>(Widget page) {
    return PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          GentleFadeScaleTransition().buildTransition(
        context,
        smoothCurve,
        Alignment.center,
        animation,
        secondaryAnimation,
        child,
      ),
    );
  }
}
class HeroExpandTransition extends CustomTransition {
  HeroExpandTransition();

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppPageTransitions.smoothCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final fadeAnim = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.08, 0.85, curve: Curves.easeOut),
      reverseCurve: const Interval(0.0, 0.65, curve: Curves.easeIn),
    );

    final scaleAnim = Tween<double>(
      begin: 0.975,
      end: 1.0,
    ).animate(curved);

    final offsetAnim = Tween<Offset>(
      begin: const Offset(0.0, 0.025),
      end: Offset.zero,
    ).animate(curved);

    final exitScale = Tween<double>(
      begin: 1.0,
      end: 0.96,
    ).animate(CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppPageTransitions.smoothCurve,
    ));

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: FadeTransition(
            opacity: fadeAnim,
            child: ColoredBox(
              color: const Color(0xFF062B49).withValues(alpha: 0.16),
            ),
          ),
        ),
        ScaleTransition(
          scale: exitScale,
          child: FadeTransition(
            opacity: fadeAnim,
            child: SlideTransition(
              position: offsetAnim,
              child: ScaleTransition(
                scale: scaleAnim,
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}


class SharedAxisParallaxTransition extends CustomTransition {
  SharedAxisParallaxTransition();

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enterCurve = CurvedAnimation(
      parent: animation,
      curve: AppPageTransitions.smoothCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final exitCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppPageTransitions.smoothCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final enterSlide = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(enterCurve);

    final exitSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.18, 0.0),
    ).animate(exitCurve);

    final exitScale = Tween<double>(
      begin: 1.0,
      end: 0.97,
    ).animate(exitCurve);

    final scrimFade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: FadeTransition(
            opacity: scrimFade,
            child: ColoredBox(
              color: const Color(0xFF062B49).withValues(alpha: 0.14),
            ),
          ),
        ),
        SlideTransition(
          position: exitSlide,
          child: ScaleTransition(
            scale: exitScale,
            child: SlideTransition(
              position: enterSlide,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF062B49).withValues(alpha: 0.14),
                      blurRadius: 24,
                      offset: const Offset(-6, 0),
                    ),
                  ],
                ),
                child: child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Silky Sheet Slide-Up — For creation flows, AI assistant, boost & compare.
///
/// Slides smoothly upward with dynamic rounded-to-sharp top corners and a soft
/// navy scrim behind the sheet.
class SilkySheetSlideTransition extends CustomTransition {
  SilkySheetSlideTransition();

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enterCurve = CurvedAnimation(
      parent: animation,
      curve: AppPageTransitions.sheetCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final exitScale = Tween<double>(
      begin: 1.0,
      end: 0.96,
    ).animate(CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppPageTransitions.smoothCurve,
    ));

    final slide = Tween<Offset>(
      begin: const Offset(0.0, 1.0),
      end: Offset.zero,
    ).animate(enterCurve);

    final radiusAnim = Tween<double>(
      begin: 26.0,
      end: 0.0,
    ).animate(enterCurve);

    final scrimFade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: FadeTransition(
            opacity: scrimFade,
            child: ColoredBox(
              color: const Color(0xFF062B49).withValues(alpha: 0.22),
            ),
          ),
        ),
        ScaleTransition(
          scale: exitScale,
          child: SlideTransition(
            position: slide,
            child: AnimatedBuilder(
              animation: radiusAnim,
              child: child,
              builder: (context, sheetChild) {
                final r = radiusAnim.value;
                return ClipRRect(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(r)),
                  child: sheetChild,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Gentle Fade + Subtle Scale — For top-level transitions (Splash, Role, Dashboards).
class GentleFadeScaleTransition extends CustomTransition {
  GentleFadeScaleTransition();

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppPageTransitions.smoothCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final scaleAnim = Tween<double>(
      begin: 0.985,
      end: 1.0,
    ).animate(curved);

    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: scaleAnim,
        child: child,
      ),
    );
  }
}

/// Soft Zoom Rise — Available for compact modal-like pages if needed.
class SoftZoomRiseTransition extends CustomTransition {
  SoftZoomRiseTransition();

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppPageTransitions.smoothCurve,
      reverseCurve: Curves.easeInCubic,
    );

    final fadeAnim = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.0, 0.78, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    final scaleAnim = Tween<double>(
      begin: 0.955,
      end: 1.0,
    ).animate(curved);

    final offsetAnim = Tween<Offset>(
      begin: const Offset(0.0, 0.03),
      end: Offset.zero,
    ).animate(curved);

    final exitScale = Tween<double>(
      begin: 1.0,
      end: 0.96,
    ).animate(CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppPageTransitions.smoothCurve,
    ));

    return ScaleTransition(
      scale: exitScale,
      child: FadeTransition(
        opacity: fadeAnim,
        child: SlideTransition(
          position: offsetAnim,
          child: ScaleTransition(
            scale: scaleAnim,
            child: child,
          ),
        ),
      ),
    );
  }
}
