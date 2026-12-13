import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/presentation/otp.dart';

class PartnerVerificationPendingScreen extends StatefulWidget {
  const PartnerVerificationPendingScreen({super.key});

  @override
  State<PartnerVerificationPendingScreen> createState() =>
      _PartnerVerificationPendingScreenState();
}

class _PartnerVerificationPendingScreenState
    extends State<PartnerVerificationPendingScreen> {
  bool _checking = false;

  String get _phone {
    final args = Get.arguments;
    return args is Map ? (args['phoneNumber']?.toString() ?? '') : '';
  }

  Future<void> _checkAndContinue() async {
    if (_checking || _phone.isEmpty) return;
    setState(() => _checking = true);
    final auth = Get.find<AuthController>();
    final sent = await auth.requestLoginOtp(phone: _phone, role: 'Partner');
    if (!mounted) return;
    setState(() => _checking = false);
    if (!sent) {
      Get.snackbar(
        'Status check failed',
        auth.state.value.errorMessage ?? 'Please try again later.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }
    Get.toNamed(
      AppRoutes.otp,
      arguments: {
        'phoneNumber': _phone,
        'mode': OtpFlowMode.login,
        'role': 'Partner',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24.w),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.hourglass_top_rounded,
                      size: 64.sp, color: AppColors.primaryDark),
                  SizedBox(height: 18.h),
                  Text(
                    'Final verification pending',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 21.sp,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    'Your phone and email checks are complete. DigiNiwas Admin must finish the final review before partner tools are available.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.sp,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: 24.h),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _checking ? null : _checkAndContinue,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: _checking
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Check again and continue'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Get.offAllNamed(AppRoutes.partnerLogin),
                    child: const Text('Back to Partner sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
