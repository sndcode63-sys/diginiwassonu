import 'dart:io';

import 'package:diginiwas/features/seller/presentation/seller_insights.dart';
import 'package:diginiwas/features/seller/presentation/seller_view_listing.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/routes/app_transitions.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_pill_search_bar.dart';
import '../../../core/widgets/app_toast.dart';
import '../controllers/seller_controller.dart';
import '../models/seller_home_feed_model.dart';
import 'seller_boost_property_screen.dart';

class MyPropertiesScreen extends StatefulWidget {
  const MyPropertiesScreen({super.key, this.tabRequest, this.onNavigateTab});

  final ValueListenable<String?>? tabRequest;
  final void Function(int index)? onNavigateTab;

  @override
  State<MyPropertiesScreen> createState() => _MyPropertiesScreenState();
}

class _MyPropertiesScreenState extends State<MyPropertiesScreen> with WidgetsBindingObserver {
  static const _tag = 'myPropertiesScreen';
  static const String _listingWhatsAppNumber = '919785322270';

  late final SellerController _controller;
  final TextEditingController _searchController = TextEditingController();
  final RxString _searchQuery = ''.obs;
  final RxString _selectedTabKey = 'all'.obs;
  final Rx _localDraft = Rx(null);

  static const Color _navy = Color(0xFF0C233B);
  static const Color _mintBorder = Color(0xFFD5EEE2);
  static const Color _mintBg = Color(0xFFF4FAF7);
  static const Color _darkGreen = Color(0xFF065F46);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = Get.isRegistered<SellerController>(tag: 'sellerHome')
        ? Get.find<SellerController>(tag: 'sellerHome')
        : (Get.isRegistered<SellerController>(tag: _tag)
            ? Get.find<SellerController>(tag: _tag)
            : Get.put(SellerController(), tag: 'sellerHome'));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (_controller.properties.isEmpty) {
          _controller.loadSellerHome();
        }
        _controller.loadPropertyPromotionPlans();
      }
    });
    _searchController
        .addListener(() => _searchQuery.value = _searchController.text.trim());
    widget.tabRequest?.addListener(_onTabRequest);
    _onTabRequest();
    _loadLocalDraft();
  }

  @override
  void didUpdateWidget(covariant MyPropertiesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabRequest != widget.tabRequest) {
      oldWidget.tabRequest?.removeListener(_onTabRequest);
      widget.tabRequest?.addListener(_onTabRequest);
      _onTabRequest();
    }
    _loadLocalDraft();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadLocalDraft();
      _controller.loadSellerHome(silent: true);
    }
  }

  Future<void> _loadLocalDraft() async {
    try {
      final draft = await StorageService.instance.getPropertyDraft();
      _localDraft.value = draft;
      _controller.localDraft.value = draft;
    } catch (_) {}
  }

  void _onTabRequest() {
    final key = widget.tabRequest?.value;
    if (key == null) return;
    _selectedTabKey.value = key;
    if (_searchController.text.isNotEmpty) _searchController.clear();
    _loadLocalDraft();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.tabRequest?.removeListener(_onTabRequest);
    _searchController.dispose();
    if (!Get.isRegistered<SellerController>(tag: 'sellerHome')) {
      Get.delete<SellerController>(tag: _tag);
    }
    super.dispose();
  }

  String _bucketOf(SellerPropertyBrief p) {
    final status = p.rawStatus.toLowerCase().trim();
    if (status.contains('draft')) {
      return 'draft';
    }
    if (status == 'submitted' ||
        status == 'pending' ||
        status.contains('review') ||
        status.contains('verification') ||
        status.contains('progress') ||
        status.contains('assign')) {
      return 'review';
    }
    switch (p.stage) {
      case SellerPropertyStage.live:
        return 'live';
      case SellerPropertyStage.partnerReview:
      case SellerPropertyStage.verified:
      case SellerPropertyStage.submitted:
        return 'review';
    }
  }

  List<SellerPropertyBrief> _filtered(List<SellerPropertyBrief> all) {
    var list = all;
    final tab = _selectedTabKey.value;
    if (tab != 'all') {
      list = list.where((p) => _bucketOf(p) == tab).toList();
    }
    final q = _searchQuery.value.toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((p) =>
      p.title.toLowerCase().contains(q) ||
          (p.addressLabel ?? '').toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      body: Obx(() {
        final isFirstLoad =
            _controller.isHomeLoading.value && _controller.properties.isEmpty;
        final all = _controller.properties;
        final localDraftMap = (_localDraft.value ?? _controller.localDraft.value) as Map?;
        final hasLocalDraft = localDraftMap != null;
        final localDraftCount = hasLocalDraft ? 1 : 0;
        final backendDraftCount = all.where((p) => _bucketOf(p) == 'draft').length;
        final draftCount = localDraftCount + backendDraftCount;
        final reviewCount = all.where((p) => _bucketOf(p) == 'review').length;
        final liveCount = all.where((p) => _bucketOf(p) == 'live').length;
        final totalCount = all.length + localDraftCount;
        final visible = _filtered(all);

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await Future.wait([
              _controller.loadSellerHome(silent: true),
              _loadLocalDraft(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
            padding: EdgeInsets.only(bottom: AppLayout.tabShellBottom(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Larger Curved Emerald Wave Header with "My Properties" inside
                SellerWaveHeader(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 44.h),
                    child: _buildHeader(),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_controller.homeError.value.isNotEmpty) ...[
                        _buildErrorBanner(_controller.homeError.value),
                        SizedBox(height: 12.h),
                      ],
                      AppPillSearchBar(
                        controller: _searchController,
                        hintText: 'Search my properties...',
                        onChanged: (val) => setState(() {}),
                        onClear: () => setState(() => _searchController.clear()),
                      ),
                      SizedBox(height: 12.h),
                      Row(
                        children: [
                          Container(
                            height: 44.h,
                            width: 44.w,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14.r),
                              border: Border.all(color: _mintBorder, width: 1.2),
                            ),
                            child: IconButton(
                              icon: Icon(Icons.tune_rounded,
                                  size: 19.sp, color: _navy),
                              tooltip: 'Filter & Insights',
                              onPressed: () {
                                if (widget.onNavigateTab != null) {
                                  widget.onNavigateTab!(3);
                                } else {
                                  Get.to(() => const SellerInsightsScreen());
                                }
                              },
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: SizedBox(
                              height: 44.h,
                              child: ElevatedButton.icon(
                                onPressed: _showAddPropertySheet,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _darkGreen,
                                  elevation: 1,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(22.r)),
                                ),
                                icon: Icon(Icons.add_rounded,
                                    color: Colors.white, size: 19.sp),
                                label: Text(
                                  'Add Property',
                                  style: GoogleFonts.poppins(
                                      fontSize: 12.5.sp,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 14.h),
                      SizedBox(
                        height: 34.h,
                        child: Builder(builder: (context) {
                          final tabs = [
                            MapEntry('all', 'All $totalCount'),
                            MapEntry('live', 'Live $liveCount'),
                            MapEntry('review', 'In Review $reviewCount'),
                            MapEntry('draft', 'Draft $draftCount'),
                          ];
                          return ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const ClampingScrollPhysics(),
                            itemCount: tabs.length,
                            separatorBuilder: (_, __) => SizedBox(width: 8.w),
                            itemBuilder: (context, index) {
                              final entry = tabs[index];
                              final isSelected =
                                  _selectedTabKey.value == entry.key;
                              return GestureDetector(
                                onTap: () {
                                  _selectedTabKey.value = entry.key;
                                  if (entry.key == 'draft' || entry.key == 'all') {
                                    _loadLocalDraft();
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  padding:
                                  EdgeInsets.symmetric(horizontal: 14.w),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color:
                                    isSelected ? _darkGreen : Colors.white,
                                    borderRadius: BorderRadius.circular(18.r),
                                    border: isSelected
                                        ? null
                                        : Border.all(
                                        color: _mintBorder, width: 1.1),
                                  ),
                                  child: Text(
                                    entry.value,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.sp,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? Colors.white
                                          : _navy,
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        }),
                      ),
                      SizedBox(height: 14.h),
                      if (_selectedTabKey.value == 'all' ||
                          _selectedTabKey.value == 'draft')
                        _buildLocalDraftBanner(),
                      if (isFirstLoad) ...[
                        _buildSkeletonCard(),
                        SizedBox(height: 14.h),
                        _buildSkeletonCard(),
                      ] else if (visible.isEmpty) ...[
                        if (!(_selectedTabKey.value == 'draft' && hasLocalDraft))
                          _buildEmptyState(all.isEmpty),
                      ] else ...[
                        for (int i = 0; i < visible.length; i++) ...[
                          StaggeredSlideEntrance(
                            index: i,
                            child: _buildPropertyCard(visible[i]),
                          ),
                          if (i != visible.length - 1) SizedBox(height: 14.h),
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

  // Curved Emerald Header with Back Button, "My Properties" Title & Subtitle, and AG Avatar
  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            InkWell(
              onTap: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else if (widget.onNavigateTab != null) {
                  widget.onNavigateTab!(0);
                }
              },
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
              'My Properties',
              style: GoogleFonts.poppins(
                fontSize: 19.sp,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.2,
              ),
            ),
            GestureDetector(
              onTap: () {
                if (widget.onNavigateTab != null) {
                  widget.onNavigateTab!(4);
                }
              },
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
        Center(
          child: Text(
            'Track & manage all your property listings',
            style: GoogleFonts.poppins(
              fontSize: 11.sp,
              fontWeight: FontWeight.w500,
              color: const Color(0xFFD1FAE5),
            ),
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

  Widget _buildPropertyCard(SellerPropertyBrief p) {
    switch (_bucketOf(p)) {
      case 'live':
        return _buildLiveCard(p);
      case 'review':
        return _buildPartnerReviewCard(p);
      default:
        return _buildDraftCard(p);
    }
  }

  void _openSellerPropertyDetails(SellerPropertyBrief p, {String? heroTag}) {
    Get.toNamed(
      AppRoutes.propertyDetails,
      arguments: {
        'viewOnly': true,
        'isSellerView': true,
        'role': 'seller',
        if (heroTag != null && heroTag.isNotEmpty) 'heroTag': heroTag,
        if (p.raw != null && p.raw!.isNotEmpty) 'property': p.raw,
        'propertyId': p.mongoId,
      },
    );
  }

  Widget _buildLiveCard(SellerPropertyBrief p) {
    final heroTag = p.mongoId.isNotEmpty ? 'prop_seller_${p.mongoId}' : null;
    return GestureDetector(
      onTap: () => _openSellerPropertyDetails(p, heroTag: heroTag),
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: const Color(0xFFE5EFEA), width: 1.0),
          boxShadow: AppDecorations.cardShadow,
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.w,
                      height: 6.w,
                      decoration: const BoxDecoration(
                          color: Color(0xFF16A34A), shape: BoxShape.circle),
                    ),
                    SizedBox(width: 5.w),
                    Text(
                      p.rawStatus.isNotEmpty && p.rawStatus.toLowerCase().contains('live')
                          ? p.rawStatus
                          : 'Live',
                      style: GoogleFonts.poppins(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF15803D)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.more_horiz_rounded,
                  color: AppColors.textSecondary, size: 20.sp),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14.r),
                child: heroTag != null
                    ? Hero(
                        tag: heroTag,
                        flightShuttleBuilder:
                            AppPageTransitions.propertyHeroFlightShuttle,
                        child: ImageCase(
                          url: p.imageUrl,
                          width: 96.w,
                          height: 96.w,
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.apartment_rounded,
                        ),
                      )
                    : ImageCase(
                        url: p.imageUrl,
                        width: 96.w,
                        height: 96.w,
                        fit: BoxFit.cover,
                        fallbackIcon: Icons.apartment_rounded,
                      ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      formatPrice(p.price),
                      style: GoogleFonts.poppins(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800,
                        color: _darkGreen,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      _specsLine(p),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 10.5.sp,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (p.addressLabel != null &&
                        p.addressLabel!.isNotEmpty) ...[
                      SizedBox(height: 3.h),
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
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    SizedBox(height: 4.h),
                    Row(
                      children: [
                        Icon(
                          (p.partnerName?.isNotEmpty == true || p.partnerId?.isNotEmpty == true)
                              ? Icons.handshake_rounded
                              : Icons.person_search_rounded,
                          size: 12.sp,
                          color: (p.partnerName?.isNotEmpty == true || p.partnerId?.isNotEmpty == true)
                              ? const Color(0xFF1B5E20)
                              : const Color(0xFF64748B),
                        ),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            (p.partnerName?.isNotEmpty == true && p.partnerName != 'DigiNiwas Partner')
                                ? 'Partner: ${p.partnerName}'
                                : (p.partnerId?.isNotEmpty == true
                                    ? 'Partner: DigiNiwas Partner'
                                    : 'Partner: Not assigned yet'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w600,
                              color: (p.partnerName?.isNotEmpty == true || p.partnerId?.isNotEmpty == true)
                                  ? const Color(0xFF1B5E20)
                                  : const Color(0xFF64748B),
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
          SizedBox(height: 12.h),
          Builder(builder: (context) {
            final isLiveProperty = p.stage == SellerPropertyStage.live &&
                !p.rawStatus.toLowerCase().contains('draft') &&
                !p.rawStatus.toLowerCase().contains('review') &&
                !p.rawStatus.toLowerCase().contains('pending') &&
                !p.rawStatus.toLowerCase().contains('submitted');
            return Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _openSellerPropertyDetails(p),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9),
                      elevation: 0,
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18.r)),
                    ),
                    child: Text('View Listing',
                        style: GoogleFonts.poppins(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: _navy)),
                  ),
                ),
                if (isLiveProperty) ...[
                  SizedBox(width: 10.w),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () => Get.to(
                        () => SellerBoostPropertyScreen(initialProperty: p),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _darkGreen,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18.r)),
                      ),
                      child: Text('Ask Partner to Promote',
                          style: GoogleFonts.poppins(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                    ),
                  ),
                ],
              ],
            );
          }),
        ],
      ),
      ),
    );
  }

  Widget _buildDraftCard(SellerPropertyBrief p) {
    final completion = _calculateCompletionPercentage(p);
    final progressValue = completion / 100.0;

    return GestureDetector(
      onTap: () => _openSellerPropertyDetails(p),
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: const Color(0xFFE5EFEA), width: 1.0),
          boxShadow: AppDecorations.cardShadow,
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.w,
                      height: 6.w,
                      decoration: const BoxDecoration(
                          color: Color(0xFF0284C7), shape: BoxShape.circle),
                    ),
                    SizedBox(width: 5.w),
                    Text(
                      'Draft',
                      style: GoogleFonts.poppins(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0369A1)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.more_horiz_rounded,
                  color: AppColors.textSecondary, size: 20.sp),
            ],
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: (p.imageUrl != null && p.imageUrl!.isNotEmpty)
                    ? ImageCase(
                    url: p.imageUrl,
                    width: 72.w,
                    height: 64.h,
                    fit: BoxFit.cover,
                    fallbackIcon: Icons.image_outlined)
                    : Container(
                  width: 72.w,
                  height: 64.h,
                  color: const Color(0xFFE5E7EB),
                  child: Icon(Icons.image_outlined,
                      size: 24.sp, color: Colors.grey.shade600),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title.isNotEmpty ? p.title : 'Draft Listing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w800,
                          color: _navy),
                    ),
                    SizedBox(height: 6.h),
                    Row(
                      children: [
                        SizedBox(
                          width: 72.w,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4.r),
                            child: LinearProgressIndicator(
                              value: progressValue,
                              minHeight: 5,
                              backgroundColor: const Color(0xFFE5E7EB),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  _darkGreen),
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          '$completion% complete',
                          style: GoogleFonts.poppins(
                              fontSize: 9.5.sp,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                    SizedBox(height: 6.h),
                    GestureDetector(
                      onTap: () async {
                        await Get.toNamed(AppRoutes.addProperty);
                        _loadLocalDraft();
                        _controller.loadSellerHome(silent: true);
                      },
                      child: Text(
                        'Continue Listing >',
                        style: GoogleFonts.poppins(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: _darkGreen),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 6.w),
              Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: _darkGreen,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: IconButton(
                  icon: Icon(Icons.add, color: Colors.white, size: 18.sp),
                  padding: EdgeInsets.zero,
                  onPressed: () async {
                    await Get.toNamed(AppRoutes.addProperty);
                    _loadLocalDraft();
                    _controller.loadSellerHome(silent: true);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildPartnerReviewCard(SellerPropertyBrief p) {
    final isVerifiedStage = p.stage == SellerPropertyStage.verified;
    final hasPartner =
        (p.partnerName != null && p.partnerName!.trim().isNotEmpty) ||
            (p.partnerId != null && p.partnerId!.trim().isNotEmpty);
    final partnerName = hasPartner
        ? (p.partnerName?.trim().isNotEmpty == true
        ? p.partnerName!.trim()
        : 'DigiNiwas Partner')
        : 'Not assigned yet';

    return GestureDetector(
      onTap: () => _openSellerPropertyDetails(p),
      child: Container(
        padding: EdgeInsets.all(14.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: const Color(0xFFE5EFEA), width: 1.0),
          boxShadow: AppDecorations.cardShadow,
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: ImageCase(
                  url: p.imageUrl,
                  width: 82.w,
                  height: 78.h,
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
                      EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8.r)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5.5.w,
                            height: 5.5.w,
                            decoration: const BoxDecoration(
                              color: Color(0xFFD97706),
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            p.rawStatus.trim().isNotEmpty
                                ? (p.rawStatus.trim().toLowerCase() == 'submitted'
                                    ? 'In Review'
                                    : p.rawStatus.trim())
                                : (isVerifiedStage ? 'Verified' : 'In Review'),
                            style: GoogleFonts.poppins(
                                fontSize: 9.5.sp,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFB45309)),
                          ),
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
                    SizedBox(height: 2.h),
                    Text(
                      formatPrice(p.price),
                      style: GoogleFonts.poppins(
                          fontSize: 13.5.sp,
                          fontWeight: FontWeight.w800,
                          color: _darkGreen),
                    ),
                    Text(
                      'Partner: $partnerName',
                      style: GoogleFonts.poppins(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _showProgressSheet(p),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF1F5F9),
                    elevation: 0,
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18.r)),
                  ),
                  child: Text('View Progress',
                      style: GoogleFonts.poppins(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: _navy)),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: OutlinedButton(
                  onPressed: (hasPartner &&
                      p.partnerPhone != null &&
                      p.partnerPhone!.isNotEmpty)
                      ? () => _callPartner(p.partnerPhone)
                      : null,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                        color: (hasPartner &&
                            p.partnerPhone != null &&
                            p.partnerPhone!.isNotEmpty)
                            ? _darkGreen
                            : Colors.grey.shade400,
                        width: 1.2),
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18.r)),
                  ),
                  child: Text(
                    hasPartner ? 'Contact Partner' : 'Not assigned yet',
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                      color: (hasPartner &&
                          p.partnerPhone != null &&
                          p.partnerPhone!.isNotEmpty)
                          ? _darkGreen
                          : Colors.grey,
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

  String _specsLine(SellerPropertyBrief p) {
    final parts = <String>[];
    if (p.bhkLabel != null) parts.add(p.bhkLabel!);
    if (p.area != null) parts.add(p.area!);
    if (parts.isEmpty && p.category != null) parts.add(p.category!);
    return parts.isEmpty ? 'Details pending' : parts.join(' • ');
  }

  int _calculateCompletionPercentage(SellerPropertyBrief p) {
    int score = 0;
    const int total = 7;

    if (p.title.isNotEmpty && !p.title.toLowerCase().contains('untitled')) {
      score++;
    }
    if (p.price != null && p.price! > 0) {
      score++;
    }
    if ((p.locality != null && p.locality!.isNotEmpty) ||
        (p.city != null && p.city!.isNotEmpty)) {
      score++;
    }
    if (p.area != null && p.area!.isNotEmpty) {
      score++;
    }
    if (p.bedrooms != null && p.bedrooms!.isNotEmpty) {
      score++;
    }
    if (p.imageUrl != null && p.imageUrl!.isNotEmpty) {
      score++;
    }
    if (!p.documentsPending) {
      score++;
    }

    final percent = ((score / total) * 100).round();
    return percent.clamp(20, 100);
  }

  Widget _buildLocalDraftBanner() {
    final draft = (_localDraft.value ?? _controller.localDraft.value) as Map?;
    if (draft == null) return const SizedBox.shrink();

    final title = (draft['title'] ?? '').toString();
    final displayTitle = title.isNotEmpty ? title : 'Draft Listing In Progress';
    final step = (draft['currentStep'] as num?)?.toInt() ?? 0;
    final percent = (((step + 1) / 7) * 100).round().clamp(15, 95);

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: _mintBorder, width: 1.2),
        boxShadow: AppDecorations.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 48.w,
            height: 48.w,
            decoration: BoxDecoration(
              color: const Color(0xFFD5EEE2),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Icon(Icons.edit_note_rounded, color: _darkGreen, size: 26.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w800,
                      color: _navy),
                ),
                SizedBox(height: 5.h),
                Row(
                  children: [
                    SizedBox(
                      width: 72.w,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4.r),
                        child: LinearProgressIndicator(
                          value: percent / 100.0,
                          minHeight: 5,
                          backgroundColor: const Color(0xFFE5E7EB),
                          valueColor:
                          const AlwaysStoppedAnimation<Color>(_darkGreen),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '$percent% complete',
                      style: GoogleFonts.poppins(
                          fontSize: 9.5.sp,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                SizedBox(height: 5.h),
                GestureDetector(
                  onTap: () async {
                    await Get.toNamed(AppRoutes.addProperty);
                    _loadLocalDraft();
                    _controller.loadSellerHome(silent: true);
                  },
                  child: Text(
                    'Continue Listing >',
                    style: GoogleFonts.poppins(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: _darkGreen),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline_rounded,
                color: Colors.grey.shade500, size: 20.sp),
            tooltip: 'Discard draft',
            onPressed: () async {
              final confirm = await Get.dialog<bool>(
                AlertDialog(
                  title: const Text('Discard Draft?'),
                  content: const Text(
                      'Are you sure you want to discard this property draft? All unsaved progress will be lost.'),
                  actions: [
                    TextButton(
                      onPressed: () => Get.back(result: false),
                      child: const Text('Keep Draft'),
                    ),
                    TextButton(
                      onPressed: () => Get.back(result: true),
                      child: const Text('Discard',
                          style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await StorageService.instance.clearPropertyDraft();
                _localDraft.value = null;
                _controller.localDraft.value = null;
                AppToast.showInfo('Draft discarded.');
              }
            },
          ),
          SizedBox(width: 4.w),
          Container(
            width: 34.w,
            height: 34.w,
            decoration: BoxDecoration(
              color: _darkGreen,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: IconButton(
              icon: Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18.sp),
              padding: EdgeInsets.zero,
              onPressed: () async {
                await Get.toNamed(AppRoutes.addProperty);
                _loadLocalDraft();
                _controller.loadSellerHome(silent: true);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      padding: EdgeInsets.all(12.r),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.red.shade100),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 18.sp),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(message,
                style: GoogleFonts.poppins(
                    fontSize: 11.5.sp, color: Colors.red.shade700)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool noPropertiesAtAll) {
    final isDraftTab = _selectedTabKey.value == 'draft';
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 38.h, horizontal: 20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _mintBorder, width: 1.2),
      ),
      child: Column(
        children: [
          Icon(
            isDraftTab ? Icons.edit_note_rounded : Icons.apartment_rounded,
            size: 38.sp,
            color: Colors.grey.shade400,
          ),
          SizedBox(height: 10.h),
          Text(
            isDraftTab
                ? 'No draft properties'
                : (noPropertiesAtAll ? 'No properties yet' : 'No properties in this filter'),
            style: GoogleFonts.poppins(
                fontSize: 13.sp, fontWeight: FontWeight.w700, color: _navy),
          ),
          SizedBox(height: 4.h),
          Text(
            isDraftTab
                ? 'You do not have any draft properties saved.'
                : (noPropertiesAtAll
                    ? 'Tap "Add Property" to list your first property.'
                    : 'Try a different tab or clear your search.'),
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
                fontSize: 11.sp, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonCard() {
    return Container(
      height: 170.h,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _mintBorder, width: 1.2),
      ),
      child: Center(
        child: SizedBox(
          width: 22.w,
          height: 22.w,
          child: CircularProgressIndicator(
              strokeWidth: 2, color: _darkGreen.withValues(alpha: 0.5)),
        ),
      ),
    );
  }

  void _showAddPropertySheet() {
    Get.bottomSheet(
      Container(
        constraints: BoxConstraints(maxHeight: Get.height * 0.92),
        decoration: BoxDecoration(
          color: _mintBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26.r)),
          border: Border.all(color: _mintBorder, width: 1.2),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 18.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38.w,
                    height: 4.h,
                    margin: EdgeInsets.only(bottom: 14.h),
                    decoration: BoxDecoration(
                      color: _mintBorder,
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                ),
                Text(
                  'Send your details on WhatsApp',
                  style: GoogleFonts.poppins(
                    fontSize: 19.sp,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Just share your property details, photos and location on WhatsApp. DigiNiwas will help you create your listing quickly.',
                  style: GoogleFonts.poppins(
                    fontSize: 11.sp,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                SizedBox(height: 16.h),
                SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Get.back();
                      await _openListingWhatsApp();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _darkGreen,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r)),
                    ),
                    icon: Icon(Icons.chat_rounded,
                        color: Colors.white, size: 20.sp),
                    label: Text(
                      'Continue on WhatsApp',
                      style: GoogleFonts.poppins(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    ),
                  ),
                ),
                SizedBox(height: 10.h),
                SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Get.back();
                      await Get.toNamed(AppRoutes.addProperty);
                      _loadLocalDraft();
                      _controller.loadSellerHome(silent: true);
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: _mintBorder, width: 1.2),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r)),
                    ),
                    icon: Icon(Icons.edit_outlined,
                        color: _darkGreen, size: 20.sp),
                    label: Text(
                      'Add Manually Instead',
                      style: GoogleFonts.poppins(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: _navy),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
    );
  }

  Future<void> _openListingWhatsApp() async {
    final message = Uri.encodeComponent(
      'Hi DigiNiwas, I want to list my property. Here are my details:\n\n'
          'Property type:\nLocation:\nPrice:\nBHK / Area:\n\n(Photos attached)',
    );
    final uri =
    Uri.parse('https://wa.me/$_listingWhatsAppNumber?text=$message');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) AppToast.error(context, 'Could not open WhatsApp.');
    } catch (_) {
      if (mounted) AppToast.error(context, 'Could not open WhatsApp.');
    }
  }

  void _showProgressSheet(SellerPropertyBrief p) {
    Get.bottomSheet(
      Container(
        padding: EdgeInsets.all(20.r),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          border: Border.all(color: _mintBorder, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.title,
                style: GoogleFonts.poppins(
                    fontSize: 15.sp, fontWeight: FontWeight.w800)),
            SizedBox(height: 6.h),
            Text(stageLabel(p.stage),
                style: GoogleFonts.poppins(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: _darkGreen)),
            SizedBox(height: 10.h),
            Text(p.statusNote,
                style: GoogleFonts.poppins(
                    fontSize: 12.sp,
                    color: AppColors.textSecondary,
                    height: 1.4)),
            SizedBox(height: 16.h),
          ],
        ),
      ),
    );
  }

  Future<void> _askPartnerToPromote(SellerPropertyBrief p) async {
    final isLiveProperty = p.stage == SellerPropertyStage.live &&
        !p.rawStatus.toLowerCase().contains('draft') &&
        !p.rawStatus.toLowerCase().contains('review') &&
        !p.rawStatus.toLowerCase().contains('pending') &&
        !p.rawStatus.toLowerCase().contains('submitted');
    if (!isLiveProperty) {
      AppToast.showInfo('Promotion is only available for live properties.');
      return;
    }

    if (_controller.propertyPromotionPlans.isEmpty) {
      await _controller.loadPropertyPromotionPlans();
    }

    final initialPlans = _controller.propertyPromotionPlans;
    String selectedType = initialPlans.isNotEmpty
        ? (initialPlans.first.code.isNotEmpty
            ? initialPlans.first.code
            : (initialPlans.first.id.isNotEmpty
                ? initialPlans.first.id
                : initialPlans.first.name))
        : '';

    final initialPlanName =
        initialPlans.isNotEmpty ? initialPlans.first.name : 'Promotion Plan';
    String lastAutoMsg =
        'Hi ${p.partnerName ?? 'Partner'}, please help promote/boost my listing "${p.title}" with $initialPlanName for quick buyer reach.';
    final msgCtrl = TextEditingController(text: lastAutoMsg);
    bool isSubmitting = false;

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 8.h),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.86,
              ),
              child: Container(
                padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 20.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(22.r)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(8.w),
                              decoration: const BoxDecoration(
                                color: Color(0xFFD1FAE5),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.rocket_launch_rounded,
                                  color: Color(0xFF059669)),
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              'Ask Partner to Boost',
                              style: GoogleFonts.poppins(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                  color: _navy),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Choose a promotion plan below. Your assigned Partner (${p.partnerName ?? 'Partner'}) will review and reserve credits to boost your listing.',
                      style: GoogleFonts.poppins(
                          fontSize: 11.5.sp, color: const Color(0xFF64748B)),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Select Promotion Plan',
                      style: GoogleFonts.poppins(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy),
                    ),
                    SizedBox(height: 8.h),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Obx(() {
                              final plans = _controller.propertyPromotionPlans;
                              if (_controller.promotionPlansLoading.value &&
                                  plans.isEmpty) {
                                return Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24.h),
                                  child: const Center(
                                    child: CircularProgressIndicator(
                                        color: Color(0xFF059669)),
                                  ),
                                );
                              }
                              if (plans.isEmpty) {
                                return Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(14.w),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12.r),
                                    border: Border.all(
                                        color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'No promotion plans available right now.',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12.sp,
                                            color: const Color(0xFF64748B),
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () async {
                                          await _controller
                                              .loadPropertyPromotionPlans();
                                          final refreshed = _controller
                                              .propertyPromotionPlans;
                                          if (refreshed.isNotEmpty) {
                                            final first = refreshed.first;
                                            final key = first.code.isNotEmpty
                                                ? first.code
                                                : (first.id.isNotEmpty
                                                    ? first.id
                                                    : first.name);
                                            setSheetState(
                                                () => selectedType = key);
                                          }
                                        },
                                        child: Text(
                                          'Retry',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.w600,
                                            color: _darkGreen,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }

                              if (selectedType.isEmpty) {
                                final first = plans.first;
                                selectedType = first.code.isNotEmpty
                                    ? first.code
                                    : (first.id.isNotEmpty
                                        ? first.id
                                        : first.name);
                              }

                              return Column(
                                children: plans.map((plan) {
                                  final planKey = plan.code.isNotEmpty
                                      ? plan.code
                                      : (plan.id.isNotEmpty
                                          ? plan.id
                                          : plan.name);
                                  final isSelected = selectedType == planKey;
                                  final upperCode = plan.code.toUpperCase();

                                  IconData planIcon = Icons.rocket_launch_rounded;
                                  Color accentColor = const Color(0xFF10B981);
                                  Color tintBg = const Color(0xFFECFDF5);
                                  Color iconBg = const Color(0xFFD1FAE5);
                                  bool isRecommended = false;
                                  List<({IconData icon, String text})> tags = [
                                    (icon: Icons.star_rounded, text: 'Recommended for You'),
                                    (icon: Icons.location_on_outlined, text: 'Popular Near Location'),
                                    (icon: Icons.visibility_outlined, text: 'Higher visibility'),
                                  ];

                                  if (upperCode.contains('AI')) {
                                    planIcon = Icons.auto_awesome_rounded;
                                    accentColor = const Color(0xFFD97706);
                                    tintBg = const Color(0xFFFFFBEB);
                                    iconBg = const Color(0xFFFEF3C7);
                                    isRecommended = true;
                                    tags = const [
                                      (icon: Icons.psychology_rounded, text: 'AI Suggested Properties'),
                                      (icon: Icons.description_outlined, text: 'Property Stories'),
                                      (icon: Icons.groups_outlined, text: 'AI Matching'),
                                    ];
                                  } else if (upperCode.contains('PREMIUM') || upperCode.contains('PARTNER')) {
                                    planIcon = Icons.workspace_premium_rounded;
                                    accentColor = const Color(0xFF2563EB);
                                    tintBg = const Color(0xFFEFF6FF);
                                    iconBg = const Color(0xFFDBEAFE);
                                    tags = const [
                                      (icon: Icons.star_rounded, text: 'All AI benefits'),
                                      (icon: Icons.campaign_rounded, text: '7 days Meta Ads'),
                                      (icon: Icons.videocam_outlined, text: 'Professional videography'),
                                      (icon: Icons.event_available_rounded, text: 'Appointment help'),
                                    ];
                                  } else if (upperCode.contains('PLATINUM')) {
                                    planIcon = Icons.diamond_rounded;
                                    accentColor = const Color(0xFF7C3AED);
                                    tintBg = const Color(0xFFF5F3FF);
                                    iconBg = const Color(0xFFEDE9FE);
                                    tags = const [
                                      (icon: Icons.workspace_premium_rounded, text: 'All premium benefits'),
                                      (icon: Icons.bar_chart_rounded, text: 'Custom Meta services'),
                                      (icon: Icons.shield_outlined, text: 'Priority placement'),
                                    ];
                                  }

                                  if (plan.displayFeatures.isNotEmpty) {
                                    tags = plan.displayFeatures
                                        .map((label) => (
                                              icon: Icons.check_circle_outline_rounded,
                                              text: label,
                                            ))
                                        .toList();
                                  } else if (plan.features.isNotEmpty) {
                                    tags = plan.features
                                        .map((label) => (
                                              icon: Icons.check_circle_outline_rounded,
                                              text: label.replaceAll('_', ' '),
                                            ))
                                        .toList();
                                  }

                                  return GestureDetector(
                                    onTap: () {
                                      setSheetState(() {
                                        selectedType = planKey;
                                        if (msgCtrl.text.trim() ==
                                            lastAutoMsg.trim()) {
                                          lastAutoMsg =
                                              'Hi ${p.partnerName ?? 'Partner'}, please help promote/boost my listing "${p.title}" with ${plan.name} for quick buyer reach.';
                                          msgCtrl.text = lastAutoMsg;
                                        }
                                      });
                                    },
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      width: double.infinity,
                                      margin: EdgeInsets.only(bottom: 10.h),
                                      padding: EdgeInsets.all(14.w),
                                      decoration: BoxDecoration(
                                        color: isSelected ? tintBg : Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(16.r),
                                        border: Border.all(
                                          color: isSelected
                                              ? accentColor
                                              : const Color(0xFFE3E8ED),
                                          width: isSelected ? 1.6 : 1.0,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: isSelected
                                                ? accentColor.withValues(
                                                    alpha: 0.14)
                                                : Colors.black.withValues(
                                                    alpha: 0.03),
                                            blurRadius: isSelected ? 12 : 8,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (isRecommended) ...[
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              children: [
                                                Container(
                                                  padding:
                                                      EdgeInsets.symmetric(
                                                          horizontal: 7.w,
                                                          vertical: 2.5.h),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFFEF3C7),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6.r),
                                                  ),
                                                  child: Text(
                                                    'MOST POPULAR',
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 8.sp,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: const Color(
                                                          0xFFB45309),
                                                      letterSpacing: 0.3,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            SizedBox(height: 6.h),
                                          ],
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 20.w,
                                                height: 20.w,
                                                margin: EdgeInsets.only(
                                                    top: 4.h, right: 10.w),
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: isSelected
                                                        ? accentColor
                                                        : const Color(
                                                            0xFF8493A3),
                                                    width: isSelected
                                                        ? 6.w
                                                        : 1.5,
                                                  ),
                                                  color: Colors.white,
                                                ),
                                              ),
                                              Container(
                                                width: 38.w,
                                                height: 38.w,
                                                margin: EdgeInsets.only(
                                                    right: 10.w),
                                                decoration: BoxDecoration(
                                                  color: iconBg,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Center(
                                                  child: Icon(planIcon,
                                                      color: accentColor,
                                                      size: 20.sp),
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Wrap(
                                                      spacing: 6.w,
                                                      runSpacing: 4.h,
                                                      crossAxisAlignment:
                                                          WrapCrossAlignment
                                                              .center,
                                                      children: [
                                                        Text(
                                                          plan.name,
                                                          softWrap: true,
                                                          style: GoogleFonts
                                                              .poppins(
                                                            fontSize: 13.5.sp,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: _navy,
                                                          ),
                                                        ),
                                                        Container(
                                                          padding: EdgeInsets
                                                              .symmetric(
                                                                  horizontal:
                                                                      6.w,
                                                                  vertical:
                                                                      2.h),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: iconBg,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        6.r),
                                                          ),
                                                          child: Text(
                                                            '${plan.durationDays} Days',
                                                            style: GoogleFonts
                                                                .poppins(
                                                              fontSize: 9.sp,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color:
                                                                  accentColor,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    if (plan.description
                                                        .trim()
                                                        .isNotEmpty) ...[
                                                      SizedBox(height: 3.h),
                                                      Text(
                                                        plan.description.trim(),
                                                        softWrap: true,
                                                        style:
                                                            GoogleFonts.poppins(
                                                          fontSize: 10.5.sp,
                                                          color: const Color(
                                                              0xFF5B6B7C),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              SizedBox(width: 8.w),
                                              Text(
                                                '${plan.credits} Credits',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 12.5.sp,
                                                  fontWeight: FontWeight.bold,
                                                  color: _navy,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (tags.isNotEmpty) ...[
                                            SizedBox(height: 10.h),
                                            Padding(
                                              padding:
                                                  EdgeInsets.only(left: 30.w),
                                              child: Wrap(
                                                spacing: 6.w,
                                                runSpacing: 6.h,
                                                children: tags.map((tag) {
                                                  return Container(
                                                    padding:
                                                        EdgeInsets.symmetric(
                                                            horizontal: 8.w,
                                                            vertical: 3.h),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.9),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.r),
                                                      border: Border.all(
                                                          color: const Color(
                                                              0xFFE2E8F0)),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(tag.icon,
                                                            size: 11.5.sp,
                                                            color: accentColor),
                                                        SizedBox(width: 4.w),
                                                        Text(
                                                          tag.text,
                                                          softWrap: true,
                                                          style: GoogleFonts
                                                              .poppins(
                                                            fontSize: 9.5.sp,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: const Color(
                                                                0xFF33475B),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              );
                            }),
                            SizedBox(height: 8.h),
                            Text(
                              'Message to Partner',
                              style: GoogleFonts.poppins(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w600,
                                  color: _navy),
                            ),
                            SizedBox(height: 6.h),
                            TextField(
                              controller: msgCtrl,
                              maxLines: 2,
                              style: GoogleFonts.poppins(fontSize: 12.sp),
                              decoration: InputDecoration(
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10.r)),
                                contentPadding: EdgeInsets.all(10.w),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    SizedBox(
                      width: double.infinity,
                      height: 46.h,
                      child: ElevatedButton(
                        onPressed: (selectedType.isEmpty || isSubmitting)
                            ? null
                            : () async {
                                setSheetState(() => isSubmitting = true);
                                final ok = await _controller.submitSellerBoostRequest(
                                  propertyId: p.mongoId,
                                  promotionType: selectedType,
                                  message: msgCtrl.text.trim(),
                                  sellerId: p.propertySellerId,
                                  partnerId: p.partnerId,
                                );
                                if (ctx.mounted) {
                                  setSheetState(() => isSubmitting = false);
                                  if (ok) Navigator.pop(ctx);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _darkGreen,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r)),
                          elevation: 0,
                        ),
                        child: isSubmitting
                            ? SizedBox(
                                width: 20.w,
                                height: 20.w,
                                child: const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                'Submit In-App Boost Request',
                                style: GoogleFonts.poppins(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _callPartner(String? phone) async {
    if (phone == null || phone.trim().isEmpty) {
      if (mounted) {
        AppToast.error(context, "Partner's phone number isn't available yet.");
      }
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone.trim());
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      AppToast.error(context, 'Could not open the dialer.');
    }
  }
}