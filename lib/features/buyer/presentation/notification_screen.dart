import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/buyer_home_controller.dart';
import '../../seller/controllers/seller_controller.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/app_adaptive_back_button.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/services/notification_service.dart';
import 'widgets/buyer_morphic_ui.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  late final BuyerHomeController controller;
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Properties',
    'Visits',
    'Inquiries',
    'Price Alerts',
  ];

  String _resolveCategory(dynamic item) {
    if (item is! Map) return 'Properties';
    final type = (item['type']?.toString() ??
            item['category']?.toString() ??
            item['eventType']?.toString() ??
            '')
        .toLowerCase();
    final title = (item['title']?.toString() ?? '').toLowerCase();
    final combined = '$type $title';

    if (combined.contains('visit') ||
        combined.contains('schedule') ||
        combined.contains('appoint')) {
      return 'Visits';
    }
    if (combined.contains('enquir') ||
        combined.contains('inquir') ||
        combined.contains('lead') ||
        combined.contains('callback')) {
      return 'Inquiries';
    }
    if (combined.contains('price') ||
        combined.contains('offer') ||
        combined.contains('discount')) {
      return 'Price Alerts';
    }
    return 'Properties';
  }

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<BuyerHomeController>()
        ? Get.find<BuyerHomeController>()
        : Get.put(BuyerHomeController());
    controller.fetchNotifications(silent: controller.notificationsList.isNotEmpty);
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: Text('Clear all notifications?',
            style: GoogleFonts.poppins(fontSize: 15.sp, fontWeight: FontWeight.w700)),
        content: Text('Saari notifications list se hata di jayengi.',
            style: GoogleFonts.poppins(fontSize: 12.sp, color: const Color(0xFF475569))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel',
                style: GoogleFonts.poppins(color: const Color(0xFF64748B))),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Clear all',
                style: GoogleFonts.poppins(
                    color: const Color(0xFFDC2626), fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await controller.clearAllNotifications();
      if (Get.isRegistered<SellerController>()) {
        Get.find<SellerController>().loadDashboardHeader();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (Get.isRegistered<SellerController>()) {
          Get.find<SellerController>().loadDashboardHeader();
        }
        if (didPop) return;
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Get.back();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: BuyerAppBar(
          title: 'Notifications',
          actions: [
            IconButton(
              icon: Icon(Icons.volume_up_rounded, size: 20.sp, color: const Color(0xFF0A5C4A)),
              tooltip: 'Test Notification Sound',
              onPressed: () {
                NotificationService.fireTestNotification(role: 'Buyer');
                AppToast.info(context, 'Testing Push Notification with sound...');
              },
            ),
            Obx(() {
              if (controller.notificationsList.isEmpty) return const SizedBox.shrink();
              return TextButton(
                onPressed: () => _confirmClearAll(context),
                child: Text(
                  'Clear',
                  style: GoogleFonts.poppins(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFDC2626),
                  ),
                ),
              );
            }),
            Obx(() {
              final unread = controller.unreadNotificationsCount.value;
              if (unread == 0) return const SizedBox.shrink();
              return TextButton(
                onPressed: () {
                  controller.markAllNotificationsAsRead();
                  if (Get.isRegistered<SellerController>()) {
                    Get.find<SellerController>().loadDashboardHeader();
                  }
                },
                child: Text(
                  'Mark read',
                  style: GoogleFonts.poppins(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0A5C4A),
                  ),
                ),
              );
            }),
          ],
        ),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Obx(() {
            if (controller.notificationsLoading.value) {
              return const NotificationShimmer();
            }

            final allList = controller.notificationsList.toList();
            if (allList.isEmpty) {
              return AppEmptyState(
                type: EmptyStateType.notification,
                title: 'No Notifications Yet',
                message: 'We will notify you about property updates, visits, price drops, and verified listings here.',
                actionLabel: 'Refresh',
                onAction: () => controller.fetchNotifications(),
              );
            }

            final list = _selectedCategory == 'All'
                ? allList
                : allList
                    .where((item) => _resolveCategory(item) == _selectedCategory)
                    .toList();

            return RefreshIndicator(
              onRefresh: controller.fetchNotifications,
              color: const Color(0xFF0A5C4A),
              child: Column(
                children: [
                  Container(
                    color: Colors.white,
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const ClampingScrollPhysics(),
                      child: Row(
                        children: _categories.map((cat) {
                          final isSel = _selectedCategory == cat;
                          final count = cat == 'All'
                              ? allList.length
                              : allList.where((n) => _resolveCategory(n) == cat).length;

                          return GestureDetector(
                            onTap: () => setState(() => _selectedCategory = cat),
                            child: Container(
                              margin: EdgeInsets.only(right: 8.w),
                              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                              decoration: BoxDecoration(
                                color: isSel ? const Color(0xFF0A5C4A) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(20.r),
                                border: Border.all(
                                  color: isSel ? const Color(0xFF0A5C4A) : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Text(
                                '$cat ($count)',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5.sp,
                                  fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                                  color: isSel ? Colors.white : const Color(0xFF0F2544),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  Expanded(
                    child: list.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: 80.h),
                              AppEmptyState(
                                type: EmptyStateType.notification,
                                title: 'No $_selectedCategory Notifications',
                                message: 'You are all caught up in this category.',
                                actionLabel: 'View All',
                                onAction: () => setState(() => _selectedCategory = 'All'),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                            itemCount: list.length,
                            separatorBuilder: (_, __) => SizedBox(height: 10.h),
                            itemBuilder: (context, index) {
                              final item = list[index];
                              final itemId = (item is Map)
                                  ? (item['_id']?.toString() ?? item['id']?.toString() ?? 'item_$index')
                                  : 'item_$index';

                              return Dismissible(
                                key: Key('notif_$itemId'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: EdgeInsets.only(right: 20.w),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444),
                                    borderRadius: BorderRadius.circular(14.r),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24.sp),
                                      SizedBox(width: 6.w),
                                      Text(
                                        'Delete',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white,
                                          fontSize: 12.sp,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                onDismissed: (_) {
                                  controller.deleteNotification(itemId);
                                  AppToast.success(context, 'Notification deleted');
                                },
                                child: StaggeredItemEntrance(
                                  index: index,
                                  child: ScaleTap(
                                    onTap: () {
                                      if (item is Map) {
                                        if (item['_id'] != null) {
                                          controller.markNotificationAsRead(item['_id'].toString());
                                        }
                                        final propId = (item['propertyId'] ?? item['property']?['_id'] ?? item['data']?['propertyId'])?.toString();
                                        if (propId != null && propId.isNotEmpty) {
                                          Get.toNamed(AppRoutes.propertyDetails, arguments: {'propertyId': propId});
                                        }
                                      }
                                    },
                                    child: _NotificationCard(
                                      notification: item is Map ? Map<String, dynamic>.from(item) : {'title': item.toString()},
                                      onTap: () {
                                        if (item is Map) {
                                          if (item['_id'] != null) {
                                            controller.markNotificationAsRead(item['_id'].toString());
                                          }
                                          final propId = (item['propertyId'] ?? item['property']?['_id'] ?? item['data']?['propertyId'])?.toString();
                                          if (propId != null && propId.isNotEmpty) {
                                            Get.toNamed(AppRoutes.propertyDetails, arguments: {'propertyId': propId});
                                          }
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;

  const _NotificationCard({
    required this.notification,
    required this.onTap,
  });

  static String _humanize(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return text;
    const map = {
      'STANDARD_BOOSTING': 'Standard Boosting',
      'AI_PROMOTION': 'AI Promotion',
      'PREMIUM_PROPERTY': 'Premium Property',
      'PLATINUM_PROPERTY': 'Platinum Property',
      'PROPERTY_BOOST': 'Property Boost',
      'PARTNER_APPROVED': 'Partner Approved',
      'PENDING_ADMIN': 'Pending Admin Review',
    };
    map.forEach((k, v) {
      text = text.replaceAll(RegExp(k, caseSensitive: false), v);
    });
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  @override
  Widget build(BuildContext context) {
    final title = _humanize(notification['title']?.toString() ?? 'Notification');
    final message = _humanize(
      notification['message']?.toString() ??
          notification['body']?.toString() ??
          notification['description']?.toString() ??
          '',
    );
    final time = notification['createdAt']?.toString() ?? notification['date']?.toString() ?? '';
    final isRead = notification['isRead'] == true || notification['read'] == true;
    final type = (notification['type']?.toString() ?? '').toLowerCase();
    final rawImage = (notification['image'] ??
            notification['imageUrl'] ??
            notification['propertyImage'] ??
            notification['data']?['imageUrl'] ??
            notification['data']?['propertyImage'])
        ?.toString() ??
        '';
    final imageUrl = ImageCase.sanitizeUrl(rawImage) ?? '';
    final category = notification['category']?.toString() ??
        (type.contains('price')
            ? 'PRICE ALERT'
            : type.contains('visit')
            ? 'SITE VISIT'
            : type.contains('enquiry') || type.contains('inquir')
            ? 'INQUIRY'
            : type.contains('verified')
            ? 'VERIFIED'
            : type.contains('boost') || type.contains('promot')
            ? 'FEATURED'
            : 'PROPERTY');

    final propId = (notification['propertyId'] ??
        notification['property']?['_id'] ??
        notification['data']?['propertyId'])
        ?.toString();

    IconData iconData = Icons.notifications_rounded;
    Color iconColor = const Color(0xFF0A5C4A);
    Color iconBg = const Color(0xFF0A5C4A).withValues(alpha: 0.1);

    if (type.contains('property') || type.contains('listing')) {
      iconData = Icons.home_work_rounded;
      iconColor = const Color(0xFF3B82F6);
      iconBg = const Color(0xFF3B82F6).withValues(alpha: 0.1);
    } else if (type.contains('visit') || type.contains('schedule')) {
      iconData = Icons.calendar_month_rounded;
      iconColor = const Color(0xFF8B5CF6);
      iconBg = const Color(0xFF8B5CF6).withValues(alpha: 0.1);
    } else if (type.contains('offer') || type.contains('price') || type.contains('discount')) {
      iconData = Icons.local_offer_rounded;
      iconColor = const Color(0xFFF59E0B);
      iconBg = const Color(0xFFF59E0B).withValues(alpha: 0.1);
    } else if (type.contains('verified') || type.contains('rera')) {
      iconData = Icons.verified_rounded;
      iconColor = const Color(0xFF10B981);
      iconBg = const Color(0xFF10B981).withValues(alpha: 0.1);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BuyerMorphicTheme.cardDecoration(
          radius: 16,
          borderColor: isRead
              ? BuyerMorphicTheme.cardBorder
              : const Color(0xFF0A5C4A).withValues(alpha: 0.55),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: ImageCase(
                  url: imageUrl,
                  width: 46.w,
                  height: 46.w,
                  fit: BoxFit.cover,
                  fallbackIcon: iconData,
                ),
              )
            else
              Container(
                padding: EdgeInsets.all(10.w),
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(iconData, color: iconColor, size: 20.sp),
              ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Text(
                          category.toUpperCase(),
                          style: GoogleFonts.poppins(
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w700,
                            color: iconColor,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      if (!isRead) ...[
                        if (_isJustArrived(time))
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            margin: EdgeInsets.only(left: 6.w),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0A5C4A),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Text(
                              'NEW',
                              style: GoogleFonts.poppins(
                                fontSize: 8.5.sp,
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
                            margin: EdgeInsets.only(left: 6.w),
                            decoration: const BoxDecoration(
                              color: Color(0xFF0A5C4A),
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 13.sp,
                      fontWeight: isRead ? FontWeight.w600 : FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (message.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(
                      message,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5.sp,
                        color: const Color(0xFF475569),
                        height: 1.35,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  SizedBox(height: 8.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (time.isNotEmpty)
                        Text(
                          _formatDate(time),
                          style: GoogleFonts.poppins(
                            fontSize: 10.sp,
                            color: const Color(0xFF94A3B8),
                            fontWeight: FontWeight.w400,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      if (propId != null && propId.isNotEmpty)
                        Row(
                          children: [
                            Text(
                              'View Property',
                              style: GoogleFonts.poppins(
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF0A5C4A),
                              ),
                            ),
                            SizedBox(width: 2.w),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 10.sp,
                              color: const Color(0xFF0A5C4A),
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
    );
  }

  bool _isJustArrived(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return false;
    return DateTime.now().difference(dt.toLocal()).inHours < 24;
  }

  String _formatDate(String raw) {
    try {
      final dt = DateTime.parse(raw).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 1) {
        return 'Just now';
      } else if (diff.inMinutes < 60) {
        return '${diff.inMinutes}m ago';
      } else if (diff.inHours < 24) {
        return '${diff.inHours}h ago';
      } else if (diff.inDays < 7) {
        return '${diff.inDays}d ago';
      } else {
        return '${dt.day}/${dt.month}/${dt.year}';
      }
    } catch (_) {
      return raw;
    }
  }
}
