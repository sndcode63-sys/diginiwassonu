import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../features/partner/controllers/partner_home_controller.dart';
import '../../../features/partner/models/partner_models.dart';
import 'partner_bottom_sheets.dart';
import 'widgets/partner_ui.dart';

class TaskScreen extends StatefulWidget {
  const TaskScreen({super.key});

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

class _TaskScreenState extends State<TaskScreen> {
  String _selectedFilter = 'All';

  static const Color _navy = Color(0xFF0C233B);
  static const Color _darkGreen = Color(0xFF065F46);
  static const Color _mintBorder = Color(0xFFD5EEE2);

  final List<String> _filters = [
    'All',
    'Pending Visits',
    'Unassigned',
  ];

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    final c = ensurePartnerHomeController();
    if (c.visits.isEmpty && c.unassignedProperties.isEmpty && !c.tasksLoading.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        c.loadTasks(silent: true);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      body: Obx(() {
        final unassigned = c.unassignedProperties;
        final pendingList = c.visits
            .where((v) =>
                v.status.toLowerCase().contains('schedul') ||
                v.status.toLowerCase().contains('pend') ||
                v.status.toLowerCase().contains('request'))
            .toList();
        final completedCount = c.visits
            .where((v) => v.status.toLowerCase().contains('complete'))
            .length;
        final pendingVisits = pendingList.length;
        final unassignedCount = unassigned.length;

        List<PartnerVisit> visits = c.visits;
        if (_selectedFilter == 'Pending Visits') {
          visits = pendingList;
        } else if (_selectedFilter == 'Unassigned') {
          visits = [];
        }

        final showUnassigned =
            _selectedFilter == 'All' || _selectedFilter == 'Unassigned';
        final showVisits = _selectedFilter != 'Unassigned';

        return RefreshIndicator(
          onRefresh: c.loadTasks,
          color: _darkGreen,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: AppLayout.tabShellBottom(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 12.h),
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 3 Multi-Color Animated Metric Counters
                      StaggeredSlideEntrance(
                        index: 0,
                        child: Row(
                          children: [
                            _metricCounter(
                              label: 'Pending Visits',
                              value: '$pendingVisits',
                              icon: Icons.directions_walk_rounded,
                              color: const Color(0xFFD97706),
                              bgColor: const Color(0xFFFEF3C7),
                              colors: SellerStatPalettes.palette1,
                              phaseOffset: 0.0,
                              onTap: () => setState(
                                      () => _selectedFilter = 'Pending Visits'),
                            ),
                            SizedBox(width: 8.w),
                            _metricCounter(
                              label: 'Completed',
                              value: '$completedCount',
                              icon: Icons.task_alt_rounded,
                              color: _darkGreen,
                              bgColor: const Color(0xFFDCFCE7),
                              colors: SellerStatPalettes.palette2,
                              phaseOffset: 0.33,
                              onTap: () => setState(
                                      () => _selectedFilter = 'All'),
                            ),
                            SizedBox(width: 8.w),
                            _metricCounter(
                              label: 'Unassigned',
                              value: '$unassignedCount',
                              icon: Icons.home_work_outlined,
                              color: const Color(0xFF0284C7),
                              bgColor: const Color(0xFFE0F2FE),
                              colors: SellerStatPalettes.palette3,
                              phaseOffset: 0.66,
                              onTap: () => setState(
                                      () => _selectedFilter = 'Unassigned'),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: 14.h),

                      // Horizontal Filter Tabs
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: Row(
                          children: _filters.map((f) {
                            final isSel = _selectedFilter == f;
                            return Padding(
                              padding: EdgeInsets.only(right: 8.w),
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _selectedFilter = f),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14.w,
                                    vertical: 7.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSel ? _darkGreen : Colors.white,
                                    borderRadius: BorderRadius.circular(20.r),
                                    border: Border.all(
                                      color: isSel ? _darkGreen : _mintBorder,
                                    ),
                                  ),
                                  child: Text(
                                    f,
                                    style: TextStyle(
                                      fontSize: 11.5.sp,
                                      fontWeight: isSel
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: isSel ? Colors.white : _navy,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      SizedBox(height: 16.h),

                      if (c.isTeamOwner.value &&
                          c.teamPendingVisits.isNotEmpty) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Sub-Agent Pending Visits (Owner Review)',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.bold,
                                color: _navy,
                              ),
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8.w,
                                vertical: 2.h,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFBEB),
                                borderRadius: BorderRadius.circular(10.r),
                                border: Border.all(
                                  color: const Color(0xFFD9961F),
                                ),
                              ),
                              child: Text(
                                '${c.teamPendingVisits.length} Actionable',
                                style: TextStyle(
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFD9961F),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8.h),
                        ...c.teamPendingVisits.map(
                              (v) => Padding(
                            padding: EdgeInsets.only(bottom: 10.h),
                            child: _teamPendingVisitCard(context, c, v),
                          ),
                        ),
                        SizedBox(height: 14.h),
                      ],
                      if ((!showVisits || visits.isEmpty) &&
                          (!showUnassigned || unassigned.isEmpty) &&
                          c.teamPendingVisits.isEmpty)
                        _emptyTasksState(context)
                      else ...[
                        if (showVisits && visits.isNotEmpty) ...[
                          Text(
                            'Assigned Partner Visits',
                            style: TextStyle(
                              fontSize: 14.5.sp,
                              fontWeight: FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: 10.h),
                          for (int i = 0; i < visits.length; i++)
                            StaggeredSlideEntrance(
                              index: i + 1,
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 12.h),
                                child: _backendVisitCard(context, c, visits[i]),
                              ),
                            ),
                          SizedBox(height: 10.h),
                        ],
                        if (showUnassigned && unassigned.isNotEmpty) ...[
                          Text(
                            'Unassigned Seller Properties',
                            style: TextStyle(
                              fontSize: 14.5.sp,
                              fontWeight: FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: 10.h),
                          ...unassigned.map(
                                (p) => Padding(
                              padding: EdgeInsets.only(bottom: 10.h),
                              child: _unassignedPropertyCard(p),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _metricCounter({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required List<Color> colors,
    required double phaseOffset,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: MultiColorAnimatedBorderCard(
        colors: colors,
        phaseOffset: phaseOffset,
        borderRadius: 18,
        borderWidth: 1.9,
        backgroundColor: Colors.white,
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 11.h),
        onTap: onTap,
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(6.w),
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 16.sp, color: color),
            ),
            SizedBox(height: 6.h),
            Text(
              value,
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            SizedBox(height: 2.h),
            Text(
              label,
              textAlign: TextAlign.center,
              softWrap: true,
              style: TextStyle(
                fontSize: 9.5.sp,
                fontWeight: FontWeight.w600,
                color: PartnerColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unassignedPropertyCard(PartnerProperty p) {
    return InkWell(
      onTap: () => Get.toNamed(
        AppRoutes.agentAddProperty,
        arguments: {
          'assignedPropertyId': p.id,
          'title': p.title,
          'city': p.city,
        },
      ),
      borderRadius: BorderRadius.circular(20.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          border: Border.all(color: _mintBorder, width: 1.0),
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: PartnerShadows.card,
        ),
        child: Row(
          children: [
            Container(
              width: 44.w,
              height: 44.w,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3EF),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                Icons.home_work_outlined,
                color: _darkGreen,
                size: 22.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    p.city.isEmpty ? p.status : '${p.city} •${p.status}',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: PartnerColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () => Get.toNamed(
                AppRoutes.agentAddProperty,
                arguments: {
                  'assignedPropertyId': p.id,
                  'title': p.title,
                  'city': p.city,
                },
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _darkGreen,
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              child: Text(
                'Claim & List',
                style: TextStyle(fontSize: 11.sp, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _backendVisitCard(
      BuildContext context,
      PartnerHomeController c,
      PartnerVisit v,
      ) {
    final propertyImg = c.resolveVisitPropertyImage(v);
    return InkWell(
      onTap: () => _showContactBuyerSheet(context, v),
      borderRadius: BorderRadius.circular(20.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          border: Border.all(color: _mintBorder, width: 1.0),
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: PartnerShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: ImageCase(
                    url: propertyImg.isNotEmpty ? propertyImg : null,
                    width: 68.w,
                    height: 68.w,
                    fit: BoxFit.cover,
                    fallbackIcon: Icons.home_work_rounded,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              v.propertyTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w800,
                                color: _navy,
                                height: 1.25,
                              ),
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.5.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Text(
                              v.status,
                              style: TextStyle(
                                fontSize: 9.5.sp,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF15803D),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 5.h),
                      Row(
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 13.sp,
                            color: PartnerColors.textSecondary,
                          ),
                          SizedBox(width: 4.w),
                          Flexible(
                            child: Text(
                              v.buyerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                color: _navy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 3.h),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 11.5.sp,
                            color: PartnerColors.textSecondary,
                          ),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: Text(
                              v.formattedScheduledAt,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5.sp,
                                color: PartnerColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (v.partnerName.isNotEmpty) ...[
              SizedBox(height: 4.h),
              Row(
                children: [
                  Icon(
                    Icons.badge_outlined,
                    size: 13.sp,
                    color: _darkGreen,
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    'Partner: ${v.partnerName}',
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: _darkGreen,
                    ),
                  ),
                  if (v.partnerCode.isNotEmpty) ...[
                    SizedBox(width: 6.w),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 6.w,
                        vertical: 1.h,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerColors.brandTint,
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Text(
                        v.partnerCode,
                        style: TextStyle(
                          fontSize: 9.5.sp,
                          fontWeight: FontWeight.w700,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (v.adminName.isNotEmpty) ...[
              SizedBox(height: 4.h),
              Row(
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 13.sp,
                    color: PartnerColors.textSecondary,
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    'Admin: ${v.adminName}',
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w500,
                      color: PartnerColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38.h,
                    child: ElevatedButton.icon(
                      onPressed: () => _showContactBuyerSheet(context, v),
                      icon: const Icon(
                        Icons.phone_in_talk_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      label: Text(
                        'Contact Buyer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _darkGreen,
                        padding: EdgeInsets.symmetric(horizontal: 8.w),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: SizedBox(
                    height: 38.h,
                    child: OutlinedButton.icon(
                      onPressed: () => showRescheduleVisitSheet(context, visit: v),
                      icon: Icon(
                        Icons.calendar_month_rounded,
                        size: 15.sp,
                        color: _darkGreen,
                      ),
                      label: Text(
                        'Reschedule Visit',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w700,
                          color: _darkGreen,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _darkGreen),
                        padding: EdgeInsets.symmetric(horizontal: 8.w),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showContactBuyerSheet(BuildContext context, PartnerVisit v) {
    final phone = v.buyerPhone.trim();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 24.h),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              SizedBox(height: 14.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Contact Buyer',
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFF6FAF8),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: _mintBorder),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22.r,
                      backgroundColor: _darkGreen.withValues(alpha: 0.12),
                      child: Text(
                        v.buyerName.isNotEmpty
                            ? v.buyerName[0].toUpperCase()
                            : 'B',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.buyerName,
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            phone.isNotEmpty
                                ? phone
                                : 'Registered DigiNiwas Buyer',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: PartnerColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F3EF),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      size: 16.sp,
                      color: _darkGreen,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        'Scheduled: ${v.formattedScheduledAt}',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w600,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (v.partnerName.isNotEmpty) ...[
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: PartnerColors.brandTint,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        size: 15.sp,
                        color: PartnerColors.brand,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Assigned Partner',
                              style: TextStyle(
                                fontSize: 10.sp,
                                color: PartnerColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              v.partnerName +
                                  (v.partnerCode.isNotEmpty
                                      ? ' • ${v.partnerCode}'
                                      : '') +
                                  (v.partnerPhone.isNotEmpty
                                      ? '\n${v.partnerPhone}'
                                      : ''),
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                                color: PartnerColors.brand,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (v.adminName.isNotEmpty) ...[
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 15.sp,
                        color: PartnerColors.textSecondary,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Admin',
                              style: TextStyle(
                                fontSize: 10.sp,
                                color: PartnerColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              v.adminName +
                                  (v.adminPhone.isNotEmpty
                                      ? ' • ${v.adminPhone}'
                                      : ''),
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: _navy,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (v.notes.isNotEmpty) ...[
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.notes_rounded,
                        size: 15.sp,
                        color: const Color(0xFFB7791F),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          v.notes,
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            color: const Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: 18.h),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        if (phone.isNotEmpty) {
                          final uri = Uri.parse('tel:$phone');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri);
                          } else {
                            AppToast.showInfo('Calling $phone');
                          }
                        } else {
                          AppToast.showInfo(
                              'Connecting to buyer via app bridge...');
                        }
                      },
                      icon: const Icon(
                        Icons.call_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: Text(
                        'Phone Call',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _darkGreen,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final cleanPhone =
                        phone.replaceAll(RegExp(r'[^0-9]'), '');
                        final targetPhone = cleanPhone.length == 10
                            ? '91$cleanPhone'
                            : cleanPhone;
                        final msg = Uri.encodeComponent(
                          'Hello ${v.buyerName}, regarding your site visit for "${v.propertyTitle}" scheduled on ${v.formattedScheduledAt}.',
                        );
                        final uri =
                        Uri.parse('https://wa.me/$targetPhone?text=$msg');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        } else {
                          AppToast.showInfo('Connecting to WhatsApp...');
                        }
                      },
                      icon: SvgPicture.asset(
                        'assets/icons/whatsapp.svg',
                        width: 16.w,
                        height: 16.w,
                      ),
                      label: Text(
                        'WhatsApp',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teamPendingVisitCard(
      BuildContext context,
      PartnerHomeController c,
      PartnerVisit v,
      ) {
    return InkWell(
      onTap: () => c.reviewTeamPendingVisit(v.id, 'Forward'),
      borderRadius: BorderRadius.circular(20.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          border: Border.all(color: _mintBorder, width: 1.0),
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: PartnerShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    v.propertyTitle,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Text(
                    'PENDING OWNER REVIEW',
                    style: TextStyle(
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFD9961F),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              'Buyer: ${v.buyerName} • Scheduled: ${v.scheduledAt.isEmpty ? "Pending" : v.scheduledAt}',
              style: TextStyle(
                fontSize: 11.5.sp,
                color: PartnerColors.textSecondary,
              ),
            ),
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => c.reviewTeamPendingVisit(v.id, 'Forward'),
                    icon: const Icon(
                      Icons.send_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    label: Text(
                      'Forward to Admin',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(backgroundColor: _darkGreen),
                  ),
                ),
                SizedBox(width: 8.w),
                OutlinedButton.icon(
                  onPressed: () => c.reviewTeamPendingVisit(v.id, 'Reject'),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: Colors.red,
                  ),
                  label: Text(
                    'Reject',
                    style: TextStyle(fontSize: 11.sp, color: Colors.red),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.red),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyTasksState(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 36.h, horizontal: 20.w),
      decoration: BoxDecoration(
        border: Border.all(color: _mintBorder, width: 1.0),
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: PartnerShadows.card,
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(14.w),
            decoration: const BoxDecoration(
              color: Color(0xFFE8F3EF),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.assignment_turned_in_rounded,
              size: 36.sp,
              color: _darkGreen,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            'All Tasks Caught Up!',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: _navy,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'You have no pending site visits or seller document verifications.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.sp,
              color: PartnerColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}