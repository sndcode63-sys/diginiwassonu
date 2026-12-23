import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../data/lead_repository.dart';
import '../models/lead_model.dart';

class LeadController extends GetxController {
  LeadController(this._repository);

  final LeadRepository _repository;

  final RxBool isSubmitting = false.obs;
  final RxnString submitError = RxnString();
  final RxnString submitMessage = RxnString();
  final RxBool isDuplicate = false.obs;
  final Rx<LeadData?> lastLead = Rx<LeadData?>(null);

  final RxList<Map<String, dynamic>> buyerLeads = <Map<String, dynamic>>[].obs;
  final RxBool buyerLeadsLoading = false.obs;

  Future<List<Map<String, dynamic>>> loadBuyerLeads({String? buyerId, String? phone}) async {
    buyerLeadsLoading.value = true;
    try {
      final list = await _repository.getBuyerLeads(buyerId: buyerId, phone: phone);
      buyerLeads.assignAll(list);
      return list;
    } finally {
      buyerLeadsLoading.value = false;
    }
  }

  Future<bool> createLeadFromProperty({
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
    isSubmitting.value = true;
    submitError.value = null;
    submitMessage.value = null;
    isDuplicate.value = false;
    try {
      final result = await _repository.createLeadFromProperty(
        propertyId: propertyId,
        buyerId: buyerId,
        partnerId: partnerId,
        name: name,
        phone: phone,
        email: email,
        message: message,
        source: source,
        contactPreference: contactPreference,
        price: price,
        estimatedValue: estimatedValue,
      );

      lastLead.value = result.data;
      submitMessage.value = result.message;
      final lowerResultMsg = (result.message ?? '').toLowerCase();
      isDuplicate.value = (result.duplicate ?? false) ||
          lowerResultMsg.contains('already exists') ||
          lowerResultMsg.contains('duplicate') ||
          lowerResultMsg.contains('already inquired') ||
          lowerResultMsg.contains('already enquired') ||
          lowerResultMsg.contains('already sent');

      if (result.success == false) {
        submitError.value = result.message ?? 'Could not send your request. Please try again.';
        return false;
      }
      return true;
    } on DioException catch (e) {
      final msg = _extractServerMessage(e) ?? 'Could not send your request. Please try again.';
      submitError.value = msg;
      submitMessage.value = msg;
      final data = e.response?.data;
      final lowerMsg = msg.toLowerCase();
      if ((data is Map && data['duplicate'] == true) ||
          e.response?.statusCode == 409 ||
          lowerMsg.contains('already exists') ||
          lowerMsg.contains('duplicate') ||
          lowerMsg.contains('already inquired') ||
          lowerMsg.contains('already enquired') ||
          lowerMsg.contains('already sent')) {
        isDuplicate.value = true;
      }
      return false;
    } catch (_) {
      submitError.value = 'Something went wrong. Please try again.';
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  String? _extractServerMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map) {
      if (data['message'] != null && data['message'].toString().trim().isNotEmpty) {
        return data['message'].toString().trim();
      }
      if (data['error'] != null && data['error'].toString().trim().isNotEmpty) {
        return data['error'].toString().trim();
      }
      if (data['msg'] != null && data['msg'].toString().trim().isNotEmpty) {
        return data['msg'].toString().trim();
      }
    }
    return null;
  }
}