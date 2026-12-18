import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/services/firebase_phone_auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_toast.dart';
import '../data/partner_repository.dart';
import 'widgets/partner_ui.dart';

/// Lets a Sub-Agent complete Email OTP and Firebase Phone OTP verification
/// using Partner Application endpoints.
class SubAgentApplicationVerificationScreen extends StatefulWidget {
  const SubAgentApplicationVerificationScreen({super.key});

  @override
  State<SubAgentApplicationVerificationScreen> createState() =>
      _SubAgentApplicationVerificationScreenState();
}

class _SubAgentApplicationVerificationScreenState
    extends State<SubAgentApplicationVerificationScreen> {
  final _applicationId = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _emailOtp = TextEditingController();
  final _phoneOtp = TextEditingController();

  bool _loading = false;
  bool _emailOtpSent = false;
  bool _emailVerified = false;
  bool _phoneOtpSent = false;
  bool _phoneVerified = false;
  String? _verificationToken;
  String? _applicationStatus;
  String? _statusMessage;
  String? _errorMessage;

  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;

  PartnerRepository get _repository => Get.find<PartnerRepository>();

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map) {
      final appId = (args['applicationId'] ?? args['id'] ?? args['_id'] ?? '').toString().trim();
      final email = (args['email'] ?? '').toString().trim();
      final rawPhone = (args['phone'] ?? '').toString().trim();
      final normalizedPhone = Validators.normalizeIndianMobile(rawPhone);

      if (appId.isNotEmpty) _applicationId.text = appId;
      if (email.isNotEmpty) _email.text = email;
      if (normalizedPhone.isNotEmpty) {
        _phone.text = normalizedPhone;
      } else if (rawPhone.isNotEmpty) {
        _phone.text = rawPhone;
      }

      if (args['emailVerified'] == true) {
        _emailVerified = true;
      }
      if (args['phoneVerified'] == true) {
        _phoneVerified = true;
      }
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _applicationId.dispose();
    _email.dispose();
    _phone.dispose();
    _emailOtp.dispose();
    _phoneOtp.dispose();
    super.dispose();
  }

  void _startCooldown([int seconds = 30]) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  String? get _validApplicationId =>
      _applicationId.text.trim().isEmpty ? null : _applicationId.text.trim();

  Future<void> _sendEmailOtp() async {
    final id = _validApplicationId;
    if (id == null) {
      _showError('Enter the Application ID shared by your Agency Owner.');
      return;
    }
    final email = _email.text.trim();
    if (email.isNotEmpty && Validators.email(email) != null) {
      _showError('Enter a valid email address.');
      return;
    }

    await _run(() async {
      final res = await _repository.resendPartnerOtp(id, channel: 'email');
      if (res['alreadyVerified'] == true) {
        final data = res['data'] is Map
            ? Map<String, dynamic>.from(res['data'] as Map)
            : <String, dynamic>{};
        final token = (data['verificationToken'] ?? res['verificationToken'])?.toString();
        if (token != null && token.trim().isNotEmpty) {
          _verificationToken = token.trim();
        }
        _emailVerified = true;
        _emailOtpSent = false;
        _statusMessage = 'Email is already verified. Proceed with Phone OTP verification.';
        await _preparePhoneVerification();
      } else {
        _emailOtpSent = true;
        _statusMessage = email.isNotEmpty
            ? '6-digit email verification code sent to $email.'
            : '6-digit email verification code sent.';
        _startCooldown();
        if (mounted) AppToast.success(context, 'Email verification code sent.');
      }
    });
  }

  Future<void> _verifyEmail() async {
    final id = _validApplicationId;
    if (id == null) {
      _showError('Enter the Application ID shared by your Agency Owner.');
      return;
    }
    final otp = _emailOtp.text.trim();
    if (Validators.otp(otp) != null) {
      _showError('Enter the 6-digit email OTP.');
      return;
    }

    await _run(() async {
      try {
        final response = await _repository.verifyPartnerEmail(id, otp: otp);
        final data = response['data'] is Map
            ? Map<String, dynamic>.from(response['data'] as Map)
            : <String, dynamic>{};
        final token = (data['verificationToken'] ?? response['verificationToken'])?.toString();
        if (token != null && token.trim().isNotEmpty) {
          _verificationToken = token.trim();
        }
      } on PartnerApiException catch (e) {
        final lower = e.message.toLowerCase();
        if (!(lower.contains('already') && lower.contains('verif'))) {
          rethrow;
        }
      }

      _emailVerified = true;
      _statusMessage = 'Email verified! Sending SMS verification code...';
      if (mounted) AppToast.success(context, 'Email verified successfully!');
      await _preparePhoneVerification();
    });
  }

  Future<void> _preparePhoneVerification() async {
    final id = _validApplicationId;
    if (id == null) {
      throw PartnerApiException('Enter a valid Application ID.');
    }

    String registeredPhone = '';
    final token = _verificationToken;
    if (token != null && token.isNotEmpty) {
      try {
        final status = await _repository.getOnboardingStatus(
          id,
          verificationToken: token,
        );
        registeredPhone = (status['phone'] ?? status['mobile'] ?? '').toString();
        if (status['phoneVerified'] == true) {
          _phoneVerified = true;
          _applicationStatus = _extractReadableStatus(status);
          _statusMessage =
              'Email & phone verification is complete!';
          return;
        }
      } catch (_) {}
    }

    final enteredPhone = Validators.normalizeIndianMobile(_phone.text);
    if (enteredPhone.isNotEmpty && Validators.mobile(enteredPhone) != null) {
      throw PartnerApiException('Enter a valid 10-digit Indian mobile number.');
    }

    var phoneToVerify = enteredPhone.isNotEmpty ? enteredPhone : registeredPhone;
    if (token != null &&
        token.isNotEmpty &&
        enteredPhone.isNotEmpty &&
        registeredPhone.isNotEmpty &&
        enteredPhone != Validators.normalizeIndianMobile(registeredPhone)) {
      final updated = await _repository.updateOnboardingPhone(
        id,
        '+91$enteredPhone',
        verificationToken: token,
      );
      phoneToVerify = (updated['phone'] ?? updated['mobile'] ?? '+91$enteredPhone').toString();
    }

    phoneToVerify = Validators.normalizeIndianMobile(phoneToVerify);
    if (Validators.mobile(phoneToVerify) != null) {
      throw PartnerApiException(
        'Enter the 10-digit mobile number for this Sub-Agent application.',
      );
    }

    _phone.text = phoneToVerify;
    await FirebasePhoneAuthService.instance.sendCode(phoneToVerify);
    _phoneOtpSent = true;
    _statusMessage = 'SMS verification code sent to +91 $phoneToVerify.';
    _startCooldown();
  }

  Future<void> _resendPhoneCode() async {
    if (!_emailVerified) {
      _showError('Complete email verification first.');
      return;
    }
    if (_cooldownSeconds > 0) return;
    await _run(() async {
      final phone = Validators.normalizeIndianMobile(_phone.text);
      if (Validators.mobile(phone) != null) {
        throw PartnerApiException('Enter a valid 10-digit mobile number.');
      }
      if (FirebasePhoneAuthService.instance.hasActiveSession) {
        await FirebasePhoneAuthService.instance.resendCode();
      } else {
        await FirebasePhoneAuthService.instance.sendCode(phone);
      }
      _phoneOtpSent = true;
      _statusMessage = 'New SMS verification code sent to +91 $phone.';
      _startCooldown();
    });
  }

  Future<void> _verifyPhone() async {
    final id = _validApplicationId;
    if (id == null || !_emailVerified) {
      _showError('Complete email verification first.');
      return;
    }
    final otp = _phoneOtp.text.trim();
    if (Validators.otp(otp) != null) {
      _showError('Enter the 6-digit SMS code.');
      return;
    }

    await _run(() async {
      final idToken = await FirebasePhoneAuthService.instance.verifyCode(otp);
      Map<String, dynamic> verification = const {};
      try {
        verification = await _repository.verifyPartnerPhone(id, idToken: idToken);
      } finally {
        await FirebasePhoneAuthService.instance.signOut();
      }

      _phoneVerified = true;
      _phoneOtpSent = false;

      Map<String, dynamic> status = const {};
      if (_verificationToken != null && _verificationToken!.isNotEmpty) {
        try {
          status = await _repository.getOnboardingStatus(
            id,
            verificationToken: _verificationToken,
          );
        } catch (_) {}
      }

      final vData = verification['data'] is Map
          ? Map<String, dynamic>.from(verification['data'] as Map)
          : verification;
      _applicationStatus = _extractReadableStatus(
        status.isNotEmpty ? status : vData,
        fallback: 'Verification Complete',
      );
      _statusMessage =
          'Email and phone verification completed successfully!';
      if (mounted) {
        AppToast.success(context, 'Email & phone verified successfully!');
      }
    });
  }

  Future<void> _refreshApplicationStatus() async {
    final id = _validApplicationId;
    if (!_phoneVerified || id == null) return;
    await _run(() async {
      final status = await _repository.getOnboardingStatus(
        id,
        verificationToken: _verificationToken,
      );
      _applicationStatus = _extractReadableStatus(status, fallback: 'Submitted');
      _statusMessage = 'Current status: $_applicationStatus.';
    });
  }

  String _extractReadableStatus(
    Map<String, dynamic> data, {
    String fallback = 'Submitted',
  }) {
    final raw = (data['accountStatus'] ??
            data['applicationStatus'] ??
            data['onboardingStatus'] ??
            data['status'] ??
            fallback)
        .toString()
        .trim();
    if (raw.isEmpty) return fallback;
    return raw.replaceAll('_', ' ');
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      await action();
    } catch (error) {
      _errorMessage = error is PartnerApiException
          ? error.message
          : error is FirebaseOtpException
              ? error.message
              : 'Could not complete verification. Please check the details and try again.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String message) {
    setState(() => _errorMessage = message);
    AppToast.showError(message);
  }

  Widget _stepPill(int number, String label, {required bool done, required bool active}) {
    final Color bg = done
        ? const Color(0xFFDCFCE7)
        : (active ? const Color(0xFFE8F3EF) : const Color(0xFFF1F5F9));
    final Color fg = done
        ? const Color(0xFF15803D)
        : (active ? AppColors.primary : PartnerColors.textSecondary);
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 6.w),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(
            color: active || done ? fg.withValues(alpha: 0.35) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              done ? Icons.check_circle_rounded : Icons.circle,
              size: done ? 15.sp : 8.sp,
              color: fg,
            ),
            SizedBox(width: 5.w),
            Flexible(
              child: Text(
                '$number. $label',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int? maxLength,
    bool enabled = true,
    IconData? icon,
    String? prefixText,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: TextField(
        controller: controller,
        enabled: enabled && !_loading,
        keyboardType: keyboardType,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          prefixText: prefixText,
          prefixIcon: icon != null ? Icon(icon, size: 19.sp, color: AppColors.primary) : null,
          counterText: '',
          filled: true,
          fillColor: (enabled && !_loading) ? Colors.white : const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _button(String label, Future<void> Function() action) => SizedBox(
        width: double.infinity,
        height: 48.h,
        child: ElevatedButton(
          onPressed: _loading ? null : action,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
          ),
          child: _loading
              ? SizedBox.square(
                  dimension: 20.w,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  label,
                  style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700),
                ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PartnerTheme(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: const PartnerRectangleAppBar(
          title: 'Sub-Agent Verification',
          subtitle: 'Verify Email & Phone Number',
        ),
        body: SafeArea(
          child: ListView(
            padding: EdgeInsets.all(18.w),
            children: [
              // Step Progress Bar
              Row(
                children: [
                  _stepPill(1, 'Email', done: _emailVerified, active: !_emailVerified),
                  SizedBox(width: 8.w),
                  _stepPill(
                    2,
                    'Phone',
                    done: _phoneVerified,
                    active: _emailVerified && !_phoneVerified,
                  ),
                  SizedBox(width: 8.w),
                  _stepPill(
                    3,
                    'Verified',
                    done: _emailVerified && _phoneVerified,
                    active: _phoneVerified,
                  ),
                ],
              ),
              SizedBox(height: 16.h),

              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14.r),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.verified_user_outlined, color: AppColors.primary, size: 20.sp),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        'Complete both Email OTP and Mobile OTP verification for this Sub-Agent application.',
                        style: TextStyle(
                          fontSize: 12.sp,
                          height: 1.4,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: const Color(0xFFE6EFEA)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _field(
                      _applicationId,
                      'Application ID *',
                      icon: Icons.badge_outlined,
                      enabled: !_emailVerified,
                    ),
                    _field(
                      _email,
                      'Application Email',
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      enabled: !_emailOtpSent && !_emailVerified,
                    ),
                    _field(
                      _phone,
                      'Mobile Number (10 digits)',
                      icon: Icons.phone_android_rounded,
                      prefixText: '+91 ',
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      enabled: !_phoneVerified,
                    ),

                    if (!_emailVerified && !_emailOtpSent)
                      _button('Send Email OTP', _sendEmailOtp)
                    else if (!_emailVerified && _emailOtpSent) ...[
                      _field(
                        _emailOtp,
                        'Enter 6-Digit Email OTP',
                        icon: Icons.mark_email_read_outlined,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                      ),
                      _button('Verify Email', _verifyEmail),
                      SizedBox(height: 6.h),
                      Center(
                        child: TextButton(
                          onPressed: (_loading || _cooldownSeconds > 0) ? null : _sendEmailOtp,
                          child: Text(
                            _cooldownSeconds > 0
                                ? 'Resend Email OTP in ${_cooldownSeconds}s'
                                : 'Resend Email OTP',
                          ),
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                        margin: EdgeInsets.only(bottom: 12.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_rounded, color: Color(0xFF15803D)),
                            SizedBox(width: 8.w),
                            const Text(
                              'Email Verified',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF15803D),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (_emailVerified && !_phoneVerified) ...[
                      if (_phoneOtpSent) ...[
                        _field(
                          _phoneOtp,
                          'Enter 6-Digit SMS OTP',
                          icon: Icons.sms_outlined,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                        ),
                        _button('Verify Phone', _verifyPhone),
                        SizedBox(height: 6.h),
                        Center(
                          child: TextButton(
                            onPressed:
                                (_loading || _cooldownSeconds > 0) ? null : _resendPhoneCode,
                            child: Text(
                              _cooldownSeconds > 0
                                  ? 'Resend SMS OTP in ${_cooldownSeconds}s'
                                  : 'Resend SMS OTP',
                            ),
                          ),
                        ),
                      ] else
                        _button(
                          'Send SMS Verification Code',
                          () => _run(_preparePhoneVerification),
                        ),
                    ],

                    if (_emailVerified && _phoneVerified) ...[
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                        margin: EdgeInsets.only(bottom: 14.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle_rounded, color: Color(0xFF15803D)),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                'Phone Verified${_applicationStatus != null ? ' • $_applicationStatus' : ''}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_verificationToken != null && _verificationToken!.isNotEmpty) ...[
                        _button('Refresh Application Status', _refreshApplicationStatus),
                        SizedBox(height: 10.h),
                      ],
                      SizedBox(
                        width: double.infinity,
                        height: 46.h,
                        child: OutlinedButton(
                          onPressed: () => Get.back(result: true),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                          ),
                          child: Text(
                            'Done',
                            style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (_errorMessage != null) ...[
                SizedBox(height: 12.h),
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626)),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(color: const Color(0xFFB91C1C), fontSize: 12.sp),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_statusMessage != null) ...[
                SizedBox(height: 12.h),
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: TextStyle(
                      height: 1.4,
                      fontSize: 12.sp,
                      color: const Color(0xFF334155),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
