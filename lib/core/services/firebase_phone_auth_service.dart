import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../config/auth_config.dart';
import '../utils/auth_debug.dart';

/// Friendly error for Firebase phone-auth failures.
class FirebaseOtpException implements Exception {
  FirebaseOtpException(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}

/// Wraps FirebaseAuth phone verification so the repository only deals with
/// three calls: [sendCode] -> [resendCode] -> [verifyCode] (returns idToken).
class FirebasePhoneAuthService {
  FirebasePhoneAuthService._();
  static final FirebasePhoneAuthService instance = FirebasePhoneAuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _verificationId;
  int? _resendToken;
  String? _phone;

  /// Sends the SMS. Completes ONLY when Firebase confirms the code was sent
  /// (`codeSent`), so the UI never opens the OTP screen before the send
  /// request has actually succeeded.
  Future<void> sendCode(String phone, {bool isResend = false}) async {
    final e164 = AuthConfig.e164(phone);
    AuthDebug.log('FIREBASE',
        '${isResend ? 'resendCode' : 'sendCode'} -> $e164 (resendToken=${isResend ? _resendToken : null})');

    if (!isResend) {
      _verificationId = null;
      _resendToken = null;
    }
    _phone = phone;

    final completer = Completer<void>();

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: e164,
        timeout: const Duration(seconds: 30),
        forceResendingToken: isResend ? _resendToken : null,
        verificationCompleted: (PhoneAuthCredential credential) {
          // Android may auto-retrieve the SMS. We still wait for `codeSent`
          // and require the user to type the OTP in the OTP screen.
          AuthDebug.log('FIREBASE', 'verificationCompleted (auto-retrieved on device)');
        },
        verificationFailed: (FirebaseAuthException e) {
          AuthDebug.error('FIREBASE', 'verificationFailed code=${e.code}', e.message);
          if (!completer.isCompleted) {
            completer.completeError(FirebaseOtpException(_friendly(e), code: e.code));
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          AuthDebug.log('FIREBASE', 'codeSent verificationId=${verificationId.substring(0, 6)}…');
          _verificationId = verificationId;
          _resendToken = resendToken;
          if (!completer.isCompleted) completer.complete();
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          AuthDebug.log('FIREBASE', 'codeAutoRetrievalTimeout (user must type OTP)');
          // Keep the existing verificationId; do not overwrite a newer one.
          _verificationId ??= verificationId;
          if (!completer.isCompleted) {
            // Send already failed if we reach timeout without codeSent.
            completer.completeError(FirebaseOtpException(
                'Could not send OTP. Please check your connection and try again.'));
          }
        },
      );
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(e is FirebaseOtpException
            ? e
            : FirebaseOtpException('Could not send OTP. Please try again.'));
      }
    }

    return completer.future.timeout(
      const Duration(seconds: 40),
      onTimeout: () => throw FirebaseOtpException(
          'OTP request timed out. Please check your internet and try again.'),
    );
  }

  Future<void> resendCode() async {
    if (_phone == null) {
      throw FirebaseOtpException('Please request an OTP first.');
    }
    return sendCode(_phone!, isResend: true);
  }

  /// Verifies the typed OTP with Firebase and returns a fresh Firebase idToken.
  Future<String> verifyCode(String smsCode) async {
    AuthDebug.log('FIREBASE', 'verifyCode (otp length=${smsCode.length})');

    if (_verificationId == null) {
      throw FirebaseOtpException(
          'OTP is not sent yet or the session expired. Please wait for the OTP or resend it.');
    }

    final credential = PhoneAuthProvider.credential(
      verificationId: _verificationId!,
      smsCode: smsCode.trim(),
    );

    try {
      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      if (user == null) {
        throw FirebaseOtpException('Verification failed. Please try again.');
      }
      // Security: the verified number must match the entered number.
      final expected = _phone == null ? null : AuthConfig.e164(_phone!);
      final verifiedPhone = user.phoneNumber;
      if (expected != null &&
          verifiedPhone != null &&
          verifiedPhone.isNotEmpty &&
          verifiedPhone != expected) {
        AuthDebug.error('FIREBASE',
            'phone mismatch expected=$expected got=$verifiedPhone', null);
        await signOut();
        throw FirebaseOtpException(
            'Verified number does not match the number you entered. Please try again.');
      }
      final idToken = await user.getIdToken(true);
      if (idToken == null || idToken.isEmpty) {
        throw FirebaseOtpException('Could not get a verification token.');
      }
      AuthDebug.log('FIREBASE',
          'signIn OK uid=${user.uid} phone=${user.phoneNumber} idToken=${idToken.substring(0, 8)}…(${idToken.length} chars)');
      return idToken;
    } on FirebaseAuthException catch (e) {
      AuthDebug.error('FIREBASE', 'signInWithCredential failed code=${e.code}', e.message);
      throw FirebaseOtpException(_friendly(e), code: e.code);
    }
  }

  /// True when an OTP send has completed and the typed code can be verified.
  bool get hasActiveSession => _verificationId != null;

  /// Clear old OTP state before a new number / new flow.
  void reset() {
    _verificationId = null;
    _resendToken = null;
    _phone = null;
  }

  /// Firebase session is only for OTP proof — the app session is the backend JWT.
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      AuthDebug.log('FIREBASE', 'signed out of Firebase (backend JWT is the session)');
    } catch (_) {}
  }

  String _friendly(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return 'Invalid phone number. Please check and try again.';
      case 'invalid-verification-code':
        return 'Incorrect OTP. Please check the code and try again.';
      case 'session-expired':
      case 'code-expired':
        return 'OTP expired. Please request a new one.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a while and try again.';
      case 'quota-exceeded':
        return 'SMS limit reached for now. Please try again later.';
      case 'network-request-failed':
        return 'No internet connection. Please check and retry.';
      case 'app-not-authorized':
      case 'missing-client-identifier':
      case 'invalid-app-credential':
        return 'App is not authorised for phone login. Please update the app or contact support.';
      case 'operation-not-allowed':
        return 'Phone sign-in is not enabled right now. Please contact support.';
      default:
        return e.message ?? 'OTP verification failed. Please try again.';
    }
  }
}
