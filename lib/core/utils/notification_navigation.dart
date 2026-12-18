import 'package:get/get.dart';

import '../models/notification_property_model.dart';
import '../routes/app_routes.dart';
import '../storage/storage_service.dart';
import '../services/notification_service.dart';
import 'app_logger.dart';

/// Central routing for notification taps (push FCM data and in-app rows).
///
/// - Event tap: refresh inbox, mark the notification read by its own `_id`,
///   then route by `entityType` / `entityId` with existing native routes.
/// - View property tap: use `data.propertyMongoId` or `propertyDetails._id`
///   with the existing property details screen. Never use the display code.
/// - `snapshotOnly` listings are treated as historical / unavailable and are
///   not opened.
class NotificationNavigation {
  NotificationNavigation._();

  static String _asString(dynamic v) => v?.toString().trim() ?? '';

  static String _notificationsRoute(String role) {
    if (role == 'seller') return AppRoutes.sellerNotifications;
    if (role == 'buyer') return AppRoutes.buyerNotifications;
    return AppRoutes.partnerNotifications;
  }

  static bool _canOpenProperty(Map raw) =>
      !isNotificationSnapshotOnly(raw) &&
      resolveNotificationPropertyMongoId(raw).isNotEmpty;

  /// Opens the property details screen for a notification, if the listing is
  /// still available and has a linked Mongo ID.
  static Future<void> openProperty(Map raw) async {
    if (isNotificationSnapshotOnly(raw)) {
      _info('This listing is no longer available.');
      return;
    }
    final mongoId = resolveNotificationPropertyMongoId(raw);
    if (mongoId.isEmpty) {
      _info('Property details are not available.');
      return;
    }
    Get.toNamed(
      AppRoutes.propertyDetails,
      arguments: {'propertyId': mongoId},
    );
  }

  /// Handles a tap on a notification row / push event.
  /// [markRead] lets the screen update its own local list before the API call.
  static Future<void> handleEventTap(
    Map raw, {
    Future<void> Function(String id)? markRead,
  }) async {
    try {
      AppLogger.i('Notification event tap: ${raw['entityType']} ${raw['entityId']}');

      // Refresh the inbox on every tap.
      await NotificationService.triggerInAppRefresh();

      // The notification's own _id — not the entity ID.
      String selfId = '';
      for (final key in const ['_id', 'id', 'notificationId']) {
        selfId = _asString(raw[key]);
        if (selfId.isNotEmpty) break;
      }

      if (selfId.isNotEmpty) {
        try {
          if (markRead != null) {
            await markRead(selfId);
          } else {
            await NotificationService.instance.markNotificationRead(selfId);
          }
        } catch (_) {}
      }

      final role = ((await StorageService.instance.role) ?? '').trim().toLowerCase();
      final notificationsRoute = _notificationsRoute(role);
      final entityType = _asString(raw['entityType']);
      final type = _asString(raw['type']).toUpperCase();
      final actionUrl = _asString(raw['actionUrl']);

      // --- entityType routing ---
      switch (entityType) {
        case 'Visit':
        case 'Lead':
        case 'PromotionRequest':
        case 'SellerBoostRequest':
          // Visit / lead / promotion IDs are never replaced with a property ID.
          Get.toNamed(notificationsRoute);
          return;
        case 'NewProperty':
        case 'Property':
          await openProperty(raw);
          return;
        case 'CreditTransaction':
        case 'CreditPurchaseOrder':
          if (role == 'partner' || role == 'agent') {
            Get.toNamed(AppRoutes.creditWallet);
          } else {
            Get.toNamed(notificationsRoute);
          }
          return;
        case 'SavedProperty':
          Get.toNamed(notificationsRoute);
          return;
        case 'PropertyOffer':
          if (_canOpenProperty(raw)) {
            await openProperty(raw);
          } else {
            Get.toNamed(notificationsRoute);
          }
          return;
      }

      // --- internal actionUrl routing (only known prefixes, never arbitrary URLs) ---
      final route = _safeActionRoute(actionUrl, notificationsRoute);
      if (route != null) {
        if (route == _propertyActionPrefix) {
          await openProperty(raw);
        } else {
          Get.toNamed(route);
        }
        return;
      }

      // --- type-based fallback ---
      if ((type.contains('CREDIT') ||
              type.contains('WALLET') ||
              type.contains('PAYMENT')) &&
          (role == 'partner' || role == 'agent')) {
        Get.toNamed(AppRoutes.creditWallet);
        return;
      }
      Get.toNamed(notificationsRoute);
    } catch (e) {
      AppLogger.w('Failed to navigate from notification: $e');
    }
  }

  static const String _propertyActionPrefix = '__property__';

  /// Returns a known route, [_propertyActionPrefix] for property detail URLs,
  /// or null. Rejects external URLs, protocol-relative paths and `..`.
  static String? _safeActionRoute(String actionUrl, String notificationsRoute) {
    if (actionUrl.isEmpty) return null;
    final url = actionUrl.trim();
    if (!url.startsWith('/') || url.startsWith('//') || url.contains('..')) return null;
    if (url.contains('://')) return null;

    final segments = url.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    final head = segments.first.toLowerCase();
    final hasId = segments.length > 1 && segments[1].isNotEmpty;

    if (head == 'visits' || head == 'leads' || head == 'promotions' || head == 'promotion') {
      return notificationsRoute;
    }
    if ((head == 'property' || head == 'properties') && hasId) {
      return _propertyActionPrefix;
    }
    if (head == 'credits' || head == 'wallet') {
      return AppRoutes.creditWallet;
    }
    return null;
  }

  static void _info(String message) {
    try {
      Get.snackbar(
        'DigiNiwas',
        message,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 2),
      );
    } catch (_) {}
  }
}
