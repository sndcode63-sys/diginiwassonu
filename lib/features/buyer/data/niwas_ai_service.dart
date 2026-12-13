import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/api_constants.dart';
import '../models/niwas_ai_models.dart';

class NiwasAiService {
  NiwasAiService._internal();

  static final NiwasAiService instance = NiwasAiService._internal();
  static String get baseUrl => AppConfig.niwasAiBaseUrl;

  List<String> get _candidateBaseUrls => [
        AppConfig.niwasAiBaseUrl,
        ApiConstants.baseUrl,
        'https://api.diginiwas.com',
      ].where((u) => u.trim().isNotEmpty).toSet().toList();

  /// POST /v1/chat
  /// Sends a message and receives the assistant's reply along with property cards and sources
  Future<Map<String, dynamic>> sendChatMessage({
    required String message,
    String? sessionId,
    String? propertyId,
    String? city,
    double? latitude,
    double? longitude,
  }) async {
    final payload = <String, dynamic>{
      'message': message.trim(),
    };
    if (sessionId != null && sessionId.trim().isNotEmpty) {
      payload['session_id'] = sessionId.trim();
    }
    if (propertyId != null && propertyId.trim().isNotEmpty) {
      payload['property_id'] = propertyId.trim();
    }
    if (city != null && city.trim().isNotEmpty) {
      payload['city'] = city.trim();
    }
    if (latitude != null && longitude != null) {
      payload['latitude'] = latitude;
      payload['longitude'] = longitude;
    }

    final activeSessionId = (sessionId != null && sessionId.trim().isNotEmpty)
        ? sessionId.trim()
        : 'session_${DateTime.now().millisecondsSinceEpoch}';

    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/v1/chat';
      debugPrint('🤖 [Niwas AI Request] POST $fullUrl');
      debugPrint('📤 [Payload] $payload');

      try {
        final dioClient = Dio(
          BaseOptions(
            baseUrl: base,
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 30),
            sendTimeout: const Duration(seconds: 12),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        );

        final response = await dioClient.post('/v1/chat', data: payload);
        debugPrint('📥 [Niwas AI Response ${response.statusCode}] $fullUrl -> ${response.data}');

        final data = response.data;
        if (data is Map<String, dynamic>) {
          final replyText = data['reply']?.toString() ?? 'I could not find an answer at this moment.';
          final returnedSessionId = data['session_id']?.toString() ?? activeSessionId;

          List<AiPropertyCard> propertyCards = [];
          if (data['properties'] is List) {
            propertyCards = (data['properties'] as List)
                .whereType<Map<String, dynamic>>()
                .map((p) => AiPropertyCard.fromJson(p))
                .toList();
          }

          List<AiSource> sources = [];
          if (data['sources'] is List) {
            sources = (data['sources'] as List)
                .whereType<Map<String, dynamic>>()
                .map((s) => AiSource.fromJson(s))
                .toList();
          }

          return {
            'success': true,
            'session_id': returnedSessionId,
            'reply': replyText,
            'properties': propertyCards,
            'sources': sources,
            'model': data['model']?.toString() ?? 'Niwas AI',
          };
        }
      } on DioException catch (e) {
        debugPrint('❌ [Niwas AI DioError ${e.response?.statusCode ?? 0}] $fullUrl -> ${e.message}');
        if (e.response?.data != null) {
          debugPrint('❌ [Niwas AI Error Body] ${e.response?.data}');
        }
      } catch (e) {
        debugPrint('❌ [Niwas AI Error] $fullUrl -> $e');
      }
    }

    return {
      'success': false,
      'session_id': activeSessionId,
      'message': 'Niwas AI server is temporarily unavailable. Please try again.',
      'properties': <AiPropertyCard>[],
      'sources': <AiSource>[],
    };
  }

  /// GET /v1/sessions/{session_id}/history
  Future<List<Map<String, dynamic>>> getSessionHistory(String sessionId) async {
    if (sessionId.trim().isEmpty) return [];

    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/v1/sessions/${sessionId.trim()}/history';
      debugPrint('🤖 [Niwas AI History Request] GET $fullUrl');
      try {
        final dioClient = Dio(
          BaseOptions(
            baseUrl: base,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
          ),
        );
        final response = await dioClient.get('/v1/sessions/${sessionId.trim()}/history');
        debugPrint('📥 [Niwas AI History Response ${response.statusCode}] $fullUrl -> ${response.data}');

        if (response.data is List) {
          return List<Map<String, dynamic>>.from(response.data);
        }
        if (response.data is Map && response.data['messages'] is List) {
          return List<Map<String, dynamic>>.from(response.data['messages']);
        }
      } catch (e) {
        debugPrint('❌ [Niwas AI History Error] $fullUrl -> $e');
      }
    }
    return [];
  }

  /// DELETE /v1/sessions/{session_id}
  Future<bool> deleteSession(String sessionId) async {
    if (sessionId.trim().isEmpty) return false;

    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/v1/sessions/${sessionId.trim()}';
      debugPrint('🤖 [Niwas AI Delete Request] DELETE $fullUrl');
      try {
        final dioClient = Dio(
          BaseOptions(
            baseUrl: base,
            connectTimeout: const Duration(seconds: 8),
          ),
        );
        await dioClient.delete('/v1/sessions/${sessionId.trim()}');
        debugPrint('📥 [Niwas AI Delete Response] $fullUrl -> Deleted successfully');
        return true;
      } catch (e) {
        debugPrint('❌ [Niwas AI Delete Error] $fullUrl -> $e');
      }
    }
    return false;
  }

  /// GET /v1/properties/{property_id}/snapshot
  Future<PropertySnapshotData?> getPropertySnapshot(String propertyId) async {
    if (propertyId.trim().isEmpty) return null;

    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/v1/properties/${propertyId.trim()}/snapshot';
      debugPrint('🤖 [Niwas AI Snapshot Request] GET $fullUrl');
      try {
        final dioClient = Dio(
          BaseOptions(
            baseUrl: base,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
          ),
        );
        final response = await dioClient.get('/v1/properties/${propertyId.trim()}/snapshot');
        debugPrint('📥 [Niwas AI Snapshot Response ${response.statusCode}] $fullUrl -> ${response.data}');
        if (response.data is Map<String, dynamic>) {
          return PropertySnapshotData.fromJson(response.data);
        }
      } catch (e) {
        debugPrint('❌ [Niwas AI Snapshot Error] $fullUrl -> $e');
      }
    }
    return null;
  }

  /// GET /health
  Future<bool> checkHealth() async {
    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/health';
      try {
        final dioClient = Dio(BaseOptions(baseUrl: base, connectTimeout: const Duration(seconds: 5)));
        final response = await dioClient.get('/health');
        debugPrint('📥 [Niwas AI Health Response ${response.statusCode}] $fullUrl -> ${response.data}');
        if (response.data != null && response.data['status'] == 'ok') {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }
}
