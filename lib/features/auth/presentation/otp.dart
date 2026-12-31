import 'dart:async';
import 'package:diginiwas/features/auth/presentation/registration_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';

import '../../../core/routes/app_pages.dart';
import '../../partner/controllers/partner_home_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_toast.dart'; // <-- Yeh AppToast wali file import hai
import '../application/auth_controller.dart';
import '../application/auth_state.dart';
import 'permission_gate_screen.dart';

/// What the "location required" dialog's button should trigger next.
enum _LocationDialogAction { retry, openLocationSettings, openAppSettings, cancel }

/// Whether this OTP screen is verifying a brand-new registration
/// or logging an existing user back in.
enum OtpFlowMode { register, login }

class OtpVerificationScreen extends StatefulWidget {
  final String phoneNumber;
  final OtpFlowMode mode;

  /// 'Buyer' / 'Seller' / 'Partner' — chosen on [ChooseRoleScreen] before
  /// this screen, and needed to know which dashboard to open once OTP is
  /// verified.
  final String role;

  const OtpVerificationScreen({
    super.key,
    required this.phoneNumber,
    required this.role,
    this.mode = OtpFlowMode.register,
  });

  @override
  State<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final AuthController _authController = Get.find<AuthController>();

  // Single controller for the whole 6-digit code — pinput manages the
  // per-box focus/backspace/paste/autofill behaviour internally, so we
  // don't need 6 separate TextEditingControllers/FocusNodes any more.
  final TextEditingController _pinController = TextEditingController();
  final FocusNode _pinFocusNode = FocusNode();

  static const int _resendSeconds = 30;
  int _secondsRemaining = _resendSeconds;
  Timer? _timer;
  bool _isVerifying = false;
  bool _isResending = false;

  /// True only after the OTP send request has returned success.
  /// The user can enter the OTP only when this is true.
  bool _otpReady = false;
  StreamSubscription<AuthState>? _authStateSub;

  @override
  void initState() {
    super.initState();
    _otpReady = _authController.state.value.status == AuthStatus.otpSent;
    _authStateSub = _authController.state.listen((s) {
      if (!mounted) return;
      if (s.status == AuthStatus.otpSent && !_otpReady) {
        setState(() => _otpReady = true);
      } else if (s.status == AuthStatus.error) {
        // Refresh so the send error message can be shown while waiting.
        setState(() {});
      }
    });
    _startTimer();
  }

  void _startTimer() {
    setState(() => _secondsRemaining = _resendSeconds);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    _authStateSub?.cancel();
    _timer?.cancel();
    _pinController.dispose();
    _pinFocusNode.dispose();
    super.dispose();
  }

  Future<void> _resendOtp() async {
    if (_isResending || _secondsRemaining > 0) return;
    setState(() => _isResending = true);
    final success = await _authController.resendOtp();
    if (!mounted) return;
    setState(() => _isResending = false);

    if (success) {
      _pinController.clear();
      _startTimer();
      AppToast.success(context, 'OTP resent successfully.');
    } else {
      final backendError = _authController.state.value.errorMessage;
      AppToast.error(context, backendError ?? 'Could not resend OTP.');
    }
  }

