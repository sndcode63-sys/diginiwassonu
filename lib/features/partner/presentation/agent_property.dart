import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:google_fonts/google_fonts.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_pill_search_bar.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../features/partner/controllers/partner_home_controller.dart';
import '../../../features/partner/models/partner_models.dart';
import 'boost_property_screen.dart';
import 'partner_bottom_sheets.dart';
import 'widgets/partner_ui.dart';

class AgentPropertiesScreen extends StatefulWidget {
  const AgentPropertiesScreen({super.key});

  @override
  State<AgentPropertiesScreen> createState() => _AgentPropertiesScreenState();
}

class _AgentPropertiesScreenState extends State<AgentPropertiesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  static const Color _navy = Color(0xFF0C233B);
  static const Color _darkGreen = Color(0xFF065F46);
  static const Color _mintBorder = Color(0xFFD5EEE2);

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    final c = ensurePartnerHomeController();
    if (c.properties.isEmpty && !c.propertiesLoading.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        c.loadProperties(silent: true);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'partner_add_property_fab',
        onPressed: () => Get.toNamed(AppRoutes.agentAddProperty),
        backgroundColor: _darkGreen,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: Text(
          '+ Add Property',
          style: TextStyle(
            fontSize: 12.5.sp,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
      body: Obx(() {
        final list = c.filteredProperties;
        final totalCount = c.properties.length;
        final liveCount = c.propLiveCount;
        final reviewCount = c.propReviewCount;
        final draftCount = c.propDraftCount;

        return RefreshIndicator(
          onRefresh: c.loadProperties,
          color: _darkGreen,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: 100.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 12.h),
                Padding(
                  padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 4 Multi-Color Animated Top Metrics
                      StaggeredSlideEntrance(
                        index: 0,
                        child: Row(
                          children: [
                            _metricBox(
                              'Total',
                              '$totalCount',
                              _darkGreen,
                              const Color(0xFFDCFCE7),
                              SellerStatPalettes.palette1,
                              0.0,
                              onTap: () => c.propertiesTab.value = 'All',
                            ),
                            SizedBox(width: 6.w),
                            _metricBox(
                              'Live',
                              '$liveCount',
                              const Color(0xFF16A34A),
                              const Color(0xFFE6F5EE),
                              SellerStatPalettes.palette2,
                              0.25,
                              onTap: () => c.propertiesTab.value = 'Live',
                            ),
                            SizedBox(width: 6.w),
                            _metricBox(
                              'In Review',
                              '$reviewCount',
                              const Color(0xFFD97706),
                              const Color(0xFFFEF3C7),
                              SellerStatPalettes.palette3,
                              0.50,
                              onTap: () => c.propertiesTab.value = 'In Review',
                            ),
                            SizedBox(width: 6.w),
                            _metricBox(
                              'Drafts',
                              '$draftCount',
                              const Color(0xFF0284C7),
                              const Color(0xFFE0F2FE),
                              SellerStatPalettes.palette4,
                              0.75,
                              onTap: () => c.propertiesTab.value = 'Draft',
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: 14.h),

                      // Search Bar + Add Button
                      Row(
                        children: [
                          Expanded(
                            child: AppPillSearchBar(
                              controller: _searchCtrl,
                              focusNode: _searchFocus,
                              hintText:
                              'Search properties by location or title...',
                              onChanged: (v) {
                                c.propertySearch.value = v;
                                setState(() {});
                              },
                              onClear: () {
                                c.propertySearch.value = '';
                                setState(() {});
                              },
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Container(
                            height: 48.h,
                            decoration: BoxDecoration(
                              color: _darkGreen,
                              borderRadius: BorderRadius.circular(30.r),
                              boxShadow: [
                                BoxShadow(
                                  color: _darkGreen.withValues(alpha: 0.28),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton.icon(
                              onPressed: () =>
                                  Get.toNamed(AppRoutes.agentAddProperty),
                              icon: const Icon(
                                Icons.add_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                              label: Text(
                                'Add',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: EdgeInsets.symmetric(horizontal: 14.w),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30.r),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: 12.h),

                      // Filter Tabs
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: Row(
                          children: [
                            _tabChip(c, 'All', totalCount),
                            SizedBox(width: 8.w),
                            _tabChip(c, 'Live', liveCount),
                            SizedBox(width: 8.w),
                            _tabChip(c, 'In Review', reviewCount),
                            SizedBox(width: 8.w),
                            _tabChip(c, 'Draft', draftCount),
                          ],
                        ),
                      ),

                      SizedBox(height: 16.h),

                      // Property Listings
                      if (c.propertiesLoading.value)
                        ShimmerGroup(
                          child: Column(
                            children: List.generate(
                              3,
                              (_) => Padding(
                                padding: EdgeInsets.only(bottom: 12.h),
                                child: ShimmerBox(
                                  height: 180.h,
                                  width: double.infinity,
                                  borderRadius: 18.r,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((c.propertiesTab.value == 'Draft' || c.propertiesTab.value == 'All') && c.localDraft.value != null)
                              _buildLocalDraftBanner(context, c),
                            if (list.isEmpty && !((c.propertiesTab.value == 'Draft' || c.propertiesTab.value == 'All') && c.localDraft.value != null))
                              _emptyPropertyState(context)
                            else
                              Column(
                                children: List.generate(list.length, (i) {
                                  return StaggeredSlideEntrance(
                                    index: i + 1,
                                    child: Padding(
                                      padding: EdgeInsets.only(bottom: 14.h),
                                      child: _dynamicPropertyCard(context, c, list[i]),
                                    ),
                                  );
                                }),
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
      }),
    );
  }

  Widget _metricBox(
      String label,
      String value,
      Color textColor,
      Color bgColor,
      List<Color> colors,
      double phaseOffset, {
        VoidCallback? onTap,
      }) {
    return Expanded(
      child: MultiColorAnimatedBorderCard(
        colors: colors,
        phaseOffset: phaseOffset,
        borderRadius: 16,
        borderWidth: 1.8,
        backgroundColor: Colors.white,
        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 4.w),
        onTap: onTap,
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
            SizedBox(height: 5.h),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.sp,
                fontWeight: FontWeight.w600,
                color: PartnerColors.textSecondary,
              ),
              softWrap: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabChip(PartnerHomeController c, String tab, int count) {
    final curTab = c.propertiesTab.value.toLowerCase().replaceAll(' ', '');
    final targetTab = tab.toLowerCase().replaceAll(' ', '');
    final isSel = curTab == targetTab ||
        (curTab.contains('review') && targetTab.contains('review'));
    return GestureDetector(
      onTap: () => c.propertiesTab.value = tab,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: isSel ? _darkGreen : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: isSel ? _darkGreen : _mintBorder,
          ),
          boxShadow: isSel
              ? const [
            BoxShadow(
              color: Color(0x29065F46),
              blurRadius: 10,
              offset: Offset(0, 4),
            )
          ]
              : null,
        ),
        child: Text(
          '$tab ($count)',
          style: TextStyle(
            fontSize: 11.5.sp,
            fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
            color: isSel ? Colors.white : _navy,
          ),
        ),
      ),
    );
  }

  Widget _emptyPropertyState(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 36.h, horizontal: 20.w),
      decoration: BoxDecoration(
        border: Border.all(color: _mintBorder),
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
              Icons.apartment_rounded,
              size: 36.sp,
              color: _darkGreen,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            'No Properties Found',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: _navy,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'Add your verified seller properties to manage visits, leads and earn brokerage.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.sp,
              color: PartnerColors.textSecondary,
            ),
          ),
          SizedBox(height: 16.h),
          ElevatedButton.icon(
            onPressed: () => Get.toNamed(AppRoutes.agentAddProperty),
            icon: const Icon(Icons.add_rounded, size: 16, color: Colors.white),
            label: Text(
              '+ Add New Property',
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _darkGreen,
              padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dynamicPropertyCard(
      BuildContext context,
      PartnerHomeController c,
      PartnerProperty p,
      ) {
    final isLive = p.isLive;
    final isReview = p.isReview;
    final hasImage = p.imageUrl != null && p.imageUrl!.isNotEmpty;
    final statusTone = isLive
        ? PartnerTone.success
        : isReview
        ? PartnerTone.warning
        : PartnerTone.neutral;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _mintBorder),
        boxShadow: PartnerShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _showSimplePropertyView(context, p, c),
            child: Stack(
              children: [
                if (hasImage)
                  ImageCase(
                    url: p.imageUrl,
                    width: double.infinity,
                    height: 160.h,
                    fit: BoxFit.cover,
                  )
                else
                  Container(
                    height: 130.h,
                    width: double.infinity,
                    color: isReview
                        ? PartnerColors.warningTint
                        : PartnerColors.brandMist,
                    child: Center(
                      child: Icon(
                        Icons.apartment_rounded,
                        size: 42.sp,
                        color:
                        isReview ? PartnerColors.warning : _darkGreen,
                      ),
                    ),
                  ),
                if (hasImage)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.28),
                              Colors.transparent,
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.38),
                            ],
                            stops: const [0, 0.35, 0.6, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 10.h,
                  left: 10.w,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: PartnerStatusChip(
                      label: p.status.isEmpty ? 'Draft' : p.status,
                      tone: statusTone,
                      dense: true,
                      icon: isLive
                          ? Icons.check_circle_rounded
                          : isReview
                          ? Icons.hourglass_top_rounded
                          : Icons.edit_note_rounded,
                    ),
                  ),
                ),
                if (p.isBoosted)
                  Positioned(
                    top: 10.h,
                    right: 10.w,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: PartnerColors.gold,
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 12.sp,
                            color: Colors.white,
                          ),
                          SizedBox(width: 2.w),
                          Text(
                            'Boosted',
                            style: TextStyle(
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Obx(() {
                  final hasSellerReq = c.incomingSellerRequests
                      .any((r) => r.propertyId == p.id && r.isPending);
                  if (!hasSellerReq) return const SizedBox.shrink();
                  return Positioned(
                    top: 10.h,
                    right: p.isBoosted ? 82.w : 10.w,
                    child: GestureDetector(
                      onTap: () => Get.toNamed(
                        AppRoutes.boostProperty,
                        arguments: {'initialTabIndex': 2},
                      ),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC2410C),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.campaign_rounded,
                              size: 12.sp,
                              color: Colors.white,
                            ),
                            SizedBox(width: 3.w),
                            Text(
                              'Seller Boost Req',
                              style: TextStyle(
                                fontSize: 9.5.sp,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                if (hasImage && p.priceLabel.isNotEmpty)
                  Positioned(
                    left: 12.w,
                    bottom: 10.h,
                    child: Text(
                      p.priceLabel,
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 14.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.title,
                  softWrap: true,
                  style: PartnerText.title(14.5),
                ),
                SizedBox(height: 5.h),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 14.sp,
                      color: PartnerColors.textTertiary,
                    ),
                    SizedBox(width: 3.w),
                    Expanded(
                      child: Text(
                        p.address.isEmpty ? p.city : p.address,
                        softWrap: true,
                        style: PartnerText.body(11.5),
                      ),
                    ),
                  ],
                ),
                if (!hasImage && p.priceLabel.isNotEmpty) ...[
                  SizedBox(height: 8.h),
                  Text(
                    p.priceLabel,
                    style: PartnerText.title(16, color: _darkGreen),
                  ),
                ],
                SizedBox(height: 12.h),
                if (isLive) ...[
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: p.isBoosted
                              ? () => c.unboostProperty(p)
                              : () => Get.to(
                                () => BoostPropertyScreen(property: p),
                          ),
                          icon: Icon(
                            p.isBoosted
                                ? Icons.bolt_rounded
                                : Icons.rocket_launch_rounded,
                            size: 15.sp,
                            color: Colors.white,
                          ),
                          label: Text(
                            p.isBoosted ? 'Boosted' : 'Boost Property',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                            p.isBoosted ? PartnerColors.gold : _darkGreen,
                            padding: EdgeInsets.symmetric(vertical: 11.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      OutlinedButton.icon(
                        onPressed: () {
                          Get.toNamed(
                            AppRoutes.propertyDetails,
                            arguments: {
                              'isPartnerView': true,
                              'isPartner': true,
                              'role': 'partner',
                              'property': p.raw.isNotEmpty
                                  ? p.raw
                                  : {
                                '_id': p.id,
                                'propertyId': p.id,
                                'title': p.title,
                                'price': p.price,
                                'locality': p.locality,
                                'city': p.city,
                                'address': p.address,
                                'propertyType': p.propertyType,
                                'bedrooms': p.bedrooms,
                                'furnishing': p.furnishing,
                                'images': p.images,
                                'media': {'images': p.images},
                                'description': p.description,
                                'area': p.area,
                                'status': p.status,
                              },
                              'propertyId': p.id,
                            },
                          );
                        },
                        icon: Icon(
                          Icons.visibility_outlined,
                          size: 16.sp,
                          color: _darkGreen,
                        ),
                        label: Text(
                          'View',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w800,
                            color: _darkGreen,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 11.h,
                          ),
                          side: BorderSide(
                            color: _darkGreen.withValues(alpha: 0.35),
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Get.toNamed(
                              AppRoutes.propertyDetails,
                              arguments: {
                                'property': p.raw.isNotEmpty
                                    ? p.raw
                                    : {
                                  '_id': p.id,
                                  'propertyId': p.id,
                                  'title': p.title,
                                  'price': p.price,
                                  'locality': p.locality,
                                  'city': p.city,
                                  'address': p.address,
                                  'propertyType': p.propertyType,
                                  'bedrooms': p.bedrooms,
                                  'furnishing': p.furnishing,
                                  'images': p.images,
                                  'media': {'images': p.images},
                                  'description': p.description,
                                  'area': p.area,
                                  'status': p.status,
                                },
                                'propertyId': p.id,
                              },
                            );
                          },
                          icon: Icon(
                            Icons.visibility_outlined,
                            size: 16.sp,
                            color: _darkGreen,
                          ),
                          label: Text(
                            'View Details',
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w800,
                              color: _darkGreen,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              vertical: 11.h,
                            ),
                            side: BorderSide(
                              color: _darkGreen.withValues(alpha: 0.35),
                              width: 1.2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                            backgroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                Obx(() {
                  if (!c.isTeamOwner.value) return const SizedBox.shrink();
                  final isDelegated = p.raw['delegatedTo'] != null ||
                      p.raw['subAgentId'] != null ||
                      (p.raw['delegatedMemberId']?.toString().isNotEmpty == true);
                  return Padding(
                    padding: EdgeInsets.only(top: 8.h),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => showDelegatePropertySheet(context, property: p),
                            icon: Icon(Icons.person_add_alt_1_outlined, size: 15.sp, color: _darkGreen),
                            label: Text(
                              isDelegated ? 'Reassign Sub-Agent' : 'Delegate to Sub-Agent',
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.w700,
                                color: _darkGreen,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 9.h),
                              side: BorderSide(color: _darkGreen.withValues(alpha: 0.35)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                        if (isDelegated) ...[
                          SizedBox(width: 8.w),
                          OutlinedButton(
                            onPressed: () => c.removePropertyDelegation(propertyId: p.id),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
                              side: BorderSide(color: Colors.red.shade300),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              backgroundColor: Colors.white,
                            ),
                            child: Text(
                              'Remove',
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.w700,
                                color: Colors.red.shade700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocalDraftBanner(BuildContext context, PartnerHomeController c) {
    final draft = c.localDraft.value;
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
        border: Border.all(color: const Color(0xFFD5EEE2), width: 1.2),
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
                          valueColor: const AlwaysStoppedAnimation<Color>(_darkGreen),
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
                    c.loadLocalDraft();
                    c.loadProperties();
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
            icon: Icon(Icons.delete_outline_rounded, color: Colors.grey.shade500, size: 20.sp),
            tooltip: 'Discard draft',
            onPressed: () async {
              final confirm = await Get.dialog<bool>(
                AlertDialog(
                  title: const Text('Discard Draft?'),
                  content: const Text('Are you sure you want to discard this property draft? All unsaved progress will be lost.'),
                  actions: [
                    TextButton(
                      onPressed: () => Get.back(result: false),
                      child: const Text('Keep Draft'),
                    ),
                    TextButton(
                      onPressed: () => Get.back(result: true),
                      child: const Text('Discard', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await StorageService.instance.clearPropertyDraft();
                c.localDraft.value = null;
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
                c.loadLocalDraft();
                c.loadProperties();
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showSimplePropertyView(
      BuildContext context,
      PartnerProperty p,
      PartnerHomeController c,
      ) {
    int activeImgIdx = 0;
    final images = p.allImages;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final isLive = p.isLive;
          final statusTone = isLive ? PartnerTone.success : PartnerTone.warning;

          return Container(
            constraints: BoxConstraints(maxHeight: 0.88.sh),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 10.h),
                Container(
                  width: 44.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(height: 12.h),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20.w),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.title,
                          softWrap: true,
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            color: _navy,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      PartnerStatusChip(
                        label: p.status.isEmpty ? 'Draft' : p.status,
                        tone: statusTone,
                        dense: true,
                      ),
                      SizedBox(width: 8.w),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 20.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (images.isNotEmpty) ...[
                          Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16.r),
                                child: SizedBox(
                                  height: 200.h,
                                  width: double.infinity,
                                  child: PageView.builder(
                                    itemCount: images.length,
                                    onPageChanged: (idx) =>
                                        setModalState(() => activeImgIdx = idx),
                                    itemBuilder: (_, idx) => ImageCase(
                                      url: images[idx],
                                      width: double.infinity,
                                      height: 200.h,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                              if (images.length > 1)
                                Positioned(
                                  bottom: 8.h,
                                  right: 12.w,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8.w,
                                      vertical: 3.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                      Colors.black.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(12.r),
                                    ),
                                    child: Text(
                                      '${activeImgIdx + 1}/${images.length}',
                                      style: TextStyle(
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 14.h),
                        ],
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.priceLabel.isNotEmpty
                                        ? p.priceLabel
                                        : 'Price on request',
                                    style: TextStyle(
                                      fontSize: 20.sp,
                                      fontWeight: FontWeight.w800,
                                      color: _darkGreen,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 15.sp,
                                        color: PartnerColors.textSecondary,
                                      ),
                                      SizedBox(width: 4.w),
                                      Expanded(
                                        child: Text(
                                          p.locality.isNotEmpty
                                              ? '${p.locality}, ${p.city}'
                                              : (p.address.isNotEmpty
                                              ? p.address
                                              : p.city),
                                          style: TextStyle(
                                            fontSize: 12.sp,
                                            color: PartnerColors.textSecondary,
                                          ),
                                          softWrap: true,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 16.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: [
                            if (!p.isPlotOrLand &&
                                p.bedrooms.isNotEmpty &&
                                !p.bedrooms.toLowerCase().contains('0 bhk'))
                              _specChip(Icons.bed_outlined, p.bedrooms),
                            if (p.propertyType.isNotEmpty)
                              _specChip(
                                p.isPlotOrLand
                                    ? Icons.landscape_outlined
                                    : Icons.apartment_rounded,
                                p.propertyType,
                              ),
                            if (p.area.isNotEmpty)
                              _specChip(Icons.straighten_rounded, p.area),
                            if (!p.isPlotOrLand && p.furnishing.isNotEmpty)
                              _specChip(Icons.chair_outlined, p.furnishing),
                            if (p.facing.isNotEmpty)
                              _specChip(Icons.explore_outlined, p.facing),
                          ],
                        ),
                        if (p.description.isNotEmpty) ...[
                          SizedBox(height: 16.h),
                          const Divider(height: 1, color: PartnerColors.lineSoft),
                          SizedBox(height: 12.h),
                          Text(
                            'About Property',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            p.description,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: PartnerColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                        if (p.sellerName.isNotEmpty ||
                            p.sellerPhone.isNotEmpty) ...[
                          SizedBox(height: 16.h),
                          const Divider(height: 1, color: PartnerColors.lineSoft),
                          SizedBox(height: 12.h),
                          Text(
                            'Owner / Contact',
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF6F8FA),
                              borderRadius: BorderRadius.circular(12.r),
                              border:
                              Border.all(color: const Color(0xFFE3E8ED)),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18.r,
                                  backgroundColor:
                                  _darkGreen.withValues(alpha: 0.12),
                                  child: Icon(
                                    Icons.person_outline_rounded,
                                    size: 18.sp,
                                    color: _darkGreen,
                                  ),
                                ),
                                SizedBox(width: 10.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.sellerName.isNotEmpty
                                            ? p.sellerName
                                            : 'Property Owner',
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          fontWeight: FontWeight.bold,
                                          color: _navy,
                                        ),
                                      ),
                                      if (p.sellerPhone.isNotEmpty) ...[
                                        SizedBox(height: 2.h),
                                        Text(
                                          p.sellerPhone,
                                          style: TextStyle(
                                            fontSize: 11.5.sp,
                                            color: PartnerColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (p.postedDate.isNotEmpty) ...[
                          SizedBox(height: 14.h),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 12.sp,
                                color: PartnerColors.textTertiary,
                              ),
                              SizedBox(width: 5.w),
                              Text(
                                'Listed on ${p.postedDate}',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: PartnerColors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ],
                        SizedBox(height: 18.h),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              Get.toNamed(
                                AppRoutes.propertyDetails,
                                arguments: {
                                  'isPartnerView': true,
                                  'isPartner': true,
                                  'role': 'partner',
                                  'property': p.raw.isNotEmpty
                                      ? p.raw
                                      : {
                                    '_id': p.id,
                                    'propertyId': p.id,
                                    'title': p.title,
                                    'price': p.price,
                                    'locality': p.locality,
                                    'city': p.city,
                                    'address': p.address,
                                    'propertyType': p.propertyType,
                                    'bedrooms': p.bedrooms,
                                    'furnishing': p.furnishing,
                                    'images': p.images,
                                    'media': {'images': p.images},
                                    'description': p.description,
                                    'area': p.area,
                                    'status': p.status,
                                  },
                                  'propertyId': p.id,
                                },
                              );
                            },
                            icon: Icon(
                              Icons.open_in_new_rounded,
                              size: 16.sp,
                              color: Colors.white,
                            ),
                            label: Text(
                              'View Complete Property Details',
                              style: TextStyle(
                                fontSize: 13.sp,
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
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _specChip(IconData icon, String text) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: _darkGreen),
          SizedBox(width: 4.w),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w600,
              color: _navy,
            ),
          ),
        ],
      ),
    );
  }
}