import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../features/partner/models/lead_model.dart';
import '../../../core/network/api_service.dart';

class LeadRepository {
  LeadRepository(this._api);

  final ApiService _api;

  Future<LeadModel> createLeadFromProperty({
    required String propertyId,
    String? buyerId,
    String? partnerId,
    required String name,
    required String phone,
    String? email,
    String? message,
    String? source,
    required String contactPreference,
    num? price,
    num? estimatedValue,
  }) async {
    final effectivePrice = price ?? estimatedValue;
    final Map<String, dynamic> payload = {
      'propertyId': propertyId,
      if (buyerId != null && buyerId.isNotEmpty) 'buyerId': buyerId,
      if (partnerId != null && partnerId.isNotEmpty) 'partnerId': partnerId,
      'name': name.trim(),
      'phone': phone.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      // Backend Mongoose schema rejects 'Inquiry' enum. If source is 'inquiry' or empty,
      // omit it so backend defaults apply, or pass standard 'Property Details'.
      if (source != null && source.trim().isNotEmpty && source.trim().toLowerCase() != 'inquiry')
        'source': source.trim(),
      if (effectivePrice != null && effectivePrice > 0) ...{
        'price': effectivePrice,
        'estimatedValue': effectivePrice,
      },
      'contactPreference': contactPreference,
      'consentVerified': true,
    };

    final Response response = await _api.post(
      ApiConstants.createLeadFromProperty,
      data: payload,
    );
    return LeadModel.fromJson(_asMap(response.data));
  }

  /// Fetches all leads belonging to the logged-in buyer from GET /api/leads
  Future<List<Map<String, dynamic>>> getBuyerLeads({String? buyerId, String? phone}) async {
    try {
      final Response response = await _api.get(
        ApiConstants.leads,
        queryParameters: {
          if (buyerId != null && buyerId.isNotEmpty) 'buyerId': buyerId,
        },
      );
      final data = response.data;
      if (data is Map && data['data'] is List) {
        final all = (data['data'] as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();

        if (buyerId == null || buyerId.isEmpty) return all;
        final cleanBuyerId = buyerId.trim().toLowerCase();
        final cleanPhone = phone?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';

        final filtered = all.where((lead) {
          final b = lead['buyer'];
          final c = lead['createdBy'];
          final bMongoId = (b is Map ? b['buyerMongoId'] : null)?.toString().toLowerCase();
          final bCode = (b is Map ? b['buyerCode'] : null)?.toString().toLowerCase();
          final bPhone = (b is Map ? b['phone'] : null)?.toString().replaceAll(RegExp(r'[^0-9]'), '');
          final cUserId = (c is Map ? c['userId'] : null)?.toString().toLowerCase();
          final leadBuyerId = lead['buyerId']?.toString().toLowerCase();

          return bMongoId == cleanBuyerId ||
              cUserId == cleanBuyerId ||
              leadBuyerId == cleanBuyerId ||
              (bCode != null && bCode.isNotEmpty && bCode == cleanBuyerId) ||
              (cleanPhone.isNotEmpty && bPhone != null && (bPhone.endsWith(cleanPhone) || cleanPhone.endsWith(bPhone)));
        }).toList();

        return filtered;
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Unexpected response shape from ApiService — expected a JSON object.');
  }
}