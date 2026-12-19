import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import '../../firebase_options.dart';
import '../constants/api_constants.dart';
import '../network/api_service.dart';
import '../storage/secure_storage_service.dart';
import '../storage/storage_service.dart';
import '../utils/app_logger.dart';
import '../utils/notification_navigation.dart';
import '../../features/buyer/controllers/buyer_home_controller.dart';
import '../../features/partner/controllers/partner_home_controller.dart';
import '../../features/seller/controllers/seller_controller.dart';

/// Top-level background message handler required by FirebaseMessaging.
/// Must be outside of any class and annotated with @pragma('vm:entry-point').
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    AppLogger.i('Handling background FCM message: ${message.messageId}');
    // The background isolate is separate from the UI isolate. Local notifications
    // must be initialized again here before they can be shown.
    await NotificationService.ensureLocalNotificationsReady();
    // On iOS the OS already displays messages that carry a notification payload.
    if (!Platform.isIOS || message.notification == null) {
      await NotificationService.showNotificationFromRemoteMessage(message);
    }
  } catch (e, stack) {
    AppLogger.e('Background message handler failed', e, stack);
  }
}

class NotificationService with WidgetsBindingObserver {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String channelId = 'diginiwas_housing_channel_v3';
  static const String channelName = 'DigiNiwas Property Alerts';
  static const String channelDescription =
      'High-priority alerts for property updates, leads, site visits, and transactions with sound.';

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static final Int64List _vibrationPattern =
      Int64List.fromList([0, 250, 150, 250]);

