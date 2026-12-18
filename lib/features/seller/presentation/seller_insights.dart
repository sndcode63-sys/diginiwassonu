import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../controllers/seller_controller.dart';
import '../models/seller_home_feed_model.dart';
import 'my_partner.dart';
import 'seller_view_listing.dart';

class SellerInsightsScreen extends StatefulWidget {
  const SellerInsightsScreen({super.key, this.onNavigateTab});

  final void Function(int tabIndex)? onNavigateTab;

  @override
  State<SellerInsightsScreen> createState() => _SellerInsightsScreenState();
}

class _SellerInsightsScreenState extends State<SellerInsightsScreen> {
  static const _tag = 'sellerInsightsScreen';

  late final SellerController _controller;
  final RxString _period = '30d'.obs;

  static const Map<String, String> _periodOptions = {
    '7d': 'Last 7 days',
    '30d': 'Last 30 days',
    '90d': 'Last 90 days',
    'all': 'All time',
  };

  static const Color _navy = Color(0xFF0C233B);
  static const Color _mintBorder = Color(0xFFD5EEE2);
  static const Color _mintBg = Color(0xFFF4FAF7);
  static const Color _darkGreen = Color(0xFF065F46);

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<SellerController>(tag: _tag)
        ? Get.find<SellerController>(tag: _tag)
        : Get.put(SellerController(), tag: _tag);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.loadSellerHome();
        _controller.loadSellerInsights(period: _period.value);
      }
    });
  }

  @override
  void dispose() {
    Get.delete<SellerController>(tag: _tag);
    super.dispose();
  }

  void _goHome() {
    if (widget.onNavigateTab != null) {
      widget.onNavigateTab!(0);
    } else {
      Get.back();
    }
  }

  void _goProperties() {
    if (widget.onNavigateTab != null) {
      widget.onNavigateTab!(1);
    } else {
      Get.back();
    }
  }

  void _goPartner() {
    if (widget.onNavigateTab != null) {
      widget.onNavigateTab!(2);
    } else {
      Get.to(() => const MyPartnerScreen());
    }
  }

  Widget _tappable({required VoidCallback onTap, required Widget child}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: child,
    );
  }

  DateTime? _dateOf(Map item) =>
      DateTime.tryParse((item['createdAt'] ?? item['requestedVisitAt'] ?? '').toString());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      body: Obx(() {
        final insights = _controller.sellerInsights.value;
        final hasInsights = insights != null;
        final insightsLoading = _controller.isInsightsLoading.value;
        final isHomeFirstLoad =
            _controller.isHomeLoading.value && _controller.properties.isEmpty;
        final isFirstLoad = isHomeFirstLoad || (insightsLoading && !hasInsights);
        final rangeDays = switch (_period.value) {
          '7d' => 7,
          '30d' => 30,
          '90d' => 90,
          _ => null,
        };
        final now = DateTime.now();
        final rangeStart = rangeDays == null
            ? DateTime.fromMillisecondsSinceEpoch(0)
            : now.subtract(Duration(days: rangeDays));

        final leadsInRange = _controller.sellerLeads.where((l) {
          final d = _dateOf(l);
          return d != null && d.isAfter(rangeStart);
        }).toList();
        final visitsInRange = _controller.sellerVisits.where((v) {
          final d = _dateOf(v);
          return d != null && d.isAfter(rangeStart);
        }).toList();

        final properties = _controller.properties;
        final totalViews = insights?.propertyViews ?? 0;
        final totalSaves = insights?.savedByBuyers ?? 0;
        final enquiries = insights?.enquiries ?? 0;
        final siteVisits = insights?.siteVisits ?? 0;
        final activeOffers = insights?.activeOffers ?? 0;
        const unavailable = '—';

        final weekly =
        _weeklyBuckets(leadsInRange, visitsInRange, rangeStart, now);
        final topProperty = _topPerformingProperty(properties);
        final topPropertyEnquiries = topProperty == null
            ? 0
            : _controller.sellerLeads
            .where((l) => (l['propertyId'] ?? '').toString() == topProperty.id)
            .length;

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await Future.wait([
              _controller.loadSellerHome(silent: true),
              _controller.loadSellerInsights(
                period: _period.value,
                silent: true,
              ),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: 110.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SellerWaveHeader(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 40.h),
                    child: _buildHeader(),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildRangeSelector(),
                      SizedBox(height: 16.h),

                      if (isFirstLoad) ...[
                        _buildLoadingBlock(),
                      ] else ...[
                        if (_controller.homeError.value.isNotEmpty) ...[
                          _buildErrorBanner(_controller.homeError.value),
                          SizedBox(height: 12.h),
                        ],
                        if (_controller.insightsError.value.isNotEmpty) ...[
                          _buildErrorBanner(_controller.insightsError.value),
                          SizedBox(height: 12.h),
                        ],

                        // Row 1: Property Views + Saved by Buyers
                        StaggeredSlideEntrance(
                          index: 0,
                          child: Row(
                            children: [
                              Expanded(
                                child: _animatedStatCard(
                                  icon: Icons.remove_red_eye_outlined,
                                  iconBg: const Color(0xFFDCFCE7),
                                  iconColor: const Color(0xFF16A34A),
                                  label: 'PROPERTY VIEWS',
                                  value: hasInsights ? '$totalViews' : unavailable,
                                  deltaLabel: hasInsights
                                      ? 'In selected period'
                                      : 'Unavailable',
                                  colors: SellerStatPalettes.palette1,
                                  phaseOffset: 0.0,
                                  onTap: _goProperties,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: _animatedStatCard(
                                  icon: Icons.bookmark_border_rounded,
                                  iconBg: const Color(0xFFE0F2FE),
                                  iconColor: const Color(0xFF0284C7),
                                  label: 'SAVED BY BUYERS',
                                  value: hasInsights ? '$totalSaves' : unavailable,
                                  deltaLabel:
                                      hasInsights ? 'Active saves' : 'Unavailable',
                                  colors: SellerStatPalettes.palette2,
                                  phaseOffset: 0.20,
                                  onTap: _goProperties,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 12.h),

                        // Row 2: Enquiries + Site Visits
                        StaggeredSlideEntrance(
                          index: 1,
                          child: Row(
                            children: [
                              Expanded(
                                child: _animatedStatCard(
                                  icon: Icons.chat_bubble_outline_rounded,
                                  iconBg: const Color(0xFFFEF3C7),
                                  iconColor: const Color(0xFFD97706),
                                  label: 'ENQUIRIES',
                                  value: hasInsights ? '$enquiries' : unavailable,
                                  deltaLabel:
                                      hasInsights ? 'All lead statuses' : 'Unavailable',
                                  colors: SellerStatPalettes.palette3,
                                  phaseOffset: 0.40,
                                  onTap: _goPartner,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: _animatedStatCard(
                                  icon: Icons.person_pin_circle_outlined,
                                  iconBg: const Color(0xFFEDE9FE),
                                  iconColor: const Color(0xFF7C3AED),
                                  label: 'SITE VISITS',
                                  value: hasInsights ? '$siteVisits' : unavailable,
                                  deltaLabel: hasInsights
                                      ? '${insights.scheduledVisits} scheduled • ${insights.completedVisits} done'
                                      : 'Unavailable',
                                  colors: SellerStatPalettes.palette4,
                                  phaseOffset: 0.60,
                                  onTap: _goPartner,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 12.h),

                        // Row 3: Active Offers
                        StaggeredSlideEntrance(
                          index: 2,
                          child: _animatedStatCard(
                            icon: Icons.handshake_outlined,
                            iconBg: const Color(0xFFDCFCE7),
                            iconColor: const Color(0xFF16A34A),
                            label: 'ACTIVE OFFERS',
                            value: hasInsights ? '$activeOffers' : unavailable,
                            deltaLabel: hasInsights
                                ? 'Pending offers in selected period'
                                : 'Unavailable',
                            colors: SellerStatPalettes.palette1,
                            phaseOffset: 0.80,
                            onTap: _goPartner,
                          ),
                        ),
                        SizedBox(height: 18.h),

                        StaggeredSlideEntrance(
                          index: 3,
                          child: _buildBuyerActivityCard(weekly),
                        ),
                        SizedBox(height: 18.h),

                        StaggeredSlideEntrance(
                          index: 4,
                          child: _buildListingFunnelCard(
                            views: totalViews,
                            saves: totalSaves,
                            enquiries: enquiries,
                            activeOffers: activeOffers,
                            hasData: hasInsights,
                          ),
                        ),
                        SizedBox(height: 18.h),

                        StaggeredSlideEntrance(
                          index: 5,
                          child: _buildTopListingCard(
                              topProperty, topPropertyEnquiries),
                        ),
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

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            InkWell(
              onTap: _goHome,
              borderRadius: BorderRadius.circular(20.r),
              child: Container(
                padding: EdgeInsets.all(7.r),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_back_rounded,
                    size: 20.sp, color: Colors.white),
              ),
            ),
            Text(
              'Seller Insights',
              style: GoogleFonts.poppins(
                fontSize: 19.sp,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.2,
              ),
            ),
            GestureDetector(
              onTap: () => widget.onNavigateTab?.call(4),
              child: Obx(() {
                final localPath = _controller.sellerAvatarLocalPath.value;
                final netUrl = _controller.sellerAvatarNetworkUrl.value;
                final hasLocal =
                    localPath.isNotEmpty && File(localPath).existsSync();
                final hasNet = netUrl.isNotEmpty;
                final name = _controller.sellerProfile.value?.name ?? '';

                return Container(
                  width: 36.w,
                  height: 36.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFF044A38),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: ClipOval(
                    child: hasLocal
                        ? Image.file(File(localPath), fit: BoxFit.cover)
                        : hasNet
                        ? ImageCase(
                      url: netUrl,
                      width: 36.w,
                      height: 36.w,
                      fit: BoxFit.cover,
                      fallbackIcon: Icons.person,
                    )
                        : Center(
                      child: Text(
                        _initialsOf(name),
                        style: GoogleFonts.poppins(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Text(
          'Understand how buyers engage with your listings',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 11.sp,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFD1FAE5),
          ),
        ),
      ],
    );
  }

  String _initialsOf(String name) {
    final parts =
    name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'AG';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Widget _buildRangeSelector() {
    return Obx(() {
      final currentLabel = _periodOptions[_period.value] ?? 'Last 30 days';

      return GestureDetector(
        onTap: () => _showRangePickerSheet(),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: _mintBorder, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.calendar_month_outlined,
                  size: 15.sp, color: _darkGreen),
              SizedBox(width: 6.w),
              Text(
                currentLabel,
                style: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              SizedBox(width: 4.w),
              Icon(Icons.keyboard_arrow_down_rounded,
                  size: 16.sp, color: const Color(0xFF64748B)),
            ],
          ),
        ),
      );
    });
  }

  void _showRangePickerSheet() {
    Get.bottomSheet(
      Container(
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 24.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          border: Border.all(color: _mintBorder, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'Select Time Range',
              style: GoogleFonts.poppins(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: _navy,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              'Filter analytics and buyer interactions',
              style: GoogleFonts.poppins(
                fontSize: 11.sp,
                color: const Color(0xFF64748B),
              ),
            ),
            SizedBox(height: 16.h),
            ..._periodOptions.entries.map((entry) {
              final isSelected = _period.value == entry.key;
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFFEAF5F1)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: isSelected ? _darkGreen : _mintBorder,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.date_range_rounded,
                    color: isSelected ? _darkGreen : const Color(0xFF64748B),
                    size: 20.sp,
                  ),
                  title: Text(
                    entry.value,
                    style: GoogleFonts.poppins(
                      fontSize: 13.sp,
                      fontWeight:
                      isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? _navy : const Color(0xFF334155),
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded,
                      color: _darkGreen, size: 20.sp)
                      : null,
                  onTap: () {
                    _period.value = entry.key;
                    Get.back();
                    _controller.loadSellerInsights(period: entry.key);
                  },
                ),
              );
            }),
          ],
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F0),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18.sp),
          SizedBox(width: 10.w),
          Expanded(
              child: Text(message,
                  style: GoogleFonts.poppins(
                      fontSize: 11.5.sp, color: Colors.red.shade700))),
        ],
      ),
    );
  }

  Widget _buildLoadingBlock() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                  child: ShimmerWidget.box(height: 112.h, borderRadius: 18.r)),
              SizedBox(width: 12.w),
              Expanded(
                  child: ShimmerWidget.box(height: 112.h, borderRadius: 18.r)),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                  child: ShimmerWidget.box(height: 112.h, borderRadius: 18.r)),
              SizedBox(width: 12.w),
              Expanded(
                  child: ShimmerWidget.box(height: 112.h, borderRadius: 18.r)),
            ],
          ),
          SizedBox(height: 16.h),
          ShimmerWidget.box(
              width: double.infinity, height: 150.h, borderRadius: 20.r),
        ],
      ),
    );
  }

  Widget _animatedStatCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
    required List<Color> colors,
    required double phaseOffset,
    double? delta,
    String? deltaLabel,
    VoidCallback? onTap,
  }) {
    Widget? trend;
    if (delta != null) {
      final positive = delta >= 0;
      trend = Row(
        children: [
          Icon(
              positive
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 11.sp,
              color: positive
                  ? const Color(0xFF16A34A)
                  : const Color(0xFFDC2626)),
          SizedBox(width: 2.w),
          Expanded(
            child: Text(
              '${delta.abs().toStringAsFixed(0)}% vs prev period',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 9.sp,
                fontWeight: FontWeight.w600,
                color: positive
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFDC2626),
              ),
            ),
          ),
        ],
      );
    } else if (deltaLabel != null) {
      trend = Text(
        deltaLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.poppins(
            fontSize: 9.sp, color: AppColors.textSecondary),
      );
    }

    return MultiColorAnimatedBorderCard(
      colors: colors,
      phaseOffset: phaseOffset,
      borderRadius: 18,
      borderWidth: 2.0,
      padding: EdgeInsets.all(13.r),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.all(7.r),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, size: 16.sp, color: iconColor),
              ),
              Icon(Icons.arrow_outward_rounded,
                  size: 13.sp, color: iconColor.withValues(alpha: 0.65)),
            ],
          ),
          SizedBox(height: 10.h),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 8.8.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
              letterSpacing: 0.3,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
              color: _navy,
              height: 1.1,
            ),
          ),
          SizedBox(height: 4.h),
          if (trend != null) trend,
        ],
      ),
    );
  }

  List<_WeekPoint> _weeklyBuckets(
      List leads,
      List visits,
      DateTime rangeStart,
      DateTime now,
      ) {
    const bucketCount = 4;
    final totalMs = now.difference(rangeStart).inMilliseconds;
    final bucketMs = (totalMs / bucketCount).clamp(1, double.infinity);
    final buckets =
    List.generate(bucketCount, (_) => _WeekPoint(enquiries: 0, visits: 0));

    for (final l in leads) {
      final d = _dateOf(l);
      if (d == null) continue;
      final offset = d.difference(rangeStart).inMilliseconds;
      var idx = (offset / bucketMs).floor();
      if (idx < 0) idx = 0;
      if (idx >= bucketCount) idx = bucketCount - 1;
      buckets[idx].enquiries++;
    }
    for (final v in visits) {
      final d = _dateOf(v);
      if (d == null) continue;
      final offset = d.difference(rangeStart).inMilliseconds;
      var idx = (offset / bucketMs).floor();
      if (idx < 0) idx = 0;
      if (idx >= bucketCount) idx = bucketCount - 1;
      buckets[idx].visits++;
    }
    return buckets;
  }

  Widget _buildBuyerActivityCard(List<_WeekPoint> weekly) {
    final hasAnyActivity = weekly.any((w) => w.enquiries > 0 || w.visits > 0);
    return _tappable(
      onTap: _goPartner,
      child: Container(
        padding: EdgeInsets.all(16.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: _mintBorder, width: 1.2),
          boxShadow: AppDecorations.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Buyer Activity',
                    style: GoogleFonts.poppins(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800,
                        color: _navy)),
                Row(
                  children: [
                    _legendDot(const Color(0xFF16A34A), 'Visits'),
                    SizedBox(width: 10.w),
                    _legendDot(_navy, 'Enquiries'),
                  ],
                ),
              ],
            ),
            SizedBox(height: 16.h),
            if (!hasAnyActivity) ...[
              Padding(
                padding: EdgeInsets.symmetric(vertical: 20.h),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.bar_chart_rounded,
                          size: 32.sp, color: Colors.grey.shade400),
                      SizedBox(height: 6.h),
                      Text('No buyer activity in this period yet.',
                          style: GoogleFonts.poppins(
                              fontSize: 11.sp,
                              color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
            ] else ...[
              SizedBox(
                height: 120.h,
                width: double.infinity,
                child: CustomPaint(
                  painter: _ActivityLineChartPainter(
                    seriesA: weekly.map((w) => w.enquiries.toDouble()).toList(),
                    seriesB: weekly.map((w) => w.visits.toDouble()).toList(),
                    colorA: _navy,
                    colorB: const Color(0xFF16A34A),
                  ),
                ),
              ),
              SizedBox(height: 8.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  weekly.length,
                      (i) => Text('W${i + 1}',
                      style: GoogleFonts.poppins(
                          fontSize: 9.5.sp,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            width: 7.w,
            height: 7.w,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        SizedBox(width: 4.w),
        Text(label,
            style: GoogleFonts.poppins(
                fontSize: 9.5.sp,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildListingFunnelCard({
    required int views,
    required int saves,
    required int enquiries,
    required int activeOffers,
    required bool hasData,
  }) {
    final maxVal = [views, saves, enquiries, activeOffers, 1]
        .reduce((a, b) => a > b ? a : b);
    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _mintBorder, width: 1.2),
        boxShadow: AppDecorations.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Listing Funnel',
              style: GoogleFonts.poppins(
                  fontSize: 14.sp, fontWeight: FontWeight.w800, color: _navy)),
          SizedBox(height: 14.h),
          _funnelRow('Views', views, maxVal, _darkGreen, _goProperties, hasData),
          SizedBox(height: 12.h),
          _funnelRow('Saves', saves, maxVal, const Color(0xFF0284C7),
              _goProperties, hasData),
          SizedBox(height: 12.h),
          _funnelRow('Enquiries', enquiries, maxVal, const Color(0xFFD97706),
              _goPartner, hasData),
          SizedBox(height: 12.h),
          _funnelRow('Offers', activeOffers, maxVal, const Color(0xFF16A34A),
              _goPartner, hasData),
        ],
      ),
    );
  }

  Widget _funnelRow(String label, int value, int maxVal, Color color,
      VoidCallback onTap, bool hasData) {
    final fraction = !hasData || maxVal == 0
        ? 0.0
        : (value / maxVal).clamp(0.03, 1.0);
    return _tappable(
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
            width: 62.w,
            child: Text(label,
                style: GoogleFonts.poppins(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6.r),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 8.h,
                backgroundColor: const Color(0xFFF1F5F9),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ),
          SizedBox(width: 10.w),
          SizedBox(
            width: 30.w,
            child: Text(hasData ? '$value' : '—',
                textAlign: TextAlign.end,
                style: GoogleFonts.poppins(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w800,
                    color: _navy)),
          ),
        ],
      ),
    );
  }

  SellerPropertyBrief? _topPerformingProperty(
      List<SellerPropertyBrief> properties) {
    if (properties.isEmpty) return null;
    SellerPropertyBrief? best;
    num bestScore = -1;
    for (final p in properties) {
      final enquiriesForP = _controller.sellerLeads
          .where((l) => (l['propertyId'] ?? '').toString() == p.id)
          .length;
      final num score = p.views + p.saves + enquiriesForP;
      if (score > bestScore) {
        bestScore = score;
        best = p;
      }
    }
    return best ?? properties.first;
  }

  Widget _buildTopListingCard(SellerPropertyBrief? p, int enquiries) {
    if (p == null) {
      return _tappable(
        onTap: _goProperties,
        child: Container(
          padding: EdgeInsets.all(20.r),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: _mintBorder, width: 1.2),
          ),
          child: Center(
            child: Text('Add a property to see performance insights.',
                style: GoogleFonts.poppins(
                    fontSize: 12.sp, color: AppColors.textSecondary)),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _mintBorder, width: 1.2),
        boxShadow: AppDecorations.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Top Performing Listing',
              style: GoogleFonts.poppins(
                  fontSize: 14.sp, fontWeight: FontWeight.w800, color: _navy)),
          SizedBox(height: 12.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: ImageCase(
                  url: p.imageUrl,
                  width: 78.w,
                  height: 78.w,
                  fit: BoxFit.cover,
                  fallbackIcon: Icons.apartment,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding:
                      EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.5.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                              width: 5.5.w,
                              height: 5.5.w,
                              decoration: const BoxDecoration(
                                  color: Color(0xFF16A34A),
                                  shape: BoxShape.circle)),
                          SizedBox(width: 4.w),
                          Text('Active',
                              style: GoogleFonts.poppins(
                                  fontSize: 9.sp,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF15803D))),
                        ],
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      p.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w800,
                          color: _navy),
                    ),
                    if (p.addressLabel != null) ...[
                      SizedBox(height: 2.h),
                      Row(
                        children: [
                          Icon(Icons.location_on_outlined,
                              size: 12.sp, color: AppColors.textSecondary),
                          SizedBox(width: 2.w),
                          Expanded(
                            child: Text(
                              p.addressLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                  fontSize: 10.sp,
                                  color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              _chip(Icons.remove_red_eye_outlined, '${p.views} Views'),
              _chip(Icons.bookmark_border_rounded, '${p.saves} Saves'),
              _chip(Icons.chat_bubble_outline_rounded, '$enquiries Enquiries'),
            ],
          ),
          SizedBox(height: 14.h),
          SizedBox(
            width: double.infinity,
            height: 42.h,
            child: ElevatedButton(
              onPressed: () =>
                  Get.to(() => SellerPropertyDetailsScreen(property: p)),
              style: ElevatedButton.styleFrom(
                backgroundColor: _darkGreen,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22.r)),
              ),
              child: Text('View Listing',
                  style: GoogleFonts.poppins(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _mintBorder, width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: _darkGreen),
          SizedBox(width: 4.w),
          Text(label,
              style: GoogleFonts.poppins(
                  fontSize: 10.sp, fontWeight: FontWeight.w600, color: _navy)),
        ],
      ),
    );
  }
}

