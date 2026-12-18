import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../controllers/seller_controller.dart';
import 'my_partner.dart';

class SellerInsightsScreen extends StatefulWidget {
  const SellerInsightsScreen({super.key, this.onNavigateTab});

  final void Function(int tabIndex)? onNavigateTab;

  @override
  State<SellerInsightsScreen> createState() => _SellerInsightsScreenState();
}

class _SellerInsightsScreenState extends State<SellerInsightsScreen>
    with SingleTickerProviderStateMixin {
  static const _tag = 'sellerInsightsScreen';

  late final SellerController _controller;
  bool _ownsController = false;
  final RxString _period = '30d'.obs;
  late final AnimationController _waveCtrl;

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
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat();

    if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
      _controller = Get.find<SellerController>(tag: 'sellerHome');
    } else if (Get.isRegistered<SellerController>(tag: _tag)) {
      _controller = Get.find<SellerController>(tag: _tag);
    } else {
      _controller = Get.put(SellerController(), tag: _tag);
      _ownsController = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (_controller.properties.isEmpty) {
          _controller.loadSellerHome();
        }
        _controller.loadSellerInsights(period: _period.value);
      }
    });
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    if (_ownsController) {
      Get.delete<SellerController>(tag: _tag);
    }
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

        final totalViews = insights?.propertyViews ?? 0;
        final totalSaves = insights?.savedByBuyers ?? 0;
        final enquiries = insights?.enquiries ?? 0;
        final siteVisits = insights?.siteVisits ?? 0;
        final scheduledVisits = insights?.scheduledVisits ?? 0;
        final completedVisits = insights?.completedVisits ?? 0;
        final activeOffers = insights?.activeOffers ?? 0;

        return Column(
          children: [
            SellerWaveHeader(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 28.h),
                child: _buildHeader(),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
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
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: EdgeInsets.only(bottom: AppLayout.tabShellBottom(context)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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

                        // Floating Water-Wave Circles Overview
                        StaggeredSlideEntrance(
                          index: 0,
                          child: _buildFloatingWaterCirclesCard(
                            views: totalViews,
                            saves: totalSaves,
                            enquiries: enquiries,
                            visits: siteVisits,
                            scheduledVisits: scheduledVisits,
                            completedVisits: completedVisits,
                            offers: activeOffers,
                            hasData: hasInsights,
                          ),
                        ),
                        SizedBox(height: 18.h),

                        // Insights Comparison Chart Graph
                        StaggeredSlideEntrance(
                          index: 1,
                          child: _buildInsightsChartCard(
                            views: totalViews,
                            saves: totalSaves,
                            enquiries: enquiries,
                            visits: siteVisits,
                            scheduledVisits: scheduledVisits,
                            completedVisits: completedVisits,
                            offers: activeOffers,
                            hasData: hasInsights,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
              ),
            ),
          ],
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
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.sp,
                                  ),
                                ),
                              ),
                  ),
                );
              }),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_graph_rounded,
                  size: 14.sp, color: const Color(0xFFA7F3D0)),
              SizedBox(width: 6.w),
              Text(
                'Live property performance & buyer demand',
                style: GoogleFonts.poppins(
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _initialsOf(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'DG';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Widget _buildRangeSelector() {
    final label = _periodOptions[_period.value] ?? 'Last 30 days';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Performance Overview',
          style: GoogleFonts.poppins(
            fontSize: 15.sp,
            fontWeight: FontWeight.w800,
            color: _navy,
          ),
        ),
        InkWell(
          onTap: _openRangePicker,
          borderRadius: BorderRadius.circular(20.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(color: _mintBorder, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today_outlined,
                    size: 13.sp, color: _darkGreen),
                SizedBox(width: 6.w),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: _navy,
                  ),
                ),
                SizedBox(width: 3.w),
                Icon(Icons.keyboard_arrow_down_rounded,
                    size: 16.sp, color: _darkGreen),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _openRangePicker() {
    Get.bottomSheet(
      Container(
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 26.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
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
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
            ),
            SizedBox(height: 14.h),
            Text(
              'Select Period',
              style: GoogleFonts.poppins(
                fontSize: 16.sp,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            SizedBox(height: 10.h),
            ..._periodOptions.entries.map((entry) {
              final isSelected = _period.value == entry.key;
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                decoration: BoxDecoration(
                  color: isSelected ? _mintBg : Colors.white,
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(
                    color: isSelected ? _darkGreen : _mintBorder,
                  ),
                ),
                child: ListTile(
                  title: Text(
                    entry.value,
                    style: GoogleFonts.poppins(
                      fontSize: 13.sp,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: _navy,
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
              width: double.infinity, height: 180.h, borderRadius: 20.r),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // FLOATING WATER-WAVE CIRCLES CARD
  // ---------------------------------------------------------------------------
  Widget _buildFloatingWaterCirclesCard({
    required int views,
    required int saves,
    required int enquiries,
    required int visits,
    required int scheduledVisits,
    required int completedVisits,
    required int offers,
    required bool hasData,
  }) {
    final maxVal = math.max(
      1,
      [views, saves, enquiries, visits, offers].reduce(math.max),
    );
    final circles = [
      (
        label: 'Views',
        sub: null as String?,
        count: views,
        color: const Color(0xFF16A34A),
        secondary: const Color(0xFF4ADE80),
        phase: 0.0,
        floatAmp: 5.0,
        onTap: _goProperties,
      ),
      (
        label: 'Saves',
        sub: null as String?,
        count: saves,
        color: const Color(0xFF0284C7),
        secondary: const Color(0xFF38BDF8),
        phase: 0.22,
        floatAmp: 6.5,
        onTap: _goProperties,
      ),
      (
        label: 'Enquiries',
        sub: null as String?,
        count: enquiries,
        color: const Color(0xFFD97706),
        secondary: const Color(0xFFFBBF24),
        phase: 0.45,
        floatAmp: 5.5,
        onTap: _goPartner,
      ),
      (
        label: 'Visits',
        sub: hasData ? '$scheduledVisits sched • $completedVisits done' : null,
        count: visits,
        color: const Color(0xFF7C3AED),
        secondary: const Color(0xFFA78BFA),
        phase: 0.68,
        floatAmp: 6.0,
        onTap: _goPartner,
      ),
      (
        label: 'Offers',
        sub: null as String?,
        count: offers,
        color: const Color(0xFF0A5C4A),
        secondary: const Color(0xFF14A383),
        phase: 0.88,
        floatAmp: 5.0,
        onTap: _goPartner,
      ),
    ];

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: _mintBorder, width: 1.2),
        boxShadow: AppDecorations.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Live Engagement Waves',
                style: GoogleFonts.poppins(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: _mintBg,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: _mintBorder),
                ),
                child: Text(
                  'LIVE PULSE',
                  style: GoogleFonts.poppins(
                    fontSize: 8.5.sp,
                    fontWeight: FontWeight.w700,
                    color: _darkGreen,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          AnimatedBuilder(
            animation: _waveCtrl,
            builder: (context, _) {
              final t = _waveCtrl.value;
              return Wrap(
                spacing: 12.w,
                runSpacing: 14.h,
                alignment: WrapAlignment.spaceEvenly,
                children: circles.map((item) {
                  final dy =
                      math.sin((t + item.phase) * math.pi * 2) * item.floatAmp;
                  final fill = hasData
                      ? (item.count == 0
                          ? 0.18
                          : (0.28 + (item.count / maxVal) * 0.58)
                              .clamp(0.28, 0.88))
                      : 0.16;

                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: GestureDetector(
                      onTap: item.onTap,
                      child: SizedBox(
                        width: 92.w,
                        child: Column(
                          children: [
                            Container(
                              width: 74.w,
                              height: 74.w,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: item.color.withValues(alpha: 0.06),
                                border: Border.all(
                                  color: item.color.withValues(alpha: 0.35),
                                  width: 1.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: item.color.withValues(alpha: 0.16),
                                    blurRadius: 14,
                                    spreadRadius: -2,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    CustomPaint(
                                      size: Size(74.w, 74.w),
                                      painter: _WaterWaveCirclePainter(
                                        progress: t,
                                        phaseOffset: item.phase,
                                        fillFraction: fill,
                                        primaryColor: item.color,
                                        secondaryColor: item.secondary,
                                      ),
                                    ),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 7.w,
                                        vertical: 2.h,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.white.withValues(alpha: 0.86),
                                        borderRadius: BorderRadius.circular(10.r),
                                      ),
                                      child: Text(
                                        hasData ? '${item.count}' : '—',
                                        style: GoogleFonts.poppins(
                                          fontSize: 15.sp,
                                          fontWeight: FontWeight.w800,
                                          color: _navy,
                                          height: 1.1,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 6.h),
                            Text(
                              item.label,
                              style: GoogleFonts.poppins(
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w700,
                                color: _navy,
                              ),
                            ),
                            if (item.sub != null) ...[
                              SizedBox(height: 1.h),
                              Text(
                                item.sub!,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 8.5.sp,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // INSIGHTS BAR CHART GRAPH
  // ---------------------------------------------------------------------------
  Widget _buildInsightsChartCard({
    required int views,
    required int saves,
    required int enquiries,
    required int visits,
    required int scheduledVisits,
    required int completedVisits,
    required int offers,
    required bool hasData,
  }) {
    final bars = [
      (label: 'Views', value: views, color: const Color(0xFF16A34A)),
      (label: 'Saves', value: saves, color: const Color(0xFF0284C7)),
      (label: 'Enquiries', value: enquiries, color: const Color(0xFFD97706)),
      (label: 'Visits', value: visits, color: const Color(0xFF7C3AED)),
      (label: 'Offers', value: offers, color: const Color(0xFF0A5C4A)),
    ];

    final maxVal = math.max(
      1,
      bars.map((b) => b.value).reduce(math.max),
    );

    return Container(
      padding: EdgeInsets.all(16.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: _mintBorder, width: 1.2),
        boxShadow: AppDecorations.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Insights Chart',
                style: GoogleFonts.poppins(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: _mintBg,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: _mintBorder),
                ),
                child: Text(
                  hasData
                      ? '$scheduledVisits sched • $completedVisits done'
                      : 'Unavailable',
                  style: GoogleFonts.poppins(
                    fontSize: 9.5.sp,
                    fontWeight: FontWeight.w600,
                    color: _darkGreen,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 18.h),
          SizedBox(
            height: 158.h,
            child: Stack(
              children: [
                // Subtle horizontal grid lines
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(
                    4,
                    (_) => Container(
                      height: 1,
                      color: const Color(0xFFEAF2EE),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: bars.map((b) {
                    final ratio = hasData && b.value > 0
                        ? (b.value / maxVal).clamp(0.08, 1.0)
                        : 0.04;
                    final barHeight = 104.h * ratio;

                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            hasData ? '${b.value}' : '—',
                            style: GoogleFonts.poppins(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w800,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: 5.h),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 550),
                            curve: Curves.easeOutCubic,
                            width: 26.w,
                            height: barHeight,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  b.color,
                                  b.color.withValues(alpha: 0.58),
                                ],
                              ),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(10.r),
                                bottom: Radius.circular(4.r),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: b.color.withValues(alpha: 0.22),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            b.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WaterWaveCirclePainter extends CustomPainter {
  final double progress;
  final double phaseOffset;
  final double fillFraction;
  final Color primaryColor;
  final Color secondaryColor;

  _WaterWaveCirclePainter({
    required this.progress,
    required this.phaseOffset,
    required this.fillFraction,
    required this.primaryColor,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final baseY = h * (1.0 - fillFraction);
    final phase1 = (progress + phaseOffset) * math.pi * 2;
    final phase2 = (-progress + phaseOffset * 1.5) * math.pi * 2;

    // Back wave
    final backPath = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += 2) {
      final y = baseY - 2 + math.sin((x / w) * math.pi * 2 + phase2) * 3.5;
      backPath.lineTo(x, y);
    }
    backPath
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      backPath,
      Paint()..color = secondaryColor.withValues(alpha: 0.34),
    );

    // Front wave
    final frontPath = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += 2) {
      final y = baseY + math.sin((x / w) * math.pi * 2 + phase1) * 4.2;
      frontPath.lineTo(x, y);
    }
    frontPath
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      frontPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            primaryColor.withValues(alpha: 0.72),
            primaryColor.withValues(alpha: 0.92),
          ],
        ).createShader(Rect.fromLTWH(0, baseY, w, h - baseY)),
    );

    // Subtle rising floating bubbles inside the water
    final bubblePaint = Paint()..color = Colors.white.withValues(alpha: 0.42);
    for (int i = 0; i < 3; i++) {
      final bt = (progress + phaseOffset + i * 0.33) % 1.0;
      final bx = w * (0.25 + i * 0.25) + math.sin(bt * math.pi * 2) * 3;
      final by = h - bt * (h - baseY).clamp(8.0, h);
      if (by > baseY + 3) {
        canvas.drawCircle(Offset(bx, by), 1.8 + (i % 2), bubblePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WaterWaveCirclePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.fillFraction != fillFraction ||
      oldDelegate.primaryColor != primaryColor;
}
