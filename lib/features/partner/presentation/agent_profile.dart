import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/routes/app_transitions.dart';
import '../../../core/services/account_service.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/widgets/app_dotted_border.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/delete_account_dialog.dart';
import '../../../core/widgets/logout_confirmation_dialog.dart';
import '../controllers/partner_home_controller.dart';
import 'credit_wallet_screen.dart';
import 'partner_bottom_sheets.dart';
import 'widgets/partner_ui.dart';

class AgentProfileScreen extends StatelessWidget {
  const AgentProfileScreen({super.key});

  static const Color _navy = Color(0xFF0C233B);
  static const Color _darkGreen = Color(0xFF065F46);
  static const Color _mintBorder = Color(0xFFD5EEE2);

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    final c = ensurePartnerHomeController();
    if (c.myPromotions.isEmpty || c.properties.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (c.myPromotions.isEmpty) c.loadMyPromotions(silent: true);
        if (c.properties.isEmpty) c.loadProperties(silent: true);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      body: RefreshIndicator(
        color: _darkGreen,
        onRefresh: () async {
          await Future.wait([
            c.loadPartnerProfile(),
            c.loadCredits(),
            c.loadLeads(),
            c.loadProperties(),
            c.loadTasks(),
            c.loadMyPromotions(silent: true),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: AppLayout.tabShellBottom(context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 12.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: StaggeredSlideEntrance(
                  index: 0,
                  child: _buildProfileIdentityCard(context, c),
                ),
              ),
              SizedBox(height: 14.h),

              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Credit Wallet Shortcut Card
                    StaggeredSlideEntrance(
                      index: 1,
                      child: GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          AppPageTransitions.smoothRoute(
                            const CreditWalletScreen(),
                          ),
                        ),
                        child: Container(
                          padding: EdgeInsets.all(14.w),
                          decoration: BoxDecoration(
                            border: Border.all(color: _mintBorder),
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18.r),
                            boxShadow: PartnerShadows.card,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(10.w),
                                decoration: BoxDecoration(
                                  color: PartnerColors.goldSoft,
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: PartnerColors.gold,
                                  size: 22.sp,
                                ),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Credit Wallet',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.bold,
                                        color: _navy,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Obx(
                                          () => Text(
                                        '${c.creditBalance.value} Credits Available',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: _darkGreen,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ElevatedButton(
                                onPressed: () => showTopUpCreditsSheet(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _darkGreen,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14.w,
                                    vertical: 8.h,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                  ),
                                  elevation: 0,
                                ),
                                child: Text(
                                  '+ Top Up',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    SizedBox(height: 12.h),

                    // Digital Business Card Shortcut Card
                    StaggeredSlideEntrance(
                      index: 2,
                      child: GestureDetector(
                        onTap: () => Get.toNamed(AppRoutes.partnerDigitalCard),
                        child: Container(
                          padding: EdgeInsets.all(14.w),
                          decoration: BoxDecoration(
                            border: Border.all(color: _mintBorder),
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18.r),
                            boxShadow: PartnerShadows.card,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(10.w),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F3EF),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Icon(
                                  Icons.badge_outlined,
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
                                      'My Digital Business Card',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.bold,
                                        color: _navy,
                                      ),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      'Customize & share your verified profile',
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        color: const Color(0xFF5B6B7C),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 11.w,
                                  vertical: 6.h,
                                ),
                                decoration: BoxDecoration(
                                  color: _darkGreen,
                                  borderRadius: BorderRadius.circular(14.r),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.share_rounded,
                                      size: 12.sp,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 4.w),
                                    Text(
                                      'Share',
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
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

                    SizedBox(height: 12.h),

                    // Profile & Property Boosting Shortcut Card
                    StaggeredSlideEntrance(
                      index: 3,
                      child: GestureDetector(
                        onTap: () => Get.toNamed(
                          AppRoutes.boostProperty,
                          arguments: {'initialTabIndex': 1},
                        ),
                        child: Container(
                          padding: EdgeInsets.all(14.w),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFD6E4FF)),
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18.r),
                            boxShadow: PartnerShadows.card,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(10.w),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDF5FF),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Icon(
                                  Icons.rocket_launch_rounded,
                                  color: const Color(0xFF2563EB),
                                  size: 22.sp,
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
                                            'Boost Profile & Listings',
                                            softWrap: true,
                                            style: TextStyle(
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.bold,
                                              color: _navy,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 6.w),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 6.w,
                                            vertical: 2.h,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF2563EB)
                                                .withValues(alpha: 0.1),
                                            borderRadius:
                                            BorderRadius.circular(6.r),
                                          ),
                                          child: Text(
                                            'HOT',
                                            style: TextStyle(
                                              fontSize: 9.sp,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF2563EB),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      'Get 5x more views and priority client inquiries',
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        color: const Color(0xFF5B6B7C),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 11.w,
                                  vertical: 6.h,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB),
                                  borderRadius: BorderRadius.circular(14.r),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.bolt_rounded,
                                      size: 12.sp,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 4.w),
                                    Text(
                                      'Boost',
                                      style: TextStyle(
                                        fontSize: 11.5.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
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

                    SizedBox(height: 18.h),

                    // Partner Activity (3 Multi-Color Animated Counters)
                    Text(
                      'Partner Activity',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Obx(() {
                      final dash = c.leadsDashboard.value;
                      final totalLeads = dash?.totalLeads ?? c.leads.length;
                      final totalProps = c.properties.length;
                      final totalVisits = c.visits.length;

                      return Row(
                        children: [
                          _activityCounter(
                            'Leads Handled',
                            '$totalLeads',
                            _darkGreen,
                            SellerStatPalettes.palette1,
                            0.0,
                            onTap: () => c.goToTab(1),
                          ),
                          SizedBox(width: 8.w),
                          _activityCounter(
                            'Properties',
                            '$totalProps',
                            const Color(0xFF0284C7),
                            SellerStatPalettes.palette2,
                            0.33,
                            onTap: () => c.goToTab(2),
                          ),
                          SizedBox(width: 8.w),
                          _activityCounter(
                            'Site Visits',
                            '$totalVisits',
                            const Color(0xFFD97706),
                            SellerStatPalettes.palette3,
                            0.66,
                            onTap: () => c.goToTab(3),
                          ),
                        ],
                      );
                    }),

                    SizedBox(height: 18.h),

                    // Verified Reputation (3 columns)
                    Obx(() {
                      final profile = c.partnerProfile.value;
                      final responseTime =
                      (profile?.responseTime.isNotEmpty == true)
                          ? profile!.responseTime
                          : '< 15 mins';
                      const verificationRate = '100% Verified';

                      return Container(
                        padding: EdgeInsets.all(14.w),
                        decoration: BoxDecoration(
                          border: Border.all(color: _mintBorder),
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18.r),
                          boxShadow: PartnerShadows.card,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Verified Reputation',
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.w800,
                                color: _navy,
                              ),
                            ),
                            SizedBox(height: 12.h),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _reputationCol(
                                  responseTime,
                                  'Response Time',
                                  Icons.timer_outlined,
                                ),
                                Container(
                                  width: 1,
                                  height: 36.h,
                                  color: _mintBorder,
                                ),
                                _reputationCol(
                                  verificationRate,
                                  'Verification',
                                  Icons.verified_outlined,
                                ),
                                Container(
                                  width: 1,
                                  height: 36.h,
                                  color: _mintBorder,
                                ),
                                Builder(
                                  builder: (_) {
                                    final boostedCount = c.boostedPropertiesCount;
                                    return InkWell(
                                      onTap: () => Get.toNamed(
                                        AppRoutes.boostProperty,
                                        arguments: {'initialTabIndex': 3},
                                      ),
                                      child: _reputationCol(
                                        '$boostedCount Active',
                                        'Boosted Properties',
                                        Icons.rocket_launch_rounded,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),

                    SizedBox(height: 18.h),

                    // Professional & KYC Details Card
                    Obx(() {
                      final profile = c.partnerProfile.value;
                      final name = c.partnerName.value.isNotEmpty
                          ? c.partnerName.value
                          : (profile?.name.isNotEmpty == true ? profile!.name : 'Partner');
                      final phone = c.partnerPhone.value.isNotEmpty
                          ? c.partnerPhone.value
                          : (profile?.phone.isNotEmpty == true ? profile!.phone : 'Not Provided');
                      final email = c.partnerEmail.value.isNotEmpty
                          ? c.partnerEmail.value
                          : (profile?.email.isNotEmpty == true ? profile!.email : 'Not Provided');
                      final formattedId = c.partnerDisplayId.value.isNotEmpty
                          ? c.partnerDisplayId.value
                          : (profile?.partnerCode.isNotEmpty == true ? profile!.partnerCode : '—');

                      final accType = c.isTeamOwner.value
                          ? 'Channel Partner Agency / Team'
                          : ((profile != null && profile.accountTypeLabel.isNotEmpty)
                              ? profile.accountTypeLabel
                              : 'Individual Channel Partner');

                      final rawRole = (profile?.raw['role'] ??
                              profile?.raw['teamRole'] ??
                              profile?.raw['role_in_team'] ??
                              'partner')
                          .toString()
                          .toLowerCase()
                          .trim();

                      String roleLabel;
                      if (rawRole == 'agency_owner' || rawRole == 'agency_admin' || rawRole == 'team_owner') {
                        roleLabel = 'Agency Owner';
                      } else if (rawRole == 'subagent' || rawRole == 'sub_agent') {
                        roleLabel = 'Sub-Agent';
                      } else if (rawRole == 'partner' || rawRole == 'agent') {
                        roleLabel = c.isTeamOwner.value ? 'Agency Owner' : 'Channel Partner';
                      } else {
                        roleLabel = rawRole.toUpperCase();
                      }

                      final opAreas = (profile != null && profile.displayLocation.isNotEmpty)
                          ? profile.displayLocation
                          : (profile?.city.isNotEmpty == true
                              ? profile!.city
                              : 'Operating Region');
                      final city = profile?.city ?? '';
                      final state = profile?.state ?? '';
                      final cityState = [city, state].where((e) => e.trim().isNotEmpty).join(', ');
                      final officeAddr = (profile?.officeAddress.isNotEmpty == true)
                          ? profile!.officeAddress
                          : (opAreas.isNotEmpty ? opAreas : 'Registered on file');
                      final pincode = (profile?.pincode.isNotEmpty == true)
                          ? profile!.pincode
                          : 'Not Provided';

                      return Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          border: Border.all(color: _mintBorder),
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18.r),
                          boxShadow: PartnerShadows.card,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Profile Details',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w800,
                                    color: _navy,
                                  ),
                                ),
                                const PartnerStatusChip(
                                  label: 'Verified',
                                  tone: PartnerTone.success,
                                  icon: Icons.verified_user_rounded,
                                  dense: true,
                                ),
                              ],
                            ),

                            // Section 1: Account & User Details
                            _subSectionHeader(Icons.person_pin_circle_outlined, 'Account & User Details'),
                            _detailRow('Account Type', accType),
                            _detailRow('User Role', roleLabel),
                            _detailRow('Partner Code', formattedId),
                            _detailRow('Full Name', name),
                            _detailRow('Mobile Phone', phone),
                            _detailRow('Email Address', email),

                            const Divider(color: Color(0xFFE2E8F0), height: 18),

                            // Section 2: Territory & Location Details
                            _subSectionHeader(Icons.map_outlined, 'Territory & Service Location'),
                            _detailRow('Operating Territory', opAreas),
                            if (cityState.isNotEmpty)
                              _detailRow('City & State', cityState),
                            _detailRow('Office Address', officeAddr),
                            if (pincode != 'Not Provided')
                              _detailRow('PIN Code', pincode),
                          ],
                        ),
                      );
                    }),

                    SizedBox(height: 18.h),

                    // Account Actions Grouped Card
                    Obx(
                          () => Column(
                        children: [
                          _buildGroupedMenuCard([
                            if (c.isTeamOwner.value)
                              _PartnerMenuItem(
                                title: 'Team Management & Sub-Agents',
                                icon: Icons.groups_outlined,
                                onTap: () =>
                                    Get.toNamed(AppRoutes.partnerTeam),
                              ),
                            _PartnerMenuItem(
                              title: 'Partner Helpdesk & Support',
                              icon: Icons.headset_mic_outlined,
                              onTap: () {
                                AppToast.showInfo(
                                    'Support: support@diginiwas.com | Mon-Sat 9 AM - 7 PM');
                              },
                            ),
                            _PartnerMenuItem(
                              title: 'Deal Success Fee & Credit Guidelines',
                              icon: Icons.calculate_outlined,
                              onTap: () =>
                                  Get.toNamed(AppRoutes.creditGuidelines),
                            ),
                            _PartnerMenuItem(
                              title: 'Partner Policy & Fee Structure',
                              icon: Icons.policy_outlined,
                              onTap: () =>
                                  Get.toNamed(AppRoutes.creditGuidelines),
                            ),
                          ]),
                          SizedBox(height: 16.h),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final confirmed =
                                await showLogoutConfirmationDialog(context);
                                if (confirmed == true) {
                                  c.logout();
                                }
                              },
                              icon: const Icon(
                                Icons.logout_rounded,
                                color: Color(0xFFD64545),
                              ),
                              label: Text(
                                'Log Out',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFD64545),
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                side: const BorderSide(
                                  color: Color(0xFFFCA5A5),
                                ),
                                padding: EdgeInsets.symmetric(vertical: 12.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14.r),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 10.h),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _confirmDeleteAccount(context, c),
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                color: Color(0xFFC73A3A),
                              ),
                              label: Text(
                                'Delete Account',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFC73A3A),
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                side: const BorderSide(
                                  color: Color(0xFFFECACA),
                                ),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileIdentityCard(
      BuildContext context,
      PartnerHomeController c,
      ) {
    return Obx(() {
      final profile = c.partnerProfile.value;
      final name = c.partnerName.value.isNotEmpty
          ? c.partnerName.value
          : (profile?.name.isNotEmpty == true ? profile!.name : 'Partner');
      final isVerified = c.isVerifiedPartner.value;

      final formattedId = c.partnerDisplayId.value.isNotEmpty
          ? c.partnerDisplayId.value
          : (profile?.partnerCode.isNotEmpty == true ? profile!.partnerCode : '—');

      final territoryText = (profile != null && profile.displayLocation.isNotEmpty)
          ? profile.displayLocation
          : (profile?.city.isNotEmpty == true
              ? profile!.city
              : 'Operating Location');
      final isAgency = c.isTeamOwner.value;
      final agencyTitle = (profile?.agencyName.isNotEmpty == true)
          ? profile!.agencyName
          : 'Partner Agency / Team';

      final activeProfileBoost = c.myPromotions.firstWhereOrNull((p) =>
          (p.isPartnerPromotion ||
              p.targetType.toUpperCase() == 'PARTNER' ||
              p.promotionType.toUpperCase().contains('PARTNER')) &&
          p.isActive &&
          !p.isExpired);
      final isProfileBoosted = c.isPartnerProfileBoosted.value || activeProfileBoost != null;

      return Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          border: Border.all(color: _mintBorder),
          color: Colors.white,
          borderRadius: BorderRadius.circular(22.r),
          boxShadow: [
            BoxShadow(
              color: _navy.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => _showChangeProfilePicSheet(context, c),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Builder(
                    builder: (_) {
                      final pic = c.partnerProfilePic.value;
                      ImageProvider? img;
                      if (pic.isNotEmpty) {
                        if (pic.startsWith('http')) {
                          img = CachedNetworkImageProvider(pic);
                        } else {
                          final f = File(pic);
                          if (f.existsSync()) {
                            img = FileImage(f);
                          }
                        }
                      }
                      return CircleAvatar(
                        radius: 32.r,
                        backgroundColor: PartnerColors.brandTint,
                        backgroundImage: img,
                        child: img == null
                            ? Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'P',
                          style: TextStyle(
                            fontSize: 24.sp,
                            fontWeight: FontWeight.bold,
                            color: _darkGreen,
                          ),
                        )
                            : null,
                      );
                    },
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: EdgeInsets.all(5.w),
                      decoration: BoxDecoration(
                        color: _darkGreen,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 11.sp,
                      ),
                    ),
                  ),
                  if (isProfileBoosted)
                    Positioned(
                      left: -2,
                      top: -6,
                      child: Container(
                        padding: EdgeInsets.all(3.w),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFD97706), width: 1.5),
                          boxShadow: const [
                            BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
                          ],
                        ),
                        child: Text(
                          '👑',
                          style: TextStyle(fontSize: 13.sp),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isProfileBoosted) ...[
                    Container(
                      margin: EdgeInsets.only(bottom: 4.h),
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFD97706), Color(0xFFB45309)],
                        ),
                        borderRadius: BorderRadius.circular(6.r),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 1)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('👑', style: TextStyle(fontSize: 10.sp)),
                          SizedBox(width: 4.w),
                          Text(
                            'TOP PARTNER • PROFILE BOOSTED',
                            style: TextStyle(
                              fontSize: 8.5.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: PartnerText.title(16.5),
                          softWrap: true,
                        ),
                      ),
                      SizedBox(width: 6.w),
                      PartnerStatusChip(
                        label: isVerified
                            ? 'Verified Partner'
                            : 'Registered Partner',
                        tone: isVerified
                            ? PartnerTone.success
                            : PartnerTone.neutral,
                        icon: isVerified
                            ? Icons.verified_rounded
                            : Icons.pending_outlined,
                        dense: true,
                      ),
                    ],
                  ),
                  if (isAgency) ...[
                    SizedBox(height: 3.h),
                    Row(
                      children: [
                        Icon(
                          Icons.corporate_fare_rounded,
                          size: 13.sp,
                          color: const Color(0xFF0A5C4A),
                        ),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            agencyTitle,
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0A5C4A),
                            ),
                            softWrap: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                  SizedBox(height: 3.h),
                  Text(
                    'ID: $formattedId • $territoryText',
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Container(
                        width: 7.w,
                        height: 7.w,
                        decoration: BoxDecoration(
                          color: isVerified
                              ? const Color(0xFF129B6C)
                              : const Color(0xFFD9961F),
                          shape: BoxShape.circle,
                        ),
                      ),
                      SizedBox(width: 5.w),
                      Text(
                        isVerified
                            ? 'Active • Available for Visits'
                            : 'Application Active',
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: isVerified
                              ? const Color(0xFF129B6C)
                              : const Color(0xFFB7791F),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  void _confirmDeleteAccount(
      BuildContext context,
      PartnerHomeController c,
      ) async {
    final deleted = await DeleteAccountDialog.show(
      context,
      roleName: 'Partner',
      onConfirmDelete: (reason) async {
        await AccountService.instance.deleteAccount(reason: reason);
        await AccountService.instance.clearAllSessionData();
      },
    );

    if (deleted == true) {
      if (Get.isRegistered<PartnerHomeController>()) {
        Get.delete<PartnerHomeController>(force: true);
      }
      Get.offAllNamed(AppRoutes.chooseRole);
      Future.delayed(const Duration(milliseconds: 300), () {
        AppToast.showSuccess('Account deleted successfully.');
      });
    }
  }

  Widget _activityCounter(
      String label,
      String value,
      Color color,
      List<Color> borderColors,
      double phaseOffset, {
        VoidCallback? onTap,
      }) {
    return Expanded(
      child: MultiColorAnimatedBorderCard(
        colors: borderColors,
        phaseOffset: phaseOffset,
        borderRadius: 16,
        borderWidth: 1.9,
        backgroundColor: Colors.white,
        padding: EdgeInsets.symmetric(vertical: 11.h, horizontal: 6.w),
        onTap: onTap,
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            SizedBox(height: 3.h),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5.sp,
                fontWeight: FontWeight.w600,
                color: PartnerColors.textSecondary,
              ),
              textAlign: TextAlign.center,
              softWrap: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _reputationCol(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 18.sp, color: _darkGreen),
        SizedBox(height: 4.h),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.sp,
            fontWeight: FontWeight.bold,
            color: _navy,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          label,
          style: TextStyle(fontSize: 10.sp, color: PartnerColors.textSecondary),
        ),
      ],
    );
  }

  Widget _subSectionHeader(IconData icon, String title) {
    return Padding(
      padding: EdgeInsets.only(top: 8.h, bottom: 8.h),
      child: Row(
        children: [
          Icon(icon, size: 14.sp, color: _darkGreen),
          SizedBox(width: 6.w),
          Text(
            title,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
              color: _navy,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String title, String val) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120.w,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12.sp,
                color: PartnerColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              val,
              style: TextStyle(
                fontSize: 12.sp,
                color: _navy,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupedMenuCard(List<_PartnerMenuItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(color: _mintBorder, width: 1.0),
        boxShadow: PartnerShadows.card,
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isLast = index == items.length - 1;
          return Column(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: item.onTap,
                  borderRadius: BorderRadius.vertical(
                    top: index == 0 ? Radius.circular(22.r) : Radius.zero,
                    bottom: isLast ? Radius.circular(22.r) : Radius.zero,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F3EF),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            item.icon,
                            color: _darkGreen,
                            size: 18.sp,
                          ),
                        ),
                        SizedBox(width: 14.w),
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                              color: _navy,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13.sp,
                          color: PartnerColors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!isLast)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: const Color(0xFFF1F3F5),
                  indent: 54.w,
                  endIndent: 16.w,
                ),
            ],
          );
        }),
      ),
    );
  }

  void _showChangeProfilePicSheet(
      BuildContext context,
      PartnerHomeController c,
      ) {
    showModalBottomSheet(
      context: context,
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
              SizedBox(height: 16.h),
              Text(
                'Change Profile Photo',
                style: TextStyle(
                  fontSize: 16.5.sp,
                  fontWeight: FontWeight.bold,
                  color: _navy,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                'Upload a professional headshot for your verified agent badge',
                style: TextStyle(
                  fontSize: 11.5.sp,
                  color: PartnerColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        Navigator.pop(ctx);
                        try {
                          final picker = ImagePicker();
                          final photo = await picker.pickImage(
                            source: ImageSource.camera,
                            maxWidth: 800,
                            maxHeight: 800,
                            imageQuality: 85,
                          );
                          if (photo != null) {
                            await c.updateProfilePicture(photo.path);
                            AppToast.showSuccess(
                                'Profile photo updated successfully.');
                          }
                        } catch (e) {
                          AppToast.showError('Could not access camera: $e');
                        }
                      },
                      borderRadius: BorderRadius.circular(16.r),
                      child: AppDottedBorder(
                        radius: 16.r,
                        color: _darkGreen,
                        backgroundColor: const Color(0xFFF8FAF9),
                        padding: EdgeInsets.symmetric(
                          vertical: 20.h,
                          horizontal: 8.w,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE8F3EF),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                color: _darkGreen,
                                size: 24.sp,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              'Take Photo',
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                fontWeight: FontWeight.bold,
                                color: _navy,
                              ),
                            ),
                            Text(
                              'Camera',
                              style: TextStyle(
                                fontSize: 10.5.sp,
                                color: PartnerColors.textSecondary,
                              ),
                            ),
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
                        try {
                          final picker = ImagePicker();
                          final photo = await picker.pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 800,
                            maxHeight: 800,
                            imageQuality: 85,
                          );
                          if (photo != null) {
                            await c.updateProfilePicture(photo.path);
                            AppToast.showSuccess(
                                'Profile photo updated successfully.');
                          }
                        } catch (e) {
                          AppToast.showError('Could not access gallery: $e');
                        }
                      },
                      borderRadius: BorderRadius.circular(16.r),
                      child: AppDottedBorder(
                        radius: 16.r,
                        color: const Color(0xFF3B7DD8),
                        backgroundColor: const Color(0xFFF8FAFC),
                        padding: EdgeInsets.symmetric(
                          vertical: 20.h,
                          horizontal: 8.w,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.r),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE9F0FB),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.photo_library_rounded,
                                color: const Color(0xFF3B7DD8),
                                size: 24.sp,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              'Choose Gallery',
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                fontWeight: FontWeight.bold,
                                color: _navy,
                              ),),
                            Text(
                              'PNG, JPG',
                              style: TextStyle(
                                fontSize: 10.5.sp,
                                color: PartnerColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Obx(() {
                if (c.partnerProfilePic.value.isEmpty) {
                  return const SizedBox.shrink();
                }
                return ListTile(
                  leading: Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: const Color(0xFFD64545),
                      size: 20.sp,
                    ),
                  ),
                  title: Text(
                    'Remove Photo',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFD64545),
                    ),
                  ),
                  subtitle: Text(
                    'Revert back to default avatar initials',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: PartnerColors.textSecondary,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await c.removeProfilePicture();
                    AppToast.showInfo(
                        'Profile photo reverted to default avatar.');
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartnerMenuItem {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _PartnerMenuItem({
    required this.title,
    required this.icon,
    required this.onTap,
  });
}