import 'dart:async';

import 'package:get/get.dart';

import '../../features/partner/controllers/partner_home_controller.dart';
import '../models/notification_property_model.dart';
import '../routes/app_routes.dart';
import '../services/notification_service.dart';
import '../storage/storage_service.dart';
import 'app_logger.dart';

/// Central routing for notification taps (push FCM data and in-app rows).
///
/// - Event tap: refresh inbox, mark the notification read by its own `_id`,
///   then route by `entityType` / `actionUrl` / `type` to native screens:
///     * Partner Lead            -> Partner Dashboard Leads tab (index 1)
///     * Partner Visit           -> Partner Dashboard Visits/Tasks tab (index 3)
///     * Partner Credit/Refund   -> Credit Wallet screen
///     * Partner Promotion/Boost -> Boost Property screen
/// - View property tap: use `data.propertyMongoId` or `propertyDetails._id`
///   with the existing property details screen. Never use the display code.
/// - `snapshotOnly` listings are treated as historical / unavailable and are
///   not opened.
class NotificationNavigation {
  NotificationNavigation._();

  static const int _partnerLeadsTab = 1;
  static const int _partnerVisitsTab = 3;

  static String _asString(dynamic v) => v?.toString().trim() ?? '';

  static bool _isPartnerRole(String role) =>
      role == 'partner' || role == 'agent';

  static String _notificationsRoute(String role) {
    if (role == 'seller') return AppRoutes.sellerNotifications;
    if (role == 'buyer') return AppRoutes.buyerNotifications;
    return AppRoutes.partnerNotifications;
  }

  static bool _canOpenProperty(Map raw) =>
      !isNotificationSnapshotOnly(raw) &&
      resolveNotificationPropertyMongoId(raw).isNotEmpty;

  /// Switches Partner Dashboard to [tabIndex] (1 = Leads, 3 = Visits/Tasks)
  /// and triggers lazy refresh for that tab. Pops back to the dashboard if it
  /// is already on the navigation stack; otherwise opens it directly.
  static void _openPartnerTab(int tabIndex) {
    final ctrl = ensurePartnerHomeController();
    ctrl.goToTab(tabIndex);

    if (Get.currentRoute == AppRoutes.partnerDashboard) {
      return;
    }

    var foundDashboard = false;
    Get.until((route) {
      if (route.settings.name == AppRoutes.partnerDashboard) {
        foundDashboard = true;
        return true;
      }
      return route.isFirst;
    });

    if (!foundDashboard && Get.currentRoute != AppRoutes.partnerDashboard) {
      Get.toNamed(
        AppRoutes.partnerDashboard,
        arguments: {'initialTab': tabIndex},
      );
    }
  }

  static void _openPartnerWallet() {
    final ctrl = ensurePartnerHomeController();
    unawaited(ctrl.loadCredits(silent: true));
    if (Get.currentRoute != AppRoutes.creditWallet) {
      Get.toNamed(AppRoutes.creditWallet);
    }
  }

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
      AppLogger.i(
        'Notification event tap: ${raw['entityType']} ${raw['entityId']} (${raw['type']})',
      );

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

      final nested = raw['data'] is Map ? raw['data'] as Map : const {};
      final role =
          ((await StorageService.instance.role) ?? '').trim().toLowerCase();
      final isPartner = _isPartnerRole(role);
      final notificationsRoute = _notificationsRoute(role);
      final entityType = _asString(raw['entityType']).isNotEmpty
          ? _asString(raw['entityType'])
          : _asString(nested['entityType']);
      final entityLower = entityType.toLowerCase();
      final type = (_asString(raw['type']).isNotEmpty
              ? _asString(raw['type'])
              : _asString(nested['type']))
          .toUpperCase();
      final actionUrl = _asString(raw['actionUrl']).isNotEmpty
          ? _asString(raw['actionUrl'])
          : _asString(nested['actionUrl']);