class _WeekPoint {
  int enquiries;
  int visits;
  _WeekPoint({required this.enquiries, required this.visits});
}

class _ActivityLineChartPainter extends CustomPainter {
  final List<double> seriesA;
  final List<double> seriesB;
  final Color colorA;
  final Color colorB;

  _ActivityLineChartPainter({
    required this.seriesA,
    required this.seriesB,
    required this.colorA,
    required this.colorB,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = [...seriesA, ...seriesB, 1.0].reduce((a, b) => a > b ? a : b);

    void drawSeries(List<double> series, Color color) {
      if (series.length < 2) return;
      final path = Path();
      final dx = size.width / (series.length - 1);
      final points = <Offset>[];
      for (int i = 0; i < series.length; i++) {
        final x = dx * i;
        final y = size.height - (series[i] / maxVal) * (size.height - 8) - 4;
        points.add(Offset(x, y));
      }
      path.moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        final prev = points[i - 1];
        final curr = points[i];
        final mid = Offset((prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
        path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
      }
      path.lineTo(points.last.dx, points.last.dy);

      final linePaint = Paint()
        ..color = color
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, linePaint);

      final dotPaint = Paint()..color = color;
      for (final pt in points) {
        canvas.drawCircle(pt, 3.2, dotPaint);
        canvas.drawCircle(
            pt,
            3.2,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5);
      }
    }

    drawSeries(seriesB, colorB);
    drawSeries(seriesA, colorA);
  }

  @override
  bool shouldRepaint(covariant _ActivityLineChartPainter oldDelegate) {
    return oldDelegate.seriesA != seriesA || oldDelegate.seriesB != seriesB;
  }
}