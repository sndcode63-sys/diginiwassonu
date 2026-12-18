import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/app_layout.dart';
import '../controllers/partner_home_controller.dart';
import 'partner_bottom_sheets.dart';
import 'widgets/deal_success_fee_calculator.dart';

import 'widgets/partner_ui.dart';
class CreditGuidelinesScreen extends StatefulWidget {
  const CreditGuidelinesScreen({super.key});

  @override
  State<CreditGuidelinesScreen> createState() => _CreditGuidelinesScreenState();
}

class _CreditGuidelinesScreenState extends State<CreditGuidelinesScreen> {
  // Refund Dialog State
  String _selectedRefundReason = 'Buyer contact unreachable or switched off';
  String _customRefundRemarks = '';
  bool _isGeneratingPdf = false;

  final List<String> _refundReasons = [
    'Buyer contact unreachable or switched off',
    'Invalid or wrong phone number',
    'Buyer already purchased / rented elsewhere',
    'Did not make this property inquiry (Wrong lead)',
    'Duplicate lead inquiry',
  ];

  void _showRefundDialog(BuildContext context, PartnerHomeController c) {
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
          padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 24.h + MediaQuery.of(context).viewInsets.bottom),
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
                SizedBox(height: 16.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Claim 100% Credit Refund',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0B1B2E),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                SizedBox(height: 6.h),
                Text(
                  'If an unlocked buyer contact was invalid or unreachable, ${c.leadUnlockCost.value} credits will be auto-refunded to your wallet under DigiNiwas 100% Guarantee.',
                  style: TextStyle(fontSize: 11.5.sp, color: PartnerColors.textSecondary, height: 1.3),
                ),
                SizedBox(height: 14.h),
                Text(
                  'Select Refund Reason',
                  style: TextStyle(fontSize: 12.5.sp, fontWeight: FontWeight.bold, color: const Color(0xFF0B1B2E)),
                ),
                SizedBox(height: 8.h),
                ..._refundReasons.map((r) {
                  final isSel = _selectedRefundReason == r;
                  return GestureDetector(
                    onTap: () => setModalState(() => _selectedRefundReason = r),
                    child: Container(
                      margin: EdgeInsets.only(bottom: 6.h),
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                      decoration: BoxDecoration(
                        color: isSel ? const Color(0xFFE8F3EF) : const Color(0xFFF6F8FA),
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(
                          color: isSel ? const Color(0xFF0A5C4A) : const Color(0xFFE3E8ED),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSel ? Icons.radio_button_checked : Icons.radio_button_off,
                            size: 16.sp,
                            color: isSel ? const Color(0xFF0A5C4A) : Colors.grey,
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Text(
                              r,
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: isSel ? FontWeight.w600 : FontWeight.normal,
                                color: isSel ? const Color(0xFF0A5C4A) : const Color(0xFF0B1B2E),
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
                  onChanged: (v) => _customRefundRemarks = v,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Additional remarks / message (optional)',
                    hintStyle: TextStyle(fontSize: 12.sp, color: PartnerColors.textTertiary),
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
                      borderSide: const BorderSide(color: Color(0xFF0A5C4A)),
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(context);
                      final notes = _customRefundRemarks.trim();
                      final finalReason = notes.isNotEmpty
                          ? '$_selectedRefundReason ($notes)'
                          : (_selectedRefundReason.isNotEmpty
                              ? _selectedRefundReason
                              : 'Buyer contact unreachable or switched off');
                      await c.requestCreditRefund(
                        credits: c.leadUnlockCost.value,
                        reason: finalReason,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A5C4A),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      elevation: 0,
                    ),
                    child: Text(
                      'Submit Refund Request (${c.leadUnlockCost.value} Credits)',
                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      PartnerTheme(child: Builder(builder: _partnerBody));

  Widget _partnerBody(BuildContext context) {
    final c = ensurePartnerHomeController();

    return Scaffold(
      backgroundColor: PartnerColors.canvas,
      appBar: PartnerRectangleAppBar(
        title: 'Credit Guidelines & Rules',
        subtitle: 'क्रेडिट कैसे काम करता है • DigiNiwas Partner',
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
            onPressed: () {
              Get.snackbar(
                'DigiNiwas Partner Policy',
                '0% Platform Fee on your own self-sourced listings. Disclosed service fee applies only to assigned properties.',
                snackPosition: SnackPosition.BOTTOM,
                backgroundColor: const Color(0xFF1F3447),
                colorText: Colors.white,
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, AppLayout.pageBottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Brand Banner
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(18.w),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1F3447), Color(0xFF1E3343)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18.r),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1F3447).withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(6.w),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3FCFA6).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Icon(Icons.stars_rounded, color: const Color(0xFF3FCFA6), size: 20.sp),
                            ),
                            SizedBox(width: 8.w),
                            Text(
                              'DIGINIWAS CREDITS',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF3FCFA6),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(
                            'Digital भी, Genuine भी',
                            style: TextStyle(
                              fontSize: 10.sp,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      'Grow Your Real Estate Business with Zero Commission',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        height: 1.25,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Credits are the fuel for DigiNiwas Partners. Unlock verified buyers, boost your listings to 3x buyers, and keep 100% of your brokerage fees.',
                      style: TextStyle(fontSize: 12.sp, color: Colors.white70, height: 1.35),
                    ),
                    SizedBox(height: 14.h),
                    // Wallet Snapshot Row
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Your Active Balance', style: TextStyle(fontSize: 10.5.sp, color: Colors.white60)),
                              SizedBox(height: 2.h),
                              Obx(() => Text(
                                    '${c.creditBalance.value} Credits',
                                    style: TextStyle(
                                      fontSize: 17.sp,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF3FCFA6),
                                    ),
                                  )),
                            ],
                          ),
                          ElevatedButton.icon(
                            onPressed: () => showTopUpCreditsSheet(context),
                            icon: Icon(Icons.add_rounded, size: 14.sp, color: const Color(0xFF0B1B2E)),
                            label: Text(
                              'Top Up',
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0B1B2E),
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF3FCFA6),
                              elevation: 0,
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 20.h),

              // SECTION 1: How Credits Work (Rate Card)
              Text(
                'Credit Rate Card • क्रेडिट कैसे खर्च होता है?',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0B1B2E),
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                'Transparent, fixed credit costs for every action. No surprises.',
                style: TextStyle(fontSize: 11.5.sp, color: PartnerColors.textSecondary),
              ),
              SizedBox(height: 10.h),

              Obx(() {
                final leadCost = c.leadUnlockCost.value;
                final boostMatches = c.propertyPlans.where((p) => p.placement.toUpperCase().contains('BOOST') || p.durationDays == 7);
                final boostPlan = boostMatches.isNotEmpty ? boostMatches.first : null;
                final boostCost = boostPlan != null && boostPlan.credits > 0 ? boostPlan.credits : 50;
                final boostDays = boostPlan?.durationDays ?? 7;

                final homeMatches = c.propertyPlans.where((p) => p.placement.toUpperCase().contains('FEATURE') || p.placement.toUpperCase().contains('HOME') || p.durationDays == 14);
                final homePlan = homeMatches.isNotEmpty ? homeMatches.first : null;
                final homeCost = homePlan != null && homePlan.credits > 0 ? homePlan.credits : 100;
                final homeDays = homePlan?.durationDays ?? 14;

                return Column(
                  children: [
                    _rateCardTile(
                      icon: Icons.lock_open_rounded,
                      title: 'Unlock Buyer Lead Contact',
                      cost: '$leadCost Credits',
                      costColor: const Color(0xFF0A5C4A),
                      features: [
                        'Direct Phone Number & WhatsApp connection',
                        'Verified Buyer Budget, Timeline & Preferences',
                        'AI Match Score for your assigned area',
                        '100% Refundable if contact is invalid or fake',
                      ],
                    ),
                    SizedBox(height: 10.h),
                    _rateCardTile(
                      icon: Icons.rocket_launch_rounded,
                      title: 'Boost Property Listing ($boostDays Days)',
                      cost: '$boostCost Credits',
                      costColor: const Color(0xFF3B7DD8),
                      features: [
                        '3x higher visibility in buyer search and recommendations',
                        'Highlighted "Featured" badge on listing thumbnail',
                        'Priority push notifications to active matching buyers',
                        'Active for $boostDays full days with view counter analytics',
                      ],
                    ),
                    SizedBox(height: 10.h),
                    _rateCardTile(
                      icon: Icons.star_rounded,
                      title: 'Feature on Homepage ($homeDays Days)',
                      cost: '$homeCost Credits',
                      costColor: const Color(0xFFD9961F),
                      features: [
                        'Top banner placement on city exploration feed',
                        'Spotlight in weekly buyer newsletter and WhatsApp alert',
                        'Ideal for luxury and high-value developer properties',
                      ],
                    ),
                    SizedBox(height: 10.h),
                    _rateCardTile(
                      icon: Icons.verified_user_rounded,
                      title: 'Verified Partner Site Visit Badge',
                      cost: '35 Credits',
                      costColor: const Color(0xFF129B6C),
                      features: [
                        'Official DigiNiwas "Verified Inspection" badge',
                        'Seller trust score increases, attracting 4x serious inquiries',
                        'Upload inspection photos and building checklist',
                      ],
                    ),
                  ],
                );
              }),

              SizedBox(height: 24.h),

              // SECTION 2: DigiNiwas Deal Success Fee Calculator
              const DealSuccessFeeCalculatorWidget(),

              SizedBox(height: 20.h),

              // SECTION 3: 100% Refund Protection Guarantee
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F5EE),
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFFB5E4CC)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield_rounded, color: const Color(0xFF12805C), size: 24.sp),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '100% Refund Protection Policy',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0A5C4A),
                                ),
                              ),
                              Text(
                                'गलत या अमान्य लीड पर 100% क्रेडिट वापसी',
                                style: TextStyle(fontSize: 11.sp, color: const Color(0xFF047857)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      'DigiNiwas verifies every buyer phone before listing. However, if any unlocked lead turns out to be unreachable, switched off for 48 hours, or was submitted by mistake, your 25 credits are credited back to your wallet instantly.',
                      style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFF0A5C4A), height: 1.35),
                    ),
                    SizedBox(height: 12.h),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _showRefundDialog(context, c),
                        icon: Icon(Icons.assignment_return_outlined, size: 16.sp, color: const Color(0xFF0A5C4A)),
                        label: Text(
                          'Claim Lead Credit Refund',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF0A5C4A),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFF12805C)),
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 20.h),

              // SECTION 4: Team & Agency Allocation
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFFE3E8ED)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.groups_outlined, color: const Color(0xFF0A5C4A), size: 22.sp),
                        SizedBox(width: 10.w),
                        Text(
                          'Agency & Team Credit Pooling',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF0B1B2E),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      'Agency owners can buy high-tier credit packs (e.g. 3,000 or 5,000 credits with up to 25% discounts) and allocate credit quotas to sub-agents directly from Team Management.',
                      style: TextStyle(fontSize: 11.5.sp, color: PartnerColors.textSecondary, height: 1.35),
                    ),
                    SizedBox(height: 10.h),
                    Row(
                      children: [
                        _bulletItem('Centralized billing & invoice'),
                        SizedBox(width: 8.w),
                        _bulletItem('Instant sub-agent distribution'),
                      ],
                    ),
                  ],
                ),
              ),

              SizedBox(height: 20.h),

              // SECTION 5: FAQs
              Text(
                'Frequently Asked Questions (FAQ)',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0B1B2E),
                ),
              ),
              SizedBox(height: 10.h),

              _faqTile(
                question: 'Do purchased credits expire?',
                answer: 'No. Purchased credits do not expire and remain active in your DigiNiwas Partner Wallet indefinitely.',
              ),
              _faqTile(
                question: 'Does DigiNiwas take a percentage of my deal closure brokerage?',
                answer: 'For your own partner-sourced listings, DigiNiwas charges 0% platform closure fee. For seller-originated properties assigned to you by DigiNiwas, a disclosed partner service/closure fee applies and is shown before you accept the assignment.',
              ),
              _faqTile(
                question: 'How many times can a buyer lead be unlocked?',
                answer: 'A buyer lead is only unlocked for up to 3 verified partners in the designated locality to prevent lead fatigue and maintain high conversion for partners.',
              ),
              _faqTile(
                question: 'How does the credit refund get processed?',
                answer: 'If an unlocked contact is invalid, incorrect, or unreachable, submit a refund request within 48 hours. DigiNiwas reviews the claim and restores the eligible credits back to your wallet.',
              ),

              SizedBox(height: 24.h),

              // Bottom Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isGeneratingPdf ? null : () => _downloadCreditGuidelinesPdf(context, c),
                      icon: _isGeneratingPdf
                          ? SizedBox(
                              width: 14.sp,
                              height: 14.sp,
                              child: const CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0A5C4A)),
                            )
                          : Icon(Icons.download_rounded, size: 16.sp, color: const Color(0xFF0A5C4A)),
                      label: Text(
                        _isGeneratingPdf ? 'Generating PDF...' : 'Download PDF',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0A5C4A),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF0A5C4A)),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => showTopUpCreditsSheet(context),
                      icon: Icon(Icons.add_circle_outline_rounded, size: 16.sp, color: Colors.white),
                      label: Text(
                        'Top Up Credits',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A5C4A),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                        elevation: 0,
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

  Widget _rateCardTile({
    required IconData icon,
    required String title,
    required String cost,
    required Color costColor,
    required List<String> features,
  }) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE3E8ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: costColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(icon, color: costColor, size: 18.sp),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0B1B2E),
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: costColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  cost,
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    fontWeight: FontWeight.bold,
                    color: costColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          ...features.map((f) => Padding(
                padding: EdgeInsets.only(bottom: 4.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle_rounded, size: 13.sp, color: const Color(0xFF129B6C)),
                    SizedBox(width: 6.w),
                    Expanded(
                      child: Text(
                        f,
                        style: TextStyle(fontSize: 11.5.sp, color: PartnerColors.ink, height: 1.25),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _bulletItem(String text) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: const Color(0xFFEEF2F5),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          children: [
            Icon(Icons.check, size: 12.sp, color: const Color(0xFF0A5C4A)),
            SizedBox(width: 4.w),
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 10.sp, color: const Color(0xFF0B1B2E), fontWeight: FontWeight.w600),
                softWrap: true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _faqTile({required String question, required String answer}) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFE3E8ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline_rounded, size: 16.sp, color: const Color(0xFF0A5C4A)),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  question,
                  style: TextStyle(
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0B1B2E),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Text(
            answer,
            style: TextStyle(fontSize: 11.5.sp, color: PartnerColors.textSecondary, height: 1.3),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadCreditGuidelinesPdf(BuildContext context, PartnerHomeController c) async {
    if (_isGeneratingPdf) return;
    setState(() => _isGeneratingPdf = true);

    try {
      final pdf = pw.Document();

      final leadCost = c.leadUnlockCost.value;
      final boostMatches = c.propertyPlans.where(
        (p) => p.placement.toUpperCase().contains('BOOST') || p.durationDays == 7,
      );
      final boostPlan = boostMatches.isNotEmpty ? boostMatches.first : null;
      final boostCost = boostPlan != null && boostPlan.credits > 0 ? boostPlan.credits : 50;
      final boostDays = boostPlan?.durationDays ?? 7;

      final homeMatches = c.propertyPlans.where(
        (p) =>
            p.placement.toUpperCase().contains('FEATURE') ||
            p.placement.toUpperCase().contains('HOME') ||
            p.durationDays == 14,
      );
      final homePlan = homeMatches.isNotEmpty ? homeMatches.first : null;
      final homeCost = homePlan != null && homePlan.credits > 0 ? homePlan.credits : 100;
      final homeDays = homePlan?.durationDays ?? 14;

      const primaryColor = PdfColor.fromInt(0xFF0A5C4A);
      const darkColor = PdfColor.fromInt(0xFF0B1B2E);
      const greyColor = PdfColor.fromInt(0xFF5B6B7C);
      const lightBgColor = PdfColor.fromInt(0xFFF6F8FA);
      const greenAccent = PdfColor.fromInt(0xFF129B6C);

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 28),
          header: (pw.Context ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 16),
            padding: const pw.EdgeInsets.only(bottom: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'DIGINIWAS PARTNER NETWORK',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    pw.Text(
                      'Official Credit Guidelines, Pricing & Operating Policies',
                      style: pw.TextStyle(fontSize: 8.5, color: greyColor),
                    ),
                  ],
                ),
                pw.Text(
                  'Digital bhi, Genuine bhi',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
          footer: (pw.Context ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(top: 14),
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'DigiNiwas Technologies Pvt. Ltd. • www.diginiwas.com • Partner Support',
                  style: pw.TextStyle(fontSize: 8, color: greyColor),
                ),
                pw.Text(
                  'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                  style: pw.TextStyle(fontSize: 8, color: greyColor),
                ),
              ],
            ),
          ),
          build: (pw.Context ctx) => [
            // Banner
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: darkColor,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'DIGINIWAS CREDITS OVERVIEW',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: greenAccent,
                        ),
                      ),
                      pw.Text(
                        'Zero Commission on Self-Sourced Listings',
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.white,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Grow Your Real Estate Business with Zero Commission',
                    style: const pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Credits are the fuel for DigiNiwas Partners. Unlock verified buyers, boost your listings to 3x buyers, and keep 100% of your brokerage fees on self-sourced listings.',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey300,
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 16),

            // SECTION 1: Rate Card
            pw.Text(
              '1. Credit Rate Card & Usage Costs',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkColor,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Transparent, fixed credit costs for every action. No hidden fees.',
              style: pw.TextStyle(fontSize: 9, color: greyColor),
            ),
            pw.SizedBox(height: 8),

            _buildPdfRateCard(
              title: 'Unlock Buyer Lead Contact',
              cost: '$leadCost Credits',
              primaryColor: primaryColor,
              lightBgColor: lightBgColor,
              bullets: [
                'Direct verified phone number & WhatsApp contact',
                'Verified buyer budget, timeline & property preferences',
                'AI Match score for your registered operational locality',
                '100% Refundable under Guarantee if contact is invalid',
              ],
            ),
            pw.SizedBox(height: 8),
            _buildPdfRateCard(
              title: 'Boost Property Listing ($boostDays Days)',
              cost: '$boostCost Credits',
              primaryColor: primaryColor,
              lightBgColor: lightBgColor,
              bullets: [
                '3x higher search visibility across buyer feeds and search',
                'Eye-catching "Featured" badge on property card thumbnail',
                'Priority push notifications sent to matching active buyers',
                'Active for $boostDays consecutive days with analytics reporting',
              ],
            ),
            pw.SizedBox(height: 8),
            _buildPdfRateCard(
              title: 'Feature on City Homepage ($homeDays Days)',
              cost: '$homeCost Credits',
              primaryColor: primaryColor,
              lightBgColor: lightBgColor,
              bullets: [
                'Top banner placement on city discovery feed',
                'Spotlight in weekly buyer digest and WhatsApp broadcasts',
                'Recommended for luxury, developer, and prime properties',
              ],
            ),
            pw.SizedBox(height: 8),
            _buildPdfRateCard(
              title: 'Verified Partner Site Visit Badge',
              cost: '35 Credits',
              primaryColor: primaryColor,
              lightBgColor: lightBgColor,
              bullets: [
                'Official DigiNiwas "Verified Inspection" badge on listing',
                'Buyer trust increases significantly, attracting serious inquiries',
                'Upload inspection checklist, photos, and verification stamp',
              ],
            ),

            pw.SizedBox(height: 16),

            // SECTION 2: 100% Refund Protection Policy
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFE8F5EE),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.Border.all(color: greenAccent, width: 0.8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '2. 100% Lead Refund Protection Guarantee',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'DigiNiwas verifies every buyer phone before listing. However, if any unlocked lead turns out to be unreachable, switched off for 48 hours, an invalid number, or submitted by mistake, your full credits are restored back to your wallet.',
                    style: pw.TextStyle(fontSize: 9, color: primaryColor),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Eligible Refund Grounds: (1) Buyer contact unreachable or switched off for 48h, (2) Invalid or wrong phone number, (3) Buyer already closed elsewhere prior to lead delivery, (4) Inaccurate lead inquiry type. Claims must be submitted via Partner App within 48 hours of unlocking.',
                    style: pw.TextStyle(fontSize: 8.5, color: greyColor),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 14),

            // SECTION 3: Platform & Brokerage Fee Structure
            pw.Text(
              '3. Brokerage & Platform Closure Fees',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkColor,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: lightBgColor,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '* Self-Sourced Listings: 0% Platform Fee. You keep 100% of your brokerage fee.',
                    style: pw.TextStyle(fontSize: 9, color: darkColor, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    '* DigiNiwas Assigned Listings: For seller-originated properties directly assigned to you, a nominal partner service fee applies upon successful closure. The exact fee is transparently disclosed before you accept any assignment.',
                    style: pw.TextStyle(fontSize: 8.5, color: greyColor),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 14),

            // SECTION 4: Team & Agency Pooling
            pw.Text(
              '4. Agency & Team Credit Allocation',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkColor,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Real estate agencies and broker teams can purchase high-tier credit packs with up to 25% bulk savings. Agency owners can assign credit quotas to sub-agents and view centralized team analytics.',
              style: pw.TextStyle(fontSize: 9, color: greyColor),
            ),

            pw.SizedBox(height: 14),

            // SECTION 5: FAQs
            pw.Text(
              '5. Frequently Asked Questions (FAQ)',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkColor,
              ),
            ),
            pw.SizedBox(height: 6),
            _buildPdfFaq(
              q: 'Do purchased credits expire?',
              a: 'No. Purchased credits never expire and remain active in your DigiNiwas Partner Wallet indefinitely.',
              darkColor: darkColor,
              greyColor: greyColor,
            ),
            _buildPdfFaq(
              q: 'How many times can a buyer lead be unlocked?',
              a: 'A buyer lead is only unlocked for up to 3 verified partners in the designated locality to prevent buyer fatigue and protect high conversion.',
              darkColor: darkColor,
              greyColor: greyColor,
            ),
            _buildPdfFaq(
              q: 'How does the credit refund get processed?',
              a: 'Submit a refund request via the Partner App within 48 hours. The DigiNiwas audit team reviews and restores eligible credits back to your wallet.',
              darkColor: darkColor,
              greyColor: greyColor,
            ),
          ],
        ),
      );

      final bytes = await pdf.save();

      // Save to device storage
      final outputDir = await getApplicationDocumentsDirectory();
      final file = File('${outputDir.path}/DigiNiwas_Credit_Guidelines.pdf');
      await file.writeAsBytes(bytes);

      // Share / Download PDF file via system dialog
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: 'DigiNiwas Partner Credit Guidelines & Policies',
          text: 'Official DigiNiwas Partner Credit Guidelines & Policies PDF',
        ),
      );

      Get.snackbar(
        'PDF Downloaded',
        'Official Guidelines PDF saved successfully! Opening viewer/share...',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF0B1B2E),
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      debugPrint('Error generating credit guidelines PDF: $e');
      Get.snackbar(
        'Download Failed',
        'Could not generate PDF: $e',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.shade900,
        colorText: Colors.white,
      );
    } finally {
      if (mounted) {
        setState(() => _isGeneratingPdf = false);
      }
    }
  }

  pw.Widget _buildPdfRateCard({
    required String title,
    required String cost,
    required PdfColor primaryColor,
    required PdfColor lightBgColor,
    required List<String> bullets,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: lightBgColor,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                title,
                style: const pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: pw.BoxDecoration(
                  color: primaryColor,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Text(
                  cost,
                  style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.white),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          ...bullets.map(
            (b) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('- ', style: pw.TextStyle(fontSize: 8, color: primaryColor)),
                  pw.Expanded(
                    child: pw.Text(b, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfFaq({
    required String q,
    required String a,
    required PdfColor darkColor,
    required PdfColor greyColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('Q: $q', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: darkColor)),
          pw.SizedBox(height: 2),
          pw.Text('A: $a', style: pw.TextStyle(fontSize: 8.5, color: greyColor)),
        ],
      ),
    );
  }
}
