import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/account_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_dotted_border.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/delete_account_dialog.dart';
import '../../../core/widgets/logout_confirmation_dialog.dart';
import '../../auth/application/auth_controller.dart';
import '../controllers/seller_controller.dart';
import '../models/seller_home_feed_model.dart';

class SellerProfileScreen extends StatelessWidget {
  const SellerProfileScreen({super.key, this.onNavigateTab});

  final void Function(int tabIndex)? onNavigateTab;

  SellerController get _controller {
    if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
      return Get.find<SellerController>(tag: 'sellerHome');
    }
    if (Get.isRegistered<SellerController>()) {
      return Get.find<SellerController>();
    }
    return Get.put(SellerController(), tag: 'sellerHome');
  }

  static const Color _navy = Color(0xFF0C233B);
  static const Color _mintBorder = Color(0xFFD5EEE2);
  static const Color _darkGreen = Color(0xFF065F46);

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      body: Obx(() {
        final isFirstLoad = controller.isHomeLoading.value &&
            controller.sellerProfile.value == null &&
            controller.properties.isEmpty;

        return Column(
          children: [
            SellerWaveHeader(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
                child: _buildHeader(context),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => controller.loadSellerHome(silent: true),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: EdgeInsets.only(bottom: AppLayout.tabShellBottom(context)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 0),
                        child: isFirstLoad
                            ? ShimmerWidget.box(
                                width: double.infinity,
                                height: 205.h,
                                borderRadius: 22.r,
                              )
                            : StaggeredSlideEntrance(
                                index: 0,
                                child: _buildProfileCard(context, controller),
                              ),
                      ),
                      SizedBox(height: 16.h),

                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: isFirstLoad
                      ? _buildSkeleton()
                      : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (controller.homeError.value.isNotEmpty) ...[
                        _buildErrorBanner(controller),
                        SizedBox(height: 14.h),
                      ],

                      StaggeredSlideEntrance(
                        index: 1,
                        child: _buildAssignedPartnerCard(controller),
                      ),
                      SizedBox(height: 16.h),

                      StaggeredSlideEntrance(
                        index: 2,
                        child: _buildGroupedMenuCard([
                          _SellerMenuItem(
                            icon: Icons.apartment_rounded,
                            title: 'My Properties & Drafts',
                            onTap: () => onNavigateTab?.call(1),
                          ),
                          _SellerMenuItem(
                            icon: Icons.people_outline_rounded,
                            title: 'Assigned Partner Details',
                            onTap: () => onNavigateTab?.call(2),
                          ),
                          _SellerMenuItem(
                            icon: Icons.help_outline_rounded,
                            title: 'Help & Support',
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  backgroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                      BorderRadius.circular(16.r)),
                                  title: Text('DigiNiwas Support',
                                      style: GoogleFonts.poppins(
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.bold)),
                                  content: Text(
                                    'For assistance, property queries, or verification help:\n\nEmail: info@diginiwas.com\nWebsite: www.diginiwas.com',
                                    style: GoogleFonts.poppins(
                                        fontSize: 13.sp,
                                        color: const Color(0xFF475569)),
                                  ),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.of(ctx).pop(),
                                        child: const Text('Close')),
                                  ],
                                ),
                              );
                            },
                          ),
                          _SellerMenuItem(
                            icon: Icons.description_outlined,
                            title: 'Terms of Service',
                            onTap: () =>
                                Get.toNamed(AppRoutes.termsOfService),
                          ),
                          _SellerMenuItem(
                            icon: Icons.shield_outlined,
                            title: 'Privacy Policy',
                            onTap: () =>
                                Get.toNamed(AppRoutes.privacyPolicy),
                          ),
                        ]),
                      ),
                      SizedBox(height: 20.h),

                      SizedBox(
                        width: double.infinity,
                        height: 46.h,
                        child: ElevatedButton(
                          onPressed: () => Get.offAllNamed(
                            AppRoutes.chooseRole,
                            arguments: {'preselect': 'buyer'},
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _darkGreen,
                            elevation: 1,
                            shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(24.r)),
                          ),
                          child: Text(
                            'Switch to Buyer Mode',
                            style: GoogleFonts.poppins(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 12.h),

                      Center(
                        child: TextButton.icon(
                          onPressed: () => _confirmLogout(context),
                          icon: Icon(Icons.logout_rounded,
                              size: 17.sp, color: Colors.red.shade500),
                          label: Text(
                            'Log Out',
                            style: GoogleFonts.poppins(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.red.shade500,
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _confirmDeleteAccount(context),
                          icon: Icon(Icons.delete_forever_rounded,
                              size: 17.sp,
                              color: const Color(0xFFDC2626)),
                          label: Text(
                            'Delete Account',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ),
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

  Widget _buildHeader(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else if (onNavigateTab != null) {
              onNavigateTab!(0);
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
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Seller Profile',
                style: GoogleFonts.poppins(
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                'Manage your seller account, assigned partners & documents',
                style: GoogleFonts.poppins(
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFFD1FAE5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(SellerController controller) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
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
            child: Text(
              controller.homeError.value,
              style: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.redAccent),
            ),
          ),
          TextButton(
            onPressed: () => controller.loadSellerHome(),
            child: Text(
              'Retry',
              style: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w800,
                  color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShimmerWidget.box(
            width: double.infinity, height: 140.h, borderRadius: 20.r),
        SizedBox(height: 16.h),
        Row(
          children: [
            Expanded(child: ShimmerWidget.box(height: 90.h, borderRadius: 16.r)),
            SizedBox(width: 12.w),
            Expanded(child: ShimmerWidget.box(height: 90.h, borderRadius: 16.r)),
          ],
        ),
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(child: ShimmerWidget.box(height: 90.h, borderRadius: 16.r)),
            SizedBox(width: 12.w),
            Expanded(child: ShimmerWidget.box(height: 90.h, borderRadius: 16.r)),
          ],
        ),
      ],
    );
  }

  Widget _buildProfileCard(BuildContext context, SellerController controller) {
    final profile = controller.sellerProfile.value;
    final name =
    (profile?.name.isNotEmpty ?? false) ? profile!.name : 'DigiNiwas Seller';
    final email = profile?.email ?? '';
    final phone = profile?.phone ?? '';
    final isVerified = profile?.isVerified ?? false;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 18.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: const Color(0xFFE5EFEA), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => _showPhotoPickerSheet(context, controller),
            child: Stack(
              children: [
                Obx(() {
                  final localPath = controller.sellerAvatarLocalPath.value;
                  final netUrl = controller.sellerAvatarNetworkUrl.value;
                  final hasLocal =
                      localPath.isNotEmpty && File(localPath).existsSync();
                  final hasNet = netUrl.isNotEmpty;

                  if (hasLocal) {
                    return Container(
                      width: 68.w,
                      height: 68.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _darkGreen, width: 2),
                      ),
                      child: ClipOval(
                        child: Image.file(
                          File(localPath),
                          width: 68.w,
                          height: 68.w,
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  }

                  if (hasNet) {
                    return Container(
                      width: 68.w,
                      height: 68.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: _darkGreen, width: 2),
                      ),
                      child: ClipOval(
                        child: ImageCase(
                          url: netUrl,
                          width: 68.w,
                          height: 68.w,
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.person,
                        ),
                      ),
                    );
                  }

                  return Container(
                    width: 68.w,
                    height: 68.w,
                    decoration: const BoxDecoration(
                      color: _darkGreen,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        _initialsOf(name),
                        style: GoogleFonts.poppins(
                          fontSize: 21.sp,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  );
                }),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: EdgeInsets.all(5.r),
                    decoration: BoxDecoration(
                      color: _navy,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(
                      Icons.camera_alt_rounded,
                      color: Colors.white,
                      size: 12.sp,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
          Text(
            name,
            style: GoogleFonts.poppins(
              fontSize: 16.sp,
              fontWeight: FontWeight.w800,
              color: _navy,
            ),
          ),
          SizedBox(height: 4.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(color: _mintBorder, width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isVerified
                      ? Icons.check_circle_rounded
                      : Icons.hourglass_top_rounded,
                  size: 12.sp,
                  color: const Color(0xFF15803D),
                ),
                SizedBox(width: 4.w),
                Text(
                  isVerified
                      ? 'Verified Property Owner'
                      : 'Verification Pending',
                  style: GoogleFonts.poppins(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF15803D)),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
          if (email.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.mail_outline_rounded,
                    size: 14.sp, color: AppColors.textSecondary),
                SizedBox(width: 6.w),
                Flexible(
                  child: Text(
                    email,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
            SizedBox(height: 4.h),
          ],
          if (phone.isNotEmpty)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.phone_android_rounded,
                    size: 14.sp, color: AppColors.textSecondary),
                SizedBox(width: 6.w),
                Text(
                  phone,
                  style: GoogleFonts.poppins(
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary),
                ),
              ],
            ),
        ],
      ),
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

  Widget _buildAssignedPartnerCard(SellerController controller) {
    final Map<String, List<dynamic>> byPartner = {};
    for (final prop in controller.properties) {
      final pid = prop.partnerId?.trim() ?? '';
      final pName = prop.partnerName?.trim() ?? '';
      final pPhone = prop.partnerPhone?.trim() ?? '';
      final key = pid.isNotEmpty
          ? pid
          : (pName.isNotEmpty && pName != 'DigiNiwas Partner'
              ? pName
              : pPhone);
      if (key.isEmpty) continue;
      byPartner.putIfAbsent(key, () => []).add(prop);
    }

    if (byPartner.isEmpty && controller.progressProperty.value != null) {
      final p = controller.progressProperty.value!;
      final pid = p.partnerId?.trim() ?? '';
      final pName = p.partnerName?.trim() ?? '';
      final pPhone = p.partnerPhone?.trim() ?? '';
      final key = pid.isNotEmpty
          ? pid
          : (pName.isNotEmpty && pName != 'DigiNiwas Partner'
              ? pName
              : pPhone);
      if (key.isNotEmpty) {
        byPartner[key] = [p];
      }
    }

    final partnerEntries = byPartner.entries.toList();

    return Container(
      padding: EdgeInsets.all(16.r),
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
              Icon(Icons.groups_rounded, size: 20.sp, color: _darkGreen),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'Partner Assignments',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5.sp,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
              ),
              if (partnerEntries.isNotEmpty)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F3EF),
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: Text(
                    '${partnerEntries.length} ${partnerEntries.length == 1 ? 'Partner' : 'Partners'}',
                    style: GoogleFonts.poppins(
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w700,
                      color: _darkGreen,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            partnerEntries.isEmpty
                ? (controller.properties.isNotEmpty
                    ? '${controller.properties.length} ${controller.properties.length == 1 ? 'property' : 'properties'} submitted — partner matching in progress.'
                    : 'You will be matched with a DigiNiwas Partner once your property is submitted.')
                : 'Your properties are managed by the following DigiNiwas Partners.',
            style: GoogleFonts.poppins(
              fontSize: 11.sp,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w400,
            ),
          ),
          if (partnerEntries.isNotEmpty) ...[
            SizedBox(height: 12.h),
            ...List.generate(partnerEntries.length, (idx) {
              final entry = partnerEntries[idx];
              final props = entry.value;
              final rep = props.first;
              final partnerName = rep.partnerName ?? 'DigiNiwas Partner';
              final phone = (rep.partnerPhone as String?)?.trim() ?? '';
              final avatarUrl = rep.partnerAvatarUrl as String?;
              final isVerified = rep.partnerVerified == true;
              final count = props.length;

              return Padding(
                padding: EdgeInsets.only(bottom: idx == partnerEntries.length - 1 ? 0 : 10.h),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16.r),
                  onTap: () => Get.to(() => SellerPartnerDetailsScreen(
                        partnerName: partnerName,
                        partnerPhone: phone,
                        partnerAvatarUrl: avatarUrl,
                        partnerVerified: isVerified,
                        properties: props,
                        onOpenMyProperties: () => onNavigateTab?.call(2),
                      )),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FCFA),
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: const Color(0xFFE2EDE7)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42.w,
                          height: 42.w,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0A5C4A),
                            shape: BoxShape.circle,
                          ),
                          child: ClipOval(
                            child: (avatarUrl != null && avatarUrl.isNotEmpty)
                                ? ImageCase(
                                    url: avatarUrl,
                                    width: 42.w,
                                    height: 42.w,
                                    fit: BoxFit.cover,
                                    fallbackIcon: Icons.person,
                                  )
                                : Center(
                                    child: Text(
                                      _initialsOf(partnerName),
                                      style: GoogleFonts.poppins(
                                        fontSize: 13.5.sp,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        SizedBox(width: 11.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                partnerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                  color: _navy,
                                ),
                              ),
                              if (phone.isNotEmpty) ...[
                                SizedBox(height: 2.h),
                                Row(
                                  children: [
                                    Icon(Icons.phone_android_rounded,
                                        size: 11.5.sp, color: AppColors.textSecondary),
                                    SizedBox(width: 3.w),
                                    Flexible(
                                      child: Text(
                                        phone,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 11.sp,
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              SizedBox(height: 4.h),
                              Text(
                                props.map((p) => p.title).where((t) => t.toString().trim().isNotEmpty).join(' • '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 10.sp,
                                  color: _darkGreen,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE5F4ED),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.apartment_rounded, size: 14.sp, color: _darkGreen),
                              SizedBox(width: 5.w),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$count',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w800,
                                      color: _navy,
                                      height: 1.05,
                                    ),
                                  ),
                                  Text(
                                    count == 1 ? 'Property' : 'Properties',
                                    style: GoogleFonts.poppins(
                                      fontSize: 9.sp,
                                      fontWeight: FontWeight.w600,
                                      color: _darkGreen,
                                      height: 1.1,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 4.w),
                        Icon(Icons.chevron_right_rounded, size: 18.sp, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4-Side Multi-Color Animated Border Stat Tiles
  // ---------------------------------------------------------------------------
  Widget _buildStatsGrid(SellerController controller) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildAnimatedStatTile(
                label: 'Total Listed',
                count: '${controller.myListingsCount.value}',
                icon: Icons.apartment_rounded,
                iconBg: const Color(0xFFDCFCE7),
                iconColor: const Color(0xFF16A34A),
                colors: SellerStatPalettes.palette1,
                phaseOffset: 0.0,
                onTap: () => onNavigateTab?.call(1),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _buildAnimatedStatTile(
                label: 'Total Inquiries',
                count: '${controller.buyerInterestCount.value}',
                icon: Icons.chat_bubble_outline_rounded,
                iconBg: const Color(0xFFE0F2FE),
                iconColor: const Color(0xFF0284C7),
                colors: SellerStatPalettes.palette2,
                phaseOffset: 0.25,
                onTap: () => onNavigateTab?.call(3),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(
              child: _buildAnimatedStatTile(
                label: 'Site Visits',
                count: '${controller.siteVisitsCount.value}',
                icon: Icons.directions_walk_rounded,
                iconBg: const Color(0xFFFEF3C7),
                iconColor: const Color(0xFFD97706),
                colors: SellerStatPalettes.palette3,
                phaseOffset: 0.50,
                onTap: () => onNavigateTab?.call(3),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _buildAnimatedStatTile(
                label: 'Active Offers',
                count: '${controller.offersToReviewCount.value}',
                icon: Icons.local_offer_outlined,
                iconBg: const Color(0xFFEDE9FE),
                iconColor: const Color(0xFF7C3AED),
                colors: SellerStatPalettes.palette4,
                phaseOffset: 0.75,
                onTap: () => onNavigateTab?.call(3),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAnimatedStatTile({
    required String label,
    required String count,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required List<Color> colors,
    required double phaseOffset,
    required VoidCallback onTap,
  }) {
    return MultiColorAnimatedBorderCard(
      colors: colors,
      phaseOffset: phaseOffset,
      borderRadius: 18,
      borderWidth: 2.0,
      padding: EdgeInsets.all(14.r),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.all(6.r),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, color: iconColor, size: 16.sp),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Text(
            count,
            style: GoogleFonts.poppins(
              fontSize: 20.sp,
              fontWeight: FontWeight.w800,
              color: _navy,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupedMenuCard(List<_SellerMenuItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: const Color(0xFFE5EFEA), width: 1.0),
        boxShadow: AppDecorations.cardShadow,
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isLast = index == items.length - 1;
          return Column(
            children: [
              InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.vertical(
                  top: index == 0 ? Radius.circular(20.r) : Radius.zero,
                  bottom: isLast ? Radius.circular(20.r) : Radius.zero,
                ),
                child: Padding(
                  padding:
                  EdgeInsets.symmetric(horizontal: 14.w, vertical: 13.h),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(8.r),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF5F1),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Icon(item.icon, color: _darkGreen, size: 19.sp),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Text(
                          item.title,
                          style: GoogleFonts.poppins(
                            fontSize: 12.5.sp,
                            fontWeight: FontWeight.w700,
                            color: _navy,
                          ),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          size: 20.sp, color: AppColors.textSecondary),
                    ],
                  ),
                ),
              ),
              if (!isLast)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: const Color(0xFFF1F5F9),
                  indent: 52.w,
                  endIndent: 14.w,
                ),
            ],
          );
        }),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showLogoutConfirmationDialog(context);
    if (!confirmed || !context.mounted) return;

    Get.offAllNamed(AppRoutes.chooseRole);
    AppToast.showSuccess('Logged out successfully');

    unawaited(() async {
      try {
        await Get.find<AuthController>().logout();
      } catch (_) {}
      try {
        await AccountService.instance.clearAllSessionData();
      } catch (_) {}
    }());
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final deleted = await DeleteAccountDialog.show(
      context,
      roleName: 'Seller',
      onConfirmDelete: (reason) async {
        await AccountService.instance.deleteAccount(reason: reason);
        await AccountService.instance.clearAllSessionData();
      },
    );

    if (deleted == true) {
      Get.offAllNamed(AppRoutes.chooseRole);
      Future.delayed(const Duration(milliseconds: 300), () {
        Get.snackbar(
          'Account Deleted',
          'Account deleted successfully.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: const Color(0xFF0F172A),
          colorText: Colors.white,
          margin: const EdgeInsets.all(16),
        );
      });
    }
  }

  void _showPhotoPickerSheet(
      BuildContext context, SellerController controller) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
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
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                'Change Profile Photo',
                style: GoogleFonts.poppins(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1E293B),
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                'Choose a photo from your gallery or take a new one',
                style: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  color: const Color(0xFF64748B),
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        Navigator.pop(ctx);
                        final picker = ImagePicker();
                        final image = await picker.pickImage(
                            source: ImageSource.camera, imageQuality: 85);
                        if (image != null) {
                          await controller.updateSellerAvatar(image.path);
                          if (context.mounted) {
                            AppToast.success(
                                context, 'Profile photo updated successfully!');
                          }
                        }
                      },
                      borderRadius: BorderRadius.circular(16.r),
                      child: AppDottedBorder(
                        radius: 16.r,
                        color: AppColors.primary,
                        backgroundColor: const Color(0xFFF8FAF9),
                        padding: EdgeInsets.symmetric(
                            vertical: 20.h, horizontal: 8.w),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: const BoxDecoration(
                                color: Color(0xFFEAF5F1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.camera_alt_rounded,
                                  color: AppColors.primary, size: 24.sp),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              'Take Photo',
                              style: GoogleFonts.poppins(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1E293B)),
                            ),
                            Text('Camera',
                                style: GoogleFonts.poppins(
                                    fontSize: 10.sp,
                                    color: const Color(0xFF64748B))),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        Navigator.pop(ctx);
                        final picker = ImagePicker();
                        final image = await picker.pickImage(
                            source: ImageSource.gallery, imageQuality: 85);
                        if (image != null) {
                          await controller.updateSellerAvatar(image.path);
                          if (context.mounted) {
                            AppToast.success(
                                context, 'Profile photo updated successfully!');
                          }
                        }
                      },
                      borderRadius: BorderRadius.circular(16.r),
                      child: AppDottedBorder(
                        radius: 16.r,
                        color: const Color(0xFF173554),
                        backgroundColor: const Color(0xFFF8FAFC),
                        padding: EdgeInsets.symmetric(
                            vertical: 20.h, horizontal: 8.w),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE8EEF5),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.photo_library_rounded,
                                  color: const Color(0xFF173554), size: 24.sp),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              'Choose Gallery',
                              style: GoogleFonts.poppins(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1E293B)),
                            ),
                            Text('PNG, JPG',
                                style: GoogleFonts.poppins(
                                    fontSize: 10.sp,
                                    color: const Color(0xFF64748B))),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
            ],
          ),
        );
      },
    );
  }
}

class _SellerMenuItem {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _SellerMenuItem({
    required this.icon,
    required this.title,
    required this.onTap,
  });
}

class SellerPartnerDetailsScreen extends StatelessWidget {
  const SellerPartnerDetailsScreen({
    super.key,
    required this.partnerName,
    required this.partnerPhone,
    this.partnerAvatarUrl,
    this.partnerVerified = false,
    required this.properties,
    this.onOpenMyProperties,
  });

  final String partnerName;
  final String partnerPhone;
  final String? partnerAvatarUrl;
  final bool partnerVerified;
  final List<dynamic> properties;
  final VoidCallback? onOpenMyProperties;

  static const Color _navy = Color(0xFF0C233B);
  static const Color _darkGreen = Color(0xFF065F46);

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'P';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _formatPrice(num? price) {
    if (price == null || price <= 0) return 'Price on Request';
    final d = price.toDouble();
    if (d >= 10000000) return '₹ ${(d / 10000000).toStringAsFixed(2)} Cr';
    if (d >= 100000) return '₹ ${(d / 100000).toStringAsFixed(1)} Lakh';
    if (d >= 1000) return '₹ ${(d / 1000).toStringAsFixed(1)} K';
    return '₹ ${d.toStringAsFixed(0)}';
  }

  Future<void> _call(String phone) async {
    if (phone.trim().isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone.trim());
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final liveCount = properties.where((p) => p.stage == SellerPropertyStage.live).length;
    final otherCount = properties.length - liveCount;

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      body: Column(
        children: [
          // Deep Emerald Header
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              16.w,
              MediaQuery.of(context).padding.top + 10.h,
              16.w,
              22.h,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF053B2E), Color(0xFF0A5C4A)],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(24.r)),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Get.back(),
                  child: Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20.sp),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Partner Details',
                        style: GoogleFonts.poppins(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Assigned properties & status',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5.sp,
                          color: const Color(0xFFD1FAE5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: EdgeInsets.all(16.w),
              children: [
                // Partner Summary Card
                Container(
                  padding: EdgeInsets.all(14.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18.r),
                    border: Border.all(color: const Color(0xFFE5EFEA)),
                    boxShadow: AppDecorations.cardShadow,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48.w,
                            height: 48.w,
                            decoration: const BoxDecoration(
                              color: Color(0xFFD1FAE5),
                              shape: BoxShape.circle,
                            ),
                            child: ClipOval(
                              child: (partnerAvatarUrl != null && partnerAvatarUrl!.isNotEmpty)
                                  ? ImageCase(
                                      url: partnerAvatarUrl,
                                      width: 48.w,
                                      height: 48.w,
                                      fit: BoxFit.cover,
                                      fallbackIcon: Icons.person,
                                    )
                                  : Center(
                                      child: Text(
                                        _initials(partnerName),
                                        style: GoogleFonts.poppins(
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w800,
                                          color: _darkGreen,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        partnerName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.poppins(
                                          fontSize: 15.sp,
                                          fontWeight: FontWeight.w700,
                                          color: _navy,
                                        ),
                                      ),
                                    ),
                                    if (partnerVerified) ...[
                                      SizedBox(width: 5.w),
                                      Icon(Icons.verified_rounded, size: 15.sp, color: _darkGreen),
                                    ],
                                  ],
                                ),
                                if (partnerPhone.isNotEmpty) ...[
                                  SizedBox(height: 2.h),
                                  Row(
                                    children: [
                                      Icon(Icons.phone_android_rounded,
                                          size: 12.sp, color: AppColors.textSecondary),
                                      SizedBox(width: 4.w),
                                      Text(
                                        partnerPhone,
                                        style: GoogleFonts.poppins(
                                          fontSize: 12.sp,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (partnerPhone.isNotEmpty)
                            InkWell(
                              onTap: () => _call(partnerPhone),
                              borderRadius: BorderRadius.circular(50.r),
                              child: Container(
                                padding: EdgeInsets.all(10.w),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE8F3EF),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.call_rounded, size: 18.sp, color: _darkGreen),
                              ),
                            ),
                        ],
                      ),
                      SizedBox(height: 14.h),
                      Row(
                        children: [
                          _statBox('Assigned\nProperties', '${properties.length}', Icons.apartment_rounded),
                          SizedBox(width: 8.w),
                          _statBox('Live\nListings', '$liveCount', Icons.check_circle_outline_rounded),
                          SizedBox(width: 8.w),
                          _statBox('In Review\n/ Draft', '$otherCount', Icons.pending_actions_rounded),
                        ],
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 18.h),
                Row(
                  children: [
                    Icon(Icons.apartment_rounded, size: 18.sp, color: _darkGreen),
                    SizedBox(width: 6.w),
                    Text(
                      'Assigned Properties (${properties.length})',
                      style: GoogleFonts.poppins(
                        fontSize: 14.5.sp,
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),

                ...properties.map((prop) {
                  final loc = [
                    (prop.locality ?? '').toString().trim(),
                    (prop.city ?? '').toString().trim(),
                  ].where((s) => s.isNotEmpty).join(', ');
                  final priceText = _formatPrice(prop.price);
                  final bhk = (prop.bedrooms ?? prop.category ?? '').toString().trim();
                  final area = (prop.area ?? '').toString().trim();

                  return GestureDetector(
                    onTap: () {
                      Get.back();
                      onOpenMyProperties?.call();
                    },
                    child: Container(
                      margin: EdgeInsets.only(bottom: 12.h),
                      padding: EdgeInsets.all(10.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: AppDecorations.cardShadow,
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12.r),
                            child: ImageCase(
                              url: prop.imageUrl,
                              width: 88.w,
                              height: 82.w,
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
                                  prop.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13.5.sp,
                                    fontWeight: FontWeight.w700,
                                    color: _navy,
                                  ),
                                ),
                                if (loc.isNotEmpty) ...[
                                  SizedBox(height: 2.h),
                                  Text(
                                    loc,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.sp,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                                SizedBox(height: 4.h),
                                Text(
                                  priceText,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13.5.sp,
                                    fontWeight: FontWeight.w800,
                                    color: _darkGreen,
                                  ),
                                ),
                                if (bhk.isNotEmpty || area.isNotEmpty) ...[
                                  SizedBox(height: 5.h),
                                  Wrap(
                                    spacing: 6.w,
                                    runSpacing: 4.h,
                                    children: [
                                      if (bhk.isNotEmpty) _miniChip(Icons.bed_outlined, bhk),
                                      if (area.isNotEmpty) _miniChip(Icons.square_foot_rounded, area),
                                    ],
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 6.w),
        decoration: BoxDecoration(
          color: const Color(0xFFF6FAF8),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: const Color(0xFFE2EDE7)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16.sp, color: _darkGreen),
            SizedBox(height: 4.h),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 9.5.sp,
                color: AppColors.textSecondary,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniChip(IconData icon, String text) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.sp, color: _darkGreen),
          SizedBox(width: 4.w),
          Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 10.sp,
              fontWeight: FontWeight.w600,
              color: _navy,
            ),
          ),
        ],
      ),
    );
  }
}