      // --- entityType routing ---
      switch (entityLower) {
        case 'lead':
          if (isPartner) {
            _openPartnerTab(_partnerLeadsTab);
          } else {
            Get.toNamed(notificationsRoute);
          }
          return;
        case 'visit':
          if (isPartner) {
            _openPartnerTab(_partnerVisitsTab);
          } else {
            Get.toNamed(notificationsRoute);
          }
          return;
        case 'credittransaction':
        case 'creditpurchaseorder':
        case 'leadrefundrequest':
        case 'refundrequest':
          if (isPartner) {
            _openPartnerWallet();
          } else {
            Get.toNamed(notificationsRoute);
          }
          return;
        case 'promotionrequest':
        case 'sellerboostrequest':
          if (isPartner) {
            Get.toNamed(AppRoutes.boostProperty);
          } else {
            Get.toNamed(notificationsRoute);
          }
          return;
        case 'newproperty':
        case 'property':
          await openProperty(raw);
          return;
        case 'savedproperty':
          Get.toNamed(notificationsRoute);
          return;
        case 'propertyoffer':
          if (_canOpenProperty(raw)) {
            await openProperty(raw);
          } else {
            Get.toNamed(notificationsRoute);
          }
          return;
      }

      // --- internal actionUrl routing (only known prefixes, never arbitrary URLs) ---
      final route = _safeActionRoute(
        actionUrl,
        notificationsRoute,
        isPartner: isPartner,
      );
      if (route != null) {
        if (route == _propertyActionPrefix) {
          await openProperty(raw);
        } else if (route == _partnerLeadsAction) {
          _openPartnerTab(_partnerLeadsTab);
        } else if (route == _partnerVisitsAction) {
          _openPartnerTab(_partnerVisitsTab);
        } else if (route == AppRoutes.creditWallet && isPartner) {
          _openPartnerWallet();
        } else {
          Get.toNamed(route);
        }
        return;
      }

      // --- type-based fallback ---
      if (isPartner) {
        if (type.contains('CREDIT') ||
            type.contains('WALLET') ||
            type.contains('PAYMENT') ||
            type.contains('REFUND')) {
          _openPartnerWallet();
          return;
        }
        if (type.contains('VISIT')) {
          _openPartnerTab(_partnerVisitsTab);
          return;
        }
        if (type.contains('LEAD')) {
          _openPartnerTab(_partnerLeadsTab);
          return;
        }
        if (type.contains('BOOST') || type.contains('PROMOTION')) {
          Get.toNamed(AppRoutes.boostProperty);
          return;
        }
      }

      Get.toNamed(notificationsRoute);
    } catch (e) {
      AppLogger.w('Failed to navigate from notification: $e');
    }
  }

  static const String _propertyActionPrefix = '__property__';
  static const String _partnerLeadsAction = '__partner_leads__';
  static const String _partnerVisitsAction = '__partner_visits__';

  /// Returns a known route, internal action token, or null.
  /// Rejects external URLs, protocol-relative paths and `..`.
  static String? _safeActionRoute(
    String actionUrl,
    String notificationsRoute, {
    required bool isPartner,
  }) {
    if (actionUrl.isEmpty) return null;
    final url = actionUrl.trim();
    if (!url.startsWith('/') || url.startsWith('//') || url.contains('..')) {
      return null;
    }
    if (url.contains('://')) return null;

    final segments = url.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    final head = segments.first.toLowerCase();
    final hasId = segments.length > 1 && segments[1].isNotEmpty;

    if (head == 'leads') {
      if (url.toLowerCase().contains('refund') && isPartner) {
        return AppRoutes.creditWallet;
      }
      return isPartner ? _partnerLeadsAction : notificationsRoute;
    }
    if (head == 'visits') {
      return isPartner ? _partnerVisitsAction : notificationsRoute;
    }
    if (head == 'promotions' || head == 'promotion') {
      return isPartner ? AppRoutes.boostProperty : notificationsRoute;
    }
    if ((head == 'property' || head == 'properties') && hasId) {
      return _propertyActionPrefix;
    }
    if (head == 'credits' || head == 'wallet') {
      return isPartner ? AppRoutes.creditWallet : notificationsRoute;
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