  static final AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
    channelId,
    channelName,
    description: channelDescription,
    importance: Importance.max,
    playSound: true,
    sound: const RawResourceAndroidNotificationSound('notification_sound'),
    enableVibration: true,
    vibrationPattern: _vibrationPattern,
    showBadge: true,
  );

  /// Initializes Firebase, FCM listeners, local notification channels, and permissions.
  Future<void> initialize() async {
    try {
      // Refresh the inbox when the app comes back to the foreground.
      WidgetsBinding.instance.addObserver(this);

      // 1. Initialize Firebase
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      // 2. Set background message handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // 3. Request permissions (Android 13+ & iOS)
      await _requestPermissions();

      // 4. Setup Local Notifications (Channel + Icons)
      await _setupLocalNotifications();

      // 5. Configure Foreground Presentation Options for iOS
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // 6. Setup Foreground & Opened listeners
      _setupListeners();

      // 7. Fetch and save initial FCM token
      unawaited(_fetchAndSyncToken());

      // 8. Sync topics for active logged-in role (if any) instead of forcing buyer topics at startup
      unawaited(() async {
        final role = ((await StorageService.instance.role) ?? '').trim().toLowerCase();
        final uid = await StorageService.instance.userId;
        if (role.isNotEmpty) {
          await syncRoleTopics(role: role, userId: uid);
        }
      }());

      // 9. Check for notification that opened the app from terminated state
      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      if (initialMessage != null) {
        AppLogger.i('App launched from terminated state via notification: ${initialMessage.data}');
        Future.delayed(const Duration(milliseconds: 600), () {
          handleNotificationTap(initialMessage.data);
        });
      }

      // 10. Start foreground periodic poller for real-time notifications
      startNotificationPolling();

      AppLogger.i('🔔 NotificationService successfully initialized');
    } catch (e, stack) {
      AppLogger.e('Failed to initialize NotificationService', e, stack);
    }
  }

  bool _isForeground = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isForeground = true;
      triggerInAppRefresh();
      if (_pollingTimer == null) startNotificationPolling();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _isForeground = false;
    }
  }

  /// Request permissions for iOS and Android 13+
  Future<void> _requestPermissions() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      AppLogger.i('FCM Notification permission status: ${settings.authorizationStatus}');

      if (Platform.isAndroid) {
        final androidImplementation = _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidImplementation?.requestNotificationsPermission();
      }
    } catch (e) {
      AppLogger.w('Error requesting notification permissions: $e');
    }
  }

  /// Sets up Android notification channels and local notification settings
  Future<void> _setupLocalNotifications() async {
    const androidInitSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInitSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      defaultPresentAlert: true,
      defaultPresentBadge: true,
      defaultPresentSound: true,
    );

    const initSettings = InitializationSettings(
      android: androidInitSettings,
      iOS: darwinInitSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.payload != null && response.payload!.isNotEmpty) {
          try {
            final data = jsonDecode(response.payload!) as Map<String, dynamic>;
            handleNotificationTap(data);
          } catch (e) {
            AppLogger.w('Failed to parse notification payload: $e');
          }
        }
      },
    );

    // Create high importance channel on Android
    final androidImplementation = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      try {
        await androidImplementation.deleteNotificationChannel('diginiwas_housing_channel_v2');
      } catch (_) {}
      await createAndroidChannel(androidImplementation);
    }
  }

  static bool _localNotificationsReady = false;

  /// Initializes local notifications and creates the Android channel.
  /// Safe to call more than once and from the background isolate.
  static Future<void> ensureLocalNotificationsReady() async {
    if (_localNotificationsReady) return;
    try {
      const androidInitSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInitSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidInitSettings,
        iOS: darwinInitSettings,
      );
      await _localNotifications.initialize(initSettings);
      final androidImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        await createAndroidChannel(androidImplementation);
      }
      _localNotificationsReady = true;
    } catch (e) {
      AppLogger.w('Local notification setup failed in background isolate: $e');
    }
  }

  /// Creates the high importance channel. Falls back to a channel without the
  /// custom sound if the sound resource is missing, so notifications still show.
  static Future<void> createAndroidChannel(
      AndroidFlutterLocalNotificationsPlugin androidImplementation) async {
    try {
      await androidImplementation.createNotificationChannel(_androidChannel);
    } catch (e) {
      AppLogger.w('Custom sound channel failed, using default sound: $e');
      try {
        const fallbackChannel = AndroidNotificationChannel(
          channelId,
          channelName,
          description: channelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        );
        await androidImplementation.createNotificationChannel(fallbackChannel);
      } catch (e2) {
        AppLogger.w('Android notification channel creation failed: $e2');
      }
    }
  }

  /// Setup listeners for foreground messages and taps
  void _setupListeners() {
    // 0. Configure iOS foreground presentation
    FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // 1. Foreground message handler
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      AppLogger.i('Received foreground FCM message: ${message.messageId}');
      // Avoid duplicate presentation on iOS when OS already shows notification payload
      if (!Platform.isIOS || message.notification == null) {
        showNotificationFromRemoteMessage(message);
      }
      triggerInAppRefresh();
    });

    // 2. Notification opened when app was running in background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      AppLogger.i('App opened from background via notification: ${message.data}');
      handleNotificationTap(message.data);
    });

    // 3. Token refresh handler — re-register with backend on every refresh
    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      AppLogger.i('🔄 FCM Token refreshed — re-registering with backend');
      _registerDeviceWithBackend(newToken);
    });
  }

  /// Downloads a remote image URL to a local temporary file for rich notifications
  static Future<String?> _downloadAndSaveFile(String url, String fileName) async {
    if (url.trim().isEmpty || !url.startsWith('http')) return null;
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 8);
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close().timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        client.close();
        return null;
      }
      final bytesList = <int>[];
      await for (var chunk in response) {
        bytesList.addAll(chunk);
      }
      client.close();
      if (bytesList.isEmpty) return null;
      final filePath = '${Directory.systemTemp.path}/$fileName';
      final file = File(filePath);
      await file.writeAsBytes(bytesList);
      return filePath;
    } catch (e) {
      AppLogger.w('Failed to download notification image from $url: $e');
      return null;
    }
  }

  /// Displays a heads-up notification with custom sound and optional property image
  static Future<void> showNotificationFromRemoteMessage(
      RemoteMessage message) async {
    try {
      final notification = message.notification;
      final data = message.data;

      // Deduplicate local presentation by notificationId (PDF spec)
      final notifId = data['notificationId']?.toString() ?? data['_id']?.toString() ?? '';
      if (notifId.isNotEmpty) {
        final alreadyShown = await StorageService.instance.isPushNotificationShown(notifId);
        if (alreadyShown) return;
        await StorageService.instance.markPushNotificationShown(notifId);
      }

      // Extract title and body from notification or data
      final rawTitle = notification?.title ??
          data['title']?.toString() ??
          data['notificationTitle']?.toString() ??
          'DigiNiwas';

      final rawBody = notification?.body ??
          data['body']?.toString() ??
          data['message']?.toString() ??
          '';

      final title = _humanizeNotificationText(rawTitle);
      final body = _humanizeNotificationText(rawBody);

      if (title.isEmpty && body.isEmpty) return;

      final imageUrl = notification?.android?.imageUrl ??
          notification?.apple?.imageUrl ??
          data['image']?.toString() ??
          data['imageUrl']?.toString() ??
          data['propertyImage']?.toString() ??
          data['picture']?.toString() ??
          data['photo']?.toString() ??
          data['thumbnail']?.toString() ??
          data['coverImage']?.toString() ??
          data['img']?.toString();

      await showHousingStyleNotification(
        title: title,
        body: body,
        summaryText: data['role'] != null ? 'DigiNiwas ${data['role']}' : 'DigiNiwas Housing',
        imageUrl: imageUrl,
        data: data,
      );
    } catch (e, stack) {
      AppLogger.e('Failed to display local notification from remote message', e, stack);
    }
  }

  /// Displays a rich Housing.com style heads-up push notification with custom chime sound, vibration,
  /// and full Big Picture property photos for Buyers, Agents, and Sellers.
  static Future<void> showHousingStyleNotification({
    required String title,
    required String body,
    String? summaryText,
    String? imageUrl,
    Map<String, dynamic>? data,
  }) async {
    try {
      final notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      String? localImagePath;
      if (imageUrl != null && imageUrl.isNotEmpty) {
        final safeName = 'prop_${DateTime.now().millisecondsSinceEpoch}.jpg';
        localImagePath = await _downloadAndSaveFile(imageUrl, safeName);
      }

      StyleInformation styleInformation;
      if (localImagePath != null && File(localImagePath).existsSync()) {
        styleInformation = BigPictureStyleInformation(
          FilePathAndroidBitmap(localImagePath),
          largeIcon: FilePathAndroidBitmap(localImagePath),
          contentTitle: title,
          summaryText: summaryText ?? 'DigiNiwas Housing',
          htmlFormatContent: false,
          htmlFormatTitle: false,
          hideExpandedLargeIcon: true,
        );
      } else {
        styleInformation = BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: summaryText ?? 'DigiNiwas Housing',
          htmlFormatContent: false,
          htmlFormatTitle: false,
        );
      }

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('notification_sound'),
        enableVibration: true,
        vibrationPattern: _vibrationPattern,
        color: const Color(0xFF007A5E),
        styleInformation: styleInformation,
        largeIcon: (localImagePath != null && File(localImagePath).existsSync())
            ? FilePathAndroidBitmap(localImagePath)
            : null,
        subText: summaryText ?? 'DigiNiwas Housing',
        category: AndroidNotificationCategory.recommendation,
        icon: '@mipmap/ic_launcher',
        audioAttributesUsage: AudioAttributesUsage.notification,
      );

      final darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: 'notification_sound.wav',
        attachments: (localImagePath != null && File(localImagePath).existsSync())
            ? [DarwinNotificationAttachment(localImagePath)]
            : null,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _localNotifications.show(
        notificationId,
        title,
        body,
        notificationDetails,
        payload: data != null ? jsonEncode(data) : null,
      );
    } catch (e, stack) {
      AppLogger.e('Failed to display housing style notification', e, stack);
    }
  }

  static String _humanizeNotificationText(String input) {
    var text = input.trim();
    if (text.isEmpty) return text;
    const replacements = {
      'STANDARD_BOOSTING': 'Standard Boosting',
      'AI_PROMOTION': 'AI Promotion',
      'PREMIUM_PROPERTY': 'Premium Property',
      'PLATINUM_PROPERTY': 'Platinum Property',
      'PROPERTY_BOOST': 'Property Boost',
      'PARTNER_APPROVED': 'Partner Approved',
      'PENDING_ADMIN': 'Pending Admin Review',
      'PARTNER_REJECTED': 'Declined by Partner',
    };
    replacements.forEach((key, value) {
      text = text.replaceAll(RegExp(key, caseSensitive: false), value);
    });
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Deep link and navigation handler for notification taps.
  /// Delegates to [NotificationNavigation] (event ID vs property Mongo ID).
  static Future<void> handleNotificationTap(Map<String, dynamic> data) async {
    AppLogger.i('🔔 Notification tap routing: $data');
    await NotificationNavigation.handleEventTap(Map<String, dynamic>.from(data));
  }

  /// Marks one notification read by its own _id.
  Future<void> markNotificationRead(String id) async {
    if (id.isEmpty) return;
    try {
      await ApiService.instance.patch(ApiConstants.markNotificationRead(id));
    } catch (e) {
      AppLogger.w('Mark notification read failed: $e');
    }
  }

  /// Fetches FCM token and registers it with the backend.
  /// Called once after login/init and again on token refresh.
  Future<String?> _fetchAndSyncToken() async {
    try {
      // iOS needs the APNs device token before FCM can issue a token.
      if (Platform.isIOS) {
        await FirebaseMessaging.instance.setAutoInitEnabled(true);
        for (var attempt = 0; attempt < 6; attempt++) {
          final apns = await FirebaseMessaging.instance.getAPNSToken();
          if (apns != null && apns.isNotEmpty) break;
          await Future.delayed(const Duration(seconds: 2));
        }
      }
      String? token = await FirebaseMessaging.instance.getToken();
      if (Platform.isIOS && (token == null || token.isEmpty)) {
        // Retry once APNs token has been registered.
        for (var attempt = 0; attempt < 3 && (token == null || token.isEmpty); attempt++) {
          await Future.delayed(const Duration(seconds: 2));
          token = await FirebaseMessaging.instance.getToken();
        }
      }
      if (token != null && token.isNotEmpty) {
        AppLogger.i('🔑 Device FCM Token obtained');
        await _registerDeviceWithBackend(token);
        return token;
      }
      AppLogger.w('FCM token is empty on ${Platform.isIOS ? "iOS" : "Android"}');
    } catch (e) {
      AppLogger.w('Could not fetch FCM token: $e');
    }
    return null;
  }

  /// Saves FCM token locally AND registers it with the Diginiwas backend.
  /// POST /api/v1/notifications/devices  { token, platform }
  Future<void> _registerDeviceWithBackend(String token) async {
    // 1. Always save locally first (offline resilience)
    try {
      await SecureStorageService.instance.saveFcmToken(token);
    } catch (e) {
      AppLogger.w('Failed to save FCM token locally: $e');
    }

    // 2. Register with backend — requires JWT (user must be logged in)
    try {
      final jwt = await SecureStorageService.instance.getAccessToken();
      if (jwt == null || jwt.isEmpty) {
        return;
      }
      final activeRole =
          ((await StorageService.instance.role) ?? '').trim().toLowerCase();
      final platform = Platform.isIOS ? 'ios' : 'android';
      final res = await ApiService.instance.post(
        ApiConstants.registerDevice,
        data: {
          'token': token,
          'platform': platform,
        },
      );
      if (res.data is Map && res.data['success'] == true) {
        AppLogger.i('✅ FCM device registered with backend (platform: $platform, role: $activeRole)');
      } else {
        AppLogger.w('FCM device registration returned: ${res.data}');
      }
    } catch (e) {
      // Backend may not be reachable at startup — will retry on next token refresh
      AppLogger.w('FCM device backend registration failed (will retry on refresh): $e');
    }
  }

  /// Unregisters the FCM token from the backend on logout.
  /// DELETE /api/v1/notifications/devices  { token }
  Future<void> unregisterDeviceFromBackend() async {
    try {
      final token = await SecureStorageService.instance.getFcmToken();
      if (token == null || token.isEmpty) return;
      await ApiService.instance.delete(
        ApiConstants.unregisterDevice,
        data: {'token': token},
      );
      AppLogger.i('✅ FCM device unregistered from backend');
    } catch (e) {
      AppLogger.w('Failed to unregister FCM device: $e');
    }
  }

  /// Public method to register device token (call after login completes)
  Future<void> registerDeviceAfterLogin() async {
    await _fetchAndSyncToken();
  }

  /// Public method to get the current FCM token
  Future<String?> getFcmToken() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Subscribes buyer to global and city-level property alert topics
  Future<void> subscribeToPropertyAlerts({String? city}) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic('new_properties');
      await FirebaseMessaging.instance.subscribeToTopic('all_buyers');
      if (city != null && city.trim().isNotEmpty) {
        final cleanCity = city.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
        await FirebaseMessaging.instance.subscribeToTopic('city_$cleanCity');
        AppLogger.i('Subscribed to topic: city_$cleanCity');
      }
      AppLogger.i('Subscribed to new_properties and all_buyers topics');
    } catch (e) {
      AppLogger.w('Failed to subscribe to property topics: $e');
    }
  }

  /// Subscribes current user to specific FCM topics based on their active role (Buyer, Partner, Seller)
  Future<void> syncRoleTopics({
    required String role,
    String? userId,
    String? city,
  }) async {
    try {
      final cleanRole = role.trim().toLowerCase();
      final messaging = FirebaseMessaging.instance;

      // Unsubscribe from other roles' topics when switching roles on the same device
      if (cleanRole != 'buyer') {
        await messaging.unsubscribeFromTopic('all_buyers');
        await messaging.unsubscribeFromTopic('new_properties');
        if (userId != null && userId.isNotEmpty) {
          await messaging.unsubscribeFromTopic('buyer_$userId');
        }
      }
      if (cleanRole != 'partner' && cleanRole != 'agent') {
        await messaging.unsubscribeFromTopic('all_partners');
        await messaging.unsubscribeFromTopic('new_leads');
        if (userId != null && userId.isNotEmpty) {
          await messaging.unsubscribeFromTopic('partner_$userId');
        }
      }
      if (cleanRole != 'seller') {
        await messaging.unsubscribeFromTopic('all_sellers');
        await messaging.unsubscribeFromTopic('seller_properties');
        if (userId != null && userId.isNotEmpty) {
          await messaging.unsubscribeFromTopic('seller_$userId');
        }
      }

      if (cleanRole == 'buyer') {
        await messaging.subscribeToTopic('all_buyers');
        await messaging.subscribeToTopic('new_properties');
        if (userId != null && userId.isNotEmpty) {
          await messaging.subscribeToTopic('buyer_$userId');
        }
      } else if (cleanRole == 'partner' || cleanRole == 'agent') {
        await messaging.subscribeToTopic('all_partners');
        await messaging.subscribeToTopic('new_leads');
        if (userId != null && userId.isNotEmpty) {
          await messaging.subscribeToTopic('partner_$userId');
        }
      } else if (cleanRole == 'seller') {
        await messaging.subscribeToTopic('all_sellers');
        await messaging.subscribeToTopic('seller_properties');
        if (userId != null && userId.isNotEmpty) {
          await messaging.subscribeToTopic('seller_$userId');
        }
      }
      if (city != null && city.trim().isNotEmpty) {
        final cleanCity = city.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
        await messaging.subscribeToTopic('city_$cleanCity');
      }
      AppLogger.i('🔔 Synced role topics for: $cleanRole (user: $userId, city: $city)');
    } catch (e) {
      AppLogger.w('Failed to sync role topics: $e');
    }
  }

  /// Converts an in-app notification to a real heads-up system push notification with custom sound and vibration.
  static Future<void> triggerPushForInAppNotification({
    required String id,
    required String title,
    required String body,
    String? role,
    String? imageUrl,
    Map<String, dynamic>? data,
  }) async {
    try {
      if (id.isEmpty) return;
      final alreadyPushed = await StorageService.instance.isPushNotificationShown(id);
      if (alreadyPushed) return;
      await StorageService.instance.markPushNotificationShown(id);

      final roleTag = (role != null && role.isNotEmpty)
          ? 'DigiNiwas ${role[0].toUpperCase()}${role.substring(1).toLowerCase()}'
          : 'DigiNiwas Alerts';

      await showHousingStyleNotification(
        title: title,
        body: body,
        summaryText: roleTag,
        imageUrl: imageUrl,
        data: {
          'id': id,
          'role': role ?? '',
          if (imageUrl != null) 'imageUrl': imageUrl,
          ...?data,
        },
      );
      AppLogger.i('🔔 Push notification fired with sound and image for: $title (ID: $id)');
    } catch (e, stack) {
      AppLogger.e('Failed to fire push notification for in-app item', e, stack);
    }
  }

  /// Batch syncs an in-app notification list to push notifications.
  /// Shows the newest unpushed items so the user hears the notification sound, sees the property image and heads-up banner.
  static Future<void> syncInAppNotificationsToPush({
    required List<Map<String, dynamic>> notifications,
    required String role,
    int maxNewToPush = 2,
  }) async {
    try {
      int pushedCount = 0;
      for (final item in notifications) {
        final isRead = item['isRead'] == true || item['read'] == true;
        if (isRead) continue;

        final id = item['_id']?.toString() ??
            item['id']?.toString() ??
            item['notificationId']?.toString() ??
            '';
        if (id.isEmpty) continue;

        final alreadyPushed = await StorageService.instance.isPushNotificationShown(id);
        if (alreadyPushed) continue;

        final title = item['title']?.toString() ??
            item['notificationTitle']?.toString() ??
            'DigiNiwas Update';
        final body = item['message']?.toString() ??
            item['body']?.toString() ??
            item['description']?.toString() ??
            '';

        // Extract image URL from various potential nested structures
        String? imageUrl = item['image']?.toString() ??
            item['imageUrl']?.toString() ??
            item['propertyImage']?.toString() ??
            item['picture']?.toString();

        if (imageUrl == null && item['property'] is Map) {
          final prop = item['property'] as Map;
          imageUrl = prop['image']?.toString() ??
              (prop['images'] is List && (prop['images'] as List).isNotEmpty
                  ? prop['images'][0]?.toString()
                  : null);
        }

        if (imageUrl == null && item['propertySnapshot'] is Map) {
          final snap = item['propertySnapshot'] as Map;
          imageUrl = snap['image']?.toString() ??
              (snap['images'] is List && (snap['images'] as List).isNotEmpty
                  ? snap['images'][0]?.toString()
                  : null);
        }

        if (imageUrl == null && item['data'] is Map) {
          final d = item['data'] as Map;
          imageUrl = d['propertyImage']?.toString() ??
              d['imageUrl']?.toString() ??
              d['image']?.toString() ??
              (d['propertyDetails'] is Map
                  ? (d['propertyDetails'] as Map)['image']?.toString()
                  : null);
        }

        if (title.isNotEmpty || body.isNotEmpty) {
          await triggerPushForInAppNotification(
            id: id,
            title: title,
            body: body,
            role: role,
            imageUrl: imageUrl,
            data: item,
          );
          pushedCount++;
          if (pushedCount >= maxNewToPush) break;
        }
      }
    } catch (e) {
      AppLogger.w('Failed to sync in-app notifications to push: $e');
    }
  }

  /// Triggers instant in-app notification count and feed refresh across active controllers
  static Future<void> triggerInAppRefresh() async {
    try {
      if (Get.isRegistered<BuyerHomeController>()) {
        Get.find<BuyerHomeController>().fetchNotifications(silent: true);
      }
      if (Get.isRegistered<PartnerHomeController>()) {
        Get.find<PartnerHomeController>().fetchNotifications(silent: true);
      }
      if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
        Get.find<SellerController>(tag: 'sellerHome').fetchNotifications(silent: true);
      } else if (Get.isRegistered<SellerController>()) {
        Get.find<SellerController>().fetchNotifications(silent: true);
      }
    } catch (_) {}
  }

  static Timer? _pollingTimer;

  /// Starts a periodic foreground poller (every 45 seconds) to fetch fresh notifications
  /// for whichever role is currently active and fire push notifications with sound.
  void startNotificationPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
      // Do not poll while the app is in the background (saves battery and data).
      if (!_isForeground) return;
      try {
        final role = (await StorageService.instance.role)?.toLowerCase() ?? '';
        if (role.isEmpty) return;
        if (role == 'buyer') {
          if (Get.isRegistered<BuyerHomeController>()) {
            await Get.find<BuyerHomeController>().fetchNotifications();
          }
        } else if (role == 'partner' || role == 'agent') {
          if (Get.isRegistered<PartnerHomeController>()) {
            await Get.find<PartnerHomeController>().fetchNotifications();
          }
        } else if (role == 'seller') {
          if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
            await Get.find<SellerController>(tag: 'sellerHome').fetchNotifications();
          } else if (Get.isRegistered<SellerController>()) {
            await Get.find<SellerController>().fetchNotifications();
          }
        }
      } catch (_) {}
    });
  }

  /// Stops the periodic foreground poller
  void stopNotificationPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// Helper to test and verify that push notification with sound and property image is working
  static Future<void> fireTestNotification({String? role, bool withImage = true}) async {
    final roleName = role ?? 'User';
    final isBuyer = roleName.toLowerCase() == 'buyer';
    
    // Luxury property photo for visual testing on device
    final testImageUrl = withImage
        ? 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?w=800&auto=format&fit=crop&q=80'
        : null;

    final title = isBuyer
        ? '🏡 New Match: 3 BHK Luxury Villa in Gurugram'
        : 'DigiNiwas $roleName Alert 🔔';

    final body = isBuyer
        ? '₹1.25 Cr • Sector 57, Gurugram. 100% Verified by DigiNiwas Partner. Tap to view floor plan & schedule visit.'
        : 'Push notification with custom sound is 100% active and working!';

    await showHousingStyleNotification(
      title: title,
      body: body,
      summaryText: 'DigiNiwas Housing',
      imageUrl: testImageUrl,
      data: {
        'type': isBuyer ? 'property' : 'test',
        'propertyId': 'test_prop_123',
        'role': roleName,
        'title': title,
        'body': body,
      },
    );
  }
}
