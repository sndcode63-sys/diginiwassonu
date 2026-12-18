import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';

class ChooseRoleScreen extends StatefulWidget {
  const ChooseRoleScreen({super.key});

  @override
  State<ChooseRoleScreen> createState() => _ChooseRoleScreenState();
}

class _ChooseRoleScreenState extends State<ChooseRoleScreen>
    with SingleTickerProviderStateMixin {
  String? _selectedRole;
  late final AnimationController _entranceController;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<Offset> _headerSlide;
  late final Animation<double> _headerFade;
  late final List<Animation<Offset>> _cardSlides;
  late final List<Animation<double>> _cardFades;
  late final Animation<Offset> _buttonSlide;
  late final Animation<double> _buttonFade;

  @override
  void initState() {
    super.initState();

    final args = Get.arguments;
    if (args is Map && args['preselect'] is String) {
      final pre = (args['preselect'] as String).toLowerCase().trim();
      if (_apiRole.containsKey(pre)) {
        _selectedRole = pre;
      }
    }

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    // 1. Logo elastic pop
    _logoScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.42, curve: Curves.easeOutBack),
      ),
    );
    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
      ),
    );

    // 2. Title & Subtitle slide-up
    _headerSlide =
        Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.14, 0.52, curve: Curves.easeOutCubic),
          ),
        );
    _headerFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.14, 0.48, curve: Curves.easeOut),
      ),
    );

    // 3. Staggered 3 Role Cards cascade
    _cardSlides = List.generate(3, (index) {
      final start = 0.24 + (index * 0.11);
      final end = (start + 0.40).clamp(0.0, 1.0);
      return Tween<Offset>(begin: const Offset(0, 0.28), end: Offset.zero)
          .animate(
        CurvedAnimation(
          parent: _entranceController,
          curve: Interval(start, end, curve: Curves.easeOutCubic),
        ),
      );
    });

    _cardFades = List.generate(3, (index) {
      final start = 0.24 + (index * 0.11);
      final end = (start + 0.35).clamp(0.0, 1.0);
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _entranceController,
          curve: Interval(start, end, curve: Curves.easeOut),
        ),
      );
    });

    // 4. Bottom Continue Button slide-up
    _buttonSlide =
        Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _entranceController,
            curve: const Interval(0.55, 0.95, curve: Curves.easeOutCubic),
          ),
        );
    _buttonFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.55, 0.90, curve: Curves.easeOut),
      ),
    );

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  static const Map<String, String> _apiRole = {
    'buyer': 'Buyer',
    'seller': 'Seller',
    'partner': 'Partner',
  };

  static const Map<String, String> _roleMessages = {
    'buyer': 'Great choice! Setting you up to find verified properties.',
    'seller': 'Awesome! Let’s get your properties listed for trusted buyers.',
    'partner': 'Welcome aboard! Ready to grow your real estate network.',
  };

  static const Map<String, _RoleTheme> _roleThemes = {
    'buyer': _RoleTheme(
      accent: Color(0xFF0A5C4A),
      tintBg: Color(0xFFE8F5EF),
      iconBg: Color(0xFFD1FAE5),
      badgeText: 'EXPLORE & BUY',
    ),
    'seller': _RoleTheme(
      accent: Color(0xFF2563EB),
      tintBg: Color(0xFFEFF6FF),
      iconBg: Color(0xFFDBEAFE),
      badgeText: 'LIST & SELL FAST',
    ),
    'partner': _RoleTheme(
      accent: Color(0xFFD97706),
      tintBg: Color(0xFFFFFBEB),
      iconBg: Color(0xFFFEF3C7),
      badgeText: 'GROW NETWORK',
    ),
  };

  void _handleContinue() {
    final selected = _selectedRole;
    if (selected == null) return;

    if (selected == 'partner') {
      Get.toNamed(AppRoutes.partnerLogin);
      return;
    }

    Get.toNamed(AppRoutes.registration,
        arguments: {'role': _apiRole[selected]!});
  }

  @override
  Widget build(BuildContext context) {
    final activeTheme =
    _selectedRole != null ? _roleThemes[_selectedRole]! : null;

    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              activeTheme != null
                  ? activeTheme.tintBg
                  : const Color(0xFFD4F1F4),
              const Color(0xFFF7FBFD),
              Colors.white,
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Padding(
                    padding:
                    EdgeInsets.symmetric(horizontal: 22.w, vertical: 16.h),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 440.w),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(height: 8.h),

                            // 1. Animated Logo Entrance
                            FadeTransition(
                              opacity: _logoFade,
                              child: ScaleTransition(
                                scale: _logoScale,
                                child: Image.asset(
                                  'assets/images/app_logo.png',
                                  height: 75.h,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.home_work_rounded,
                                            size: 48.sp,
                                            color: AppColors.primary,
                                          ),
                                          SizedBox(height: 4.h),
                                          Text(
                                            'DIGINIWAS',
                                            style: TextStyle(
                                              fontSize: 20.sp,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 2.0,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                ),
                              ),
                            ),

                            SizedBox(height: 18.h),

                            // 2. Animated Title & Subtitle
                            FadeTransition(
                              opacity: _headerFade,
                              child: SlideTransition(
                                position: _headerSlide,
                                child: Column(
                                  children: [
                                    Text(
                                      'Choose Your Role',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 22.sp,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    SizedBox(height: 6.h),
                                    Text(
                                      'Tell us how you want to use\nDigiNiwas',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        height: 1.4,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            SizedBox(height: 26.h),

                            // 3. Staggered Role Cards
                            _animatedRoleWrapper(
                              index: 0,
                              child: _buildRoleCard(
                                roleKey: 'buyer',
                                title: 'Buyer',
                                subtitle:
                                'Find your perfect property with verified listings',
                                iconOrAsset: Icons.apartment_rounded,
                                assetPath: 'assets/images/buyer_role.png',
                              ),
                            ),
                            SizedBox(height: 14.h),
                            _animatedRoleWrapper(
                              index: 1,
                              child: _buildRoleCard(
                                roleKey: 'seller',
                                title: 'Seller',
                                subtitle:
                                'Sell your property faster with trusted buyers',
                                iconOrAsset: Icons.real_estate_agent_rounded,
                                assetPath: 'assets/images/seller_role.png',
                              ),
                            ),
                            SizedBox(height: 14.h),
                            _animatedRoleWrapper(
                              index: 2,
                              child: _buildRoleCard(
                                roleKey: 'partner',
                                title: 'Partner / Agent',
                                subtitle:
                                'Grow your real estate business with DigiNiwas',
                                iconOrAsset: Icons.business_center_rounded,
                                assetPath: 'assets/images/partner_role.png',
                              ),
                            ),

                            // Dynamic Confirmation Banner
                            AnimatedSize(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                              child: _selectedRole != null
                                  ? Container(
                                key: ValueKey(_selectedRole),
                                margin: EdgeInsets.only(top: 18.h),
                                padding: EdgeInsets.symmetric(
                                    horizontal: 16.w, vertical: 12.h),
                                decoration: BoxDecoration(
                                  color: activeTheme!.tintBg,
                                  borderRadius:
                                  BorderRadius.circular(14.r),
                                  border: Border.all(
                                    color: activeTheme.accent
                                        .withValues(alpha: 0.35),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: activeTheme.accent
                                          .withValues(alpha: 0.10),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.verified_rounded,
                                      color: activeTheme.accent,
                                      size: 20.sp,
                                    ),
                                    SizedBox(width: 12.w),
                                    Expanded(
                                      child: Text(
                                        _roleMessages[_selectedRole]!,
                                        style: TextStyle(
                                          fontSize: 12.5.sp,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                                  : const SizedBox.shrink(),
                            ),

                            SizedBox(height: 28.h),

                            // 4. Animated Continue Button
                            FadeTransition(
                              opacity: _buttonFade,
                              child: SlideTransition(
                                position: _buttonSlide,
                                child: AppButton(
                                  label: _selectedRole != null
                                      ? 'Continue as ${_apiRole[_selectedRole]}'
                                      : 'Continue',
                                  icon: Icons.arrow_forward_rounded,
                                  onPressed: _selectedRole == null
                                      ? null
                                      : _handleContinue,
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
            },
          ),
        ),
      ),
    );
  }

  Widget _animatedRoleWrapper({required int index, required Widget child}) {
    return FadeTransition(
      opacity: _cardFades[index],
      child: SlideTransition(
        position: _cardSlides[index],
        child: child,
      ),
    );
  }

  Widget _buildRoleCard({
    required String roleKey,
    required String title,
    required String subtitle,
    required IconData iconOrAsset,
    required String assetPath,
  }) {
    final bool isSelected = _selectedRole == roleKey;
    final theme = _roleThemes[roleKey]!;

    return GestureDetector(
      onTap: () => setState(() => _selectedRole = roleKey),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, isSelected ? -3.h : 0, 0),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 15.h),
        decoration: BoxDecoration(
          color: isSelected ? theme.tintBg.withValues(alpha: 0.55) : Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: isSelected ? theme.accent : AppColors.border,
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? theme.accent.withValues(alpha: 0.18)
                  : AppColors.textPrimary.withValues(alpha: 0.04),
              blurRadius: isSelected ? 18 : 8,
              offset: Offset(0, isSelected ? 6 : 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 54.w,
              height: 54.h,
              decoration: BoxDecoration(
                color: isSelected ? theme.iconBg : AppColors.softBackground,
                borderRadius: BorderRadius.circular(14.r),
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  iconOrAsset,
                  color: isSelected ? theme.accent : AppColors.textSecondary,
                  size: 26.sp,
                ),
              ),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? theme.accent
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 7.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: theme.iconBg,
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          theme.badgeText,
                          style: TextStyle(
                            fontSize: 8.5.sp,
                            fontWeight: FontWeight.w800,
                            color: theme.accent,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.sp,
                      height: 1.35,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 24.w,
              height: 24.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? theme.accent : Colors.transparent,
                border: Border.all(
                  color: isSelected ? theme.accent : AppColors.border,
                  width: 1.8,
                ),
              ),
              child: isSelected
                  ? Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 16.sp,
              )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleTheme {
  final Color accent;
  final Color tintBg;
  final Color iconBg;
  final String badgeText;

  const _RoleTheme({
    required this.accent,
    required this.tintBg,
    required this.iconBg,
    required this.badgeText,
  });
}