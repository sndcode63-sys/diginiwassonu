import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/services/notification_service.dart';
import 'core/utils/app_logger.dart';

class AppHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Accept self-signed certificates in debug builds only.
  if (kDebugMode) {
    HttpOverrides.global = AppHttpOverrides();
  }
  AppLogger.i('🚀 App started');

  // Draw the first frame immediately. Push notification setup (Firebase,
  // permission dialogs, FCM token) runs right after so it never blocks
  // app cold start.
  runApp(const MyApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(() async {
      try {
        await NotificationService.instance.initialize();
      } catch (e, stack) {
        AppLogger.e('Failed to initialize NotificationService in main()', e, stack);
      }
    }());
  });
}
