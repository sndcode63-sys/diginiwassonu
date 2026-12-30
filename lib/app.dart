import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'core/bindings/initial_binding.dart';
import 'core/routes/app_pages.dart';
import 'core/routes/app_routes.dart';
import 'core/routes/app_transitions.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_scroll_behavior.dart';
import 'core/widgets/app_toast.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      // The default font scaler uses the width ratio only. On a tablet or a
      // desktop window the width ratio is much larger than the height ratio,
      // so fonts would grow much faster than the rest of the layout. Scale text
      // with the smaller of the two ratios instead.
      fontSizeResolver: (fontSize, instance) =>
          fontSize * instance.scaleText,
      builder: (context, child) {
        return GetMaterialApp(
          scaffoldMessengerKey: AppToast.messengerKey,
          title: 'DigiNiwas',
          debugShowCheckedModeBanner: false,
          initialBinding: InitialBinding(),
          initialRoute: AppRoutes.splash,
          getPages: AppPages.pages,
          defaultTransition: Transition.fadeIn,
          customTransition: SharedAxisParallaxTransition(),
          transitionDuration: AppPageTransitions.parallaxDuration,
          scrollBehavior: const AppBouncingScrollBehavior(),
          theme: AppTheme.lightTheme,
        );
      },
    );
  }
}
