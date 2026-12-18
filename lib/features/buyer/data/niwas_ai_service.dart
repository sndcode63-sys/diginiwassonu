import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/api_constants.dart';
import '../models/niwas_ai_models.dart';

class NiwasAiService {
  NiwasAiService._internal();

  static final NiwasAiService instance = NiwasAiService._internal();
  static String get baseUrl => AppConfig.niwasAiBaseUrl;

  /// Primary AI server first, then the main API host. Both are valid base
  /// URLs that already include any required path prefix.
  List<String> get _candidateBaseUrls => [
        AppConfig.niwasAiBaseUrl.trim(),
        ApiConstants.baseUrl,
      ].where((u) => u.isNotEmpty).toSet().toList();

  /// One reusable client per base URL. Creating a new Dio for every call was
  /// slow and left sockets open.
  final Map<String, Dio> _clients = {};

  Dio _clientFor(String base) {
    return _clients.putIfAbsent(
      base,
      () => Dio(
        BaseOptions(
          baseUrl: base,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 25),
          sendTimeout: const Duration(seconds: 4),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      ),
    );
  }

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
      if (kDebugMode) {
        debugPrint('🤖 [Niwas AI Request] POST $fullUrl');
        debugPrint('📤 [Payload] $payload');
      }

      try {
        final response = await _clientFor(base).post('/v1/chat', data: payload);
        if (kDebugMode) {
          debugPrint('📥 [Niwas AI Response ${response.statusCode}] $fullUrl -> ${response.data}');
        }

        final data = response.data;
        if (data is Map<String, dynamic>) {
          final replyText = data['reply']?.toString() ?? 'I could not find an answer at this moment.';
          final returnedSessionId = data['session_id']?.toString() ?? activeSessionId;

          List<AiPropertyCard> propertyCards = [];
          if (data['properties'] is List) {
            propertyCards = (data['properties'] as List)
                .whereType<Map>()
                .map((p) => AiPropertyCard.fromJson(Map<String, dynamic>.from(p)))
                .toList();
          }

          List<AiSource> sources = [];
          if (data['sources'] is List) {
            sources = (data['sources'] as List)
                .whereType<Map>()
                .map((s) => AiSource.fromJson(Map<String, dynamic>.from(s)))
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
        if (kDebugMode) {
          debugPrint('❌ [Niwas AI DioError ${e.response?.statusCode ?? 0}] $fullUrl -> ${e.message}');
          if (e.response?.data != null) {
            debugPrint('❌ [Niwas AI Error Body] ${e.response?.data}');
          }
        }
      } catch (e) {
        if (kDebugMode) debugPrint('❌ [Niwas AI Error] $fullUrl -> $e');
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
      if (kDebugMode) debugPrint('🤖 [Niwas AI History Request] GET $fullUrl');
      try {
        final response = await _clientFor(base).get('/v1/sessions/${sessionId.trim()}/history');
        if (kDebugMode) {
          debugPrint('📥 [Niwas AI History Response ${response.statusCode}] $fullUrl -> ${response.data}');
        }

        if (response.data is List) {
          return (response.data as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (response.data is Map && response.data['messages'] is List) {
          return (response.data['messages'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      } catch (e) {
        if (kDebugMode) debugPrint('❌ [Niwas AI History Error] $fullUrl -> $e');
      }
    }
    return [];
  }

  /// DELETE /v1/sessions/{session_id}
  Future<bool> deleteSession(String sessionId) async {
    if (sessionId.trim().isEmpty) return false;

    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/v1/sessions/${sessionId.trim()}';
      if (kDebugMode) debugPrint('🤖 [Niwas AI Delete Request] DELETE $fullUrl');
      try {
        await _clientFor(base).delete('/v1/sessions/${sessionId.trim()}');
        if (kDebugMode) debugPrint('📥 [Niwas AI Delete Response] $fullUrl -> Deleted successfully');
        return true;
      } catch (e) {
        if (kDebugMode) debugPrint('❌ [Niwas AI Delete Error] $fullUrl -> $e');
      }
    }
    return false;
  }

  /// GET /v1/properties/{property_id}/snapshot
  Future<PropertySnapshotData?> getPropertySnapshot(String propertyId) async {
    if (propertyId.trim().isEmpty) return null;

    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/v1/properties/${propertyId.trim()}/snapshot';
      if (kDebugMode) debugPrint('🤖 [Niwas AI Snapshot Request] GET $fullUrl');
      try {
        final response = await _clientFor(base).get('/v1/properties/${propertyId.trim()}/snapshot');
        if (kDebugMode) {
          debugPrint('📥 [Niwas AI Snapshot Response ${response.statusCode}] $fullUrl -> ${response.data}');
        }
        if (response.data is Map<String, dynamic>) {
          return PropertySnapshotData.fromJson(Map<String, dynamic>.from(response.data as Map));
        }
        if (response.data is Map) {
          return PropertySnapshotData.fromJson(Map<String, dynamic>.from(response.data as Map));
        }
      } catch (e) {
        if (kDebugMode) debugPrint('❌ [Niwas AI Snapshot Error] $fullUrl -> $e');
      }
    }
    return null;
  }

  /// GET /health
  Future<bool> checkHealth() async {
    for (final base in _candidateBaseUrls) {
      final fullUrl = '$base/health';
      try {
        final response = await _clientFor(base).get('/health');
        if (kDebugMode) {
          debugPrint('📥 [Niwas AI Health Response ${response.statusCode}] $fullUrl -> ${response.data}');
        }
        if (response.data != null && response.data['status'] == 'ok') {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }
}
