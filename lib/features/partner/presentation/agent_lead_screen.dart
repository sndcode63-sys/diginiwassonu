import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/seller_animated_widgets.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_pill_search_bar.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../features/partner/controllers/partner_home_controller.dart';
import '../../../features/partner/models/partner_models.dart';
import 'partner_bottom_sheets.dart';
import 'widgets/partner_ui.dart';

class AgentLeadsScreen extends StatefulWidget {
  const AgentLeadsScreen({super.key});

  @override
  State<AgentLeadsScreen> createState() => _AgentLeadsScreenState();
}

class _AgentLeadsScreenState extends State<AgentLeadsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final RxString _searchQuery = ''.obs;
  Timer? _searchDebounce;

  static const Color _navy = Color(0xFF0C233B);
  static const Color _darkGreen = Color(0xFF065F46);
  static const Color _mintBorder = Color(0xFFD5EEE2);

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      final trimmed = raw.trim();
      if (_searchQuery.value != trimmed) {
        _searchQuery.value = trimmed;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = ensurePartnerHomeController();
      c.loadCreditSettings();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _makeCall(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) {
      Get.snackbar('Contact', 'No phone number available for this lead.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final uri = Uri.parse('tel:$cleanPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        Get.snackbar('Call', 'Unable to initiate call to $cleanPhone',
            snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      Get.snackbar('Call Error', e.toString(),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  Future<void> _openWhatsApp(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      Get.snackbar('Contact', 'No phone number available for this lead.',
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    final waPhone = digits.length == 10 ? '91$digits' : digits;
    final uri = Uri.parse('https://wa.me/$waPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        Get.snackbar('WhatsApp', 'Could not open WhatsApp.',
            snackPosition: SnackPosition.BOTTOM);
      }
    } catch (e) {
      Get.snackbar('WhatsApp Error', e.toString(),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    final c = ensurePartnerHomeController();
    if (c.leads.isEmpty && !c.leadsLoading.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        c.loadLeads(silent: true);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF8),
      body: Obx(() {
        final dash = c.leadsDashboard.value;
        final allLeads = c.filteredLeads;
        final q = _searchQuery.value.toLowerCase();
        final leads = q.isEmpty
            ? allLeads
            : allLeads
            .where((l) =>
        l.buyerName.toLowerCase().contains(q) ||
            l.propertyTitle.toLowerCase().contains(q) ||
            l.phone.contains(q) ||
            l.location.toLowerCase().contains(q))
            .toList();
        final availableLeads = c.leads.where((l) => !l.isUnlocked).toList();
        final unlockedLeads = c.leads.where((l) => l.isUnlocked).toList();
        final availableCount = (dash != null && dash.available > 0)
            ? dash.available
            : availableLeads.length;
        final unlockedCount = (dash != null && dash.unlocked > 0)
            ? dash.unlocked
            : unlockedLeads.length;
        final siteVisitsCount = (dash != null && dash.visitPlanned > 0)
            ? dash.visitPlanned
            : c.visits.length;
        final leadViewedCount = c.leads
            .where((l) =>
                l.status.toLowerCase().contains('view') ||
                l.raw['status']?.toString().toLowerCase() == 'lead_viewed')
            .length;
        final leadRequestedCount = c.leads
            .where((l) =>
                l.status.toLowerCase().contains('request') ||
                l.raw['status']?.toString().toLowerCase() == 'lead_requested')
            .length;

        return RefreshIndicator(
          onRefresh: c.loadLeads,
          color: _darkGreen,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Credit Banner
                      StaggeredSlideEntrance(
                        index: 0,
                        child: _creditBanner(context, c),
                      ),

                      SizedBox(height: 14.h),

                      // 3 Multi-Color Animated Metric Counters
                      StaggeredSlideEntrance(
                        index: 1,
                        child: Row(
                          children: [
                            _counter(
                              'New Leads',
                              '$availableCount',
                              Icons.person_search_outlined,
                              _darkGreen,
                              const Color(0xFFDCFCE7),
                              SellerStatPalettes.palette1,
                              0.0,
                              onTap: () => c.leadsTab.value = 'Available',
                            ),
                            SizedBox(width: 8.w),
                            _counter(
                              'Unlocked',
                              '$unlockedCount',
                              Icons.lock_open_rounded,
                              const Color(0xFF0284C7),
                              const Color(0xFFE0F2FE),
                              SellerStatPalettes.palette2,
                              0.33,
                              onTap: () => c.leadsTab.value = 'Unlocked',
                            ),
                            SizedBox(width: 8.w),
                            _counter(
                              'Site Visits',
                              '$siteVisitsCount',
                              Icons.directions_walk_rounded,
                              const Color(0xFFD97706),
                              const Color(0xFFFEF3C7),
                              SellerStatPalettes.palette3,
                              0.66,
                              onTap: () => c.leadsTab.value = 'Visit Planned',
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: 14.h),

                      // Floating Search Bar
                      AppPillSearchBar(
                        controller: _searchCtrl,
                        hintText:
                        'Search leads by buyer name, phone, or title...',
                        onChanged: _onSearchChanged,
                        onClear: () {
                          _searchDebounce?.cancel();
                          _searchQuery.value = '';
                        },
                      ),

                      SizedBox(height: 14.h),

                      // Filter Tabs
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const ClampingScrollPhysics(),
                        child: Row(
                          children: [
                            _filterTab(c, 'Available', availableCount),
                            SizedBox(width: 8.w),
                            _filterTab(c, 'Unlocked', unlockedCount),
                            SizedBox(width: 8.w),
                            _filterTab(c, 'Lead Viewed', leadViewedCount),
                            SizedBox(width: 8.w),
                            _filterTab(c, 'Lead Requested', leadRequestedCount),
                            SizedBox(width: 8.w),
                            _refundClaimsChip(context, c),
                          ],
                        ),
                      ),

                      SizedBox(height: 16.h),
                    ],
                  ),
                ),
              ),
              if (c.leadsLoading.value)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16.w,
                    8.h,
                    16.w,
                    AppLayout.tabShellBottom(context),
                  ),
                  sliver: SliverToBoxAdapter(
                    child: ShimmerGroup(
                      child: Column(
                        children: List.generate(
                          3,
                          (_) => Padding(
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: ShimmerBox(
                              height: 130.h,
                              width: double.infinity,
                              borderRadius: 18.r,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else if (leads.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16.w,
                    0,
                    16.w,
                    AppLayout.tabShellBottom(context),
                  ),
                  sliver: SliverToBoxAdapter(child: _emptyLeadsState(context)),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16.w,
                    0,
                    16.w,
                    AppLayout.tabShellBottom(context),
                  ),
                  sliver: SliverList.builder(
                    itemCount: leads.length,
                    itemBuilder: (_, i) => StaggeredSlideEntrance(
                      index: i > 6 ? 6 : i + 2,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 14.h),
                        child: _dynamicLeadCard(context, c, leads[i]),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _creditBanner(BuildContext context, PartnerHomeController c) {
    return Container(
      width: double.infinity,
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
              size: 22.sp,
              color: PartnerColors.gold,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      '${c.creditBalance.value}',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                    SizedBox(width: 4.w),
                    Flexible(
                      child: Text(
                        'Credits Available',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w600,
                          color: PartnerColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 2.h),
                GestureDetector(
                  onTap: () => Get.toNamed(AppRoutes.creditGuidelines),
                  child: Row(
                    children: [
                      Flexible(
                        child: Obx(
                              () => Text(
                            'Unlock lead: ${c.leadUnlockCost.value} Credits',
                            style: TextStyle(
                              fontSize: 10.5.sp,
                              color: _darkGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 3.w),
                      Icon(
                        Icons.info_outline_rounded,
                        size: 12.sp,
                        color: _darkGreen,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          ElevatedButton(
            onPressed: () => showTopUpCreditsSheet(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: _darkGreen,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
              ),
            ),
            child: Text(
              '+ Top Up',
              style: TextStyle(fontSize: 11.5.sp, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _counter(
      String label,
      String value,
      IconData icon,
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
              padding: EdgeInsets.all(6.w),
              decoration: BoxDecoration(
                color: bgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 15.sp, color: textColor),
            ),
            SizedBox(height: 5.h),
            Text(
              value,
              style: TextStyle(
                fontSize: 15.5.sp,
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
                fontSize: 9.2.sp,
                fontWeight: FontWeight.w600,
                color: PartnerColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterTab(PartnerHomeController c, String tab, int count) {
    final selected = c.leadsTab.value.toLowerCase() == tab.toLowerCase() ||
        (tab == 'Lead Viewed' &&
            c.leadsTab.value.toLowerCase().contains('view')) ||
        (tab == 'Lead Requested' &&
            c.leadsTab.value.toLowerCase().contains('request'));
    return GestureDetector(
      onTap: () => c.leadsTab.value = tab,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: selected ? _darkGreen : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: selected ? _darkGreen : _mintBorder,
          ),
          boxShadow: selected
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
            fontWeight: selected ? FontWeight.bold : FontWeight.w600,
            color: selected ? Colors.white : _navy,
          ),
        ),
      ),
    );
  }

  Widget _emptyLeadsState(BuildContext context) {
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
              Icons.person_search_rounded,
              size: 36.sp,
              color: _darkGreen,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            'No Buyer Leads Yet',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: _navy,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            'When prospective buyers inquire about properties in your territory, verified leads will show up here.',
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

  Widget _dynamicLeadCard(
      BuildContext context,
      PartnerHomeController c,
      PartnerLead lead,
      ) {
    final unlocked = lead.isUnlocked;
    void openCard() {
      if (!unlocked) {
        _confirmAndUnlockLead(context, c, lead);
      } else {
        _showLeadDetailSheet(context, c, lead);
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: _mintBorder, width: 1.0),
        boxShadow: PartnerShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: openCard,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 12.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PartnerIconChip(
                      icon: unlocked
                          ? Icons.person_rounded
                          : Icons.lock_outline_rounded,
                      color: unlocked ? PartnerColors.success : _darkGreen,
                      background: unlocked
                          ? PartnerColors.successTint
                          : PartnerColors.brandTint,
                      size: 42,
                      iconSize: 21,
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            unlocked
                                ? '${lead.buyerName} • ${lead.phone}'
                                : lead.propertyTitle,
                            softWrap: true,
                            style: PartnerText.title(14),
                          ),
                          SizedBox(height: 6.h),
                          Wrap(
                            spacing: 6.w,
                            runSpacing: 4.h,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              unlocked
                                  ? const PartnerStatusChip(
                                label: 'Unlocked',
                                tone: PartnerTone.success,
                                icon: Icons.lock_open_rounded,
                                dense: true,
                              )
                                  : const PartnerStatusChip(
                                label: 'Verified inquiry',
                                tone: PartnerTone.brand,
                                icon: Icons.verified_rounded,
                                dense: true,
                              ),
                              if (lead.status.trim().isNotEmpty)
                                PartnerStatusChip(
                                  label: lead.status,
                                  tone: PartnerTone.neutral,
                                  dense: true,
                                ),
                              if (unlocked && lead.createdAt != null)
                                PartnerStatusChip(
                                  label: DateFormat('dd MMM yyyy, hh:mm a')
                                      .format(lead.createdAt!.toLocal()),
                                  icon: Icons.schedule_rounded,
                                  tone: PartnerTone.neutral,
                                  dense: true,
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
          ),
          Container(
            margin: EdgeInsets.symmetric(horizontal: 14.w),
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF6FAF8),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _leadInfo(
                    Icons.location_on_outlined,
                    'Location',
                    lead.location,
                  ),
                ),
                Container(width: 1, height: 28.h, color: _mintBorder),
                SizedBox(width: 12.w),
                Expanded(
                  child: _leadInfo(
                    Icons.account_balance_wallet_outlined,
                    'Price',
                    lead.formattedTotalPrice,
                  ),
                ),
              ],
            ),
          ),
          if (lead.formattedPricePerArea != null)
            Padding(
              padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 0),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: PartnerColors.brandTint,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: _mintBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.square_foot_rounded,
                        size: 14.sp, color: _darkGreen),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: Text(
                        lead.formattedPricePerArea!,
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w700,
                          color: _darkGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (lead.lastConversationNote.isNotEmpty ||
              lead.canEditLastConversation)
            _lastConversationSection(context, c, lead),
          if (lead.refundClaim != null || lead.canSubmitRefundClaim)
            _refundClaimSection(context, c, lead),
          SizedBox(height: 12.h),
          Padding(
            padding: EdgeInsets.fromLTRB(14.w, 0, 14.w, 14.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                unlocked
                    ? _unlockedLeadActions(context, c, lead)
                    : _lockedLeadActions(context, c, lead),
                Obx(() {
                  if (!c.isTeamOwner.value) return const SizedBox.shrink();
                  final isAssigned = lead.raw['allocatedSubPartner'] != null ||
                      lead.raw['allocatedToSubPartner'] != null ||
                      (lead.raw['subPartnerId']?.toString().isNotEmpty == true);
                  return Padding(
                    padding: EdgeInsets.only(top: 8.h),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => showAllocateLeadSheet(context, lead: lead),
                            icon: Icon(Icons.group_add_outlined, size: 15.sp, color: _darkGreen),
                            label: Text(
                              isAssigned ? 'Reassign Sub-Agent' : 'Assign to Sub-Agent',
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
                            ),
                          ),
                        ),
                        if (isAssigned) ...[
                          SizedBox(width: 8.w),
                          OutlinedButton(
                            onPressed: () => c.removeLeadSubPartnerAllocation(lead),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
                              side: BorderSide(color: Colors.red.shade300),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                            ),
                            child: Text(
                              'Unassign',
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

  Widget _leadInfo(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16.sp, color: PartnerColors.textTertiary),
        SizedBox(width: 6.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: PartnerText.body(
                  9.5,
                  color: PartnerColors.textTertiary,
                  weight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 1.h),
              Text(
                value.trim().isEmpty ? '—' : value,
                softWrap: true,
                style: PartnerText.body(
                  11.5,
                  color: _navy,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _lockedLeadActions(
      BuildContext context,
      PartnerHomeController c,
      PartnerLead lead,
      ) {
    return SizedBox(
      width: double.infinity,
      child: Obx(() {
        final cost =
        lead.unlockCost > 0 ? lead.unlockCost : c.leadUnlockCost.value;
        return ElevatedButton.icon(
          onPressed: c.unlockLoading.value
              ? null
              : () => _confirmAndUnlockLead(context, c, lead),
          icon: Icon(Icons.lock_open_rounded, size: 16.sp, color: Colors.white),
          label: Text(
            'Unlock Contact • $cost Credits',
            style: TextStyle(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _darkGreen,
            padding: EdgeInsets.symmetric(vertical: 12.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18.r),
            ),
            elevation: 0,
          ),
        );
      }),
    );
  }

  void _confirmAndUnlockLead(
      BuildContext context,
      PartnerHomeController c,
      PartnerLead lead,
      ) {
    final cost = lead.unlockCost > 0 ? lead.unlockCost : c.leadUnlockCost.value;
    final currentBalance = c.creditBalance.value;

    if (currentBalance < cost) {
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 28.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(height: 20.h),
              Container(
                width: 60.r,
                height: 60.r,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF4E5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 30.sp,
                  color: const Color(0xFFD97706),
                ),
              ),
              SizedBox(height: 14.h),
              Text(
                'Insufficient Credits',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: _navy,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                'You have $currentBalance Credits in your wallet. Unlocking this buyer lead requires $cost Credits.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: PartnerColors.textSecondary,
                  height: 1.4,
                ),
              ),
              SizedBox(height: 22.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showTopUpCreditsSheet(context);
                  },
                  icon: Icon(
                    Icons.add_card_rounded,
                    size: 18.sp,
                    color: Colors.white,
                  ),
                  label: Text(
                    'Top Up Wallet',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _darkGreen,
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              SizedBox(height: 10.h),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: PartnerColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
            ),
            SizedBox(height: 18.h),
            Row(
              children: [
                Container(
                  width: 44.r,
                  height: 44.r,
                  decoration: BoxDecoration(
                    color: PartnerColors.brandTint,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    Icons.lock_open_rounded,
                    size: 22.sp,
                    color: _darkGreen,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unlock Buyer Lead',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        'Contact number & details will be permanently revealed.',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          color: PartnerColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),
            Container(
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lead.propertyTitle,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 13.sp,
                        color: PartnerColors.textSecondary,
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        lead.location.isNotEmpty ? lead.location : 'Varanasi',
                        style: TextStyle(
                          fontSize: 11.5.sp,
                          color: PartnerColors.textSecondary,
                        ),
                      ),
                      if (lead.budget.isNotEmpty) ...[
                        const Text(
                          ' • ',
                          style: TextStyle(color: PartnerColors.textSecondary),
                        ),
                        Text(
                          lead.budget,
                          style: TextStyle(
                            fontSize: 11.5.sp,
                            fontWeight: FontWeight.w600,
                            color: _darkGreen,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 14.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Lead Unlock Cost:',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: PartnerColors.textSecondary,
                    ),
                  ),
                  Text(
                    '$cost Credits',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.bold,
                      color: _darkGreen,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Remaining Balance:',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      color: PartnerColors.textSecondary,
                    ),
                  ),
                  Text(
                    '${currentBalance - cost} Credits',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF16A34A),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 14.sp,
                  color: PartnerColors.success,
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    '100% Guarantee: If contact is fake/unreachable, credits are refundable.',
                    style: TextStyle(
                      fontSize: 10.5.sp,
                      color: PartnerColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 20.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                        color: PartnerColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      c.unlockLead(lead);
                    },
                    icon: Icon(
                      Icons.lock_open_rounded,
                      size: 16.sp,
                      color: Colors.white,
                    ),
                    label: Text(
                      'Confirm & Unlock ($cost)',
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
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      elevation: 0,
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

  Widget _unlockedLeadActions(
      BuildContext context,
      PartnerHomeController c,
      PartnerLead lead,
      ) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 38.h,
            child: ElevatedButton.icon(
              onPressed: () => _makeCall(lead.phone),
              icon: Icon(
                Icons.phone_rounded,
                size: 15.sp,
                color: Colors.white,
              ),
              label: Text(
                'Call',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _darkGreen,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: SizedBox(
            height: 38.h,
            child: OutlinedButton.icon(
              onPressed: () => _openWhatsApp(lead.phone),
              icon: SvgPicture.asset(
                'assets/icons/whatsapp.svg',
                width: 16.sp,
                height: 16.sp,
              ),
              label: Text(
                'WhatsApp',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  color: _darkGreen,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: _darkGreen, width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showLeadRefundDialog(
      BuildContext context,
      PartnerHomeController c,
      PartnerLead lead,
      ) {
    String selectedReason = 'Buyer contact unreachable or switched off';
    String customRemarks = '';
    final cost = lead.unlockCost > 0 ? lead.unlockCost : c.leadUnlockCost.value;

    final reasons = [
      'Buyer contact unreachable or switched off',
      'Invalid or wrong phone number',
      'Buyer already purchased / rented elsewhere',
      'Did not make this property inquiry (Wrong lead)',
      'Duplicate lead inquiry',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          padding: EdgeInsets.fromLTRB(
            20.w,
            14.h,
            20.w,
            24.h + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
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
                  SizedBox(height: 16.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Claim Lead Credit Refund',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(context),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    'Lead: ${lead.buyerName.isNotEmpty ? lead.buyerName : "Buyer"} (${lead.propertyTitle.isNotEmpty ? lead.propertyTitle : "Property"})',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: _darkGreen,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'If this contact was fake or unreachable, $cost credits will be auto-refunded to your wallet under DigiNiwas 100% Guarantee.',
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: PartnerColors.textSecondary,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Text(
                    'Select Refund Reason',
                    style: TextStyle(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.bold,
                      color: _navy,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  ...reasons.map((r) {
                    final isSel = selectedReason == r;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedReason = r),
                      child: Container(
                        margin: EdgeInsets.only(bottom: 6.h),
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 10.h,
                        ),
                        decoration: BoxDecoration(
                          color: isSel
                              ? const Color(0xFFE8F3EF)
                              : const Color(0xFFF6F8FA),
                          borderRadius: BorderRadius.circular(10.r),
                          border: Border.all(
                            color: isSel ? _darkGreen : const Color(0xFFE3E8ED),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isSel
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 16.sp,
                              color: isSel ? _darkGreen : Colors.grey,
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Text(
                                r,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: isSel
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                  color: isSel ? _darkGreen : _navy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  SizedBox(height: 10.h),
                  TextField(
                    onChanged: (v) => customRemarks = v,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Additional remarks / message (optional)',
                      hintStyle: TextStyle(
                        fontSize: 12.sp,
                        color: PartnerColors.textTertiary,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: EdgeInsets.all(12.w),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10.r),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10.r),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10.r),
                        borderSide: const BorderSide(color: _darkGreen),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        final notes = customRemarks.trim();
                        final finalReason = notes.isNotEmpty
                            ? '$selectedReason ($notes)'
                            : (selectedReason.isNotEmpty
                            ? selectedReason
                            : 'Buyer contact unreachable or switched off');
                        await c.requestCreditRefund(
                          credits: cost,
                          reason: finalReason,
                          relatedTransactionId: lead.id,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE11D48),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        'Claim $cost Credits Refund',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showScheduleVisitDialog(
      BuildContext context,
      PartnerHomeController c, {
        required String buyerName,
        required String propertyTitle,
        String? buyerId,
        String? propertyId,
      }) {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    String selectedSlot = '11:00 AM';
    String? chosenPropertyId = (propertyId != null && propertyId.isNotEmpty)
        ? propertyId
        : (c.properties.isNotEmpty ? c.properties.first.id : null);
    final notesCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          padding: EdgeInsets.fromLTRB(
            20.w,
            14.h,
            20.w,
            24.h + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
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
                    SizedBox(height: 16.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Schedule Site Visit',
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.bold,
                            color: _navy,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(context),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'Buyer: $buyerName • $propertyTitle',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: _darkGreen,
                        fontWeight: FontWeight.w600,
                      ),
                      softWrap: true,
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      'Visit Date',
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate,
                          firstDate: DateTime.now(),
                          lastDate:
                          DateTime.now().add(const Duration(days: 60)),
                          builder: (context, child) => Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.light(
                                primary: Color(0xFF065F46),
                                onPrimary: Colors.white,
                                onSurface: Color(0xFF0C233B),
                              ),
                            ),
                            child: child!,
                          ),
                        );
                        if (picked != null) {
                          setModalState(() => selectedDate = picked);
                        }
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 11.h,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F8FA),
                          borderRadius: BorderRadius.circular(10.r),
                          border: Border.all(color: const Color(0xFFE3E8ED)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 16.sp,
                              color: _darkGreen,
                            ),
                            SizedBox(width: 8.w),
                            Text(
                              DateFormat('EEEE, dd MMMM yyyy')
                                  .format(selectedDate),
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                fontWeight: FontWeight.w600,
                                color: _navy,
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.edit_calendar_outlined,
                              size: 16.sp,
                              color: PartnerColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      'Select Preferred Time Slot',
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 6.h,
                      children: [
                        '10:00 AM',
                        '11:30 AM',
                        '02:00 PM',
                        '04:30 PM',
                        '06:00 PM',
                      ].map((slot) {
                        final isSel = selectedSlot == slot;
                        return ChoiceChip(
                          label: Text(slot),
                          selected: isSel,
                          onSelected: (val) {
                            if (val) setModalState(() => selectedSlot = slot);
                          },
                          labelStyle: TextStyle(
                            fontSize: 11.5.sp,
                            color: isSel ? Colors.white : PartnerColors.ink,
                            fontWeight:
                            isSel ? FontWeight.bold : FontWeight.normal,
                          ),
                          selectedColor: _darkGreen,
                        );
                      }).toList(),
                    ),
                    if (propertyId == null && c.properties.isNotEmpty) ...[
                      SizedBox(height: 14.h),
                      Text(
                        'Select Property for Visit',
                        style: TextStyle(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F8FA),
                          borderRadius: BorderRadius.circular(10.r),
                          border: Border.all(color: const Color(0xFFE3E8ED)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton(
                            value: chosenPropertyId,
                            isExpanded: true,
                            items: c.properties.map((p) {
                              return DropdownMenuItem(
                                value: p.id,
                                child: Text(
                                  '${p.title} (${p.city})',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: _navy,
                                  ),
                                  softWrap: true,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(
                                        () => chosenPropertyId = val);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: 14.h),
                    Text(
                      'Special Visit Instructions / Notes',
                      style: TextStyle(
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    TextField(
                      controller: notesCtrl,
                      decoration: InputDecoration(
                        hintText:
                        'e.g. Buyer interested in seeing club house & parking spot',
                        hintStyle: TextStyle(
                          fontSize: 11.5.sp,
                          color: PartnerColors.textTertiary,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF6F8FA),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10.r),
                          borderSide:
                          const BorderSide(color: Color(0xFFE3E8ED)),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 10.h,
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          final targetPropId = chosenPropertyId ?? propertyId;
                          if (targetPropId == null || targetPropId.isEmpty) {
                            Get.snackbar(
                              'Property Required',
                              'Please link a property to schedule this site visit.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }
                          Navigator.pop(context);
                          await c.createVisitRequest(
                            propertyId: targetPropId,
                            buyerId: buyerId,
                            requestedVisitAt: selectedDate,
                            notes:
                            '${notesCtrl.text.trim()} (Time: $selectedSlot)',
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _darkGreen,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          'Confirm & Schedule Visit',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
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

  // ==================== PDF API v1: Refund Claims, Notes & Detail ====================

  Widget _refundClaimsChip(BuildContext context, PartnerHomeController c) {
    return GestureDetector(
      onTap: () => _showMyRefundClaimsSheet(context, c),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: _mintBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.assignment_return_outlined,
                size: 14.sp, color: _darkGreen),
            SizedBox(width: 5.w),
            Text(
              'Refund Claims',
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: _darkGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lastConversationSection(
    BuildContext context,
    PartnerHomeController c,
    PartnerLead lead,
  ) {
    final hasNote = lead.lastConversationNote.isNotEmpty;
    final updatedAt = lead.lastConversationAt;
    return Container(
      margin: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 0),
      padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.sticky_note_2_outlined, size: 16.sp, color: _darkGreen),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasNote ? 'Last Note' : 'No conversation note yet',
                  style: TextStyle(
                    fontSize: 10.5.sp,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF475569),
                  ),
                ),
                if (hasNote) ...[
                  SizedBox(height: 2.h),
                  Text(
                    lead.lastConversationNote,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFF0F172A),
                      height: 1.35,
                    ),
                  ),
                ],
                if (updatedAt != null) ...[
                  SizedBox(height: 3.h),
                  Text(
                    DateFormat('dd MMM yyyy, hh:mm a')
                        .format(updatedAt.toLocal()),
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (lead.canEditLastConversation)
            TextButton(
              onPressed: () => _showEditLastNoteSheet(context, c, lead),
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                hasNote ? 'Edit' : 'Add Note',
                style: TextStyle(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w700,
                  color: _darkGreen,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _refundClaimSection(
    BuildContext context,
    PartnerHomeController c,
    PartnerLead lead,
  ) {
    final claim = lead.refundClaim;
    if (claim != null) {
      Color bg;
      Color fg;
      String label;
      IconData icon;
      if (claim.isApproved) {
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        label = 'Refund Approved • +${claim.refundedCredits} credits';
        icon = Icons.check_circle_outline_rounded;
      } else if (claim.isRejected) {
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        label = 'Refund Rejected';
        icon = Icons.cancel_outlined;
      } else {
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        label = 'Refund Under Review (${claim.creditsClaimed} credits)';
        icon = Icons.hourglass_top_rounded;
      }

      return Container(
        margin: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 0),
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15.sp, color: fg),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
            if (claim.isRejected && claim.adminRemarks.isNotEmpty) ...[
              SizedBox(height: 3.h),
              Text(
                'Remark: ${claim.adminRemarks}',
                style: TextStyle(fontSize: 11.sp, color: fg),
              ),
            ],
          ],
        ),
      );
    }

    if (!lead.canSubmitRefundClaim) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _showRefundClaimSheet(context, c, lead),
          icon: Icon(Icons.report_problem_outlined,
              size: 14.sp, color: const Color(0xFFB45309)),
          label: Text(
            'Claim Refund (Invalid Lead)',
            style: TextStyle(
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFB45309),
            ),
          ),
          style: TextButton.styleFrom(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ),
    );
  }

  void _showLeadDetailSheet(
    BuildContext context,
    PartnerHomeController c,
    PartnerLead initialLead,
  ) {
    final Rx<PartnerLead> leadRx = initialLead.obs;
    final RxBool loadingDetail = true.obs;

    c.fetchLeadDetail(initialLead).then((fresh) {
      if (fresh != null) leadRx.value = fresh;
      loadingDetail.value = false;
    });

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18.w, 12.h, 18.w, 20.h),
          child: Obx(() {
            final l = leadRx.value;
            return SingleChildScrollView(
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
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.buyerName,
                          style: PartnerText.title(17),
                        ),
                      ),
                      if (loadingDetail.value)
                        SizedBox(
                          width: 16.w,
                          height: 16.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _darkGreen,
                          ),
                        ),
                    ],
                  ),
                  if (l.leadCode.isNotEmpty) ...[
                    SizedBox(height: 2.h),
                    Text(
                      'Lead ID: ${l.leadCode}',
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  SizedBox(height: 12.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(12.r),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6FAF8),
                      borderRadius: BorderRadius.circular(14.r),
                      border: Border.all(color: _mintBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.propertyTitle,
                          style: TextStyle(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF062B49),
                          ),
                        ),
                        if (l.location.isNotEmpty) ...[
                          SizedBox(height: 4.h),
                          Text(
                            l.location,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                        SizedBox(height: 8.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l.formattedTotalPrice.isNotEmpty
                                  ? l.formattedTotalPrice
                                  : 'Price on request',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w800,
                                color: _darkGreen,
                              ),
                            ),
                            if (l.formattedPricePerArea != null)
                              Text(
                                l.formattedPricePerArea!,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF062B49),
                                ),
                              ),
                          ],
                        ),
                        if (l.areaValue != null && l.areaUnit.isNotEmpty) ...[
                          SizedBox(height: 4.h),
                          Text(
                            '${l.areaType.isNotEmpty ? '${l.areaType}: ' : ''}${l.areaValue} ${l.areaUnit}',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              color: const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),
                  if (l.lastConversationNote.isNotEmpty ||
                      l.canEditLastConversation)
                    _lastConversationSection(ctx, c, l),
                  if (l.refundClaim != null || l.canSubmitRefundClaim)
                    _refundClaimSection(ctx, c, l),
                  SizedBox(height: 12.h),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  void _showEditLastNoteSheet(
    BuildContext context,
    PartnerHomeController c,
    PartnerLead lead,
  ) {
    final noteCtrl = TextEditingController(text: lead.lastConversationNote);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          18.w,
          14.h,
          18.w,
          MediaQuery.of(ctx).viewInsets.bottom + 20.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Last Conversation Note', style: PartnerText.title(16)),
            SizedBox(height: 4.h),
            Text(
              'Saves/replaces the latest note (max 2,000 characters).',
              style: TextStyle(
                fontSize: 11.5.sp,
                color: const Color(0xFF64748B),
              ),
            ),
            SizedBox(height: 12.h),
            TextField(
              controller: noteCtrl,
              maxLines: 4,
              maxLength: 2000,
              decoration: InputDecoration(
                hintText: 'e.g. Buyer requested a call on Friday.',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.r),
                  borderSide: const BorderSide(color: _darkGreen, width: 1.5),
                ),
              ),
            ),
            SizedBox(height: 10.h),
            Obx(() {
              final saving = c.noteSaving.value;
              return ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final text = noteCtrl.text.trim();
                        if (text.isEmpty) {
                          AppToast.error('Please enter a non-empty note.');
                          return;
                        }
                        final ok = await c.saveLastConversationNote(
                          lead,
                          note: text,
                        );
                        if (ok && ctx.mounted) Navigator.of(ctx).pop();
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _darkGreen,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Save Note',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showRefundClaimSheet(
    BuildContext context,
    PartnerHomeController c,
    PartnerLead lead,
  ) {
    final reasonCtrl = TextEditingController();
    final detailsCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          18.w,
          14.h,
          18.w,
          MediaQuery.of(ctx).viewInsets.bottom + 20.h,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Claim Invalid Lead Refund', style: PartnerText.title(16)),
              SizedBox(height: 4.h),
              Text(
                'Refund amount is calculated automatically from your original unlock debit. One claim per debit.',
                style: TextStyle(
                  fontSize: 11.5.sp,
                  color: const Color(0xFF64748B),
                ),
              ),
              SizedBox(height: 12.h),
              TextField(
                controller: reasonCtrl,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: 'Reason *',
                  hintText: 'e.g. Buyer contact number is incorrect',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
              SizedBox(height: 8.h),
              TextField(
                controller: detailsCtrl,
                maxLines: 3,
                maxLength: 2000,
                decoration: InputDecoration(
                  labelText: 'Additional details (optional)',
                  hintText: 'e.g. Called twice; number is not assigned.',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
              SizedBox(height: 10.h),
              Obx(() {
                final busy = c.refundSubmitting.value;
                return ElevatedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final reason = reasonCtrl.text.trim();
                          if (reason.isEmpty) {
                            AppToast.error('Please enter a refund reason.');
                            return;
                          }
                          final ok = await c.submitRefundClaim(
                            lead,
                            reason: reason,
                            details: detailsCtrl.text.trim(),
                          );
                          if (ok && ctx.mounted) Navigator.of(ctx).pop();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB45309),
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Submit Refund Claim',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _showMyRefundClaimsSheet(
    BuildContext context,
    PartnerHomeController c,
  ) {
    final RxString statusFilter = 'All'.obs;
    c.loadMyRefundClaims();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => Padding(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              Text('My Refund Claims', style: PartnerText.title(17)),
              SizedBox(height: 10.h),
              Obx(() {
                const statuses = ['All', 'Pending', 'Approved', 'Rejected'];
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: statuses.map((st) {
                      final active = statusFilter.value == st;
                      return Padding(
                        padding: EdgeInsets.only(right: 8.w),
                        child: ChoiceChip(
                          label: Text(st),
                          selected: active,
                          selectedColor: _darkGreen,
                          labelStyle: TextStyle(
                            color: active ? Colors.white : _darkGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.sp,
                          ),
                          onSelected: (_) {
                            statusFilter.value = st;
                            c.loadMyRefundClaims(status: st);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                );
              }),
              SizedBox(height: 10.h),
              Expanded(
                child: Obx(() {
                  if (c.refundClaimsLoading.value) {
                    return AppSkeleton.list(
                      count: 4,
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                    );
                  }
                  final items = c.refundClaims;
                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        'No refund claims found.',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    controller: scrollCtrl,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => SizedBox(height: 10.h),
                    itemBuilder: (_, i) {
                      final claim = items[i];
                      final color = claim.isApproved
                          ? const Color(0xFF15803D)
                          : claim.isRejected
                              ? const Color(0xFFB91C1C)
                              : const Color(0xFFB45309);
                      final tint = claim.isApproved
                          ? const Color(0xFFDCFCE7)
                          : claim.isRejected
                              ? const Color(0xFFFEE2E2)
                              : const Color(0xFFFEF3C7);
                      return Container(
                        padding: EdgeInsets.all(12.r),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  claim.leadId.isNotEmpty
                                      ? claim.leadId
                                      : 'Lead Refund',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF062B49),
                                  ),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 8.w, vertical: 3.h),
                                  decoration: BoxDecoration(
                                    color: tint,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    claim.isPending
                                        ? 'Under Review'
                                        : claim.status,
                                    style: TextStyle(
                                      fontSize: 10.5.sp,
                                      fontWeight: FontWeight.w700,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 5.h),
                            Text(
                              claim.reason,
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: const Color(0xFF334155),
                              ),
                            ),
                            SizedBox(height: 6.h),
                            Text(
                              claim.isApproved
                                  ? 'Refunded: ${claim.refundedCredits} credits'
                                  : 'Claimed: ${claim.creditsClaimed} credits',
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.w700,
                                color: color,
                              ),
                            ),
                            if (claim.adminRemarks.isNotEmpty) ...[
                              SizedBox(height: 4.h),
                              Text(
                                'Admin remark: ${claim.adminRemarks}',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}