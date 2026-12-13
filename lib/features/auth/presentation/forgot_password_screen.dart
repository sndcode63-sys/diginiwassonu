import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/auth_debug.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../application/auth_controller.dart';
import 'registration_screen.dart' show DigiNiwasLogo;

/// Common Forgot / Reset password screen for Buyer, Seller and Partner
/// Per DigiNiwas Auth API Guide:
/// POST /api/v1/auth/forgot-password { "email": "...", "role": "buyer"|"seller"|"partner" }
/// POST /api/v1/auth/reset-password  { "email": "...", "role": "...", "otp": "...", "newPassword": "..." }
class ForgotPasswordScreen extends StatefulWidget {
  final String? initialRole;
  const ForgotPasswordScreen({super.key, this.initialRole});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final AuthController _auth = Get.find<AuthController>();
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _newPass = TextEditingController();
  final _confirmPass = TextEditingController();

  late String _selectedRole;
  bool _otpStep = false;
  bool _loading = false;
  bool _obscure = true;
  int _timerSeconds = 30;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final argsRole = Get.arguments is Map ? Get.arguments['role']?.toString() : null;
    _selectedRole = widget.initialRole ?? argsRole ?? 'Buyer';
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _timerSeconds = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_timerSeconds <= 1) {
        t.cancel();
        setState(() => _timerSeconds = 0);
      } else {
        setState(() => _timerSeconds--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _otp.dispose();
    _newPass.dispose();
    _confirmPass.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      AppToast.error(context, 'Enter a valid registered email address.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final error = await _auth.forgotPassword(email: email, role: _selectedRole);
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      AppToast.error(context, error);
      return;
    }
    AppToast.success(context, 'Password reset OTP sent to $email');
    _startTimer();
    setState(() => _otpStep = true);
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    final otp = _otp.text.trim();
    final pass = _newPass.text;
    if (otp.length != 6) {
      AppToast.error(context, 'Enter the complete 6-digit OTP.');
      return;
    }
    if (pass.length < 8) {
      AppToast.error(context, 'Password must be at least 8 characters.');
      return;
    }
    if (pass != _confirmPass.text) {
      AppToast.error(context, 'Passwords do not match.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final error = await _auth.resetPassword(
      email: email,
      role: _selectedRole,
      otp: otp,
      newPassword: pass,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      AppToast.error(context, error);
      return;
    }
    AuthDebug.log('FORGOT', 'password reset done -> back to login');
    AppToast.success(context, 'Password reset successfully. You can now login with your new password.');
    Get.offAllNamed(AppRoutes.chooseRole);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
            onPressed: () => Get.back(),
          ),
          title: Text(
            'Reset Password',
            style: TextStyle(
              fontSize: 17.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 16.h),
              physics: const ClampingScrollPhysics(),
              child: Column(
                children: [
                  const DigiNiwasLogo(),
                  SizedBox(height: 18.h),
                  Text(
                    _otpStep
                        ? 'Enter the 6-digit OTP sent to your email and set a new password.'
                        : 'Enter your registered email to receive a password reset OTP.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: 18.h),

                  // Role Selector
                  if (!_otpStep) ...[
                    Container(
                      height: 40.h,
                      padding: EdgeInsets.all(3.r),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8EFF3),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Row(
                        children: ['Buyer', 'Seller', 'Partner'].map((role) {
                          final isSel = _selectedRole.toLowerCase() == role.toLowerCase();
                          return Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedRole = role),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isSel ? AppColors.primary : Colors.transparent,
                                  borderRadius: BorderRadius.circular(18.r),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  role,
                                  style: TextStyle(
                                    fontSize: 12.5.sp,
                                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                                    color: isSel ? Colors.white : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    SizedBox(height: 18.h),
                  ],

                  // Email Field
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Registered Email Address',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0B1B2E),
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F5),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: TextField(
                          controller: _email,
                          enabled: !_otpStep,
                          keyboardType: TextInputType.emailAddress,
                          style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'name@example.com',
                            hintStyle: TextStyle(fontSize: 13.sp, color: const Color(0xFF94A3B8), fontWeight: FontWeight.w400),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 13.h),
                            prefixIcon: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12.w),
                              child: Icon(Icons.mail_outline_rounded, size: 18.sp, color: const Color(0xFF64748B)),
                            ),
                            prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (_otpStep) ...[
                    SizedBox(height: 20.h),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Enter 6-Digit Email OTP',
                          style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: const Color(0xFF0B1B2E)),
                        ),
                        SizedBox(height: 8.h),
                        Center(
                          child: Pinput(
                            length: 6,
                            controller: _otp,
                            defaultPinTheme: PinTheme(
                              width: 48.w,
                              height: 52.h,
                              textStyle: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F5),
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(color: Colors.transparent, width: 1.2),
                              ),
                            ),
                            focusedPinTheme: PinTheme(
                              width: 48.w,
                              height: 52.h,
                              textStyle: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(color: AppColors.primary, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        // Right-aligned Resend Timer / Action without "Resend" while running
                        Align(
                          alignment: Alignment.centerRight,
                          child: _timerSeconds > 0
                              ? Text(
                                  '00:${_timerSeconds.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                )
                              : GestureDetector(
                                  onTap: _loading ? null : () async {
                                    await _sendOtp();
                                  },
                                  child: Text(
                                    'Resend OTP',
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'New Password',
                          style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: const Color(0xFF0B1B2E)),
                        ),
                        SizedBox(height: 6.h),
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F5),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: TextField(
                            controller: _newPass,
                            obscureText: _obscure,
                            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: 'New password (min 8 chars)',
                              hintStyle: TextStyle(fontSize: 13.sp, color: const Color(0xFF94A3B8), fontWeight: FontWeight.w400),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(vertical: 13.h),
                              prefixIcon: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12.w),
                                child: Icon(Icons.lock_outline_rounded, size: 18.sp, color: const Color(0xFF64748B)),
                              ),
                              prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                              suffixIcon: GestureDetector(
                                onTap: () => setState(() => _obscure = !_obscure),
                                child: Padding(
                                  padding: EdgeInsets.only(right: 12.w),
                                  child: Icon(
                                    _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    size: 19.sp,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Confirm New Password',
                          style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: const Color(0xFF0B1B2E)),
                        ),
                        SizedBox(height: 6.h),
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F5),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: TextField(
                            controller: _confirmPass,
                            obscureText: _obscure,
                            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: 'Confirm new password',
                              hintStyle: TextStyle(fontSize: 13.sp, color: const Color(0xFF94A3B8), fontWeight: FontWeight.w400),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(vertical: 13.h),
                              prefixIcon: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12.w),
                                child: Icon(Icons.lock_reset_rounded, size: 18.sp, color: const Color(0xFF64748B)),
                              ),
                              prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                              suffixIcon: GestureDetector(
                                onTap: () => setState(() => _obscure = !_obscure),
                                child: Padding(
                                  padding: EdgeInsets.only(right: 12.w),
                                  child: Icon(
                                    _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    size: 19.sp,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  SizedBox(height: 26.h),
                  AppButton(
                    label: _otpStep ? 'Reset Password' : 'Send Reset OTP',
                    icon: Icons.arrow_forward_rounded,
                    isLoading: _loading,
                    onPressed: _loading ? null : (_otpStep ? _reset : _sendOtp),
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
