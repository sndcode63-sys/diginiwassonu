import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/models/notification_property_model.dart';
import '../../../core/widgets/notification_property_card.dart';
import '../../../core/utils/notification_navigation.dart';
import '../controllers/partner_home_controller.dart';
import '../models/partner_models.dart';

import 'widgets/partner_ui.dart';
/// Wraps one raw notification map coming from the backend and exposes
/// display-ready fields with safe fallbacks, the same way [PartnerLead]
/// wraps a raw lead map. This keeps the screen fully dynamic: nothing
/// here is hardcoded sample data.
class _NotificationView {
  _NotificationView(this.raw);
  final Map<String, dynamic> raw;

  String get id => asString(raw['_id']) ?? asString(raw['id']) ?? '';

  static String _humanize(String input) {
    var text = input.trim();
    if (text.isEmpty) return text;
    const map = {
      'STANDARD_BOOSTING': 'Standard Boosting',
      'AI_PROMOTION': 'AI Promotion',
      'PREMIUM_PROPERTY': 'Premium Property',
      'PLATINUM_PROPERTY': 'Platinum Property',
      'PROPERTY_BOOST': 'Property Boost',
      'PARTNER_APPROVED': 'Partner Approved',
      'PENDING_ADMIN': 'Pending Admin Review',
      'PARTNER_REJECTED': 'Declined by Partner',
    };
    map.forEach((k, v) {
      text = text.replaceAll(RegExp(k, caseSensitive: false), v);
    });
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String get title => _humanize(
        asString(raw['title']) ??
            asString(raw['notificationTitle']) ??
            asString(raw['heading']) ??
            'Notification',
      );

  String get message => _humanize(
        asString(raw['message']) ??
            asString(raw['body']) ??
            asString(raw['description']) ??
            '',
      );

  NotificationPropertyDetails? get property =>
      NotificationPropertyDetails.fromNotification(raw);

  String get imageUrl {
    final propCover = property?.coverImageUrl ?? '';
    final rawImg = propCover.isNotEmpty
        ? propCover
        : asString(raw['image']) ??
            asString(raw['imageUrl']) ??
            asString(raw['propertyImage']) ??
            '';
    return ImageCase.sanitizeUrl(rawImg) ?? '';
  }

  String get category {
    final nested = raw['data'] is Map ? raw['data'] as Map : const {};
    final entity = (asString(raw['entityType']) ??
            asString(nested['entityType']) ??
            '')
        .toLowerCase();
    final raw0 = (asString(raw['type']) ??
            asString(nested['type']) ??
            asString(raw['category']) ??
            '')
        .toUpperCase();

    if (entity == 'leadrefundrequest' ||
        entity == 'refundrequest' ||
        entity == 'credittransaction' ||
        entity == 'creditpurchaseorder' ||
        raw0.contains('CREDIT') ||
        raw0.contains('WALLET') ||
        raw0.contains('PAYMENT') ||
        raw0.contains('REFUND')) {
      return 'Credits';
    }
    if (entity == 'visit' || raw0.contains('VISIT')) return 'Visits';
    if (entity == 'lead' || raw0.contains('LEAD')) return 'Leads';
    if (entity == 'promotionrequest' ||
        entity == 'sellerboostrequest' ||
        raw0.contains('BOOST') ||
        raw0.contains('PROMOTION')) {
      return 'Boosts';
    }
    if (raw0.contains('ASSIGN') ||
        raw0.contains('TEAM') ||
        raw0.contains('VERIF') ||
        raw0.contains('PROPERTY') ||
        raw0.contains('DOCUMENT')) {
      return 'Assignments';
    }
    return asString(raw['category']) ?? 'General';
  }

  bool get routesToSection =>
      category == 'Leads' ||
      category == 'Visits' ||
      category == 'Credits' ||
      category == 'Boosts';

  String get primaryActionLabel {
    switch (category) {
      case 'Leads':
        return 'View Lead';
      case 'Visits':
        return 'View Visit';
      case 'Credits':
        return 'View Wallet';
      case 'Boosts':
        return 'View Boost';
      default:
        return actionLabel ?? 'View Property';
    }
  }

  bool get isRead => raw['isRead'] == true || raw['read'] == true;

  DateTime? get createdAt {
    final v = raw['createdAt'] ?? raw['timestamp'] ?? raw['date'] ?? raw['time'];
    if (v is String) return DateTime.tryParse(v);
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    return null;
  }

  String get timeLabel {
    final dt = createdAt;
    if (dt == null) {
      final t = asString(raw['time']);
      return (t != null && t.isNotEmpty) ? t : '';
    }
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('d MMM').format(dt);
  }

  String? get actionLabel => asString(raw['actionLabel']);

  int? get targetTab {
    switch (category) {
      case 'Leads':
        return 1;
      case 'Assignments':
        return 2;
      case 'Visits':
        return 3;
      default:
        return null;
    }
  }

  String? get targetRoute {
    if (category == 'Credits') return AppRoutes.creditWallet;
    if (category == 'Boosts') return AppRoutes.boostProperty;
    return null;
  }

  IconData get icon {
    switch (category) {
      case 'Leads':
        return Icons.person_search_rounded;
      case 'Visits':
        return Icons.calendar_month_rounded;
      case 'Boosts':
        return Icons.rocket_launch_rounded;
      case 'Credits':
        return Icons.stars_rounded;
      case 'Assignments':
        return Icons.assignment_turned_in_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color get iconColor {
    switch (category) {
      case 'Leads':
        return const Color(0xFF0A5C4A);
      case 'Visits':
        return const Color(0xFFD9961F);
      case 'Credits':
        return const Color(0xFF129B6C);
      case 'Assignments':
        return const Color(0xFF0B1B2E);
      default:
        return const Color(0xFF5B6B7C);
    }
  }

  Color get iconBg {
    switch (category) {
      case 'Leads':
        return const Color(0xFFE8F3EF);
      case 'Visits':
        return const Color(0xFFFFFBEB);
      case 'Credits':
        return const Color(0xFFE6F5EE);
      case 'Assignments':
        return const Color(0xFFE9F0FB);
      default:
        return const Color(0xFFEEF2F5);
    }
  }
}

class PartnerNotificationsScreen extends StatefulWidget {
  const PartnerNotificationsScreen({super.key});

  @override
  State<PartnerNotificationsScreen> createState() => _PartnerNotificationsScreenState();
}

class _PartnerNotificationsScreenState extends State<PartnerNotificationsScreen> {
  String selectedFilter = 'All';
  final Set<String> _expandedIds = <String>{};
  late final PartnerHomeController c;

  @override
  void initState() {
    super.initState();
    c = ensurePartnerHomeController();
    // Pull fresh notifications silently in background without clearing cached view
    c.fetchNotifications(silent: c.notificationsList.isNotEmpty);
  }

  List<_NotificationView> _views() =>
      c.notificationsList.map((raw) => _NotificationView(raw)).toList();

  List<_NotificationView> _filtered(List<_NotificationView> all) {
    if (selectedFilter == 'All') return all;
    return all.where((n) => n.category == selectedFilter).toList();
  }

  void markAllAsRead() {
    c.markAllNotificationsAsRead();
    Get.snackbar(
      'Marked as Read',
      'All notifications marked as read.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xFF0A5C4A),
      colorText: Colors.white,
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> handleNotificationTap(_NotificationView item) async {
    await NotificationNavigation.handleEventTap(
      Map<String, dynamic>.from(item.raw),
      markRead: c.markNotificationAsRead,
    );
  }

  /// Returns true if the notification arrived within the last 24 hours (shows "NEW" badge).
  bool _isJustArrived(_NotificationView item) {
    final dt = item.createdAt;
    if (dt == null) return false;
    return DateTime.now().difference(dt).inHours < 24;
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: Text(
          'Clear all notifications?',
          style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'All notifications will be removed from the list.',
          style: TextStyle(fontSize: 12.sp, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Clear all',
              style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (ok == true) {
      await c.clearAllNotifications();
    }
  }

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: PartnerRectangleAppBar(
        title: 'Notifications',
        subtitle: 'Activity alerts & updates',
        actions: [
          Obx(() {
            if (c.unreadNotificationsCount.value <= 0) return const SizedBox.shrink();
            return TextButton(
              onPressed: markAllAsRead,
              child: Text(
                'Mark All Read',
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            );
          }),
          Obx(() {
            if (c.notificationsList.isEmpty) return const SizedBox.shrink();
            return TextButton(
              onPressed: () => _confirmClearAll(context),
              child: Text(
                'Clear',
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            );
          }),
          SizedBox(width: 4.w),
        ],
      ),
      body: Obx(() {
        final all = _views();
        final list = _filtered(all);

        return RefreshIndicator(
          onRefresh: c.fetchNotifications,
          child: Column(
            children: [
              // Filter Tabs
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(bottom: BorderSide(color: PartnerColors.line)),
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  child: Row(
                    children: ['All', 'Leads', 'Visits', 'Boosts', 'Credits', 'Assignments'].map((filter) {
                      final isSel = selectedFilter == filter;
                      final count = filter == 'All'
                          ? all.length
                          : all.where((n) => n.category == filter).length;

                      return GestureDetector(
                        onTap: () => setState(() => selectedFilter = filter),
                        child: Container(
                          margin: EdgeInsets.only(right: 8.w),
                          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: isSel ? const Color(0xFF0A5C4A) : const Color(0xFFEEF2F5),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(
                              color: isSel ? const Color(0xFF0A5C4A) : const Color(0xFFE3E8ED),
                            ),
                          ),
                          child: Text(
                            '$filter ($count)',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                              color: isSel ? Colors.white : const Color(0xFF0B1B2E),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // Notification List
              Expanded(
                child: c.notificationsLoading.value && all.isEmpty
                    ? _buildShimmerList()
                    : list.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: 60.h),
                              Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(20.w),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0A5C4A).withValues(alpha: 0.08),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.notifications_none_rounded,
                                        size: 44.sp,
                                        color: const Color(0xFF0A5C4A),
                                      ),
                                    ),
                                    SizedBox(height: 14.h),
                                    Text(
                                      'No Notifications',
                                      style: TextStyle(
                                        fontSize: 16.sp,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF0B1B2E),
                                      ),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      'You are all caught up in this category.',
                                      style: TextStyle(fontSize: 12.sp, color: PartnerColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, AppLayout.pageBottom),
                            itemCount: list.length,
                            itemBuilder: (context, index) {
                              final item = list[index];
                              final itemId = item.id.isNotEmpty ? item.id : 'partner_notif_$index';

                              return Dismissible(
                                key: Key('partner_notif_$itemId'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  margin: EdgeInsets.only(bottom: 10.h),
                                  alignment: Alignment.centerRight,
                                  padding: EdgeInsets.only(right: 20.w),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD64545),
                                    borderRadius: BorderRadius.circular(14.r),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24.sp),
                                      SizedBox(width: 6.w),
                                      Text(
                                        'Delete',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.sp,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                onDismissed: (_) {
                                  c.deleteNotification(item.id);
                                  AppToast.success(context, 'Notification deleted');
                                },
                                child: _notificationCard(item, itemId),
                              );
                            },
                          ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _notificationCard(_NotificationView item, String itemId) {
    final isExpanded = _expandedIds.contains(itemId);
    final canExpand = item.property != null || item.message.length > 75;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (canExpand) {
          setState(() {
            if (isExpanded) {
              _expandedIds.remove(itemId);
            } else {
              _expandedIds.add(itemId);
            }
          });
          if (!item.isRead && item.id.isNotEmpty) {
            c.markNotificationAsRead(item.id);
          }
        } else {
          handleNotificationTap(item);
        }
      },
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: Container(
          margin: EdgeInsets.only(bottom: 10.h),
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            color: item.isRead ? Colors.white : PartnerColors.brandMist,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: item.isRead ? PartnerColors.line : PartnerColors.brand.withValues(alpha: 0.28),
            ),
            boxShadow: item.isRead ? PartnerShadows.card : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon or Property Thumbnail
              if (item.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: ImageCase(
                    url: item.imageUrl,
                    width: 46.w,
                    height: 46.w,
                    fit: BoxFit.cover,
                    fallbackIcon: item.icon,
                  ),
                )
              else
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: item.iconBg,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(item.icon, size: 20.sp, color: item.iconColor),
                ),
              SizedBox(width: 12.w),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0B1B2E),
                            ),
                            maxLines: isExpanded ? null : 2,
                            overflow: isExpanded ? null : TextOverflow.ellipsis,
                          ),
                        ),
                        if (!item.isRead) ...[
                          SizedBox(width: 6.w),
                          if (_isJustArrived(item))
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0A5C4A),
                                borderRadius: BorderRadius.circular(20.r),
                              ),
                              child: Text(
                                'NEW',
                                style: TextStyle(
                                  fontSize: 9.sp,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            )
                          else
                            Container(
                              width: 8.w,
                              height: 8.w,
                              decoration: const BoxDecoration(
                                color: Color(0xFF0A5C4A),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ],
                    ),
                    if (item.message.isNotEmpty) ...[
                      SizedBox(height: 3.h),
                      Text(
                        item.message,
                        maxLines: isExpanded ? null : 2,
                        overflow: isExpanded ? null : TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          color: PartnerColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (isExpanded && item.property != null) ...[
                      SizedBox(height: 8.h),
                      NotificationPropertyCard(
                        property: item.property!,
                        accentColor: const Color(0xFF0A5C4A),
                        viewLabel: item.routesToSection
                            ? item.primaryActionLabel
                            : 'View Property',
                        alwaysShowAction: item.routesToSection,
                        onViewProperty: () => item.routesToSection
                            ? handleNotificationTap(item)
                            : NotificationNavigation.openProperty(item.raw),
                      ),
                    ],
                    SizedBox(height: 8.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item.timeLabel,
                          style: TextStyle(fontSize: 10.5.sp, color: PartnerColors.textTertiary),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (canExpand && item.routesToSection) ...[
                              GestureDetector(
                                onTap: () => handleNotificationTap(item),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 8.w,
                                    vertical: 3.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE6F4F0),
                                    borderRadius: BorderRadius.circular(20.r),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        item.primaryActionLabel,
                                        style: TextStyle(
                                          fontSize: 10.5.sp,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF0A5C4A),
                                        ),
                                      ),
                                      SizedBox(width: 2.w),
                                      Icon(
                                        Icons.arrow_forward_ios_rounded,
                                        size: 8.5.sp,
                                        color: const Color(0xFF0A5C4A),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(width: 8.w),
                            ],
                            if (canExpand) ...[
                              Text(
                                isExpanded ? 'Show less' : 'Details',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF0A5C4A),
                                ),
                              ),
                              SizedBox(width: 2.w),
                              Icon(
                                isExpanded
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 16.sp,
                                color: const Color(0xFF0A5C4A),
                              ),
                            ] else if (item.actionLabel != null ||
                                item.routesToSection ||
                                item.targetTab != null ||
                                item.targetRoute != null ||
                                !item.isRead)
                              GestureDetector(
                                onTap: () => handleNotificationTap(item),
                                child: Row(
                                  children: [
                                    Text(
                                      item.routesToSection
                                          ? item.primaryActionLabel
                                          : (item.actionLabel ?? 'View'),
                                      style: TextStyle(
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF0A5C4A),
                                      ),
                                    ),
                                    SizedBox(width: 2.w),
                                    Icon(Icons.arrow_forward_ios_rounded, size: 9.sp, color: const Color(0xFF0A5C4A)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, AppLayout.pageBottom),
      itemCount: 6,
      itemBuilder: (context, index) {
        return Container(
          margin: EdgeInsets.only(bottom: 10.h),
          padding: EdgeInsets.all(14.r),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFFE9F1EE)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerWidget.box(width: 44.r, height: 44.r, borderRadius: 22.r),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerWidget.box(width: 140.w, height: 14.h, borderRadius: 4.r),
                    SizedBox(height: 8.h),
                    ShimmerWidget.box(width: double.infinity, height: 11.h, borderRadius: 4.r),
                    SizedBox(height: 6.h),
                    ShimmerWidget.box(width: 80.w, height: 9.h, borderRadius: 4.r),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
