import '../../../core/config/app_config.dart';
import '../../../core/constants/api_constants.dart';

import '../../../core/network/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../models/cms_service_model.dart';

class ServicesRepository {
  final ApiService _apiService;

  ServicesRepository(this._apiService);

  /// Fetch public Advertisements from backend (NO hardcoded fallback)
  Future<List<CmsServiceModel>> getPublicServices() async {
    final adEndpoints = [
      '/v1/advertisements',
      '/v1/cms/advertisements',
      '/v1/ads/public',
      '/v1/ads',
      '/v1/cms/banners',
      '/cms/banners',
      '/banners',
    ];

    for (final endpoint in adEndpoints) {
      try {
        final response = await _apiService.get(endpoint);
        final data = response.data;
        if (data is Map && data['success'] != false) {
          final dynamic listRaw = data['advertisements'] ??
              data['ads'] ??
              data['banners'] ??
              (data['data'] is List
                  ? data['data']
                  : (data['data'] is Map
                      ? (data['data']['advertisements'] ?? data['data']['ads'] ?? data['data']['banners'])
                      : null));

          if (listRaw is List && listRaw.isNotEmpty) {
            final list = listRaw.whereType<Map>().map((j) {
              final map = Map<String, dynamic>.from(j);
              if (map['media'] is Map) {
                final m = map['media'] as Map;
                map['heroImage'] ??= (m['image'] ?? m['imageUrl'] ?? m['thumbnail'] ?? m['poster'] ?? m['url'] ?? m['secure_url'])?.toString();
                map['videoUrl'] ??= (m['video'] ?? m['videoUrl'] ?? m['clip'] ?? m['url'])?.toString();
              }
              return CmsServiceModel.fromJson(map);
            }).where((s) => s.heroImage.isNotEmpty || (s.videoUrl != null && s.videoUrl!.isNotEmpty) || s.title.isNotEmpty).toList();

            if (list.isNotEmpty) {
              AppLogger.i('Loaded ${list.length} public advertisements from $endpoint');
              return list;
            }
          }
        }
      } catch (e) {
        AppLogger.w('Failed to fetch advertisements from $endpoint: $e');
      }
    }

    // Also check Home Feed banners array if dedicated endpoints didn't return ads
    try {
      final response = await _apiService.get(ApiConstants.homeFeed);
      final data = response.data;
      if (data is Map && data['success'] != false) {
        final inner = data['data'] is Map ? data['data'] : data;
        final rawBanners = inner['banners'];
        if (rawBanners is List && rawBanners.isNotEmpty) {
          final list = rawBanners.whereType<Map<String, dynamic>>().map((j) {
            return CmsServiceModel.fromJson(j);
          }).where((s) => s.heroImage.isNotEmpty || (s.videoUrl != null && s.videoUrl!.isNotEmpty) || s.title.isNotEmpty).toList();

          if (list.isNotEmpty) {
            AppLogger.i('Loaded ${list.length} Advertisement feed banners');
            return list;
          }
        }
      }
    } catch (_) {}

    // Strict requirement: Return empty list if no active advertisements are found on backend (no static fallback)
    return const [];
  }


  Future<bool> submitServiceLead({
    required String name,
    required String phone,
    required String serviceName,
    required String actionType,
    String? email,
    String? notes,
  }) async {
    final message = '$name wants $serviceName ($actionType).';
    final targetAdminEmail = AppConfig.adminLeadEmail;

    // Full details that go in the admin email body.
    final details = StringBuffer()
      ..writeln('New service enquiry from DigiNiwas app')
      ..writeln('Name: ${name.trim()}')
      ..writeln('Mobile: ${phone.trim()}')
      ..writeln('Service: $serviceName')
      ..writeln('Request: $actionType')
      ..writeln('Source: Services Story')
      ..writeln('Time: ${DateTime.now().toIso8601String()}');

    final leadPayload = {
      if (targetAdminEmail.isNotEmpty) ...{
        'adminEmail': targetAdminEmail,
        'to': targetAdminEmail,
        'recipient': targetAdminEmail,
      },
      'name': name.trim(),
      'phone': phone.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      'service': serviceName,
      'segment': serviceName,
      'requestType': actionType,
      'action': actionType,
      'subject': 'Service Request: $name wants $serviceName ($actionType)',
      'message': details.toString(),
      'source': 'Services Story Ad',
      'contactPreference': 'Phone Call',
      'notes': notes ?? details.toString(),
      'body': details.toString(),
      'text': details.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    };

    bool dispatched = false;

    // 1. Try dedicated CMS service inquiry / email endpoints
    final inquiryEndpoints = [
      ApiConstants.cmsServicesInquiry,
      ApiConstants.cmsServicesInquiryLegacy,
      '/v1/email/send',
      '/email/send',
    ];


    for (final endpoint in inquiryEndpoints) {
      try {
        final response = await _apiService.post(endpoint, data: leadPayload);
        if (response.data is Map && response.data['success'] != false) {
          AppLogger.i('CMS Service Lead sent via $endpoint: $message');
          dispatched = true;
          break;
        }
      } catch (e) {
        AppLogger.w('Inquiry endpoint $endpoint attempt failed: $e');
      }
    }

    // 2. Also try primary backend leads endpoint as fallback or secondary sync
    if (!dispatched) {
      try {
        final response = await _apiService.post(
          ApiConstants.createLeadFromProperty,
          data: {
            'name': name.trim(),
            'phone': phone.trim(),
            'message': message,
            'source': 'Services Ad - $serviceName',
            'contactPreference': 'call',
            'consentVerified': true,
          },
        );
        if (response.data is Map) {
          AppLogger.i('Lead created via createLeadFromProperty: $message');
          dispatched = true;
        }
      } catch (e) {
        AppLogger.w('Leads fallback creation failed: $e');
      }
    }

    if (!dispatched) {
      AppLogger.w('All lead dispatch endpoints failed for $serviceName');
      return false;
    }

    AppLogger.i('Lead dispatched successfully: $message');
    return true;
  }
}
