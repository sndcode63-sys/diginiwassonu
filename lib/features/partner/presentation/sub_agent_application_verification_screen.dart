import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/services/firebase_phone_auth_service.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_toast.dart';
import '../data/partner_repository.dart';

/// Lets a SubAgent complete the email and Firebase phone checks for an
/// application created by their team owner. The email verification token is
/// kept in memory only and is never written to device storage.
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
  String? _statusMessage;
  String? _errorMessage;

  PartnerRepository get _repository => Get.find<PartnerRepository>();

  @override
  void dispose() {
    _applicationId.dispose();
    _email.dispose();
    _phone.dispose();
    _emailOtp.dispose();
    _phoneOtp.dispose();
    super.dispose();
  }

  String? get _validApplicationId =>
      _applicationId.text.trim().isEmpty ? null : _applicationId.text.trim();

  Future<void> _sendEmailOtp() async {
    final id = _validApplicationId;
    if (id == null) {
      _showError('Enter the Application ID shared by the owner.');
      return;
    }
    final email = _email.text.trim();
    if (Validators.email(email) != null) {
      _showError('Enter the email used for this application.');
      return;
    }
    await _run(() async {
      await _repository.resendPartnerOtp(id, channel: 'email');
      _emailOtpSent = true;
      _statusMessage = 'Email verification code sent.';
    });
  }

  Future<void> _verifyEmail() async {
    final id = _validApplicationId;
    if (id == null) {
      _showError('Enter the Application ID shared by the owner.');
      return;
    }
    final otp = _emailOtp.text.trim();
    if (Validators.otp(otp) != null) {
      _showError('Enter the 6-digit email code.');
      return;
    }
    await _run(() async {
      final response = await _repository.verifyPartnerEmail(id, otp: otp);
      final data = response['data'] is Map
          ? Map<String, dynamic>.from(response['data'] as Map)
          : <String, dynamic>{};
      final token = (data['verificationToken'] ?? response['verificationToken'])?.toString();
      if (token == null || token.trim().isEmpty) {
        throw PartnerApiException('Email verified, but the server did not return the verification token.');
      }
      _verificationToken = token;
      _emailVerified = true;
      _statusMessage = 'Email verified. Send the SMS code to verify the application phone.';
      await _preparePhoneVerification();
    });
  }

  Future<void> _preparePhoneVerification() async {
    final id = _validApplicationId;
    final token = _verificationToken;
    if (id == null || token == null) {
      throw PartnerApiException('Verify the application email first.');
    }
    final status = await _repository.getPartnerOnboardingStatus(
      applicationId: id,
      verificationToken: token,
    );
    final registeredPhone = (status['phone'] ?? status['mobile'] ?? '').toString();
    final enteredPhone = Validators.normalizeIndianMobile(_phone.text);
    if (enteredPhone.isNotEmpty && Validators.mobile(enteredPhone) != null) {
      throw PartnerApiException('Enter a valid 10-digit mobile number.');
    }
    var phoneToVerify = enteredPhone.isNotEmpty ? enteredPhone : registeredPhone;
    if (enteredPhone.isNotEmpty && registeredPhone.isNotEmpty &&
        enteredPhone != Validators.normalizeIndianMobile(registeredPhone)) {
      final updated = await _repository.updatePendingPartnerPhone(
        applicationId: id,
        verificationToken: token,
        phone: '+91$enteredPhone',
      );
      phoneToVerify = (updated['phone'] ?? updated['mobile'] ?? '+91$enteredPhone').toString();
    }
    phoneToVerify = Validators.normalizeIndianMobile(phoneToVerify);
    if (Validators.mobile(phoneToVerify) != null) {
      throw PartnerApiException('No valid mobile number is on the application. Enter the number to use.');
    }
    _phone.text = phoneToVerify;
    await FirebasePhoneAuthService.instance.sendCode(phoneToVerify);
    _phoneOtpSent = true;
    _statusMessage = 'SMS code sent to +91 $phoneToVerify.';
  }

  Future<void> _resendPhoneCode() async {
    if (!_emailVerified) {
      _showError('Verify the email before requesting SMS verification.');
      return;
    }
    await _run(() async {
      final phone = Validators.normalizeIndianMobile(_phone.text);
      if (FirebasePhoneAuthService.instance.hasActiveSession) {
        await FirebasePhoneAuthService.instance.resendCode();
      } else {
        await FirebasePhoneAuthService.instance.sendCode(phone);
      }
      _phoneOtpSent = true;
      _statusMessage = 'A new SMS code was requested.';
    });
  }

  Future<void> _verifyPhone() async {
    final id = _validApplicationId;
    if (id == null || !_emailVerified || _verificationToken == null) {
      _showError('Complete email verification first.');
      return;
    }
    if (Validators.otp(_phoneOtp.text.trim()) != null) {
      _showError('Enter the 6-digit SMS code.');
      return;
    }
    await _run(() async {
      final idToken = await FirebasePhoneAuthService.instance.verifyCode(_phoneOtp.text.trim());
      final verification = await _repository.verifyPartnerPhone(id, idToken: idToken);
      await FirebasePhoneAuthService.instance.signOut();
      _phoneVerified = true;
      final status = await _repository.getPartnerOnboardingStatus(
        applicationId: id,
        verificationToken: _verificationToken!,
      );
      final rawStatus = (status['accountStatus'] ??
              status['applicationStatus'] ??
              status['onboardingStatus'] ??
              status['status'] ??
              (verification['data'] is Map
                  ? (verification['data'] as Map)['applicationStatus']
                  : verification['applicationStatus']) ??
              'VERIFICATION_COMPLETE')
          .toString()
          .replaceAll('_', ' ');
      _statusMessage = 'Email and phone verified. Application status: $rawStatus. '
          'The owner/Admin must finish approval before Partner login is enabled.';
      _phoneOtpSent = false;
    });
  }

  Future<void> _refreshApplicationStatus() async {
    final id = _validApplicationId;
    final token = _verificationToken;
    if (!_phoneVerified || id == null || token == null) return;
    await _run(() async {
      final status = await _repository.getPartnerOnboardingStatus(
        applicationId: id,
        verificationToken: token,
      );
      final rawStatus = (status['accountStatus'] ??
              status['applicationStatus'] ??
              status['onboardingStatus'] ??
              status['status'] ??
              'Submitted')
          .toString()
          .replaceAll('_', ' ');
      _statusMessage = 'Application status: $rawStatus. Owner/Admin approval is still required before Partner login.';
    });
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

  Widget _field(TextEditingController controller, String label,
      {TextInputType? keyboardType, int? maxLength, bool enabled = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        enabled: enabled && !_loading,
        keyboardType: keyboardType,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          counterText: '',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Widget _button(String label, Future<void> Function() action) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _loading ? null : action,
          child: _loading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sub-Agent verification')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Enter the application details shared by your team owner. Email and phone verification do not grant login access; owner/Admin approval is still required.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 20),
            _field(_applicationId, 'Application ID', enabled: !_emailVerified),
            _field(_email, 'Application email', keyboardType: TextInputType.emailAddress, enabled: !_emailOtpSent),
            _field(_phone, 'Application mobile number', keyboardType: TextInputType.phone, maxLength: 10, enabled: !_emailVerified),
            if (!_emailOtpSent)
              _button('Send email code', _sendEmailOtp)
            else if (!_emailVerified) ...[
              _field(_emailOtp, 'Email code', keyboardType: TextInputType.number, maxLength: 6),
              _button('Verify email', _verifyEmail),
              TextButton(onPressed: _loading ? null : _sendEmailOtp, child: const Text('Resend email code')),
            ] else
              const ListTile(
                leading: Icon(Icons.check_circle, color: Colors.green),
                title: Text('Email verified'),
              ),
            if (_emailVerified && !_phoneVerified && _phoneOtpSent) ...[
              _field(_phoneOtp, 'SMS code', keyboardType: TextInputType.number, maxLength: 6),
              _button('Verify phone and check status', _verifyPhone),
              TextButton(onPressed: _loading ? null : _resendPhoneCode, child: const Text('Resend SMS code')),
            ] else if (_emailVerified && !_phoneVerified && !_phoneOtpSent)
              _button('Check application and send SMS code', () => _run(_preparePhoneVerification)),
            if (_phoneVerified)
              _button('Refresh application status', _refreshApplicationStatus),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            ],
            if (_statusMessage != null) ...[
              const SizedBox(height: 16),
              Text(_statusMessage!, style: const TextStyle(height: 1.4)),
            ],
          ],
        ),
      ),
    );
  }
}
