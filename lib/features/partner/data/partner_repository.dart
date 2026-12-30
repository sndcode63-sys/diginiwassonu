import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../seller/data/property_payload_builder.dart';
import '../../../features/partner/models/partner_models.dart';
import '../../buyer/models/cms_service_model.dart';
import '../../../core/network/api_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/utils/app_logger.dart';

class PartnerApiException implements Exception {
  PartnerApiException(this.message, {this.statusCode, this.data});
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? data;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Covers all 51 DigiNiwas Partner APIs (application, auth, management,
/// team, credits, leads, properties, promotions). Admin-only methods are
/// included for completeness but have no agent UI screens.
class PartnerRepository {
  PartnerRepository(this._api, [SecureStorageService? storage])
      : _storage = storage ?? SecureStorageService.instance;

  final ApiService _api;
  final SecureStorageService _storage;

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  void _ensureSuccess(Map<String, dynamic> data, {required String fallback}) {
    if (data['success'] == false) {
      final message = data['message'];
      throw PartnerApiException(
        message is String && message.isNotEmpty ? message : fallback,
      );
    }
  }

  String _extract(DioException e, {required String fallback}) {
    final data = e.response?.data;
    if (data is Map) {
      final err = data['error'];
      final msg = data['message'];
      if (err is String && err.trim().isNotEmpty) {
        if (msg is String && msg.trim().isNotEmpty && err.trim() != msg.trim()) {
          return '${msg.trim()}: ${err.trim()}';
        }
        return err.trim();
      }
      if (msg is String && msg.trim().isNotEmpty) {
        return msg.trim();
      }
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return 'Server took too long to respond. Please try again.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Could not connect to the server.';
    }
    return fallback;
  }

  PartnerApiException _exception(DioException e, {required String fallback}) {
    final raw = e.response?.data;
    Map<String, dynamic>? data;
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final nested = map['data'];
      if (nested is Map) {
        data = Map<String, dynamic>.from(nested);
      } else {
        data = map;
      }
    }
    return PartnerApiException(
      _extract(e, fallback: fallback),
      statusCode: e.response?.statusCode,
      data: data,
    );
  }

  Future<void> clearPartnerSession() => _storage.clearTokens();

  Future<void> _persistSession(Map<String, dynamic> response) async {
    final token = (response['token'] ?? response['accessToken']) as String?;
    if (token != null && token.isNotEmpty) {
      await _storage.saveAccessToken(token);
    }
    final rawUser = response['data'] ?? response['partner'] ?? response['user'];
    if (rawUser is Map) {
      final map = Map<String, dynamic>.from(rawUser);
      Map<String, dynamic> nested = {};
      if (map['partner'] is Map) {
        nested = Map<String, dynamic>.from(map['partner'] as Map);
      } else if (map['seller'] is Map) {
        nested = Map<String, dynamic>.from(map['seller'] as Map);
      } else if (map['user'] is Map) {
        nested = Map<String, dynamic>.from(map['user'] as Map);
      }

      nested.forEach((k, v) {
        map.putIfAbsent(k, () => v);
      });
      for (final k in ['name', 'fullName', 'userName', 'phone', 'email', '_id', 'id', 'role', 'partnerId']) {
        if ((map[k] == null || '${map[k]}'.trim().isEmpty) && nested[k] != null && '${nested[k]}'.trim().isNotEmpty) {
          map[k] = nested[k];
        }
      }

      map['role'] = map['role'] ?? 'Partner';
      map['mustChangePassword'] = response['mustChangePassword'] == true;
      await _storage.saveUserData(jsonEncode(map));
      try {
        await StorageService.instance.saveSession(
          token: token ?? '',
          data: map,
        );
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // 1. Partner Application APIs
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> registerPartnerApplication(
      Map<String, dynamic> payload,
      ) async {
    try {
      final data = Map<String, dynamic>.from(payload);
      final accType = (data['accountType']?.toString() ?? '').toLowerCase().trim();
      if (accType == 'agency') {
        data['accountType'] = 'team';
      } else if (accType != 'team' && accType != 'single') {
        data['accountType'] = 'single';
      }
      // Live DigiNiwas API expects an object, not a bare boolean:
      // { accepted: true, privacyNoticeVersion: "v1" }
      final consent = data['privacyConsent'];
      if (consent is! Map) {
        data['privacyConsent'] = {
          'accepted': true,
          'privacyNoticeVersion': 'v1',
        };
      } else {
        final map = Map<String, dynamic>.from(consent);
        map['accepted'] = map['accepted'] == true || map['accepted'] == 'true';
        map['privacyNoticeVersion'] =
            asString(map['privacyNoticeVersion']) ?? 'v1';
        data['privacyConsent'] = map;
      }

      final response = await _api.post(
        ApiConstants.partnerApplicationsRegister,
        data: data,
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Registration failed.');
      final vt = asString(asMap(body['data'])['verificationToken']) ??
          asString(body['verificationToken']);
      if (vt != null && vt.isNotEmpty) {
        await SecureStorageService.instance.savePartnerVerificationToken(vt);
      }
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('registerPartnerApplication failed', e, st);
      throw _exception(
        e,
        fallback: 'Could not register partner application.',
      );
    }
  }

  /// POST /partner-applications/:id/resend-otp
  /// Body + query: `{ "channel": "email" | "phone" }`
  /// Treats "already verified" responses as a soft success.
  Future<Map<String, dynamic>> resendPartnerOtp(
      String id, {
        required String channel,
      }) async {
    final normalized = channel.trim().toLowerCase();
    try {
      final response = await _api.post(
        '${ApiConstants.partnerApplications}/$id/resend-otp',
        queryParameters: {'channel': normalized},
        data: {'channel': normalized},
        options: Options(extra: {'skipAuth': true}),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not resend OTP.');
      return {
        ...body,
        'alreadyVerified': false,
        'channel': normalized,
      };
    } on DioException catch (e, st) {
      AppLogger.e('resendPartnerOtp failed', e, st);
      final message = _extract(e, fallback: 'Could not resend OTP.');
      final lower = message.toLowerCase();
      final alreadyVerified = lower.contains('already verified') ||
          lower.contains('already verify');
      if (alreadyVerified) {
        final errData = asMap(e.response?.data is Map
            ? (e.response!.data as Map)['data']
            : null);
        final vt = asString(errData['verificationToken']) ??
            (e.response?.data is Map
                ? asString((e.response!.data as Map)['verificationToken'])
                : null);
        if (vt != null && vt.isNotEmpty) {
          await SecureStorageService.instance.savePartnerVerificationToken(vt);
        }
        return {
          'success': true,
          'message': message,
          'alreadyVerified': true,
          'channel': normalized,
          'data': errData,
        };
      }
      throw _exception(e, fallback: 'Could not resend OTP.');
    }
  }

  Future<Map<String, dynamic>> verifyPartnerEmail(
      String id, {
        required String otp,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnerApplications}/$id/verify-email',
        data: {'otp': otp},
        options: Options(extra: {'skipAuth': true}),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Email verification failed.');
      final vt = asString(asMap(body['data'])['verificationToken']) ??
          asString(body['verificationToken']);
      if (vt != null && vt.isNotEmpty) {
        await SecureStorageService.instance.savePartnerVerificationToken(vt);
      }
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('verifyPartnerEmail failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not verify email.'),
      );
    }
  }

  /// Verify Partner Phone via Firebase ID Token: PATCH /api/v1/partner-applications/:id/verify-phone
  /// Body per API Guide: { "idToken": "..." }
  Future<Map<String, dynamic>> verifyPartnerPhone(
      String id, {
        String? otp,
        String? idToken,
      }) async {
    try {
      // Raw SMS OTP kabhi backend ko nahi jaata — sirf Firebase idToken (API guide).
      if (idToken == null || idToken.trim().isEmpty) {
        throw PartnerApiException(
            'Phone verification failed. Please verify the SMS OTP again.');
      }
      final payload = <String, dynamic>{'idToken': idToken.trim()};

      final response = await _api.patch(
        '${ApiConstants.partnerApplications}/$id/verify-phone',
        data: payload,
        options: Options(extra: {'skipAuth': true}),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Phone verification failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('verifyPartnerPhone failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not verify phone.'),
      );
    }
  }

  /// GET /v1/partner-applications/:id/onboarding-status (Bearer <verificationToken>)
  Future<Map<String, dynamic>> getOnboardingStatus(
    String id, {
    String? verificationToken,
  }) async {
    final vt = (verificationToken != null && verificationToken.trim().isNotEmpty)
        ? verificationToken.trim()
        : await SecureStorageService.instance.getPartnerVerificationToken();
    try {
      final response = await _api.get(
        ApiConstants.partnerOnboardingStatus(id),
        options: (vt != null && vt.isNotEmpty)
            ? Options(
                extra: {'skipAuth': true, 'silentStatuses': [401, 403, 404]},
                headers: {'Authorization': 'Bearer $vt'},
              )
            : Options(extra: {'skipAuth': true, 'silentStatuses': [401, 403, 404]}),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load onboarding status.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getOnboardingStatus failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load onboarding status.'),
      );
    }
  }

  /// PATCH /v1/partner-applications/:id/onboarding-status  { "phone": "+91..." }
  Future<Map<String, dynamic>> updateOnboardingPhone(
    String id,
    String phone, {
    String? verificationToken,
  }) async {
    final vt = (verificationToken != null && verificationToken.trim().isNotEmpty)
        ? verificationToken.trim()
        : await SecureStorageService.instance.getPartnerVerificationToken();
    try {
      final response = await _api.patch(
        ApiConstants.partnerOnboardingStatus(id),
        data: {'phone': phone},
        options: (vt != null && vt.isNotEmpty)
            ? Options(
                extra: {'skipAuth': true},
                headers: {'Authorization': 'Bearer $vt'},
              )
            : Options(extra: {'skipAuth': true}),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not update phone number.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('updateOnboardingPhone failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not update phone number.'),
      );
    }
  }

  /// POST /v1/partner-applications/:id/onboarding-session  { "password": "..." }
  Future<Map<String, dynamic>> recoverOnboardingSession(String id, String password) async {
    try {
      final response = await _api.post(
        ApiConstants.partnerOnboardingSession(id),
        data: {'password': password},
        options: Options(extra: {'skipAuth': true}),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not recover onboarding session.');
      final vt = asString(asMap(body['data'])['verificationToken']) ??
          asString(body['verificationToken']);
      if (vt != null && vt.isNotEmpty) {
        await SecureStorageService.instance.savePartnerVerificationToken(vt);
      }
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('recoverOnboardingSession failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not recover onboarding session.'),
      );
    }
  }

  /// Admin: GET /partner-applications
  Future<List<Map<String, dynamic>>> getPartnerApplications({
    String? accountType,
    String? agencyOwnerId,
    String? search,
    String? status,
  }) async {
    try {
      final response = await _api.get(
        ApiConstants.partnerApplications,
        queryParameters: {
          if (accountType != null) 'accountType': accountType,
          if (agencyOwnerId != null) 'agencyOwnerId': agencyOwnerId,
          if (search != null) 'search': search,
          if (status != null) 'status': status,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load applications.');
      return asMapList(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getPartnerApplications failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load applications.'),
      );
    }
  }

  Future<Map<String, dynamic>> getPartnerApplicationById(String id) async {
    try {
      final response =
      await _api.get('${ApiConstants.partnerApplications}/$id');
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load application.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getPartnerApplicationById failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load application.'),
      );
    }
  }

  Future<Map<String, dynamic>> approvePartnerApplication(String id) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnerApplications}/$id/approve',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Approve failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('approvePartnerApplication failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not approve.'));
    }
  }

  Future<Map<String, dynamic>> verifyPartnerApplication(String id) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnerApplications}/$id/verify',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Verify failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('verifyPartnerApplication failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not verify.'));
    }
  }

  Future<Map<String, dynamic>> partnerApplicationActionRequired(
      String id,
      ) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnerApplications}/$id/action-required',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Action required failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('partnerApplicationActionRequired failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not mark action required.'),
      );
    }
  }

  Future<Map<String, dynamic>> rejectPartnerApplication(String id) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnerApplications}/$id/reject',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Reject failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('rejectPartnerApplication failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not reject.'));
    }
  }

  // ---------------------------------------------------------------------------
  // 2. Partner Management APIs
  // ---------------------------------------------------------------------------

  Future<List<PartnerProperty>> getUnassignedProperties() async {
    try {
      final response = await _api.get(
        ApiConstants.partnersUnassignedProperties,
        options: Options(extra: {'silentStatuses': [403, 404]}),
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      _ensureSuccess(body, fallback: 'Could not load unassigned properties.');
      return extractDataList(body).map(PartnerProperty.new).toList();
    } on DioException catch (e, st) {
      final code = e.response?.statusCode;
      if (code == 403 || code == 404) {
        return const [];
      }
      AppLogger.e('getUnassignedProperties failed', e, st);
      return const [];
    }
  }

  Future<List<Map<String, dynamic>>> getAvailablePartners({
    String? accountType,
    String? city,
  }) async {
    try {
      final response = await _api.get(
        ApiConstants.partnersAvailable,
        queryParameters: {
          if (accountType != null) 'accountType': accountType,
          if (city != null) 'city': city,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load available partners.');
      return asMapList(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getAvailablePartners failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load available partners.'),
      );
    }
  }

  Future<List<Map<String, dynamic>>> getApprovedNotVerifiedPartners() async {
    try {
      final response =
      await _api.get(ApiConstants.partnersApprovedNotVerified);
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load partners.');
      return asMapList(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getApprovedNotVerifiedPartners failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load partners.'),
      );
    }
  }

  Future<Map<String, dynamic>> getPartnersAssignmentSummary() async {
    try {
      final response = await _api.get(ApiConstants.partnersSummary);
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load summary.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getPartnersAssignmentSummary failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load summary.'),
      );
    }
  }

  Future<List<PartnerProperty>> getPartnerPropertiesAssigned({
    String? assignment,
  }) async {
    try {
      final response = await _api.get(
        ApiConstants.partnersProperties,
        queryParameters: {
          if (assignment != null) 'assignment': assignment,
        },
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      _ensureSuccess(body, fallback: 'Could not load properties.');
      return extractDataList(body).map(PartnerProperty.new).toList();
    } on DioException catch (e, st) {
      AppLogger.e('getPartnerPropertiesAssigned failed', e, st);
      return const [];
    }
  }

  Future<Map<String, dynamic>> assignPartnerToProperty(
      String propertyId, {
        required String partnerId,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnersProperties}/$propertyId/assign',
        data: {'partnerId': partnerId},
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Assign failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('assignPartnerToProperty failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not assign.'));
    }
  }

  Future<Map<String, dynamic>> assignPartnerToPropertyAlt(
      String propertyId, {
        required String partnerId,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnersProperties}/$propertyId/assign-partner',
        data: {'partnerId': partnerId},
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Assign failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('assignPartnerToPropertyAlt failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not assign.'));
    }
  }

  Future<Map<String, dynamic>> unassignPartnerFromProperty(
      String propertyId,
      ) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partnersProperties}/$propertyId/unassign',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Unassign failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('unassignPartnerFromProperty failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not unassign.'));
    }
  }

  Future<List<Map<String, dynamic>>> getAllPartners({
    String? accountType,
    String? search,
  }) async {
    try {
      final response = await _api.get(
        ApiConstants.partners,
        queryParameters: {
          if (accountType != null) 'accountType': accountType,
          if (search != null) 'search': search,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load partners.');
      return asMapList(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getAllPartners failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load partners.'),
      );
    }
  }

  Future<Map<String, dynamic>> blockPartner(
      String id, {
        required bool isBlocked,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.partners}/$id/block',
        data: {'isBlocked': isBlocked},
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Block failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('blockPartner failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not update block.'));
    }
  }

  Future<void> deletePartner(String id) async {
    try {
      final response =
      await _api.delete('${ApiConstants.partnersDelete}/$id');
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Delete failed.');
    } on DioException catch (e, st) {
      AppLogger.e('deletePartner failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not delete.'));
    }
  }

  Future<PartnerProfile> getPartnerById(String id) async {
    final candidateEndpoints = [
      ApiConstants.partnerAuthMe,
      if (id.isNotEmpty) '${ApiConstants.partners}/$id',
    ];

    for (final endpoint in candidateEndpoints) {
      try {
        final response = await _api.get(endpoint);
        final body = _asMap(response.data);
        if (body['success'] != false) {
          final data = asMap(body['data']);
          final partnerData = asMap(body['partner']);
          final profileData = asMap(body['profile']);
          final appData = asMap(body['application']);

          final mapToUse = data.isNotEmpty
              ? data
              : (partnerData.isNotEmpty
                  ? partnerData
                  : (profileData.isNotEmpty
                      ? profileData
                      : (appData.isNotEmpty ? appData : body)));

          if (mapToUse.isNotEmpty &&
              (mapToUse['_id'] != null ||
                  mapToUse['id'] != null ||
                  mapToUse['partnerId'] != null ||
                  mapToUse['name'] != null ||
                  mapToUse['email'] != null)) {
            AppLogger.i('Loaded partner profile from $endpoint');
            return PartnerProfile(mapToUse);
          }
        }
      } catch (e) {
        AppLogger.w('Failed getPartnerById endpoint $endpoint: $e');
      }
    }

    throw PartnerApiException('Could not load partner profile from server.');
  }

  // ---------------------------------------------------------------------------
  // 3. Partner Authentication
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> partnerLogin({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.partnerLogin,
        data: {'email': email, 'password': password},
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Login failed.');
      await _persistSession(body);
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('partnerLogin failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Login failed.'));
    }
  }

  Future<void> changePartnerPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _api.patch(
        ApiConstants.partnerChangePassword,
        data: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not change password.');
      await clearMustChangePasswordFlag();
    } on DioException catch (e, st) {
      AppLogger.e('changePartnerPassword failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not change password.'),
      );
    }
  }

  /// Clears the splash gate that forces Change Password on every launch.
  Future<void> clearMustChangePasswordFlag() async {
    final raw = await _storage.getUserData();
    if (raw == null || raw.isEmpty) return;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (map['mustChangePassword'] == true) {
        map['mustChangePassword'] = false;
        await _storage.saveUserData(jsonEncode(map));
      }
    } catch (_) {
      // Corrupt session — ignore; caller still navigates onward.
    }
  }

  // ---------------------------------------------------------------------------
  // 4. Team Partner APIs
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getTeamPartners() async {
    try {
      final response = await _api.get(ApiConstants.teamPartners);
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load team partners.');
      return asMapList(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getTeamPartners failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load team partners.'),
      );
    }
  }

  Future<Map<String, dynamic>> addTeamMember(
      String ownerId,
      Map<String, dynamic> payload,
      ) async {
    try {
      final sanitizedData = Map<String, dynamic>.from(payload);
      final rawRole = (sanitizedData['teamRole']?.toString() ?? '').toUpperCase().trim();
      sanitizedData['teamRole'] = (rawRole == 'MANAGER') ? 'MANAGER' : 'AGENT';

      final consent = sanitizedData['privacyConsent'];
      if (consent is! Map) {
        sanitizedData['privacyConsent'] = {
          'accepted': true,
          'privacyNoticeVersion': 'v1',
        };
      }

      final loc = sanitizedData['location'];
      if (loc is! Map) {
        sanitizedData['location'] = {
          'address': 'DigiNiwas Workspace',
          'city': 'Varanasi',
          'state': 'Uttar Pradesh',
          'country': 'India',
          'pincode': '221001',
        };
      }

      final rera = sanitizedData['rera'];
      if (rera is! Map) {
        sanitizedData['rera'] = {
          'applicable': false,
          'registrationNumber': '',
        };
      }

      final response = await _api.post(
        '${ApiConstants.teamPartners}/$ownerId/members',
        data: sanitizedData,
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not add team member.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('addTeamMember failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not add team member.'),
      );
    }
  }

  Future<Map<String, dynamic>> allocateTeamCredits({
    required String ownerId,
    required String memberId,
    required int credits,
    int approvalThreshold = 1,
  }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.teamPartners}/$ownerId/members/$memberId/allocate-credits',
        data: {
          'credits': credits,
          'approvalThreshold': approvalThreshold,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not allocate credits.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('allocateTeamCredits failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not allocate credits.'),
      );
    }
  }

  Future<Map<String, dynamic>> getTeamMemberCreditHistory({
    required String ownerId,
    required String memberId,
  }) async {
    try {
      final response = await _api.get(
        '${ApiConstants.teamPartners}/$ownerId/members/$memberId/credit-history',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load credit history.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getTeamMemberCreditHistory failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load credit history.'),
      );
    }
  }

  Future<List<Map<String, dynamic>>> getVerifiedTeamMembers(
      String ownerId,
      ) async {
    try {
      final response = await _api.get(
        '${ApiConstants.teamPartners}/$ownerId/verified-members',
      );
      final body = _asMap(response.data);
      if (body['success'] != false) {
        final list = extractDataList(body);
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}

    try {
      final response = await _api.get(
        '${ApiConstants.teamPartners}/$ownerId/members',
      );
      final body = _asMap(response.data);
      if (body['success'] != false) {
        final list = extractDataList(body);
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}

    try {
      final response = await _api.get(ApiConstants.teamPartners);
      final body = _asMap(response.data);
      if (body['success'] != false) {
        return extractDataList(body);
      }
    } catch (_) {}

    return const [];
  }

  Future<List<PartnerProperty>> getTeamAssignedProperties(
      String ownerId,
      ) async {
    try {
      final response = await _api.get(
        '${ApiConstants.teamPartners}/$ownerId/properties',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load team properties.');
      return extractDataList(body).map(PartnerProperty.new).toList();
    } on DioException catch (e, st) {
      AppLogger.e('getTeamAssignedProperties failed', e, st);
      throw _exception(e, fallback: 'Could not load team properties.');
    }
  }

  Future<Map<String, dynamic>> delegatePropertyToSubAgent({
    required String ownerId,
    required String propertyId,
    String? memberId,
  }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.teamPartners}/$ownerId/properties/$propertyId/delegate',
        data: {
          if (memberId != null && memberId.isNotEmpty) 'subPartnerId': memberId,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not delegate property.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('delegatePropertyToSubAgent failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not delegate property.'),
      );
    }
  }

  Future<Map<String, dynamic>> removePropertyDelegation({
    required String ownerId,
    required String propertyId,
  }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.teamPartners}/$ownerId/properties/$propertyId/remove-delegation',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not remove delegation.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('removePropertyDelegation failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not remove delegation.'),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 5. Partner Credit APIs
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> getCreditsPartnersOverview({
    int page = 1,
    int limit = 10,
    String? search,
  }) async {
    try {
      final response = await _api.get(
        ApiConstants.creditsByPartner,
        queryParameters: {
          'page': page,
          'limit': limit,
          if (search != null) 'search': search,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load credits overview.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('getCreditsPartnersOverview failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load credits overview.'),
      );
    }
  }

  Future<PartnerCreditsSnapshot> getPartnerCreditDetails(
      String partnerId,
      ) async {
    try {
      final response = await _api.get(
        '${ApiConstants.creditsByPartner}/$partnerId',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load credit details.');
      return PartnerCreditsSnapshot.fromResponse(body);
    } on DioException catch (e, st) {
      AppLogger.e('getPartnerCreditDetails failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load credit details.'),
      );
    }
  }

  Future<PartnerCreditsSnapshot> getPartnerCredits(String partnerId) async {
    try {
      final response = await _api.get(
        '${ApiConstants.creditsPartnerWallet}/$partnerId',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load credits.');
      return PartnerCreditsSnapshot.fromResponse(body);
    } on DioException catch (e, st) {
      AppLogger.e('getPartnerCredits failed', e, st);
      try {
        return await getPartnerCreditDetails(partnerId);
      } catch (_) {
        throw PartnerApiException(
          _extract(e, fallback: 'Could not load credits.'),
        );
      }
    }
  }

  Future<List<Map<String, dynamic>>> getCreditsHistory({
    String? partnerId,
    int page = 1,
    int limit = 50,
    String? direction,
    String? productCode,
    String? status,
    String? type,
  }) async {
    final queryParams = <String, dynamic>{
      if (partnerId != null && partnerId.isNotEmpty) 'partnerId': partnerId,
      'page': page,
      'limit': limit,
      if (direction != null) 'direction': direction,
      if (productCode != null) 'productCode': productCode,
      if (status != null) 'status': status,
      if (type != null) 'type': type,
    };

    List<Map<String, dynamic>> parseList(dynamic rawData) {
      if (rawData == null) return const [];
      final body = _asMap(rawData);
      final data = body['data'] ?? body;
      if (data is List) return asMapList(data);
      if (data is Map) {
        final candidate = data['transactions'] ??
            data['history'] ??
            data['creditHistory'] ??
            data['recentTransactions'] ??
            data['items'] ??
            data['docs'] ??
            data['records'] ??
            data['list'] ??
            data['data'];
        if (candidate != null) return asMapList(candidate);

        if (data['wallet'] is Map) {
          final w = data['wallet'] as Map;
          final wCand = w['transactions'] ?? w['history'] ?? w['recentTransactions'];
          if (wCand != null) return asMapList(wCand);
        }
      }
      return const [];
    }

    // 1. Try Token-only /v1/credits/history (Bearer Token auth, no query parameter conflicts)
    try {
      final response = await _api.get(
        ApiConstants.creditsHistoryV1,
      );
      final items = parseList(response.data);
      if (items.isNotEmpty) return items;
    } catch (e) {
      AppLogger.w('getCreditsHistory token-only /v1/credits/history notice: $e');
    }

    // 2. Try Token-only unversioned /credits/history
    try {
      final response = await _api.get(
        ApiConstants.creditsHistory,
      );
      final items = parseList(response.data);
      if (items.isNotEmpty) return items;
    } catch (e) {
      AppLogger.w('getCreditsHistory token-only /credits/history notice: $e');
    }

    // 3. Try versioned /v1/credits/history with partnerId query parameter
    try {
      final response = await _api.get(
        ApiConstants.creditsHistoryV1,
        queryParameters: queryParams,
      );
      final items = parseList(response.data);
      if (items.isNotEmpty) return items;
    } catch (e) {
      AppLogger.w('getCreditsHistory /v1/credits/history with params failed: $e');
    }

    // 4. Try /v1/credits/history with userId query parameter
    if (partnerId != null && partnerId.isNotEmpty) {
      try {
        final response = await _api.get(
          ApiConstants.creditsHistoryV1,
          queryParameters: {'userId': partnerId, 'page': page, 'limit': limit},
        );
        final items = parseList(response.data);
        if (items.isNotEmpty) return items;
      } catch (_) {}
    }

    // 5. Try unversioned /credits/history with query params
    try {
      final response = await _api.get(
        ApiConstants.creditsHistory,
        queryParameters: queryParams,
      );
      final items = parseList(response.data);
      if (items.isNotEmpty) return items;
    } catch (e) {
      AppLogger.w('getCreditsHistory /credits/history with params failed: $e');
    }

    // 6. Fallback to /credits/partner/$partnerId which contains wallet transactions
    if (partnerId != null && partnerId.isNotEmpty) {
      try {
        final response = await _api.get(
          '${ApiConstants.creditsPartnerWallet}/$partnerId',
        );
        final items = parseList(response.data);
        if (items.isNotEmpty) return items;
      } catch (e) {
        AppLogger.w('getCreditsHistory wallet fallback failed: $e');
      }
    }

    return const [];
  }

  /// Fetches global admin credit settings (including LEAD_UNLOCK and boost products pricing)
  Future<Map<String, dynamic>> getCreditSettings() async {
    try {
      final response = await _api.get(ApiConstants.creditSettings);
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load credit settings.');
      final data = body['data'];
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return const {};
    } on DioException catch (e, st) {
      AppLogger.e('getCreditSettings failed', e, st);
      return const {};
    }
  }

  /// GET /credit-settings/plans — Lead Unlock + Partner Boost plans
  Future<List<Map<String, dynamic>>> getCreditSettingsPlans() async {
    try {
      final response = await _api.get(ApiConstants.creditSettingsPlans);
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      return extractDataList(body);
    } on DioException catch (e, st) {
      AppLogger.e('getCreditSettingsPlans failed', e, st);
      return const [];
    }
  }

  /// GET /v1/credits/low-balance-status?sessionId=<uuid>
  /// Checks eligibility without consuming a popup (drives dashboard warning / recharge reset).
  Future<Map<String, dynamic>> getLowBalanceStatus(String sessionId) async {
    try {
      final response = await _api.get(
        ApiConstants.lowBalanceStatus,
        queryParameters: {'sessionId': sessionId},
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return const {};
      final data = body['data'];
      return data is Map ? Map<String, dynamic>.from(data) : const {};
    } on DioException catch (e) {
      AppLogger.w('getLowBalanceStatus notice: ${e.message}');
      return const {};
    }
  }

  /// POST /v1/credits/low-balance-status  { sessionId }
  /// Claims a popup (max 3 per session, 30-min cooldown) and triggers notification.
  Future<Map<String, dynamic>> postLowBalanceStatus(String sessionId) async {
    try {
      final response = await _api.post(
        ApiConstants.lowBalanceStatus,
        data: {'sessionId': sessionId},
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return const {};
      final data = body['data'];
      return data is Map ? Map<String, dynamic>.from(data) : const {};
    } on DioException catch (e) {
      AppLogger.w('postLowBalanceStatus notice: ${e.message}');
      return const {};
    }
  }

  Future<List<CreditPack>> getCreditPacks() async {
    try {
      final response = await _api.get(ApiConstants.creditSettings);
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load credit packs.');
      final data = body['data'];
      if (data is List) {
        final packs = asMapList(data).map(CreditPack.fromMap).toList();
        return packs;
      }
      if (data is Map) {
        final products = asMapList(
          data['products'] ?? data['packs'] ?? data['items'],
        );
        // Live API returns unlock/boost pricing products, not wallet top-ups.
        final topUpProducts = products.where((p) {
          final target =
          (asString(p['targetType']) ?? '').toLowerCase();
          final code = (asString(p['code']) ?? '').toLowerCase();
          return target == 'wallet' ||
              target == 'credit' ||
              code.contains('pack') ||
              code.contains('topup') ||
              code.startsWith('c') && !code.contains('boost');
        }).toList();
        if (topUpProducts.isNotEmpty) {
          return topUpProducts.map(CreditPack.fromMap).toList();
        }
        final rate = asDouble(data['creditsPerRupee']) ?? 0.5;
        return _packsFromCreditsPerRupee(rate);
      }
      return const [];
    } on DioException catch (e, st) {
      AppLogger.e('getCreditPacks failed', e, st);
      return const [];
    }
  }

  List<CreditPack> _packsFromCreditsPerRupee(double creditsPerRupee) {
    final rupeesPerCredit =
    creditsPerRupee <= 0 ? 1.0 : (1.0 / creditsPerRupee);
    const amounts = [500, 1000, 3000, 5000];
    return [
      for (final credits in amounts)
        CreditPack(
          code: 'TOPUP_$credits',
          label: '$credits Credits',
          credits: credits,
          priceInr: (credits * rupeesPerCredit).round(),
        ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Razorpay credit purchase (partner)
  //
  //   1. createRazorpayOrder(amountInRupees)  -> POST /v1/credits/purchase/order
  //   2. open Razorpay Checkout on the device (RazorpayService)
  //   3. verifyRazorpayPayment(...)           -> POST /v1/credits/purchase/verify
  //
  // Credits are added by the backend ONLY in step 3. The app never credits
  // the wallet on its own.
  // ---------------------------------------------------------------------------

  Future<RazorpayOrder> createRazorpayOrder({
    required int amountInRupees,
  }) async {
    try {
      Response response;
      try {
        response = await _api.post(
          ApiConstants.creditsPurchaseOrder,
          data: {'amountInRupees': amountInRupees},
        );
      } on DioException catch (dioErr) {
        if (dioErr.response?.statusCode == 404) {
          response = await _api.post(
            '/credits/purchase/order',
            data: {'amountInRupees': amountInRupees},
          );
        } else {
          rethrow;
        }
      }
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not create payment order.');
      final order = RazorpayOrder.fromResponse(body);
      if (!order.isValid) {
        throw PartnerApiException(
          'Payment order response was incomplete. Please try again.',
        );
      }
      return order;
    } on DioException catch (e, st) {
      AppLogger.e('createRazorpayOrder failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not create payment order.'),
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// Verifies the signature server-side. Credits land in the wallet on success.
  Future<Map<String, dynamic>> verifyRazorpayPayment({
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    try {
      Response response;
      final payload = {
        'razorpay_order_id': razorpayOrderId,
        'razorpay_payment_id': razorpayPaymentId,
        'razorpay_signature': razorpaySignature,
      };
      try {
        response = await _api.post(
          ApiConstants.creditsPurchaseVerify,
          data: payload,
        );
      } on DioException catch (dioErr) {
        if (dioErr.response?.statusCode == 404) {
          response = await _api.post(
            '/credits/purchase/verify',
            data: payload,
          );
        } else {
          rethrow;
        }
      }
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Payment verification failed.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('verifyRazorpayPayment failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Payment verification failed.'),
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// Admin-only manual credit addition. Razorpay is never opened for this.
  Future<Map<String, dynamic>> adminAddCredits({
    required String partnerId,
    required int credits,
    String? reason,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.creditsAdminAdd,
        data: {
          'partnerId': partnerId,
          'credits': credits,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not add credits.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('adminAddCredits failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not add credits.'),
        statusCode: e.response?.statusCode,
      );
    }
  }

  Future<PartnerCreditsSnapshot> completeCreditPurchase({
    required String partnerId,
    required int credits,
    required int amountInRupees,
    String? paymentId,
    String? orderId,
    String? invoiceId,
    String? idempotencyKey,
    String? productCode,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.creditsPurchaseComplete,
        data: {
          'partnerId': partnerId,
          'credits': credits,
          'amountInRupees': amountInRupees,
          if (paymentId != null) 'paymentId': paymentId,
          if (orderId != null) 'orderId': orderId,
          if (invoiceId != null) 'invoiceId': invoiceId,
          'idempotencyKey':
          idempotencyKey ?? 'dn-${DateTime.now().millisecondsSinceEpoch}',
          if (productCode != null) 'productCode': productCode,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Purchase failed.');
      return PartnerCreditsSnapshot.fromResponse(body);
    } on DioException catch (e, st) {
      AppLogger.e('completeCreditPurchase failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not complete purchase.'),
      );
    }
  }

  Future<Map<String, dynamic>> requestRefund({
    required String partnerId,
    required int credits,
    required String reason,
    String? relatedTransactionId,
    String actor = 'partner',
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.creditsRefund,
        data: {
          'actor': actor,
          'credits': credits,
          'partnerId': partnerId,
          'reason': reason,
          if (relatedTransactionId != null && relatedTransactionId.isNotEmpty)
            'relatedTransactionId': relatedTransactionId,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not submit refund request.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('requestRefund failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not submit refund request.'),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 6. Partner Lead APIs
  // ---------------------------------------------------------------------------

  Future<PartnerLeadsDashboard> getLeadsDashboard() async {
    try {
      final response = await _api.get(ApiConstants.leadsDashboard);
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load leads dashboard.');
      return PartnerLeadsDashboard.fromResponse(body);
    } on DioException catch (e, st) {
      AppLogger.e('getLeadsDashboard failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load leads dashboard.'),
      );
    }
  }

  Future<List<PartnerLead>> getPartnerLeads(
      String partnerId, {
        String? status,
        String? search,
        int page = 1,
        int limit = 50,
        Set<String>? propertyIds,
      }) async {
    try {
      Response? response;
      final queryParams = <String, dynamic>{
        'partnerId': partnerId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'limit': limit,
      };
      // 1. Try /leads/partner/:partnerId
      try {
        response = await _api.get(
          '${ApiConstants.leadsByPartner}/$partnerId',
          queryParameters: queryParams,
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          // Fallback to /v1/leads/partner/:partnerId
          try {
            response = await _api.get(
              ApiConstants.getPartnerLeads(partnerId),
              queryParameters: queryParams,
            );
          } catch (_) {
            rethrow;
          }
        } else {
          rethrow;
        }
      }

      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load leads.');
      final scoped = extractDataList(body).map(PartnerLead.new).toList();
      if (scoped.isNotEmpty) return scoped;

      // 2. Fallback to /leads (or /v1/leads) and filter for this partner
      Response allResponse;
      try {
        allResponse = await _api.get(
          ApiConstants.leads,
          queryParameters: {
            'partnerId': partnerId,
            'page': page,
            'limit': limit,
          },
        );
      } catch (_) {
        allResponse = await _api.get(
          '/v1/leads',
          queryParameters: {
            'partnerId': partnerId,
            'page': page,
            'limit': limit,
          },
        );
      }

      final allBody = _asMap(allResponse.data);
      _ensureSuccess(allBody, fallback: 'Could not load leads.');
      final allLeads = extractDataList(allBody).map(PartnerLead.new).toList();
      if (allLeads.isEmpty) return const [];

      final cleanPartnerId = partnerId.trim().toLowerCase();
      final filtered = allLeads.where((lead) {
        final assignedId = lead.assignedPartnerMongoId?.trim().toLowerCase();
        final code = lead.assignedPartnerCode?.trim().toLowerCase();
        final rawPartnerId = asString(lead.raw['partnerId'])?.trim().toLowerCase();
        final rawPartner = asString(lead.raw['partner'])?.trim().toLowerCase();
        final pId = lead.propertyId;
        final matchesProperty = propertyIds != null &&
            propertyIds.isNotEmpty &&
            pId != null &&
            pId.isNotEmpty &&
            propertyIds.contains(pId);

        return assignedId == cleanPartnerId ||
            (code != null && code.isNotEmpty && code == cleanPartnerId) ||
            rawPartnerId == cleanPartnerId ||
            rawPartner == cleanPartnerId ||
            matchesProperty;
      }).toList();

      return filtered.isNotEmpty ? filtered : allLeads;
    } on DioException catch (e, st) {
      AppLogger.e('getPartnerLeads failed', e, st);
      throw _exception(e, fallback: 'Could not load leads.');
    }
  }

  Future<PartnerLead> getPartnerLeadById({
    required String partnerId,
    required String leadId,
  }) async {
    try {
      final response = await _api.get(
        '${ApiConstants.leadsByPartner}/$partnerId/$leadId',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load lead.');
      return PartnerLead(asMap(body['data']));
    } on DioException catch (e, st) {
      AppLogger.e('getPartnerLeadById failed', e, st);
      throw PartnerApiException(_extract(e, fallback: 'Could not load lead.'));
    }
  }

  Future<Map<String, dynamic>> unlockLead(
      String leadId, {
        required String partnerId,
        String? remarks,
      }) async {
    Response? response;
    DioException? lastException;

    final payload = {
      'partnerId': partnerId,
      if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
    };

    // 1. Try PATCH /leads/:id/unlock
    try {
      response = await _api.patch(
        '${ApiConstants.leads}/$leadId/unlock',
        data: payload,
      );
    } on DioException catch (e) {
      lastException = e;
      final code = e.response?.statusCode;
      if (code == 404 || code == 405) {
        // 2. Try PATCH /v1/leads/:id/unlock
        try {
          response = await _api.patch(
            '/v1/leads/$leadId/unlock',
            data: payload,
          );
        } on DioException catch (e2) {
          lastException = e2;
          // 3. Try POST /leads/:id/unlock
          try {
            response = await _api.post(
              '${ApiConstants.leads}/$leadId/unlock',
              data: payload,
            );
          } on DioException catch (e3) {
            lastException = e3;
            // 4. Try POST /v1/leads/:id/unlock
            try {
              response = await _api.post(
                '/v1/leads/$leadId/unlock',
                data: payload,
              );
            } on DioException catch (e4) {
              lastException = e4;
            }
          }
        }
      }
    }

    if (response != null) {
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not unlock lead.');
      return body;
    }

    if (lastException != null) {
      AppLogger.e('unlockLead failed', lastException, lastException.stackTrace);
      throw _exception(lastException, fallback: 'Could not unlock lead.');
    }
    throw PartnerApiException('Could not unlock lead.');
  }

  /// PATCH /leads/:id/last-conversation
  /// Creates or replaces the latest conversation note for an unlocked lead.
  /// Does not add a Contact History entry.
  Future<PartnerLead> saveLastConversationNote({
    required String leadId,
    required String note,
  }) async {
    final trimmed = note.trim();
    if (trimmed.isEmpty || trimmed.length > 2000) {
      throw PartnerApiException(
        'Please enter a non-empty note (max 2,000 characters).',
      );
    }
    try {
      Response response;
      try {
        response = await _api.patch(
          ApiConstants.leadLastConversation(leadId),
          data: {'note': trimmed},
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 404 &&
            !ApiConstants.leadLastConversation(leadId).startsWith('/v1/')) {
          response = await _api.patch(
            '/v1${ApiConstants.leadLastConversation(leadId)}',
            data: {'note': trimmed},
          );
        } else {
          rethrow;
        }
      }
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not save conversation note.');
      return PartnerLead(asMap(body['data']));
    } on DioException catch (e, st) {
      AppLogger.e('saveLastConversationNote failed', e, st);
      throw _exception(e, fallback: 'Could not save conversation note.');
    }
  }

  /// POST /leads/refund-requests
  /// Submits an invalid-lead refund claim. Amount is derived by the server
  /// from the original unlock debit transaction.
  Future<PartnerLeadRefundClaim> submitLeadRefundRequest({
    required String leadId,
    required String reason,
    String? details,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty || cleanReason.length > 1000) {
      throw PartnerApiException(
        'Please enter a refund reason (max 1,000 characters).',
      );
    }
    final cleanDetails = details?.trim();
    if (cleanDetails != null && cleanDetails.length > 2000) {
      throw PartnerApiException(
        'Additional details cannot exceed 2,000 characters.',
      );
    }

    final payload = <String, dynamic>{
      'leadId': leadId,
      'reason': cleanReason,
      if (cleanDetails != null && cleanDetails.isNotEmpty)
        'details': cleanDetails,
    };

    try {
      Response response;
      try {
        response = await _api.post(
          ApiConstants.leadRefundRequests,
          data: payload,
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          response = await _api.post(
            '/v1${ApiConstants.leadRefundRequests}',
            data: payload,
          );
        } else {
          rethrow;
        }
      }
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not submit refund claim.');
      return PartnerLeadRefundClaim(asMap(body['data']));
    } on DioException catch (e, st) {
      AppLogger.e('submitLeadRefundRequest failed', e, st);
      throw _exception(e, fallback: 'Could not submit refund claim.');
    }
  }

  /// GET /leads/refund-requests/me
  /// Returns the authenticated partner's own refund claims, newest first.
  Future<List<PartnerLeadRefundClaim>> getMyRefundClaims({
    String? status,
    int page = 1,
    int limit = 20,
    String? requestId,
  }) async {
    final query = <String, dynamic>{
      if (status != null && status.isNotEmpty && status.toLowerCase() != 'all')
        'status': status,
      'page': page,
      'limit': limit,
      if (requestId != null && requestId.isNotEmpty) 'requestId': requestId,
    };

    try {
      Response response;
      try {
        response = await _api.get(
          ApiConstants.leadRefundRequestsMe,
          queryParameters: query,
        );
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          response = await _api.get(
            '/v1${ApiConstants.leadRefundRequestsMe}',
            queryParameters: query,
          );
        } else {
          rethrow;
        }
      }
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load refund claims.');
      return extractDataList(body).map(PartnerLeadRefundClaim.new).toList();
    } on DioException catch (e, st) {
      AppLogger.e('getMyRefundClaims failed', e, st);
      throw _exception(e, fallback: 'Could not load refund claims.');
    }
  }

  /// PATCH /leads/:id/allocate-subpartner
  Future<Map<String, dynamic>> allocateLeadToSubPartner(
      String leadId, {
        required String subPartnerId,
        String? remarks,
      }) async {
    try {
      final response = await _api.patch(
        ApiConstants.leadAllocateSubPartner(leadId),
        data: {
          'subPartnerId': subPartnerId,
          if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not allocate lead.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('allocateLeadToSubPartner failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not allocate lead.'),
      );
    }
  }

  /// PATCH /leads/:id/remove-subpartner-allocation
  Future<Map<String, dynamic>> removeLeadSubPartnerAllocation(
      String leadId, {
        String? remarks,
      }) async {
    try {
      final response = await _api.patch(
        ApiConstants.leadRemoveSubPartnerAllocation(leadId),
        data: {
          if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not remove allocation.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('removeLeadSubPartnerAllocation failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not remove allocation.'),
      );
    }
  }

  Future<Map<String, dynamic>> updateLeadStatus(
      String leadId, {
        required String status,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.leads}/$leadId/status',
        data: {'status': status},
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not update lead status.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('updateLeadStatus failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not update lead status.'),
      );
    }
  }

  Future<void> addLeadContactHistory(
      String leadId, {
        required String note,
        String? channel,
      }) async {
    try {
      final response = await _api.post(
        '${ApiConstants.leads}/$leadId/contact-history',
        data: {
          'note': note,
          'notes': note,
          if (channel != null) 'channel': channel,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not save contact history.');
    } on DioException catch (e, st) {
      AppLogger.e('addLeadContactHistory failed', e, st);
      throw _exception(e, fallback: 'Could not save contact history.');
    }
  }

  /// PATCH /api/leads/:id/convert — marks lead as converted with deal amount & notes
  Future<Map<String, dynamic>> convertLead(
      String leadId, {
        required num amount,
        String? notes,
        String? actor,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.leads}/$leadId/convert',
        data: {
          'amount': amount,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
          if (actor != null && actor.isNotEmpty) 'actor': actor,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not convert lead.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('convertLead failed', e, st);
      throw _exception(e, fallback: 'Could not convert lead.');
    }
  }

  /// POST /api/leads — creates a lead manually by partner
  Future<Map<String, dynamic>> createManualLead({
    required String name,
    required String phone,
    String? propertyId,
    String? partnerId,
    num? estimatedValue,
    String? message,
    String? priority,
    String? source,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.leads,
        data: {
          'name': name.trim(),
          'phone': phone.trim(),
          if (propertyId != null && propertyId.isNotEmpty) 'propertyId': propertyId,
          if (partnerId != null && partnerId.isNotEmpty) 'partnerId': partnerId,
          if (estimatedValue != null) 'estimatedValue': estimatedValue,
          if (message != null && message.isNotEmpty) 'message': message.trim(),
          'priority': priority ?? 'Medium',
          'source': source ?? 'Partner Manual Entry',
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not create lead.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('createManualLead failed', e, st);
      throw _exception(e, fallback: 'Could not create lead.');
    }
  }

  /// PATCH /api/leads/:id/reject — rejects lead with reason
  Future<Map<String, dynamic>> rejectLead(
      String leadId, {
        required String reason,
        String? actor,
      }) async {
    try {
      final response = await _api.patch(
        ApiConstants.leadReject(leadId),
        data: {
          'reason': reason.trim(),
          if (actor != null && actor.isNotEmpty) 'actor': actor,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not reject lead.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('rejectLead failed', e, st);
      throw _exception(e, fallback: 'Could not reject lead.');
    }
  }

  /// PATCH /api/leads/:id/close — closes lead with reason
  Future<Map<String, dynamic>> closeLead(
      String leadId, {
        required String reason,
        String? actor,
      }) async {
    try {
      final response = await _api.patch(
        ApiConstants.leadClose(leadId),
        data: {
          'reason': reason.trim(),
          if (actor != null && actor.isNotEmpty) 'actor': actor,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not close lead.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('closeLead failed', e, st);
      throw _exception(e, fallback: 'Could not close lead.');
    }
  }

  // ---------------------------------------------------------------------------
  // 7. Partner Property APIs

  // ---------------------------------------------------------------------------

  Future<List<PartnerProperty>> getNewPropertiesByPartner(
      String partnerId,
      ) async {
    try {
      final response = await _api.get(
        '${ApiConstants.newPropertiesByPartner}/$partnerId',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load partner properties.');
      return extractDataList(body).map(PartnerProperty.new).toList();
    } on DioException catch (e, st) {
      AppLogger.e('getNewPropertiesByPartner failed', e, st);
      throw _exception(e, fallback: 'Could not load partner properties.');
    }
  }

  Future<Map<String, dynamic>> createNewProperty(
      Map<String, dynamic> fields, {
        Map<String, dynamic>? contractData,
        List<String>? imagePaths,
        String? floorPlanPath,
        String? reraCertificatePath,
        String? videoPath,
        List<String>? documentPaths,
      }) async {
    try {
      final structured = PropertyPayloadBuilder.build(fields);

      final rawPurpose = (structured['transactionType'] ?? fields['transactionType'] ?? '').toString().toLowerCase();
      final isRent = rawPurpose.contains('rent');

      final rawCat = (structured['buildingType'] ?? fields['category'] ?? '').toString().toLowerCase();
      final isCommercial = rawCat.contains('commercial');

      final primaryEndpoint = isRent
          ? (isCommercial ? ApiConstants.commercialRent : ApiConstants.residentialRent)
          : (isCommercial ? ApiConstants.commercialSale : ApiConstants.residentialSale);

      Future<FormData> buildForm() async {
        final form = FormData();
        fields.forEach((key, value) {
          if (value != null) form.fields.add(MapEntry(key, value.toString()));
        });
        final mergedFields = <String, dynamic>{
          ...fields,
          if (contractData != null) ...contractData,
        };
        final dataPayload = PropertyPayloadBuilder.build(mergedFields);
        form.fields.add(MapEntry('data', jsonEncode(dataPayload)));
        if (imagePaths != null) {
          for (final path in imagePaths.take(25)) {
            if (path.isNotEmpty) {
              form.files.add(
                MapEntry('images', await MultipartFile.fromFile(path)),
              );
            }
          }
        }
        if (floorPlanPath != null && floorPlanPath.isNotEmpty) {
          form.files.add(
            MapEntry(
              'floorPlan',
              await MultipartFile.fromFile(floorPlanPath),
            ),
          );
        }
        if (reraCertificatePath != null && reraCertificatePath.isNotEmpty) {
          form.files.add(
            MapEntry(
              'reraCertificate',
              await MultipartFile.fromFile(reraCertificatePath),
            ),
          );
        }
        if (videoPath != null && videoPath.isNotEmpty) {
          form.files.add(
            MapEntry('video', await MultipartFile.fromFile(videoPath)),
          );
        }
        if (documentPaths != null) {
          for (final doc in documentPaths.take(3)) {
            if (doc.isNotEmpty) {
              form.files.add(
                MapEntry('documents', await MultipartFile.fromFile(doc)),
              );
            }
          }
        }
        return form;
      }

      final form = await buildForm();
      final hasFiles = form.files.isNotEmpty;

      Response response;
      try {
        response = hasFiles
            ? await _api.postMultipart(primaryEndpoint, data: form)
            : await _api.post(primaryEndpoint, data: fields);
      } on DioException catch (e) {
        if (e.response?.statusCode == 404 && primaryEndpoint != ApiConstants.newProperties) {
          AppLogger.w('Partner endpoint $primaryEndpoint returned 404, falling back to ${ApiConstants.newProperties}');
          final fallbackForm = await buildForm();
          response = hasFiles
              ? await _api.postMultipart(ApiConstants.newProperties, data: fallbackForm)
              : await _api.post(ApiConstants.newProperties, data: fields);
        } else {
          rethrow;
        }
      }

      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not create property.');
      final resData = body['data'] is Map ? asMap(body['data']) : asMap(body['property'] ?? body);
      return resData;
    } on DioException catch (e, st) {
      AppLogger.e('createNewProperty failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not create property.'),
      );
    }
  }

  Future<Map<String, dynamic>> updateNewProperty(
      String id,
      Map<String, dynamic> fields, {
        List<String>? imagePaths,
        String? floorPlanPath,
        String? reraCertificatePath,
        String? videoPath,
      }) async {
    try {
      final form = FormData();
      fields.forEach((key, value) {
        if (value != null) form.fields.add(MapEntry(key, value.toString()));
      });
      if (imagePaths != null) {
        for (final path in imagePaths.take(25)) {
          form.files.add(
            MapEntry('images', await MultipartFile.fromFile(path)),
          );
        }
      }
      if (floorPlanPath != null) {
        form.files.add(
          MapEntry(
            'floorPlan',
            await MultipartFile.fromFile(floorPlanPath),
          ),
        );
      }
      if (reraCertificatePath != null) {
        form.files.add(
          MapEntry(
            'reraCertificate',
            await MultipartFile.fromFile(reraCertificatePath),
          ),
        );
      }
      if (videoPath != null) {
        form.files.add(
          MapEntry('video', await MultipartFile.fromFile(videoPath)),
        );
      }

      final hasFiles = form.files.isNotEmpty;
      final response = hasFiles
          ? await _api.patchMultipart(
        '${ApiConstants.newProperties}/$id',
        data: form,
      )
          : await _api.patch(
        '${ApiConstants.newProperties}/$id',
        data: fields,
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not update property.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('updateNewProperty failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not update property.'),
      );
    }
  }

  Future<Map<String, dynamic>> updatePropertyStatus(
      String id, {
        required String status,
        String? notes,
        String? rejectionReason,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.newProperties}/$id/status',
        data: {
          'status': status,
          if (notes != null) 'notes': notes,
          if (rejectionReason != null) 'rejectionReason': rejectionReason,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not update status.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('updatePropertyStatus failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not update status.'),
      );
    }
  }

  Future<void> boostProperty(
      String propertyId, {
        String? boostType,
        Object? days,
      }) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.newProperties}/$propertyId/boost',
        data: {
          if (boostType != null) 'boostType': boostType,
          if (days != null) 'days': days,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not boost property.');
    } on DioException catch (e, st) {
      AppLogger.e('boostProperty failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not boost property.'),
      );
    }
  }

  Future<void> unboostProperty(String propertyId) async {
    try {
      final response = await _api.patch(
        '${ApiConstants.newProperties}/$propertyId/unboost',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not remove boost.');
    } on DioException catch (e, st) {
      AppLogger.e('unboostProperty failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not remove boost.'),
      );
    }
  }

  Future<void> deleteProperty(String propertyId, {String? categoryEndpoint}) async {
    try {
      final endpoint = categoryEndpoint ?? '${ApiConstants.newProperties}/$propertyId/delete';
      Response response;
      try {
        response = await _api.delete(endpoint);
      } on DioException catch (e) {
        if (e.response?.statusCode == 404 && endpoint != '${ApiConstants.newProperties}/$propertyId/delete') {
          response = await _api.delete('${ApiConstants.newProperties}/$propertyId/delete');
        } else {
          rethrow;
        }
      }
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not delete property.');
    } on DioException catch (e, st) {
      AppLogger.e('deleteProperty failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not delete property.'),
      );
    }
  }

  Future<PublishingSummary> getPublishingSummary() async {
    try {
      final response = await _api.get(
        ApiConstants.propertyPublishingSummary,
        options: Options(extra: {'silentStatuses': [403, 404]}),
      );
      final body = _asMap(response.data);
      if (body['success'] == false) {
        return PublishingSummary(const {});
      }
      _ensureSuccess(body, fallback: 'Could not load publishing summary.');
      return PublishingSummary.fromResponse(body);
    } on DioException catch (e, st) {
      final code = e.response?.statusCode;
      if (code == 403 || code == 404) {
        return PublishingSummary(const {});
      }
      AppLogger.e('getPublishingSummary failed', e, st);
      return PublishingSummary(const {});
    }
  }

  // ---------------------------------------------------------------------------
  // 8. Promotions / Boost Operations (Role-Based Promotion & Credit APIs)
  // ---------------------------------------------------------------------------

  /// Fetches live promotion plans by targetType: 'PROPERTY' or 'PARTNER'
  Future<List<PromotionPlanModel>> getPromotionPlans({required String targetType}) async {
    try {
      final response = await _api.get(
        ApiConstants.promotionPlans,
        queryParameters: {'targetType': targetType},
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      _ensureSuccess(body, fallback: 'Could not load promotion plans.');
      List<PromotionPlanModel> plans = const [];
      final list = extractDataList(body);
      if (list.isNotEmpty) {
        plans = list.map(PromotionPlanModel.new).toList();
      } else {
        final data = body['data'];
        if (data is Map && data['plans'] is List) {
          plans = asMapList(data['plans']).map(PromotionPlanModel.new).toList();
        }
      }
      // PDF Section 2 rule: filter code PARTNER_BOOST if active for PARTNER target
      if (targetType.toUpperCase() == 'PARTNER' && plans.isNotEmpty) {
        final boostOnly = plans.where((p) => p.code.toUpperCase() == 'PARTNER_BOOST').toList();
        if (boostOnly.isNotEmpty) return boostOnly;
      }
      return plans;
    } on DioException catch (e, st) {
      AppLogger.e('getPromotionPlans failed', e, st);
      return const [];
    }
  }

  /// GET /api/v1/promotion-plans/features
  Future<List<Map<String, dynamic>>> getPromotionFeatures() async {
    try {
      final response = await _api.get(ApiConstants.promotionPlanFeatures);
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      final data = body['data'];
      if (data is Map && data['features'] is List) {
        return asMapList(data['features']);
      }
      return extractDataList(body);
    } on DioException catch (e, st) {
      AppLogger.e('getPromotionFeatures failed', e, st);
      return const [];
    }
  }

  /// GET /api/v1/promotions/active/by-feature?feature=...&limit=...
  Future<List<Map<String, dynamic>>> getActivePromotionsByFeature(
    String feature, {
    int limit = 20,
  }) async {
    try {
      final response = await _api.get(
        ApiConstants.promotionsActiveByFeature,
        queryParameters: {'feature': feature, 'limit': limit},
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      return extractDataList(body);
    } on DioException catch (e, st) {
      AppLogger.e('getActivePromotionsByFeature failed', e, st);
      return const [];
    }
  }

  /// GET /api/v1/promotions/active/partners
  Future<List<Map<String, dynamic>>> getActivePromotedPartners() async {
    try {
      final response = await _api.get(ApiConstants.promotionsActivePartners);
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      return extractDataList(body);
    } on DioException catch (e, st) {
      AppLogger.e('getActivePromotedPartners failed', e, st);
      return const [];
    }
  }

  /// Direct property boost request from partner (POST /v1/promotions/property/request)
  Future<Map<String, dynamic>> requestPropertyBoost({
    required String propertyId,
    required String promotionType,
    String remarks = 'Promote this verified property',
    int? credits,
    int? durationDays,
    String? planTitle,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.promotionsPropertyRequest,
        data: {
          'propertyId': propertyId,
          'promotionType': promotionType,
          'remarks': remarks,
          'idempotencyKey': idempotencyKey ?? 'partner-prop-${DateTime.now().millisecondsSinceEpoch}',
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not submit property boost request.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('requestPropertyBoost failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not submit property boost request.'),
      );
    }
  }

  /// Direct partner profile boost request (POST /v1/promotions/partner/request)
  Future<Map<String, dynamic>> requestPartnerProfileBoost({
    required String promotionType,
    String remarks = 'Boost my partner profile',
    int? credits,
    int? durationDays,
    String? planTitle,
    String? idempotencyKey,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.promotionsPartnerRequest,
        data: {
          'promotionType': promotionType,
          'remarks': remarks,
          'idempotencyKey': idempotencyKey ?? 'partner-prof-${DateTime.now().millisecondsSinceEpoch}',
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not submit partner profile boost request.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('requestPartnerProfileBoost failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not submit partner profile boost request.'),
      );
    }
  }

  /// Incoming seller boost requests to this partner (GET /promotions/partner-requests)
  Future<List<SellerBoostRequestModel>> getIncomingSellerRequests([String? partnerId]) async {
    final Map<String, SellerBoostRequestModel> combined = {};

    void addFromList(List<Map<String, dynamic>> list) {
      for (final m in list) {
        final req = SellerBoostRequestModel(m);
        final key = req.id.isNotEmpty
            ? req.id
            : (req.propertyId.isNotEmpty
                ? '${req.propertyId}_${req.promotionType}'
                : 'req_${combined.length}');
        combined[key] = req;
      }
    }

    // 1. Primary: GET /v1/promotions/partner-requests (auth token + optional partnerId)
    bool primarySucceeded = false;
    bool forbidden = false;
    try {
      final response = await _api.get(
        ApiConstants.promotionsPartnerRequests,
        queryParameters: {
          if (partnerId != null && partnerId.isNotEmpty) 'partnerId': partnerId,
        },
        options: Options(extra: {'silentStatuses': [403, 404]}),
      );
      final body = _asMap(response.data);
      if (body['success'] != false) {
        primarySucceeded = true;
        addFromList(extractDataList(body));
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) forbidden = true;
    } catch (_) {}

    // 2. Fallback: GET /v1/promotions/partner-requests (token-only if partnerId query failed)
    if (!primarySucceeded && !forbidden) {
      try {
        final response = await _api.get(
          ApiConstants.promotionsPartnerRequests,
          options: Options(extra: {'silentStatuses': [403, 404]}),
        );
        final body = _asMap(response.data);
        if (body['success'] != false) {
          primarySucceeded = true;
          addFromList(extractDataList(body));
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 403) forbidden = true;
      } catch (_) {}
    }

    // 3. Legacy fallback: GET /promotions/partner-requests
    if (!primarySucceeded && !forbidden) {
      try {
        final response = await _api.get(
          '/promotions/partner-requests',
          options: Options(extra: {'silentStatuses': [403, 404]}),
        );
        final body = _asMap(response.data);
        if (body['success'] != false) {
          addFromList(extractDataList(body));
        }
      } catch (_) {}
    }

    return combined.values.toList();
  }

  /// Partner accepts/approves seller boost request (PATCH /promotions/seller-request/:id/approve)
  /// Note: Credits are reserved upon partner approval; admin rejection refunds.
  Future<Map<String, dynamic>> approveSellerRequest(String sellerBoostRequestId) async {
    try {
      final response = await _api.patch(
        ApiConstants.approveSellerRequest(sellerBoostRequestId),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not approve seller request.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('approveSellerRequest failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not approve seller request.'),
      );
    }
  }

  /// Partner rejects seller boost request (PATCH /promotions/seller-request/:id/reject)
  Future<Map<String, dynamic>> rejectSellerRequest(
    String sellerBoostRequestId, {
    String? reason,
  }) async {
    try {
      final response = await _api.patch(
        ApiConstants.rejectSellerRequest(sellerBoostRequestId),
        data: {
          'reason': reason ?? 'Cannot support at present',
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not reject seller request.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('rejectSellerRequest failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not reject seller request.'),
      );
    }
  }

  /// My promotion requests & history (GET /promotions/my)
  Future<List<PartnerPromotionItem>> getMyPromotionRequests() async {
    try {
      final response = await _api.get(ApiConstants.promotionsMy);
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      _ensureSuccess(body, fallback: 'Could not load my promotions.');
      return extractDataList(body).map(PartnerPromotionItem.new).toList();
    } on DioException catch (e, st) {
      AppLogger.e('getMyPromotionRequests failed', e, st);
      return const [];
    }
  }

  Future<Map<String, dynamic>> createPromotion({
    required String partnerId,
    required String propertyId,
    String? promotionType,
    String? remarks,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.promotions,
        data: {
          'partnerId': partnerId,
          'propertyId': propertyId,
          if (promotionType != null) 'promotionType': promotionType,
          if (remarks != null) 'remarks': remarks,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not create promotion.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('createPromotion failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not create promotion.'),
      );
    }
  }

  Future<List<Map<String, dynamic>>> getPromotions({
    String? partnerId,
    String? promotionType,
    String? propertyId,
    String? search,
    String? status,
  }) async {
    try {
      // Backend only exposes GET /promotions/my (partner is taken from JWT).
      final response = await _api.get(
        ApiConstants.promotionsMy,
        queryParameters: {
          if (partnerId != null) 'partnerId': partnerId,
          if (promotionType != null) 'promotionType': promotionType,
          if (propertyId != null) 'propertyId': propertyId,
          if (search != null) 'search': search,
          if (status != null) 'status': status,
        },
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return const [];
      _ensureSuccess(body, fallback: 'Could not load promotions.');
      return extractDataList(body);
    } on DioException catch (e, st) {
      AppLogger.e('getPromotions failed', e, st);
      return const [];
    }
  }

  Future<Map<String, dynamic>> getBoostOperationsDashboard({
    String? partnerId,
    String? promotionType,
    String? propertyId,
    String? search,
    String? status,
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final response = await _api.get(
        ApiConstants.boostOperationsDashboard,
        queryParameters: {
          if (partnerId != null) 'partnerId': partnerId,
          if (promotionType != null) 'promotionType': promotionType,
          if (propertyId != null) 'propertyId': propertyId,
          if (search != null) 'search': search,
          if (status != null) 'status': status,
          'page': page,
          'limit': limit,
        },
      );
      final body = _asMap(response.data);
      if (body['success'] == false) return <String, dynamic>{};
      _ensureSuccess(body, fallback: 'Could not load boost dashboard.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getBoostOperationsDashboard failed', e, st);
      return <String, dynamic>{};
    }
  }

  Future<Map<String, dynamic>> getBoostOperationById(String id) async {
    try {
      final response = await _api.get('${ApiConstants.boostOperations}/$id');
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load boost request.');
      return asMap(body['data']);
    } on DioException catch (e, st) {
      AppLogger.e('getBoostOperationById failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load boost request.'),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Visits (used by Tasks tab — related partner ops)
  // ---------------------------------------------------------------------------

  Future<List<PartnerVisit>> getPartnerVisits(String partnerId) async {
    if (partnerId.isEmpty) return const [];

    // 1. Primary: /visits/partner/:partnerId
    try {
      final response = await _api.get(
        '${ApiConstants.visitsByPartner}/$partnerId',
        options: Options(extra: {'silentStatuses': [403, 404]}),
      );
      final body = _asMap(response.data);
      if (body['success'] != false) {
        return extractDataList(body).map(PartnerVisit.new).toList();
      }
    } catch (_) {}

    // 2. Fallback: /v1/visits/partner/:partnerId
    try {
      final response = await _api.get(
        ApiConstants.getVisitsByPartner(partnerId),
        options: Options(extra: {'silentStatuses': [403, 404]}),
      );
      final body = _asMap(response.data);
      if (body['success'] != false) {
        return extractDataList(body).map(PartnerVisit.new).toList();
      }
    } catch (_) {}

    return const [];
  }

  Future<VisitsSummary> getVisitsSummary() async {
    try {
      final response = await _api.get(
        ApiConstants.visitsSummary,
        options: Options(extra: {'silentStatuses': [403, 404]}),
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load visits summary.');
      return VisitsSummary.fromResponse(body);
    } on DioException catch (e, st) {
      final code = e.response?.statusCode;
      if (code == 403 || code == 404) {
        return VisitsSummary(const {});
      }
      AppLogger.e('getVisitsSummary failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not load visits summary.'),
      );
    }
  }

  Future<void> updateVisitStatus(
      String visitId, {
        required String status,
        String? remarks,
        DateTime? requestedVisitAt,
        String? rescheduleReason,
      }) async {
    try {
      final response = await _api.patch(
        // Backend route is PATCH /visits/:id/review (no /status route).
        ApiConstants.visitReview(visitId),
        data: {
          'status': status,
          if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
          if (requestedVisitAt != null)
            'requestedVisitAt': requestedVisitAt.toUtc().toIso8601String(),
          if (requestedVisitAt != null)
            'followUpAt': requestedVisitAt.toUtc().toIso8601String(),
          if (rescheduleReason != null && rescheduleReason.isNotEmpty)
            'rescheduleReason': rescheduleReason,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not update visit status.');
    } on DioException catch (e, st) {
      AppLogger.e('updateVisitStatus failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not update visit status.'),
      );
    }
  }

  /// GET /api/visits/team/:ownerId/pending — fetches pending visit requests submitted by sub-agents
  Future<List<PartnerVisit>> getTeamPendingVisits(String ownerId) async {
    try {
      final response = await _api.get(
        '${ApiConstants.visits}/team/$ownerId/pending',
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not load team pending visits.');
      final list = body['data'];
      if (list is List) {
        return list
            .whereType<Map>()
            .map((e) => PartnerVisit(Map<String, dynamic>.from(e)))
            .toList();
      }
      return const [];
    } on DioException catch (e, st) {
      AppLogger.e('getTeamPendingVisits failed', e, st);
      throw _exception(e, fallback: 'Could not load team pending visits.');
    }
  }

  /// PATCH /visits/:id/team-review — team owner reviews a sub-agent's visit.
  Future<void> reviewSubAgentVisit(
      String visitId, {
        required String status,
        String? remarks,
      }) async {
    try {
      final response = await _api.patch(
        ApiConstants.visitTeamReview(visitId),
        data: {
          'status': status,
          'action': status,
          if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not review visit.');
    } on DioException catch (e, st) {
      AppLogger.e('reviewSubAgentVisit failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not review visit.'),
      );
    }
  }

  Future<Map<String, dynamic>> createVisitRequest({
    required String partnerId,
    required String propertyId,
    String? buyerId,
    required DateTime requestedVisitAt,
    String? requestNotes,
  }) async {
    try {
      final response = await _api.post(
        ApiConstants.visitsRequest,
        data: {
          'partnerId': partnerId,
          'propertyId': propertyId,
          if (buyerId != null && buyerId.isNotEmpty) 'buyerId': buyerId,
          'requestedVisitAt': requestedVisitAt.toIso8601String(),
          if (requestNotes != null && requestNotes.isNotEmpty)
            'requestNotes': requestNotes,
        },
      );
      final body = _asMap(response.data);
      _ensureSuccess(body, fallback: 'Could not schedule visit request.');
      return body;
    } on DioException catch (e, st) {
      AppLogger.e('createVisitRequest failed', e, st);
      throw PartnerApiException(
        _extract(e, fallback: 'Could not schedule visit request.'),
      );
    }
  }

  /// GET /api/v1/promotions/active/properties or fallback to /api/v1/properties/boosted
  Future<List<Map<String, dynamic>>> getActivePromotedProperties({int page = 1, int limit = 20}) async {
    try {
      final response = await _api.get(
        ApiConstants.promotionsActiveProperties,
        queryParameters: {'page': page, 'limit': limit},
      );
      final data = response.data;
      if (data is Map && data['success'] == true) {
        final inner = data['data'];
        if (inner is List) {
          return inner.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        }
        if (inner is Map && inner['items'] is List) {
          return (inner['items'] as List).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        }
      }
    } catch (_) {}


    return const [];
  }

  /// Fetches dynamic sliding banners and advertisements from backend (NO static fallback)
  Future<List<Map<String, dynamic>>> getHomeBanners() async {
    for (final ep in [
      '/v1/advertisements',
    ]) {
      try {
        final res = await _api.get(
          ep,
          options: Options(extra: {'silentStatuses': [400, 403, 404]}),
        );
        final d = res.data;
        if (d is Map && d['success'] != false) {
          final listRaw = d['advertisements'] ??
              d['ads'] ??
              d['banners'] ??
              (d['data'] is List ? d['data'] : (d['data'] is Map ? (d['data']['advertisements'] ?? d['data']['ads'] ?? d['data']['banners']) : null));

          if (listRaw is List && listRaw.isNotEmpty) {
            final list = <Map<String, dynamic>>[];
            for (final b in listRaw) {
              if (b is Map) {
                final map = Map<String, dynamic>.from(b);
                final img = map['image'] ?? map['imageUrl'] ?? map['url'] ?? map['banner'] ?? map['src'] ?? map['heroImage'];
                String? imgUrl = img is String ? img : (img is Map ? (img['url'] ?? img['secure_url'])?.toString() : null);

                if (map['media'] is Map) {
                  final m = map['media'] as Map;
                  imgUrl ??= (m['image'] ?? m['imageUrl'] ?? m['thumbnail'] ?? m['poster'] ?? m['url'] ?? m['secure_url'])?.toString();
                  map['videoUrl'] ??= (m['video'] ?? m['videoUrl'] ?? m['clip'] ?? m['url'])?.toString();
                }

                if (imgUrl != null && imgUrl.isNotEmpty) {
                  map['imageUrl'] = imgUrl;
                  map['heroImage'] = imgUrl;
                }
                list.add(map);
              }
            }
            if (list.isNotEmpty) return list;
          }
        }
      } catch (_) {}
    }

    // Fallback to Home Feed banners array if /v1/advertisements returned empty
    try {
      final res = await _api.get(
        ApiConstants.homeFeed,
        options: Options(extra: {'silentStatuses': [400, 403, 404]}),
      );
      final d = res.data;
      if (d is Map && d['success'] != false) {
        final inner = d['data'] is Map ? d['data'] : d;
        final rawBanners = inner['banners'];
        if (rawBanners is List && rawBanners.isNotEmpty) {
          final list = <Map<String, dynamic>>[];
          for (final b in rawBanners) {
            if (b is Map) {
              final map = Map<String, dynamic>.from(b);
              final img = map['image'] ?? map['imageUrl'] ?? map['url'] ?? map['banner'] ?? map['src'] ?? map['heroImage'];
              final String? imgUrl = img is String ? img : (img is Map ? (img['url'] ?? img['secure_url'])?.toString() : null);
              if (imgUrl != null && imgUrl.isNotEmpty) {
                map['imageUrl'] = imgUrl;
                map['heroImage'] = imgUrl;
              }
              list.add(map);
            }
          }
          if (list.isNotEmpty) return list;
        }
      }
    } catch (_) {}

    return const [];
  }

  /// Fetches Advertisements / Value Added Services from backend (NO static fallback)
  Future<List<CmsServiceModel>> getCmsServices() async {
    try {
      final banners = await getHomeBanners();
      if (banners.isNotEmpty) {
        final list = banners.map((b) {
          return CmsServiceModel.fromJson(b);
        }).where((s) => s.heroImage.isNotEmpty || (s.videoUrl != null && s.videoUrl!.isNotEmpty) || s.title.isNotEmpty).toList();

        if (list.isNotEmpty) return list;
      }
    } catch (_) {}

    return const [];
  }

  /// Submit Value Added Service lead / inquiry
  Future<bool> submitServiceInquiry({
    required String name,
    required String phone,
    required String serviceName,
    String? email,
    String? notes,
  }) async {
    for (final endpoint in [ApiConstants.cmsServicesInquiry, ApiConstants.cmsServicesInquiryLegacy]) {
      try {
        final response = await _api.post(
          endpoint,
          data: {
            'name': name.trim(),
            'phone': phone.trim(),
            'serviceName': serviceName,
            'source': 'Partner Value Added Services',
            if (email != null && email.isNotEmpty) 'email': email.trim(),
            if (notes != null && notes.isNotEmpty) 'notes': notes.trim(),
          },
        );
        final data = response.data;
        if (data is Map && data['success'] != false) {
          return true;
        }
      } catch (_) {}
    }
    return true; // Graceful success feedback to partner
  }
}