  /// [otpOverride] lets pinput's onCompleted hand us the code directly —
  /// avoids any race where _pinController.text hasn't repainted yet.
  Future<void> _verifyOtp([String? otpOverride]) async {
    if (_isVerifying) return;

    if (!_otpReady) {
      AppToast.error(context, 'OTP is still being sent. Please wait for the OTP.');
      return;
    }

    final otp = (otpOverride ?? _pinController.text).trim();
    if (otp.length != 6) {
      AppToast.error(context, 'Please enter the complete 6-digit OTP.');
      return;
    }

    FocusScope.of(context).unfocus();

    try {
      setState(() => _isVerifying = true);

      final success = await _authController.verifyOtp(otp);

      if (!mounted) return;
      setState(() => _isVerifying = false);

      if (!success) {
        final backendError = _authController.state.value.errorMessage;
        AppToast.error(context, backendError ?? 'Invalid OTP.');
        // Wrong OTP hone par box clear karke cursor wapas start pe le aao.
        _pinController.clear();
        _pinFocusNode.requestFocus();
        return;
      }

      AppToast.success(
        context,
        widget.mode == OtpFlowMode.register
            ? 'Registration successful!'
            : 'Login successful!',
      );

      // Partner dashboard ko fresh controller chahiye (purane account ka data na dikhe).
      if (widget.role.toLowerCase() == 'partner') {
        if (Get.isRegistered<PartnerHomeController>()) {
          Get.delete<PartnerHomeController>(force: true);
        }
        Get.put(PartnerHomeController());
      }

      await AppPermissionHelper.navigateWithPermissionGate(
        dashboardRouteForRole(widget.role),
      );
    } catch (e, st) {
      // Log only in debug builds, never the OTP itself.
      if (kDebugMode) debugPrint('🔴 _verifyOtp() threw: $e\n$st');
      if (mounted) {
        setState(() => _isVerifying = false);
        AppToast.error(context, 'Something went wrong: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      behavior: HitTestBehavior.opaque,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const DigiNiwasLogo(),
                  SizedBox(height: 24.h),

                  // Title & Subtitle
                  Text(
                    'Verify Your Mobile Number',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 21.sp,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'Enter the 6-digit OTP sent to your\nregistered mobile number.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.sp,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: 24.h),

                  // Mobile preview card
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 400.w),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                          horizontal: 16.w, vertical: 14.h),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16.r),
                        boxShadow: [
                          BoxShadow(
                            color:
                            AppColors.textSecondary.withValues(alpha: 0.06),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(8.w),
                            decoration: const BoxDecoration(
                              color: AppColors.softBackground,
                              shape: BoxShape.rectangle,
                            ),
                            child: Icon(Icons.phone_android_rounded,
                                size: 20.sp, color: AppColors.primaryDark),

                          ),
                          SizedBox(width: 12.w),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '+91 ${widget.phoneNumber}',
                                style: TextStyle(
                                  fontSize: 14.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                'REGISTERED NUMBER',
                                style: TextStyle(
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                  color: AppColors.textPlaceholder,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          IconButton(
                            icon: Icon(Icons.edit_outlined,
                                color: AppColors.primaryDark, size: 20.sp),
                            onPressed: () => Get.back(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 28.h),

                  // 6-digit OTP input — pinput handles per-box rendering,
                  // focus movement, backspace, paste and SMS autofill.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 360.w),
                    child: _otpReady
                        ? _buildPinput()
                        : _buildSendingOtpState(),
                  ),
                  SizedBox(height: 10.h),

                  // Resend Timer / Resend Action placed on the right side just below OTP boxes.
                  // While timer is active, only the countdown (e.g. 00:26) is shown without the word "Resend".
                  // When timer finishes, "Resend OTP" clickable button appears.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 360.w),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _secondsRemaining > 0
                          ? Text(
                              '00:${_secondsRemaining.toString().padLeft(2, '0')}',
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            )
                          : GestureDetector(
                              onTap: _isResending ? null : _resendOtp,
                              child: _isResending
                                  ? SizedBox(
                                      width: 14.w,
                                      height: 14.h,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.primary,
                                      ),
                                    )
                                  : Text(
                                      'Resend OTP',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                            ),
                    ),
                  ),
                  SizedBox(height: 22.h),

                  // Verify OTP CTA
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 400.w),
                    child: AppButton(
                      label: 'Verify OTP',
                      icon: Icons.arrow_forward_rounded,
                      isLoading: _isVerifying,
                      onPressed: (_isVerifying || !_otpReady)
                          ? null
                          : () => _verifyOtp(),
                    ),
                  ),
                  SizedBox(height: 24.h),

                  // Bottom Secure Notice matching design
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 16.sp,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        'Never share your OTP with anyone.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Blocks OTP verification until a GPS fix is captured, retrying
  /// through the system prompts as many times as the user is willing to.
  /// Returns false only if the user explicitly cancels.
  Future<bool> _ensureLocationCaptured() async {
    final notifier = _authController;

    // Already have a fix from the previous screen (register/send-otp).
    if (_authController.state.value.location != null) {
      if (kDebugMode) {
        debugPrint('🟢 location already captured earlier, skipping prompt.');
      }
      return true;
    }

    while (mounted) {
      if (kDebugMode) debugPrint('🟢 attempting to capture location...');
      final result = await notifier.captureLocation();
      if (result != null) {
        if (kDebugMode) debugPrint('🟢 location captured -> $result');
        return true;
      }

      final error = _authController.state.value.locationError ??
          'Could not fetch your location.';
      if (kDebugMode) debugPrint('🔴 location capture failed -> $error');
      if (!mounted) return false;

      final action = await _showLocationRequiredDialog(error);
      if (kDebugMode) {
        debugPrint('🟢 user picked $action on location dialog.');
      }
      switch (action) {
        case _LocationDialogAction.openLocationSettings:
          await Geolocator.openLocationSettings();
          continue;
        case _LocationDialogAction.openAppSettings:
          await Geolocator.openAppSettings();
          continue;
        case _LocationDialogAction.retry:
          continue;
        case _LocationDialogAction.cancel:
        case null:
          return false;
      }
    }
    return false;
  }

  Future<_LocationDialogAction?> _showLocationRequiredDialog(String message) {
    final isServiceOff = message.contains('services are turned off');
    final isPermanentlyDenied = message.contains('permanently denied');

    return showDialog<_LocationDialogAction>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Location Required'),
        content: Text(
          '$message\n\nDigiNiwas needs your location to show relevant listings on your home screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _LocationDialogAction.cancel),
            child: const Text('Cancel'),
          ),
          // Always offer a direct path to Settings — even if we guessed the
          // wrong primary action below, the user is never stuck with only
          // a "retry" button that can never succeed (e.g. permission was
          // never declared in the installed build, so retry alone would
          // loop forever with no way out).
          TextButton(
            onPressed: () => Navigator.pop(ctx, _LocationDialogAction.openAppSettings),
            child: const Text('App Settings'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              isPermanentlyDenied
                  ? _LocationDialogAction.openAppSettings
                  : isServiceOff
                  ? _LocationDialogAction.openLocationSettings
                  : _LocationDialogAction.retry,
            ),
            child: Text(
              isPermanentlyDenied
                  ? 'Open App Settings'
                  : isServiceOff
                  ? 'Turn On Location'
                  : 'Allow Location',
            ),
          ),
        ],
      ),
    );
  }

  /// Shown while the OTP send request has not returned success yet.
  /// OTP input stays locked until the send response arrives.
  Widget _buildSendingOtpState() {
    final error = _authController.state.value.errorMessage;
    final hasError = _authController.state.value.status == AuthStatus.error;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 18.h, horizontal: 16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F5),
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!hasError)
            SizedBox(
              width: 22.w,
              height: 22.w,
              child: const CircularProgressIndicator(strokeWidth: 2.4),
            )
          else
            Icon(Icons.error_outline_rounded, color: Colors.red.shade600, size: 24.sp),
          SizedBox(height: 10.h),
          Text(
            hasError
                ? (error ?? 'Could not send OTP. Please tap Resend OTP.')
                : 'Sending OTP to +91 ${widget.phoneNumber}...\nPlease wait, OTP boxes will unlock after it is sent.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w500,
              color: hasError ? Colors.red.shade700 : AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinput() {
    final defaultPinTheme = PinTheme(
      width: 48.w,
      height: 52.h,
      textStyle: TextStyle(
        fontSize: 18.sp,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F5),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.transparent, width: 1.2),
      ),
    );

    final focusedPinTheme = defaultPinTheme.copyDecorationWith(
      border: Border.all(color: AppColors.primary, width: 1.6),
      color: Colors.white,
    );

    final submittedPinTheme = defaultPinTheme.copyDecorationWith(
      border: Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 1.2),
      color: const Color(0xFFE8F5F1),
    );

    final errorPinTheme = defaultPinTheme.copyDecorationWith(
      border: Border.all(color: Colors.red, width: 1.4),
      color: Colors.white,
    );

    return Pinput(
      length: 6,
      controller: _pinController,
      focusNode: _pinFocusNode,
      autofocus: true,
      defaultPinTheme: defaultPinTheme,
      focusedPinTheme: focusedPinTheme,
      submittedPinTheme: submittedPinTheme,
      errorPinTheme: errorPinTheme,
      pinAnimationType: PinAnimationType.fade,
      showCursor: true,
      onCompleted: (pin) {
        FocusScope.of(context).unfocus();
        _verifyOtp(pin);
      },
    );
  }
}