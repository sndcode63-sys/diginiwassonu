import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_toast.dart';
import '../../partner/models/partner_models.dart';
import '../controllers/seller_controller.dart';
import '../models/seller_home_feed_model.dart';

class SellerBoostPropertyScreen extends StatefulWidget {
  const SellerBoostPropertyScreen({
    super.key,
    this.initialProperty,
  });

  final SellerPropertyBrief? initialProperty;

  @override
  State<SellerBoostPropertyScreen> createState() =>
      _SellerBoostPropertyScreenState();
}

class _SellerBoostPropertyScreenState extends State<SellerBoostPropertyScreen> {
  static const Color _navy = Color(0xFF0B1B2E);
  static const Color _teal = Color(0xFF0A5C4A);
  static const Color _canvas = Color(0xFFF6FAF8);

  late final SellerController _controller;
  SellerPropertyBrief? _selectedProperty;
  int _selectedPlanIndex = 0;
  bool _isSubmitting = false;
  bool _isAccordionExpanded = true;
  final ScrollController _tableHorizontalScrollController = ScrollController();
  final TextEditingController _msgCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<SellerController>(tag: 'sellerHome')
        ? Get.find<SellerController>(tag: 'sellerHome')
        : Get.put(SellerController(), tag: 'sellerHome');

    _selectedProperty = widget.initialProperty ?? _pickDefaultProperty();
    _syncDefaultMessage();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_controller.properties.isEmpty) {
        await _controller.loadSellerHome(silent: true);
      }
      if (_controller.propertyPromotionPlans.isEmpty) {
        await _controller.loadPropertyPromotionPlans();
      }
      if (mounted && _selectedProperty == null) {
        setState(() {
          _selectedProperty = _pickDefaultProperty();
          _syncDefaultMessage();
        });
      }
    });
  }

  SellerPropertyBrief? _pickDefaultProperty() {
    final live = _controller.properties
        .firstWhereOrNull((p) => p.stage == SellerPropertyStage.live);
    if (live != null) return live;
    return _controller.properties.isNotEmpty
        ? _controller.properties.first
        : null;
  }

  void _syncDefaultMessage() {
    final prop = _selectedProperty;
    final plans = _controller.propertyPromotionPlans;
    final planName = (plans.isNotEmpty && _selectedPlanIndex < plans.length)
        ? plans[_selectedPlanIndex].name
        : 'Promotion Plan';
    if (prop != null) {
      _msgCtrl.text =
          'Hi ${prop.partnerName ?? 'Partner'}, please help promote/boost my listing "${prop.title}" with $planName for quick buyer reach.';
    }
  }

  @override
  void dispose() {
    _tableHorizontalScrollController.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  String _propLocation(SellerPropertyBrief p) {
    final loc = [
      (p.locality ?? '').trim(),
      (p.city ?? '').trim(),
    ].where((s) => s.isNotEmpty).join(', ');
    return loc.isNotEmpty ? loc : 'Location not set';
  }

  String _propStageLabel(SellerPropertyBrief p) {
    if (_isPropertyLive(p)) return 'Live';
    if (p.rawStatus.trim().isNotEmpty) return p.rawStatus.trim();
    return p.stage.name;
  }

  bool _isPropertyLive(SellerPropertyBrief p) {
    final raw = p.rawStatus.toLowerCase();
    return p.stage == SellerPropertyStage.live &&
        !raw.contains('draft') &&
        !raw.contains('review') &&
        !raw.contains('pending') &&
        !raw.contains('submitted');
  }

  Future<void> _submitBoostRequest() async {
    final prop = _selectedProperty;
    if (prop == null) {
      AppToast.showError('Please select a property first.');
      return;
    }
    if (!_isPropertyLive(prop)) {
      AppToast.showInfo('Promotion is only available for live properties.');
      return;
    }
    final plans = _controller.propertyPromotionPlans;
    if (plans.isEmpty) {
      AppToast.showError('No promotion plans available right now.');
      return;
    }
    final plan = plans[_selectedPlanIndex.clamp(0, plans.length - 1)];
    final planKey = plan.code.isNotEmpty
        ? plan.code
        : (plan.id.isNotEmpty ? plan.id : plan.name);

    setState(() => _isSubmitting = true);
    try {
      final ok = await _controller.submitSellerBoostRequest(
        propertyId: prop.mongoId,
        promotionType: planKey,
        message: _msgCtrl.text.trim(),
        sellerId: prop.propertySellerId,
        partnerId: prop.partnerId,
      );
      if (ok && mounted) {
        Get.back();
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _openPropertyPicker() {
    final props = _controller.properties;
    if (props.isEmpty) {
      AppToast.showInfo('No properties found. Please add a property first.');
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 0.7.sh),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 20.h),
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
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  'Select Property to Boost',
                  style: GoogleFonts.poppins(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: _navy,
                  ),
                ),
                SizedBox(height: 10.h),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: props.length,
                    separatorBuilder: (_, __) => SizedBox(height: 8.h),
                    itemBuilder: (_, i) {
                      final p = props[i];
                      final isSel = _selectedProperty?.mongoId == p.mongoId;
                      final isLive = _isPropertyLive(p);
                      return ListTile(
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 10.w, vertical: 4.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                          side: BorderSide(
                            color: isSel ? _teal : const Color(0xFFE2E8F0),
                            width: isSel ? 1.5 : 1,
                          ),
                        ),
                        tileColor:
                            isSel ? const Color(0xFFECFDF5) : Colors.white,
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10.r),
                          child: ImageCase(
                            url: p.imageUrl,
                            width: 50.w,
                            height: 50.w,
                            fit: BoxFit.cover,
                            fallbackIcon: Icons.apartment_rounded,
                          ),
                        ),
                        title: Text(
                          p.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                            color: _navy,
                          ),
                        ),
                        subtitle: Text(
                          '${_propLocation(p)} • ${_propStageLabel(p)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11.sp,
                            color: isLive
                                ? _teal
                                : const Color(0xFF64748B),
                          ),
                        ),
                        trailing: isSel
                            ? Icon(Icons.check_circle_rounded,
                                color: _teal, size: 20.sp)
                            : null,
                        onTap: () {
                          Navigator.pop(ctx);
                          setState(() {
                            _selectedProperty = p;
                            _syncDefaultMessage();
                          });
                        },
                      );
                    },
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: _navy, size: 22.sp),
          onPressed: () => Get.back(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Boost Property',
              style: GoogleFonts.poppins(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
                color: _navy,
              ),
            ),
            Text(
              'Request your partner to promote your listing',
              style: GoogleFonts.poppins(
                fontSize: 10.5.sp,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
      body: Obx(() {
        final plans = _controller.propertyPromotionPlans;
        if (_controller.promotionPlansLoading.value && plans.isEmpty) {
          return AppSkeleton.propertyList(count: 3, cardHeight: 120.h);
        }

        final selectedPlan = plans.isNotEmpty
            ? plans[_selectedPlanIndex.clamp(0, plans.length - 1)]
            : null;
        final accent = selectedPlan != null
            ? _planTheme(selectedPlan).accent
            : _teal;

        return Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: _teal,
                onRefresh: () async {
                  await Future.wait([
                    _controller.loadSellerHome(silent: true),
                    _controller.loadPropertyPromotionPlans(),
                  ]);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildPropertySelectorCard(),
                      SizedBox(height: 16.h),
                      Text(
                        'Choose a Property Boost Plan',
                        style: GoogleFonts.poppins(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                          color: _navy,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Row(
                        children: [
                          Icon(Icons.trending_up_rounded,
                              size: 14.sp, color: _teal),
                          SizedBox(width: 4.w),
                          Expanded(
                            child: Text(
                              'Your assigned partner will review and reserve credits to boost your property.',
                              style: GoogleFonts.poppins(
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF5B6B7C),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      if (plans.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(18.w),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'No Promotion Plans Available',
                                style: GoogleFonts.poppins(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w700,
                                  color: _navy,
                                ),
                              ),
                              SizedBox(height: 8.h),
                              ElevatedButton(
                                onPressed: () =>
                                    _controller.loadPropertyPromotionPlans(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _teal,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Refresh Plans'),
                              ),
                            ],
                          ),
                        )
                      else
                        ...List.generate(
                          plans.length,
                          (i) => _buildPlanCard(
                            plans[i],
                            isSelected: _selectedPlanIndex == i,
                            onTap: () {
                              setState(() {
                                _selectedPlanIndex = i;
                                _syncDefaultMessage();
                              });
                            },
                          ),
                        ),
                      if (plans.isNotEmpty) ...[
                        SizedBox(height: 14.h),
                        _buildFeatureComparisonAccordion(plans),
                      ],
                      SizedBox(height: 12.h),
                      Text(
                        'Message to Partner (Optional)',
                        style: GoogleFonts.poppins(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: _navy,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      TextField(
                        controller: _msgCtrl,
                        maxLines: 2,
                        style: GoogleFonts.poppins(fontSize: 12.sp),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide:
                                const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          contentPadding: EdgeInsets.all(12.w),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (selectedPlan != null)
              Container(
                padding: EdgeInsets.fromLTRB(
                  16.w,
                  10.h,
                  16.w,
                  MediaQuery.of(context).padding.bottom + 12.h,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitBoostRequest,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    child: _isSubmitting
                        ? SizedBox(
                            width: 20.w,
                            height: 20.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Ask Partner • ${selectedPlan.name}',
                            style: GoogleFonts.poppins(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildPropertySelectorCard() {
    final prop = _selectedProperty;
    return GestureDetector(
      onTap: _openPropertyPicker,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE3E8ED)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12.r),
              child: ImageCase(
                url: prop?.imageUrl,
                width: 64.w,
                height: 60.w,
                fit: BoxFit.cover,
                fallbackIcon: Icons.apartment_rounded,
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prop?.title ?? 'Select a Property',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    prop != null
                        ? '${_propLocation(prop)} • ${_propStageLabel(prop)}'
                        : 'Tap to choose from My Properties',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      color: const Color(0xFF5B6B7C),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F3EF),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Text(
                'Change',
                style: GoogleFonts.poppins(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                  color: _teal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  ({
    IconData icon,
    Color accent,
    Color tint,
    Color iconBg,
    bool isRecommended,
    List<String> tags,
  }) _planTheme(PromotionPlanModel plan) {
    final code = plan.code.toUpperCase();
    IconData icon = Icons.rocket_launch_rounded;
    Color accent = const Color(0xFF10B981);
    Color tint = const Color(0xFFECFDF5);
    Color iconBg = const Color(0xFFD1FAE5);
    bool recommended = false;

    if (code.contains('AI')) {
      icon = Icons.auto_awesome_rounded;
      accent = const Color(0xFFD97706);
      tint = const Color(0xFFFFFBEB);
      iconBg = const Color(0xFFFEF3C7);
      recommended = true;
    } else if (code.contains('PREMIUM') || code.contains('PARTNER')) {
      icon = Icons.workspace_premium_rounded;
      accent = const Color(0xFF2563EB);
      tint = const Color(0xFFEFF6FF);
      iconBg = const Color(0xFFDBEAFE);
    } else if (code.contains('PLATINUM')) {
      icon = Icons.diamond_rounded;
      accent = const Color(0xFF7C3AED);
      tint = const Color(0xFFF5F3FF);
      iconBg = const Color(0xFFEDE9FE);
    }

    final tags = plan.displayFeatures.isNotEmpty
        ? plan.displayFeatures
        : plan.features.map((e) => e.replaceAll('_', ' ')).toList();

    return (
      icon: icon,
      accent: accent,
      tint: tint,
      iconBg: iconBg,
      isRecommended: recommended,
      tags: tags,
    );
  }

  Widget _buildPlanCard(
    PromotionPlanModel plan, {
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = _planTheme(plan);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.only(bottom: 10.h),
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: isSelected ? theme.tint : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isSelected ? theme.accent : const Color(0xFFE3E8ED),
            width: isSelected ? 1.6 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? theme.accent.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: isSelected ? 12 : 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (theme.isRecommended) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.5.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      'MOST POPULAR',
                      style: GoogleFonts.poppins(
                        fontSize: 8.sp,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFB45309),
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6.h),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20.w,
                  height: 20.w,
                  margin: EdgeInsets.only(top: 4.h, right: 10.w),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? theme.accent
                          : const Color(0xFF8493A3),
                      width: isSelected ? 6.w : 1.5,
                    ),
                    color: Colors.white,
                  ),
                ),
                Container(
                  width: 38.w,
                  height: 38.w,
                  margin: EdgeInsets.only(right: 10.w),
                  decoration: BoxDecoration(
                    color: theme.iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(theme.icon, color: theme.accent, size: 20.sp),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6.w,
                        runSpacing: 4.h,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            plan.name,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: theme.iconBg,
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              '${plan.durationDays} Days',
                              style: GoogleFonts.poppins(
                                fontSize: 9.sp,
                                fontWeight: FontWeight.bold,
                                color: theme.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (plan.description.trim().isNotEmpty) ...[
                        SizedBox(height: 3.h),
                        Text(
                          plan.description.trim(),
                          style: GoogleFonts.poppins(
                            fontSize: 10.5.sp,
                            color: const Color(0xFF5B6B7C),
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
            if (theme.tags.isNotEmpty) ...[
              SizedBox(height: 10.h),
              Padding(
                padding: EdgeInsets.only(left: 30.w),
                child: Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: theme.tags.map((label) {
                    return Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 8.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              size: 11.5.sp, color: theme.accent),
                          SizedBox(width: 4.w),
                          Text(
                            label,
                            style: GoogleFonts.poppins(
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF33475B),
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
  }

  Widget _buildFeatureComparisonAccordion(List<PromotionPlanModel> plans) {
    if (plans.isEmpty) return const SizedBox.shrink();

    const List<({IconData icon, String title, List<String> aliases})>
        masterFeatures = [
      (
        icon: Icons.star_rounded,
        title: 'Recommended for You',
        aliases: ['recommended', 'recommended for you']
      ),
      (
        icon: Icons.location_on_outlined,
        title: 'Popular Near Your Location',
        aliases: [
          'popular',
          'popular near location',
          'popular near your location',
          'locality'
        ]
      ),
      (
        icon: Icons.psychology_rounded,
        title: 'Niwas AI Suggested Properties',
        aliases: [
          'ai suggested',
          'niwas ai suggested properties',
          'ai suggested properties',
          'ai matching'
        ]
      ),
      (
        icon: Icons.description_outlined,
        title: 'Property Stories',
        aliases: ['property stories', 'stories']
      ),
      (
        icon: Icons.campaign_rounded,
        title: '7 Days Meta Ads',
        aliases: ['meta ads', '7 days meta ads', 'facebook ads']
      ),
      (
        icon: Icons.videocam_outlined,
        title: 'Professional Videography',
        aliases: ['videography', 'professional videography', 'video shoot']
      ),
      (
        icon: Icons.event_available_rounded,
        title: 'Appointment / Site Visit Help',
        aliases: [
          'appointment',
          'site visit help',
          'appointment / site visit help'
        ]
      ),
      (
        icon: Icons.shield_outlined,
        title: 'Priority Placement',
        aliases: ['priority', 'priority placement', 'top placement']
      ),
      (
        icon: Icons.settings_outlined,
        title: 'Custom Meta Services',
        aliases: ['custom meta services', 'custom ads']
      ),
      (
        icon: Icons.assignment_turned_in_outlined,
        title: 'Admin Approval Required',
        aliases: ['admin approval', 'admin approval required', 'verification']
      ),
    ];

    bool checkFeatureHasIt(PromotionPlanModel plan,
        ({IconData icon, String title, List<String> aliases}) feat) {
      if (feat.title == 'Admin Approval Required') return true;
      for (final rf in plan.features) {
        final lower = rf.toLowerCase().trim().replaceAll('_', ' ');
        if (feat.aliases.any((a) => lower.contains(a) || a.contains(lower))) {
          return true;
        }
      }
      final theme = _planTheme(plan);
      for (final tag in theme.tags) {
        final lower = tag.toLowerCase().trim();
        if (feat.aliases.any((a) => lower.contains(a) || a.contains(lower))) {
          return true;
        }
      }
      final code = plan.code.toUpperCase();
      if (feat.title == 'Recommended for You' ||
          feat.title == 'Popular Near Your Location') {
        return true;
      }
      if (feat.title == 'Niwas AI Suggested Properties' ||
          feat.title == 'Property Stories') {
        return code.contains('AI') ||
            code.contains('FEATURED') ||
            code.contains('LOCALITY') ||
            code.contains('PREMIUM') ||
            code.contains('PLATINUM') ||
            plan.durationDays >= 15;
      }
      if (feat.title == '7 Days Meta Ads' ||
          feat.title == 'Professional Videography' ||
          feat.title == 'Appointment / Site Visit Help') {
        return code.contains('PREMIUM') ||
            code.contains('LOCALITY') ||
            code.contains('PLATINUM') ||
            code.contains('PACKAGE');
      }
      if (feat.title == 'Priority Placement' ||
          feat.title == 'Custom Meta Services') {
        return code.contains('PLATINUM') ||
            code.contains('VIP') ||
            code.contains('TOP');
      }
      return false;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _isAccordionExpanded = !_isAccordionExpanded),
            borderRadius: BorderRadius.circular(16.r),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(5.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F5EE),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Icon(Icons.format_list_bulleted_rounded,
                        color: _teal, size: 16.sp),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      "What's included in each plan?",
                      softWrap: true,
                      style: GoogleFonts.poppins(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: _navy,
                      ),
                    ),
                  ),
                  if (_isAccordionExpanded)
                    Container(
                      margin: EdgeInsets.only(right: 6.w),
                      padding:
                          EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.swipe_rounded, size: 12.sp, color: _teal),
                          SizedBox(width: 3.w),
                          Text(
                            'Swipe',
                            style: GoogleFonts.poppins(
                              fontSize: 9.sp,
                              fontWeight: FontWeight.w700,
                              color: _teal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: EdgeInsets.all(4.w),
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEF2F5),
                      shape: BoxShape.circle,
                    ),
                    child: AnimatedRotation(
                      turns: _isAccordionExpanded ? 0.0 : 0.5,
                      duration: const Duration(milliseconds: 250),
                      child: Icon(
                        Icons.keyboard_arrow_up_rounded,
                        color: _navy,
                        size: 20.sp,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            crossFadeState: _isAccordionExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            duration: const Duration(milliseconds: 280),
            sizeCurve: Curves.easeInOut,
            firstChild: Column(
              children: [
                const Divider(height: 1, color: Color(0xFFEEF2F5)),
                SingleChildScrollView(
                  controller: _tableHorizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 12.h),
                  child: Table(
                      defaultColumnWidth: const IntrinsicColumnWidth(),
                      border: TableBorder(
                        horizontalInside: BorderSide(
                            color: const Color(0xFFF1F5F9), width: 1.h),
                      ),
                      children: [
                        TableRow(
                          decoration: const BoxDecoration(
                            color: Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                          ),
                          children: [
                            Container(
                              width: 155.w,
                              padding: EdgeInsets.symmetric(
                                  horizontal: 10.w, vertical: 10.h),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Features',
                                style: GoogleFonts.poppins(
                                    fontSize: 11.sp,
                                    fontWeight: FontWeight.bold,
                                    color: _navy),
                              ),
                            ),
                            ...List.generate(plans.length, (idx) {
                              final p = plans[idx];
                              final theme = _planTheme(p);
                              final isColSelected = idx == _selectedPlanIndex;
                              return GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedPlanIndex = idx;
                                    _syncDefaultMessage();
                                  });
                                },
                                child: Container(
                                  width: 116.w,
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 8.w, vertical: 8.h),
                                  decoration: BoxDecoration(
                                    color: isColSelected
                                        ? theme.tint
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(10.r)),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: EdgeInsets.all(5.w),
                                        decoration: BoxDecoration(
                                          color: theme.iconBg,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(theme.icon,
                                            size: 14.sp, color: theme.accent),
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        p.name,
                                        textAlign: TextAlign.center,
                                        softWrap: true,
                                        style: GoogleFonts.poppins(
                                          fontSize: 10.sp,
                                          fontWeight: FontWeight.bold,
                                          color: isColSelected
                                              ? theme.accent
                                              : _navy,
                                          height: 1.2,
                                        ),
                                      ),
                                      SizedBox(height: 2.h),
                                      Text(
                                        '${p.durationDays} Days',
                                        style: GoogleFonts.poppins(
                                          fontSize: 8.5.sp,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                        ...masterFeatures.map((feat) {
                          return TableRow(
                            children: [
                              Container(
                                width: 155.w,
                                padding: EdgeInsets.symmetric(
                                    horizontal: 8.w, vertical: 9.h),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.only(top: 1.5.h),
                                      child: Icon(feat.icon,
                                          size: 13.sp,
                                          color: feat.title ==
                                                  'Admin Approval Required'
                                              ? const Color(0xFFB91C1C)
                                              : const Color(0xFF5B6B7C)),
                                    ),
                                    SizedBox(width: 6.w),
                                    Expanded(
                                      child: Text(
                                        feat.title,
                                        softWrap: true,
                                        style: GoogleFonts.poppins(
                                          fontSize: 10.sp,
                                          fontWeight: feat.title ==
                                                  'Admin Approval Required'
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: feat.title ==
                                                  'Admin Approval Required'
                                              ? const Color(0xFFB91C1C)
                                              : const Color(0xFF33475B),
                                          height: 1.25,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ...List.generate(plans.length, (idx) {
                                final p = plans[idx];
                                final theme = _planTheme(p);
                                final hasIt = checkFeatureHasIt(p, feat);
                                final isColSelected = idx == _selectedPlanIndex;
                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedPlanIndex = idx;
                                      _syncDefaultMessage();
                                    });
                                  },
                                  child: Container(
                                    width: 116.w,
                                    padding:
                                        EdgeInsets.symmetric(vertical: 9.h),
                                    color: isColSelected
                                        ? theme.tint.withValues(alpha: 0.65)
                                        : Colors.transparent,
                                    child: Center(
                                      child: hasIt
                                          ? Container(
                                              width: 22.w,
                                              height: 22.w,
                                              decoration: BoxDecoration(
                                                color: theme.iconBg,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(Icons.check_rounded,
                                                  size: 14.sp,
                                                  color: theme.accent),
                                            )
                                          : Text('—',
                                              style: GoogleFonts.poppins(
                                                  fontSize: 12.sp,
                                                  color:
                                                      const Color(0xFFCBD5E1))),
                                    ),
                                  ),
                                );
                              }),
                            ],
                          );
                        }),
                      ],
                    ),
                ),
              ],
            ),
            secondChild: const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
