/// Lightweight helpers for DigiNiwas partner API payloads.
/// Backend shapes vary; screens read via typed getters with safe fallbacks.
library;

import '../../../core/constants/api_constants.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/widgets/app_image.dart';

int? asInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.replaceAll(',', ''));
  return null;
}

double? asDouble(dynamic v) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', ''));
  return null;
}

String? asString(dynamic v) {
  if (v == null) return null;
  if (v is String) return v;
  return v.toString();
}

Map<String, dynamic> asMap(dynamic v) {
  if (v is Map) return Map<String, dynamic>.from(v);
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asMapList(dynamic v) {
  if (v is! List) return const [];
  return v
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

class PartnerProfile {
  PartnerProfile(this.raw);
  final Map<String, dynamic> raw;

  String get id =>
      asString(raw['_id']) ?? asString(raw['id']) ?? '';

  String get partnerCode =>
      asString(raw['partnerId']) ?? asString(raw['partnerCode']) ?? '';

  String get name =>
      asString(raw['name']) ?? asString(raw['fullName']) ?? 'Partner';

  String get email => asString(raw['email']) ?? '';

  String get phone => asString(raw['phone']) ?? '';

  String get accountType => asString(raw['accountType']) ?? 'partner';

  bool get isVerified =>
      raw['isVerified'] == true ||
      asString(raw['status'])?.toLowerCase() == 'verified';

  String get city =>
      asString(raw['city']) ??
      asString(asMap(raw['address'])['city']) ??
      asString(asMap(raw['location'])['city']) ??
      '';

  String get state =>
      asString(raw['state']) ??
      asString(asMap(raw['address'])['state']) ??
      '';

  String get operatingAreas {
    final areas = raw['operatingAreas'] ??
        raw['operatingCities'] ??
        raw['serviceAreas'] ??
        raw['serviceLocalities'] ??
        raw['serviceLocality'] ??
        raw['locations'];
    if (areas is List) {
      final list = areas.map((e) => e.toString().trim()).where((e) => e.isNotEmpty && e.toLowerCase() != 'null').toList();
      if (list.isNotEmpty) return list.join(', ');
    }
    if (areas is String && areas.trim().isNotEmpty && areas.trim().toLowerCase() != 'null') {
      return areas.trim();
    }

    final loc = raw['location'];
    if (loc is Map) {
      final sl = loc['serviceLocalities'] ?? loc['serviceLocality'];
      if (sl is List) {
        final list = sl.map((e) => e.toString().trim()).where((e) => e.isNotEmpty && e.toLowerCase() != 'null').toList();
        if (list.isNotEmpty) return list.join(', ');
      }
      final addr = asString(loc['address']) ?? asString(loc['locality']);
      final c = asString(loc['city']);
      if (addr != null && c != null && addr.isNotEmpty && c.isNotEmpty) {
        return '$addr, $c';
      }
      if (c != null && c.isNotEmpty) return c;
      if (addr != null && addr.isNotEmpty) return addr;
    }

    final bus = raw['business'];
    if (bus is Map) {
      final offAddr = asString(bus['officeAddress']);
      if (offAddr != null && offAddr.isNotEmpty) return offAddr;
    }

    final c = city;
    return c.isNotEmpty ? c : '';
  }

  String get specialization {
    final spec = raw['specialization'] ??
        raw['specializations'] ??
        raw['propertyTypes'];
    if (spec is List) {
      final list = spec.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
      if (list.isNotEmpty) return list.join(', ');
    }
    if (spec is String && spec.isNotEmpty) return spec;
    return '';
  }

  String get reraNumber =>
      asString(raw['reraNumber']) ??
      asString(raw['reraId']) ??
      asString(raw['reraRegistrationNumber']) ??
      asString(asMap(raw['kyc'])['reraNumber']) ??
      '';

  String get experience {
    final exp = raw['experience'] ?? raw['yearsOfExperience'] ?? raw['expYears'];
    if (exp != null && exp.toString().isNotEmpty) {
      final s = exp.toString();
      return s.toLowerCase().contains('year') ? s : '$s Years';
    }
    return '';
  }

  double get rating =>
      asDouble(raw['rating']) ??
      asDouble(raw['averageRating']) ??
      asDouble(asMap(raw['reputation'])['rating']) ??
      asDouble(asMap(raw['stats'])['rating']) ??
      0.0;

  int get reviewCount =>
      asInt(raw['reviewCount']) ??
      asInt(raw['totalReviews']) ??
      asInt(asMap(raw['stats'])['reviews']) ??
      0;

  int get dealsClosed =>
      asInt(raw['dealsClosed']) ??
      asInt(raw['totalDeals']) ??
      asInt(raw['closedDeals']) ??
      asInt(asMap(raw['stats'])['dealsClosed']) ??
      asInt(asMap(raw['reputation'])['dealsClosed']) ??
      0;

  String get responseTime =>
      asString(raw['responseTime']) ??
      asString(asMap(raw['reputation'])['responseTime']) ??
      '';

  bool get isKycVerified =>
      raw['isKycVerified'] == true ||
      asString(raw['kycStatus'])?.toLowerCase() == 'verified' ||
      asString(asMap(raw['kyc'])['status'])?.toLowerCase() == 'verified' ||
      isVerified;

  bool get isBankVerified =>
      raw['isBankVerified'] == true ||
      asString(raw['bankStatus'])?.toLowerCase() == 'verified' ||
      asString(asMap(raw['bankDetails'])['status'])?.toLowerCase() == 'verified' ||
      raw['bankDetails'] != null;

  bool get isReraVerified =>
      raw['isReraVerified'] == true ||
      asString(raw['reraStatus'])?.toLowerCase() == 'verified' ||
      reraNumber.isNotEmpty;

  String get agencyName =>
      asString(asMap(raw['business'])['businessName']) ??
      asString(raw['agencyName']) ??
      asString(raw['companyName']) ??
      '';

  String get gstNumber =>
      asString(asMap(raw['business'])['gstin']) ??
      asString(raw['gstin']) ??
      asString(raw['gstNumber']) ??
      '';

  String get panNumber {
    final direct = asString(raw['panNumber']) ??
        asString(raw['pan']) ??
        asString(asMap(raw['kyc'])['panNumber']) ??
        asString(asMap(raw['kyc'])['pan']);
    if (direct != null && direct.isNotEmpty) return direct;
    final docs = raw['identityDocuments'] ?? asMap(raw['kyc'])['documents'];
    if (docs is List) {
      for (final doc in docs) {
        if (doc is Map) {
          final type = asString(doc['documentType'])?.toUpperCase() ?? '';
          if (type == 'PAN') {
            final num = asString(doc['numberMasked']) ??
                asString(doc['number']) ??
                asString(doc['docNumber']);
            if (num != null && num.isNotEmpty) return num;
          }
        }
      }
    }
    return '';
  }

  String get maskedPan {
    final p = panNumber.trim().toUpperCase();
    if (p.isEmpty) return '';
    if (p.length >= 10) {
      return '${p.substring(0, 5)}****${p.substring(9)}';
    }
    if (p.length > 4) {
      return '${p.substring(0, 2)}****${p.substring(p.length - 2)}';
    }
    return p;
  }

  String get aadhaarNumber {
    final direct = asString(raw['aadhaarNumber']) ??
        asString(raw['aadhaar']) ??
        asString(asMap(raw['kyc'])['aadhaarNumber']) ??
        asString(asMap(raw['kyc'])['aadhaar']);
    if (direct != null && direct.isNotEmpty) return direct;
    final docs = raw['identityDocuments'] ?? asMap(raw['kyc'])['documents'];
    if (docs is List) {
      for (final doc in docs) {
        if (doc is Map) {
          final type = asString(doc['documentType'])?.toUpperCase() ?? '';
          if (type.contains('AADHAAR') || type.contains('UID')) {
            final num = asString(doc['numberMasked']) ??
                asString(doc['number']) ??
                asString(doc['docNumber']);
            if (num != null && num.isNotEmpty) return num;
          }
        }
      }
    }
    return '';
  }

  String get maskedAadhaar {
    final a = aadhaarNumber.replaceAll(RegExp(r'\s+'), '');
    if (a.isEmpty) return '';
    if (a.length >= 12) {
      return 'XXXX-XXXX-${a.substring(a.length - 4)}';
    }
    if (a.length > 4) {
      return 'XXXX-${a.substring(a.length - 4)}';
    }
    return a;
  }

  String get locality =>
      asString(asMap(raw['location'])['locality']) ??
      asString(asMap(raw['location'])['address']) ??
      asString(asMap(raw['address'])['locality']) ??
      '';

  String get displayLocation {
    final op = operatingAreas.trim();
    if (op.isNotEmpty &&
        op.toLowerCase() != 'assigned territory' &&
        op.toLowerCase() != 'partner territory' &&
        op.toLowerCase() != 'null') {
      return op;
    }
    final loc = locality.trim();
    final c = city.trim();
    final st = state.trim();
    if (loc.isNotEmpty && c.isNotEmpty && !loc.toLowerCase().contains(c.toLowerCase())) {
      return '$loc, $c';
    }
    if (c.isNotEmpty && st.isNotEmpty) {
      return '$c, $st';
    }
    if (c.isNotEmpty) return c;
    if (loc.isNotEmpty) return loc;
    if (st.isNotEmpty) return st;
    return 'India';
  }

  String get kycStatusText {
    if (isKycVerified) return 'Verified';
    final st = asString(raw['kycStatus']) ??
        asString(asMap(raw['kyc'])['status']) ??
        asString(raw['status']);
    if (st != null && st.isNotEmpty) {
      final s = st.toLowerCase();
      if (s == 'pending') return 'Pending Verification';
      if (s == 'rejected') return 'Rejected';
      if (s == 'under_review') return 'Under Review';
      return st;
    }
    return 'Pending Verification';
  }

  String get pincode =>
      asString(raw['pincode']) ??
      asString(asMap(raw['location'])['pincode']) ??
      asString(asMap(raw['address'])['pincode']) ??
      '';

  String get officeAddress =>
      asString(asMap(raw['business'])['officeAddress']) ??
      asString(asMap(raw['location'])['address']) ??
      asString(asMap(raw['address'])['address']) ??
      asString(raw['address']) ??
      '';

  String get accountTypeLabel {
    final type = accountType.toLowerCase().trim();
    final busType = (asString(raw['businessType']) ?? asString(raw['business_type']) ?? '').toLowerCase().trim();
    final tRole = (asString(raw['teamRole']) ?? asString(raw['role_in_team']) ?? '').toLowerCase().trim();
    final isAgencyFlag = raw['isTeamOwner'] == true ||
        raw['isAgency'] == true ||
        type == 'team' ||
        type == 'agency' ||
        type == 'company' ||
        type.contains('agency') ||
        type.contains('team') ||
        busType == 'company' ||
        busType.contains('agency') ||
        tRole == 'owner' ||
        tRole == 'agency_admin' ||
        tRole == 'team_owner';
    if (type.contains('subagent') || type.contains('sub_agent')) {
      return 'Sub-Agent';
    }
    if (isAgencyFlag) {
      return 'Channel Partner Agency / Team';
    }
    return 'Individual Channel Partner';
  }
}

class PartnerCreditWallet {
  PartnerCreditWallet(this.raw);
  final Map<String, dynamic> raw;

  int get balance =>
      asInt(raw['balance']) ??
      asInt(raw['credits']) ??
      asInt(raw['availableBalance']) ??
      0;

  int get totalPurchased => asInt(raw['totalPurchased']) ?? 0;

  int get totalSpent => asInt(raw['totalSpent']) ?? 0;

  DateTime? get validTill {
    final v = raw['validTill'] ?? raw['validUntil'] ?? raw['expiryDate'] ?? raw['expiresAt'];
    if (v == null) return null;
    return DateTime.tryParse(v.toString());
  }

  String get validityText {
    final dt = validTill;
    if (dt != null) {
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return 'Valid till ${dt.day} ${months[dt.month - 1]} ${dt.year}';
    }
    final rawText = asString(raw['validity']) ?? asString(raw['validTillText']);
    if (rawText != null && rawText.isNotEmpty) {
      return rawText;
    }
    return 'No Expiry';
  }
}

class PartnerCreditsSnapshot {
  PartnerCreditsSnapshot({
    required this.wallet,
    this.partner,
    this.recentTransactions = const [],
    this.raw = const {},
  });

  final PartnerCreditWallet wallet;
  final PartnerProfile? partner;
  final List<Map<String, dynamic>> recentTransactions;
  final Map<String, dynamic> raw;

  factory PartnerCreditsSnapshot.fromResponse(Map<String, dynamic> body) {
    final data = asMap(body['data'] ?? body);
    final walletMap = asMap(
      data['wallet'] ??
          data['creditWallet'] ??
          asMap(data['partner'])['creditWallet'] ??
          data,
    );
    final partnerMap = asMap(data['partner']);
    final txCandidate = data['recentTransactions'] ??
        data['transactions'] ??
        data['history'] ??
        data['creditHistory'] ??
        data['items'] ??
        data['docs'] ??
        walletMap['recentTransactions'] ??
        walletMap['transactions'] ??
        walletMap['history'] ??
        partnerMap['recentTransactions'] ??
        partnerMap['transactions'] ??
        (body['data'] is List ? body['data'] : null) ??
        (body['transactions'] is List ? body['transactions'] : null) ??
        (body['history'] is List ? body['history'] : null);
    final tx = asMapList(txCandidate);
    return PartnerCreditsSnapshot(
      wallet: PartnerCreditWallet(walletMap),
      partner: partnerMap.isEmpty ? null : PartnerProfile(partnerMap),
      recentTransactions: tx,
      raw: data,
    );
  }
}

class PartnerLeadsDashboard {
  PartnerLeadsDashboard(this.raw);
  final Map<String, dynamic> raw;

  factory PartnerLeadsDashboard.fromResponse(Map<String, dynamic> body) {
    final dash = asMap(body['dashboard'] ?? body['data'] ?? body);
    return PartnerLeadsDashboard(dash);
  }

  int get totalLeads => asInt(raw['totalLeads']) ?? asInt(raw['total']) ?? 0;

  int get unlocked => asInt(raw['unlocked']) ?? 0;

  int get available =>
      asInt(raw['available']) ??
      asInt(raw['unassigned']) ??
      (totalLeads - unlocked).clamp(0, totalLeads);

  int get assigned => asInt(raw['assigned']) ?? 0;

  int get followUp =>
      asInt(raw['followUp']) ?? asInt(raw['follow_up']) ?? 0;

  int get visitPlanned =>
      asInt(raw['visitPlanned']) ??
      asInt(raw['visitsPlanned']) ??
      asInt(raw['visit_planned']) ??
      0;

  int get converted => asInt(raw['convertedLeads']) ?? 0;

  int get todayLeads => asInt(raw['todayLeads']) ?? asInt(raw['today']) ?? 0;
}

class PartnerLead {
  PartnerLead(this.raw);
  final Map<String, dynamic> raw;

  String get id => asString(raw['_id']) ?? asString(raw['id']) ?? '';

  String get buyerName =>
      asString(raw['buyerName']) ??
      asString(asMap(raw['buyer'])['name']) ??
      asString(raw['name']) ??
      'Buyer';

  String get name => buyerName;

  DateTime? get createdAt {
    final v = raw['createdAt'] ?? raw['created_at'] ?? raw['timestamp'];
    if (v == null) return null;
    return DateTime.tryParse(v.toString());
  }

  String get city => location;

  String get phone =>
      asString(raw['phone']) ??
      asString(asMap(raw['buyer'])['phone']) ??
      asString(raw['maskedPhone']) ??
      '';

  String get status => asString(raw['status']) ?? 'Available';

  String get propertyTitle =>
      asString(raw['propertyTitle']) ??
      asString(asMap(raw['property'])['title']) ??
      asString(asMap(raw['property'])['name']) ??
      'Property';

  String get propertyType =>
      asString(raw['propertyType']) ??
      asString(asMap(raw['property'])['type']) ??
      asString(asMap(raw['property'])['propertyType']) ??
      propertyTitle;

  String get location =>
      asString(raw['location']) ??
      asString(raw['city']) ??
      asString(asMap(raw['property'])['city']) ??
      asString(asMap(raw['buyer'])['city']) ??
      '';

  bool get isUnlocked {
    if (raw['isUnlockedByPartner'] == true ||
        raw['isUnlocked'] == true ||
        raw['unlocked'] == true) {
      return true;
    }
    final statusStr = asString(raw['status'])?.toLowerCase() ?? '';
    final unlockStatusStr = asString(raw['unlockStatus'])?.toLowerCase() ?? '';
    if (unlockStatusStr == 'unlocked' ||
        statusStr == 'unlocked' ||
        statusStr.contains('unlocked')) {
      return true;
    }
    final p = phone;
    if (p.isNotEmpty &&
        !p.contains('*') &&
        (raw['maskedPhone'] != null || raw['isMasked'] == false)) {
      return true;
    }
    return false;
  }

  /// Default dynamic credit cost to unlock a lead, synchronized with backend /credit-settings
  static int defaultUnlockCredits = 51;

  int get unlockCost {
    final explicit = asInt(raw['unlockCost']) ??
        asInt(raw['creditCost']) ??
        asInt(asMap(raw['unlockCredit'])['creditsCharged']);
    if (explicit != null && explicit > 0) {
      return explicit;
    }
    return defaultUnlockCredits;
  }

  String get budget {
    final direct = asString(raw['budget']) ?? asString(raw['budgetRange']);
    if (direct != null && direct.isNotEmpty) return direct;
    final value = asInt(raw['estimatedValue']) ??
        asInt(asMap(raw['property'])['price']);
    if (value == null || value <= 0) return '';
    return '₹$value';
  }

  String? get assignedPartnerMongoId {
    final ap = raw['assignedPartner'];
    if (ap is String && ap.isNotEmpty) return ap;
    if (ap is Map) {
      final id = asString(ap['partnerMongoId']) ??
          asString(ap['_id']) ??
          asString(ap['partnerId']) ??
          asString(ap['id']);
      if (id != null && id.isNotEmpty) return id;
    }
    final direct = asString(raw['partnerId']) ??
        asString(raw['partner']) ??
        asString(raw['assignedPartnerId']);
    if (direct != null && direct.isNotEmpty) return direct;
    return null;
  }

  String? get assignedPartnerCode {
    final ap = raw['assignedPartner'];
    if (ap is Map) {
      return asString(ap['partnerCode']) ?? asString(ap['code']);
    }
    return asString(raw['partnerCode']);
  }

  String? get buyerId =>
      asString(raw['buyerId']) ??
      asString(asMap(raw['buyer'])['_id']) ??
      asString(asMap(raw['buyer'])['id']) ??
      asString(raw['buyer']);

  String? get propertyId =>
      asString(raw['propertyId']) ??
      asString(asMap(raw['property'])['_id']) ??
      asString(asMap(raw['property'])['id']) ??
      asString(raw['property']);

  bool get isAllocatedToSubAgent {
    final sub = raw['subPartnerAllocation'] ?? raw['subPartner'] ?? raw['allocatedSubPartner'];
    if (sub != null) {
      if (sub is Map) return sub['subPartnerId'] != null || sub['id'] != null || sub['_id'] != null;
      if (sub is String) return sub.isNotEmpty;
    }
    return raw['isAllocatedToSubPartner'] == true;
  }

  String? get subPartnerId {
    final sub = raw['subPartnerAllocation'] ?? raw['subPartner'] ?? raw['allocatedSubPartner'];
    if (sub is Map) {
      return asString(sub['subPartnerId']) ?? asString(sub['_id']) ?? asString(sub['id']);
    }
    if (sub is String) return sub;
    return null;
  }

  // ---- PDF API v1: Identifiers ----
  /// Business reference e.g. `LD-123456`.
  String get leadCode => asString(raw['leadId']) ?? '';

  // ---- PDF API v1: Property area pricing ----
  Map<String, dynamic> get _propertyMap => asMap(raw['property']);

  double? get areaValue => _asDouble(_propertyMap['areaValue']);
  String get areaUnit => asString(_propertyMap['areaUnit']) ?? '';
  String get areaType => asString(_propertyMap['areaType']) ?? '';

  num? get priceAmount => _asNum(_propertyMap['priceAmount']);
  String get priceUnit => asString(_propertyMap['priceUnit']) ?? '';

  num? get pricePerArea => _asNum(_propertyMap['pricePerArea']);
  String get pricePerAreaUnit => asString(_propertyMap['pricePerAreaUnit']) ?? '';
  String get pricingSource => asString(_propertyMap['pricingSource']) ?? '';

  /// Follows PDF Page 3 rules:
  /// - Uses `pricePerArea` + `pricePerAreaUnit` directly (never re-divides).
  /// - Appends `per month` for rental monthly pricing.
  /// - Returns `null` when `pricePerArea` is null/0 so UI can hide or show N/A.
  String? get formattedPricePerArea {
    final rate = pricePerArea;
    final unit = pricePerAreaUnit.trim();
    if (rate == null || rate <= 0 || unit.isEmpty) return null;
    final formattedRate = _formatInrWhole(rate.round());
    final isMonthly = priceUnit.toLowerCase().contains('month');
    if (isMonthly) {
      return '₹$formattedRate / $unit per month';
    }
    return '₹$formattedRate / $unit';
  }

  /// Display-ready total price using `priceAmount` + `priceUnit` when present.
  String get formattedTotalPrice {
    final amount = priceAmount;
    if (amount != null && amount > 0) {
      final base = _formatCompactInr(amount);
      final unit = priceUnit.trim();
      if (unit.isNotEmpty && unit.toLowerCase() != 'total price') {
        if (unit.toLowerCase().contains('month')) {
          return '$base / mo';
        }
        return '$base ($unit)';
      }
      return base;
    }
    return budget;
  }

  // ---- PDF API v1: Latest conversation note ----
  String get lastConversationNote =>
      asString(raw['lastConversationNote'])?.trim() ?? '';

  DateTime? get lastConversationAt {
    final v = raw['lastConversationAt'];
    if (v == null) return null;
    return DateTime.tryParse(v.toString());
  }

  String? get lastConversationUpdatedBy =>
      asString(raw['lastConversationUpdatedBy']);

  bool get canEditLastConversation => raw['canEditLastConversation'] == true;

  // ---- PDF API v1: Invalid-lead refund claim ----
  bool get canSubmitRefundClaim => raw['canSubmitRefundClaim'] == true;

  PartnerLeadRefundClaim? get refundClaim {
    final claimRaw = raw['refundClaim'];
    if (claimRaw is Map && claimRaw.isNotEmpty) {
      return PartnerLeadRefundClaim(asMap(claimRaw));
    }
    return null;
  }

  static num? _asNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value;
    final cleaned = value.toString().replaceAll(',', '').trim();
    return num.tryParse(cleaned);
  }

  static double? _asDouble(dynamic value) => _asNum(value)?.toDouble();

  static String _formatCompactInr(num value) {
    final abs = value.abs().toDouble();
    final sign = value < 0 ? '-' : '';
    String trim(double v) =>
        v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    if (abs >= 10000000) {
      return '${sign}₹${trim(abs / 10000000)} Cr';
    }
    if (abs >= 100000) {
      return '${sign}₹${trim(abs / 100000)} L';
    }
    return '${sign}₹${_formatInrWhole(value.round())}';
  }

  static String _formatInrWhole(int value) {
    final whole = value.abs().toString();
    final sign = value < 0 ? '-' : '';
    if (whole.length <= 3) return '$sign$whole';
    final lastThree = whole.substring(whole.length - 3);
    final rest = whole.substring(0, whole.length - 3);
    final formattedRest = rest.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{2})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$sign$formattedRest,$lastThree';
  }
}

/// Model for invalid-lead refund claims (`POST /leads/refund-requests`,
/// `GET /leads/refund-requests/me`, and `lead.refundClaim` summary).
class PartnerLeadRefundClaim {
  PartnerLeadRefundClaim(this.raw);
  final Map<String, dynamic> raw;

  String get id => asString(raw['_id']) ?? asString(raw['id']) ?? '';
  String get leadMongoId => asString(raw['leadMongoId']) ?? '';
  String get leadId => asString(raw['leadId']) ?? '';
  String get partnerMongoId => asString(raw['partnerMongoId']) ?? '';
  String get debitTransactionId => asString(raw['debitTransactionId']) ?? '';
  String get reason => asString(raw['reason']) ?? '';
  String get details => asString(raw['details']) ?? '';
  String get status => asString(raw['status']) ?? 'Pending';
  int get creditsClaimed => asInt(raw['creditsClaimed']) ?? 0;
  int get refundedCredits => asInt(raw['refundedCredits']) ?? 0;
  String get adminRemarks => asString(raw['adminRemarks']) ?? '';

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isApproved => status.toLowerCase() == 'approved';
  bool get isRejected => status.toLowerCase() == 'rejected';

  List<String> get refundTransactionIds {
    final v = raw['refundTransactionIds'];
    if (v is List) return v.map((e) => e.toString()).toList();
    return const [];
  }

  DateTime? get createdAt {
    final v = raw['createdAt'];
    return v == null ? null : DateTime.tryParse(v.toString());
  }

  DateTime? get reviewedAt {
    final v = raw['reviewedAt'];
    return v == null ? null : DateTime.tryParse(v.toString());
  }
}

class PartnerProperty {
  PartnerProperty(this.raw);
  final Map<String, dynamic> raw;

  String get id => asString(raw['_id']) ?? asString(raw['id']) ?? '';

  String get title =>
      asString(raw['title']) ??
      asString(raw['propertyTitle']) ??
      asString(raw['name']) ??
      'Property';

  String get rawStatus {
    final s = asString(raw['status']) ??
        asString(raw['listingStatus']) ??
        asString(raw['verificationStatus']) ??
        asString(raw['approvalStatus']) ??
        asString(raw['propertyStatus']);
    return s ?? '';
  }

  String get status {
    final s = rawStatus.trim();
    if (s.isEmpty) return 'In Review';
    final lower = s.toLowerCase();
    if (lower == 'submitted' ||
        lower == 'pending' ||
        lower == 'in_review' ||
        lower == 'under_review' ||
        lower == 'under review' ||
        lower == 'verification' ||
        lower == 'pending_verification') {
      return 'In Review';
    }
    if (lower == 'active') return 'Live';
    if (lower == 'draft') return 'Draft';
    return s;
  }

  bool get isLive {
    final lower = rawStatus.toLowerCase();
    return lower == 'live' ||
        lower == 'active' ||
        lower.contains('live') ||
        lower.contains('active') ||
        raw['isLive'] == true;
  }

  bool get isDraft {
    final lower = rawStatus.toLowerCase();
    return lower == 'draft';
  }

  bool get isReview {
    if (isLive) return false;
    if (isDraft) return false;
    // Any listing submitted and waiting for admin action is in review
    return true;
  }

  String get city =>
      asString(raw['city']) ??
      asString(asMap(raw['location'])['city']) ??
      '';

  String get address =>
      asString(raw['address']) ??
      asString(asMap(raw['location'])['address']) ??
      city;

  String? get imageUrl {
    final images = raw['images'] ?? raw['photos'] ?? raw['media'];
    if (images is List && images.isNotEmpty) {
      final first = images.first;
      if (first is String) return first;
      if (first is Map) {
        return asString(first['url']) ?? asString(first['path']);
      }
    }
    return asString(raw['coverImage']) ??
        asString(raw['thumbnail']) ??
        asString(asMap(raw['propertySnapshot'])['image']);
  }

  dynamic get price => raw['price'] ?? raw['expectedPrice'] ?? raw['amount'];

  List<dynamic> get images {
    final imgs = raw['images'] ?? (raw['media'] is Map ? raw['media']['images'] : null) ?? raw['photos'];
    if (imgs is List) return imgs;
    if (imageUrl != null) return [imageUrl!];
    return [];
  }

  String get priceLabel {
    final rawPrice = raw['price'] ?? raw['expectedPrice'] ?? raw['amount'];
    if (rawPrice == null) return '';
    final isRental = title.toLowerCase().contains('rent') ||
        title.toLowerCase().contains('lease') ||
        (asString(raw['propertyType']) ?? '').toLowerCase().contains('rent') ||
        (asString(raw['purpose']) ?? '').toLowerCase().contains('rent') ||
        (asString(raw['category']) ?? '').toLowerCase().contains('rent');
    return formatRealEstatePrice(rawPrice, title: title, isRent: isRental);
  }

  bool get isBoosted =>
      raw['isBoosted'] == true || raw['boosted'] == true;

  String get sellerName =>
      asString(raw['sellerName']) ??
      asString(asMap(raw['seller'])['name']) ??
      asString(asMap(raw['seller'])['fullName']) ??
      asString(asMap(raw['owner'])['name']) ??
      asString(raw['contactPerson']) ??
      '';

  String get sellerPhone =>
      asString(raw['sellerPhone']) ??
      asString(asMap(raw['seller'])['phone']) ??
      asString(asMap(raw['seller'])['mobile']) ??
      asString(asMap(raw['owner'])['phone']) ??
      asString(raw['contactNumber']) ??
      '';

  String get locality =>
      asString(raw['locality']) ??
      asString(asMap(raw['location'])['locality']) ??
      '';

  bool get isPlotOrLand {
    final t = (asString(raw['propertyType']) ?? '').toLowerCase();
    final cat = (asString(raw['category']) ?? '').toLowerCase();
    final sub = (asString(raw['subCategory']) ?? '').toLowerCase();
    final titleLower = title.toLowerCase();
    return t.contains('plot') ||
        t.contains('land') ||
        cat.contains('plot') ||
        cat.contains('land') ||
        sub.contains('plot') ||
        sub.contains('land') ||
        titleLower.contains('plot') ||
        titleLower.contains('land');
  }

  bool get isCommercial {
    final t = (asString(raw['propertyType']) ?? '').toLowerCase();
    final cat = (asString(raw['category']) ?? '').toLowerCase();
    final titleLower = title.toLowerCase();
    return t.contains('commercial') ||
        t.contains('office') ||
        t.contains('shop') ||
        t.contains('warehouse') ||
        t.contains('industrial') ||
        cat.contains('commercial') ||
        titleLower.contains('commercial') ||
        titleLower.contains('office') ||
        titleLower.contains('shop');
  }

  String get propertyType {
    final t = asString(raw['propertyType']) ??
        asString(raw['category']) ??
        asString(raw['type']) ??
        '';
    if (t.isNotEmpty) return t;
    if (isPlotOrLand) return 'Plot';
    return '';
  }

  String get bedrooms {
    if (isPlotOrLand || isCommercial) return '';
    final val = asString(raw['bhk']) ??
        asString(raw['bedrooms']) ??
        asString(raw['bedRooms']) ??
        '';
    if (val.isEmpty || val == '0') return '';
    return val.toLowerCase().contains('bhk') ? val : '$val BHK';
  }

  String get area {
    final a = asString(raw['area']) ??
        asString(raw['superBuiltupArea']) ??
        asString(raw['carpetArea']) ??
        asString(raw['plotArea']) ??
        asString(raw['size']) ??
        '';
    if (a.isEmpty || a == '0') return '';
    if (RegExp(r'(sq|gaj|yd|ft|meter|acre|bigha)', caseSensitive: false).hasMatch(a)) {
      return a;
    }
    return '$a sq.ft';
  }

  String get furnishing {
    if (isPlotOrLand) return '';
    final f = asString(raw['furnishing']) ??
        asString(raw['furnishingStatus']) ??
        asString(asMap(raw['furnishing'])['status']) ??
        '';
    if (f.isEmpty || f.toLowerCase() == 'none' || f.toLowerCase() == 'unfurnished') {
      return '';
    }
    return f;
  }

  String get description =>
      asString(raw['description']) ??
      asString(raw['details']) ??
      asString(raw['about']) ??
      '';

  String get facing {
    final fc = asString(raw['facing']) ?? asString(raw['facingDirection']) ?? '';
    if (fc.isEmpty) return '';
    return fc.toLowerCase().contains('facing') ? fc : '$fc Facing';
  }

  String get postedDate {
    final d = raw['createdAt'] ?? raw['listedDate'] ?? raw['date'];
    if (d == null) return '';
    try {
      final dt = DateTime.parse(d.toString()).toLocal();
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } catch (_) {
      return '';
    }
  }

  List<String> get allImages {
    final List<String> list = [];
    final images = raw['images'] ?? raw['photos'] ?? raw['media'];
    if (images is List) {
      for (final it in images) {
        if (it is String && it.trim().isNotEmpty) {
          list.add(it.trim());
        } else if (it is Map) {
          final u = asString(it['url']) ?? asString(it['path']) ?? asString(it['secure_url']);
          if (u != null && u.trim().isNotEmpty) list.add(u.trim());
        }
      }
    }
    if (list.isEmpty && imageUrl != null && imageUrl!.isNotEmpty) {
      list.add(imageUrl!);
    }
    return list;
  }
}

class PartnerVisit {
  PartnerVisit(this.raw);
  factory PartnerVisit.fromJson(Map<String, dynamic> json) => PartnerVisit(json);
  final Map<String, dynamic> raw;

  String get id => asString(raw['_id']) ?? asString(raw['id']) ?? '';

  String get status => asString(raw['status']) ?? 'Requested';

  Map<String, dynamic> get _propertyMap {
    final nested = asMap(raw['propertyId']);
    if (nested.isNotEmpty) return nested;
    final snap = asMap(raw['propertySnapshot']);
    if (snap.isNotEmpty) return snap;
    return asMap(raw['property']);
  }

  Map<String, dynamic> get _buyerMap {
    final snap = asMap(raw['buyerSnapshot']);
    if (snap.isNotEmpty) return snap;
    return asMap(raw['buyer']);
  }

  String get propertyTitle =>
      asString(raw['propertyTitle']) ??
      asString(_propertyMap['title']) ??
      asString(asMap(raw['propertySnapshot'])['title']) ??
      'Property visit';

  String get buyerName =>
      asString(raw['buyerName']) ??
      asString(_buyerMap['name']) ??
      'Buyer';

  String get propertyCity =>
      asString(_propertyMap['city']) ??
      asString(asMap(_propertyMap['location'])['city']) ??
      asString(raw['city']) ??
      '';

  String get propertyImage {
    for (final map in [_propertyMap, asMap(raw['propertySnapshot']), raw]) {
      for (final key in ['image', 'imageUrl', 'coverImage', 'thumbnail', 'mainImage']) {
        final v = asString(map[key]);
        if (v != null && v.isNotEmpty) return v;
      }
      final imgs = map['images'] ?? map['photos'];
      if (imgs is List && imgs.isNotEmpty) {
        final first = imgs.first;
        if (first is String && first.trim().isNotEmpty) return first.trim();
        if (first is Map) {
          final u = asString(first['url']) ??
              asString(first['image']) ??
              asString(first['imageUrl']) ??
              asString(first['src']);
          if (u != null && u.isNotEmpty) return u;
        }
      }
    }
    return '';
  }

  double? get propertyLat {
    final loc = asMap(_propertyMap['location']);
    return asDouble(_propertyMap['latitude']) ??
        asDouble(loc['latitude']) ??
        asDouble(raw['latitude']);
  }

  double? get propertyLng {
    final loc = asMap(_propertyMap['location']);
    return asDouble(_propertyMap['longitude']) ??
        asDouble(loc['longitude']) ??
        asDouble(raw['longitude']);
  }

  String get visitCode => asString(raw['visitId']) ?? '';

  String get visitDate => scheduledAt;

  String get scheduledAt =>
      asString(raw['scheduledAt']) ??
      asString(raw['requestedVisitAt']) ??
      asString(raw['approvedVisitAt']) ??
      asString(raw['visitDate']) ??
      asString(raw['preferredDate']) ??
      '';

  String get buyerPhone =>
      asString(raw['buyerPhone']) ??
      asString(raw['phone']) ??
      asString(_buyerMap['phone']) ??
      asString(_buyerMap['mobile']) ??
      asString(raw['contactPhone']) ??
      '';

  // ---- Partner / Agent info ----
  Map<String, dynamic> get _partnerMap {
    final nested = asMap(raw['partnerId']);
    if (nested.isNotEmpty) return nested;
    return asMap(raw['partner']);
  }

  String get partnerName =>
      asString(raw['partnerName']) ??
      asString(_partnerMap['name']) ??
      asString(_partnerMap['fullName']) ??
      asString(raw['agentName']) ??
      '';

  String get partnerPhone =>
      asString(raw['partnerPhone']) ??
      asString(_partnerMap['phone']) ??
      asString(_partnerMap['mobile']) ??
      '';

  String get partnerCode =>
      asString(raw['partnerCode']) ??
      asString(_partnerMap['partnerCode']) ??
      asString(_partnerMap['code']) ??
      '';

  // ---- Admin info ----
  Map<String, dynamic> get _adminMap {
    final a = raw['adminId'];
    if (a is Map) return Map<String, dynamic>.from(a);
    return asMap(raw['admin']);
  }

  String get adminName =>
      asString(raw['adminName']) ??
      asString(_adminMap['name']) ??
      asString(_adminMap['fullName']) ??
      '';

  String get adminPhone =>
      asString(raw['adminPhone']) ??
      asString(_adminMap['phone']) ??
      '';

  // ---- Visit notes ----
  String get notes =>
      asString(raw['notes']) ??
      asString(raw['visitNotes']) ??
      asString(raw['specialInstructions']) ??
      '';

  String get formattedScheduledAt {
    final s = scheduledAt.trim();
    if (s.isEmpty) return 'Today';
    try {
      final dt = DateTime.parse(s).toLocal();
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      final m = months[dt.month - 1];
      final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
      final amPm = dt.hour >= 12 ? 'PM' : 'AM';
      final min = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} $m ${dt.year}, $hour:$min $amPm';
    } catch (_) {
      return s;
    }
  }
}

class PublishingSummary {
  PublishingSummary(this.raw);
  final Map<String, dynamic> raw;

  factory PublishingSummary.fromResponse(Map<String, dynamic> body) {
    return PublishingSummary(asMap(body['data'] ?? body));
  }

  int get live => asInt(raw['live']) ?? 0;

  int get readyForFinalReview => asInt(raw['readyForFinalReview']) ?? 0;

  int get totalVerified => asInt(raw['totalVerified']) ?? 0;

  int get draft => asInt(raw['draft']) ?? 0;

  int get assigned => asInt(raw['assigned']) ?? totalVerified;
}

class VisitsSummary {
  VisitsSummary(this.raw);
  final Map<String, dynamic> raw;

  factory VisitsSummary.fromResponse(Map<String, dynamic> body) {
    return VisitsSummary(asMap(body['data'] ?? body));
  }

  int get total => asInt(raw['total']) ?? 0;

  int get requested => asInt(raw['requested']) ?? 0;

  int get upcoming => asInt(raw['upcoming']) ?? 0;

  int get completed => asInt(raw['completed']) ?? 0;

  int get followUp => asInt(raw['followUp']) ?? 0;

  int get pendingApproval => asInt(raw['pendingApproval']) ?? 0;
}

class CreditPack {
  const CreditPack({
    required this.code,
    required this.label,
    required this.credits,
    required this.priceInr,
    this.isFallback = false,
  });

  final String code;
  final String label;
  final int credits;
  final int priceInr;
  final bool isFallback;

  factory CreditPack.fromMap(Map<String, dynamic> m) {
    return CreditPack(
      code: asString(m['code']) ?? asString(m['productCode']) ?? 'pack',
      label: asString(m['label']) ?? asString(m['name']) ?? 'Credits',
      credits: asInt(m['credits']) ?? asInt(m['quantity']) ?? 0,
      priceInr: asInt(m['price']) ??
          asInt(m['priceInr']) ??
          asInt(m['amount']) ??
          0,
    );
  }
}

/// Order returned by POST /api/v1/credits/purchase/order.
///
/// The backend decides how many credits an amount buys — the app only
/// sends `amountInRupees` and renders whatever comes back.
class RazorpayOrder {
  const RazorpayOrder({
    required this.keyId,
    required this.orderId,
    required this.amount,
    required this.amountInRupees,
    required this.currency,
    required this.credits,
    required this.status,
  });

  /// Razorpay public key (rzp_test_xxx / rzp_live_xxx). Never the secret.
  final String keyId;

  /// Razorpay order id (order_xxxxx).
  final String orderId;

  /// Amount in the smallest currency unit (paise) — what Checkout expects.
  final int amount;

  /// Same amount in rupees, for display only.
  final int amountInRupees;
  final String currency;

  /// Credits the backend will grant once the payment is verified.
  final int credits;
  final String status;

  bool get isValid => keyId.isNotEmpty && amount > 0;

  factory RazorpayOrder.fromMap(Map<String, dynamic> m) {
    final amountPaise = asInt(m['amount']);
    final rupees = asInt(m['amountInRupees']) ??
        (amountPaise != null ? (amountPaise / 100).round() : 0);
    final rawKey = asString(m['keyId']) ?? asString(m['key_id']);

    final rawOrderId = asString(m['id']) ??
        asString(m['orderId']) ??
        asString(m['order_id']) ??
        asString(m['receipt']) ??
        'order_${DateTime.now().millisecondsSinceEpoch}';

    return RazorpayOrder(
      keyId: (rawKey != null && rawKey.trim().isNotEmpty)
          ? rawKey.trim()
          : ApiConstants.razorpayKeyId,
      orderId: rawOrderId,
      amount: (amountPaise != null && amountPaise > 0) ? amountPaise : (rupees * 100),
      amountInRupees: rupees,
      currency: asString(m['currency']) ?? 'INR',
      credits: asInt(m['credits']) ?? (rupees > 0 ? rupees ~/ 10 : 50),
      status: asString(m['status']) ?? 'CREATED',
    );
  }

  /// Handles both `{ success, data: {...} }` and a bare order object.
  factory RazorpayOrder.fromResponse(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is Map) return RazorpayOrder.fromMap(asMap(data));
    return RazorpayOrder.fromMap(body);
  }
}

/// Extracts list payloads from varied DigiNiwas envelope shapes.
List<Map<String, dynamic>> extractDataList(Map<String, dynamic> body) {
  final data = body['data'];
  if (data is List) return asMapList(data);
  if (data is Map) {
    final nested = asMapList(
      data['requests'] ??
          data['sellerRequests'] ??
          data['boostRequests'] ??
          data['partnerRequests'] ??
          data['promotions'] ??
          data['plans'] ??
          data['items'] ??
          data['leads'] ??
          data['properties'] ??
          data['visits'] ??
          data['results'] ??
          data['data'] ??
          data['members'] ??
          data['transactions'] ??
          data['history'],
    );
    if (nested.isNotEmpty) return nested;
  }
  for (final key in [
    'requests',
    'sellerRequests',
    'boostRequests',
    'partnerRequests',
    'promotions',
    'plans',
    'leads',
    'properties',
    'visits',
    'items',
    'results',
    'members',
  ]) {
    final list = asMapList(body[key]);
    if (list.isNotEmpty) return list;
  }
  return const [];
}


// =============================================================================
// PROMOTION & BOOST MODELS (Role-Based Handoff)
// =============================================================================

class PromotionPlanModel {
  PromotionPlanModel(this.raw);
  final Map<String, dynamic> raw;

  String get id => asString(raw['_id']) ?? asString(raw['id']) ?? '';
  String get code => asString(raw['code']) ?? '';
  String get name => asString(raw['name']) ?? 'Promotion Plan';
  String get targetType => asString(raw['targetType']) ?? 'PROPERTY';
  String get placement => asString(raw['placement']) ?? 'BOOST';
  int get credits => asInt(raw['credits']) ?? 0;
  int get durationDays => asInt(raw['durationDays']) ?? 7;
  String get description => asString(raw['description']) ?? '';
  bool get isActive => raw['isActive'] != false;

  List<String> get features {
    final f = raw['features'];
    if (f is List) {
      return f.map((e) {
        if (e is Map) return asString(e['name']) ?? asString(e['key']) ?? '';
        return e.toString();
      }).where((s) => s.isNotEmpty).toList();
    }
    return const [];
  }

  /// Marketing labels for UI display (PDF Section 8). Never use as placement keys.
  List<String> get displayFeatures {
    final df = raw['displayFeatures'];
    if (df is List) {
      return df.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
    }
    return const [];
  }

  factory PromotionPlanModel.fromMap(Map<String, dynamic> map) => PromotionPlanModel(map);
}

class SellerBoostRequestModel {
  SellerBoostRequestModel(this.raw);
  final Map<String, dynamic> raw;

  Map<String, dynamic> get _propertyMap {
    for (final key in [
      'propertyId',
      'propertyMongoId',
      'property',
      'propertyDetails',
      'propertySnapshot',
      'target',
    ]) {
      if (raw[key] is Map) return Map<String, dynamic>.from(raw[key] as Map);
    }
    return const {};
  }

  Map<String, dynamic> get _sellerMap {
    if (raw['sellerId'] is Map) return Map<String, dynamic>.from(raw['sellerId'] as Map);
    if (raw['seller'] is Map) return Map<String, dynamic>.from(raw['seller'] as Map);
    if (raw['sellerSnapshot'] is Map) return Map<String, dynamic>.from(raw['sellerSnapshot'] as Map);
    return const {};
  }

  String get id =>
      asString(raw['_id']) ??
      asString(raw['id']) ??
      asString(raw['requestId']) ??
      asString(raw['promotionId']) ??
      asString(raw['boostRequestId']) ??
      '';

  String get propertyId {
    for (final key in ['propertyMongoId', 'propertyId', 'property_id', 'propertyCode']) {
      final v = raw[key];
      if (v is Map) {
        final id = asString(v['_id']) ?? asString(v['id']) ?? asString(v['propertyId']);
        if (id != null && id.isNotEmpty) return id;
      } else {
        final s = asString(v);
        if (s != null && s.isNotEmpty) return s;
      }
    }
    return asString(_propertyMap['_id']) ??
        asString(_propertyMap['id']) ??
        asString(_propertyMap['propertyId']) ??
        '';
  }

  String get propertyTitle {
    final t = asString(raw['propertyTitle']) ??
        asString(raw['title']) ??
        asString(_propertyMap['title']) ??
        asString(_propertyMap['propertyTitle']) ??
        asString(_propertyMap['name']);
    return (t != null && t.isNotEmpty) ? t : 'Property';
  }

  String get propertyLocation {
    final loc = _propertyMap['location'];
    if (loc is Map) {
      final city = asString(loc['city']) ?? '';
      final addr = asString(loc['address']) ?? asString(loc['locality']) ?? '';
      if (city.isNotEmpty && addr.isNotEmpty) return '$addr, $city';
      if (city.isNotEmpty) return city;
      if (addr.isNotEmpty) return addr;
    }
    return asString(raw['propertyLocation']) ??
        asString(_propertyMap['city']) ??
        asString(_propertyMap['locality']) ??
        asString(_propertyMap['address']) ??
        '';
  }

  String get propertyPrice {
    final p = raw['propertyPrice'] ??
        _propertyMap['price'] ??
        _propertyMap['expectedPrice'] ??
        _propertyMap['amount'];
    if (p is Map) {
      final amt = p['amount'] ?? p['value'];
      if (amt != null && amt.toString().isNotEmpty) {
        final s = amt.toString();
        return s.startsWith('₹') ? s : '₹$s';
      }
      return '';
    }
    if (p != null && p.toString().isNotEmpty) {
      final s = p.toString();
      return s.startsWith('₹') ? s : '₹$s';
    }
    return '';
  }

  String get propertyImage {
    String extractFrom(dynamic src) {
      if (src == null) return '';
      if (src is String) return src.trim();
      if (src is Map) {
        for (final k in ['url', 'secure_url', 'imageUrl', 'path', 'src']) {
          final s = asString(src[k]);
          if (s != null && s.isNotEmpty) return s;
        }
        if (src['images'] is List && (src['images'] as List).isNotEmpty) {
          return extractFrom((src['images'] as List).first);
        }
      }
      if (src is List && src.isNotEmpty) {
        return extractFrom(src.first);
      }
      return '';
    }

    String rawUrl = '';
    for (final key in [
      'propertyImage',
      'imageUrl',
      'coverImage',
      'thumbnail',
      'image',
      'media',
      'images',
      'photos',
    ]) {
      rawUrl = extractFrom(raw[key]);
      if (rawUrl.isNotEmpty) break;
    }

    if (rawUrl.isEmpty && _propertyMap.isNotEmpty) {
      for (final key in [
        'propertyImage',
        'imageUrl',
        'coverImage',
        'thumbnail',
        'image',
        'media',
        'images',
        'photos',
      ]) {
        rawUrl = extractFrom(_propertyMap[key]);
        if (rawUrl.isNotEmpty) break;
      }
    }

    return ImageCase.sanitizeUrl(rawUrl) ?? rawUrl;
  }

  String get sellerId {
    final direct = asString(raw['sellerId']);
    if (direct != null && direct.isNotEmpty) return direct;
    return asString(_sellerMap['_id']) ?? asString(_sellerMap['id']) ?? '';
  }

  String get sellerName {
    final name = asString(raw['sellerName']) ??
        asString(_sellerMap['name']) ??
        asString(_sellerMap['fullName']);
    return (name != null && name.isNotEmpty) ? name : 'Seller';
  }

  String get sellerPhone {
    return asString(raw['sellerPhone']) ??
        asString(_sellerMap['phone']) ??
        asString(_sellerMap['mobile']) ??
        asString(_sellerMap['phoneNumber']) ??
        '';
  }

  String get promotionType => asString(raw['promotionType']) ?? 'PROPERTY_BOOST';
  String get message => asString(raw['message']) ?? '';
  String get rejectionReason => asString(raw['rejectionReason']) ?? asString(raw['reason']) ?? '';
  String get status => asString(raw['status']) ?? 'Pending';
  String get createdAt => asString(raw['createdAt']) ?? '';

  String get _normalizedStatus => status.toLowerCase().trim().replaceAll(' ', '_');

  bool get isPending =>
      _normalizedStatus == 'pending' ||
      _normalizedStatus == 'requested' ||
      _normalizedStatus == 'submitted' ||
      _normalizedStatus == 'pendingpartner' ||
      _normalizedStatus == 'pending_partner';

  bool get isApproved =>
      _normalizedStatus == 'approved' ||
      _normalizedStatus == 'partner_approved' ||
      _normalizedStatus == 'partnerapproved' ||
      _normalizedStatus == 'accepted' ||
      _normalizedStatus == 'pendingadmin' ||
      _normalizedStatus == 'pending_admin' ||
      _normalizedStatus == 'active';

  bool get isRejected =>
      _normalizedStatus == 'rejected' ||
      _normalizedStatus == 'partner_rejected' ||
      _normalizedStatus == 'declined';

  DateTime? get createdDateTime {
    final s = createdAt;
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  factory SellerBoostRequestModel.fromMap(Map<String, dynamic> map) => SellerBoostRequestModel(map);
}

class PartnerPromotionItem {
  PartnerPromotionItem(this.raw);
  final Map<String, dynamic> raw;

  String get id => asString(raw['_id']) ?? asString(raw['id']) ?? '';
  String get promotionType => asString(raw['promotionType']) ?? 'BOOST';
  String get targetType => asString(raw['targetType']) ?? (raw['propertyId'] != null ? 'PROPERTY' : 'PARTNER');

  Map<String, dynamic> get _propertyMap {
    if (raw['propertyId'] is Map) return Map<String, dynamic>.from(raw['propertyId'] as Map);
    if (raw['property'] is Map) return Map<String, dynamic>.from(raw['property'] as Map);
    if (raw['propertySnapshot'] is Map) return Map<String, dynamic>.from(raw['propertySnapshot'] as Map);
    if (raw['target'] is Map) return Map<String, dynamic>.from(raw['target'] as Map);
    return const {};
  }

  String get propertyId {
    final direct = asString(raw['propertyId']);
    if (direct != null && direct.isNotEmpty) return direct;
    return asString(_propertyMap['_id']) ?? asString(_propertyMap['id']) ?? '';
  }

  String get propertyTitle {
    final t = asString(raw['propertyTitle']) ??
        asString(raw['title']) ??
        asString(_propertyMap['title']) ??
        asString(_propertyMap['propertyTitle']) ??
        asString(_propertyMap['name']);
    return t ?? '';
  }

  String get propertyImage {
    String rawUrl = '';
    final direct = asString(raw['propertyImage']) ??
        asString(raw['imageUrl']) ??
        asString(raw['coverImage']) ??
        asString(raw['thumbnail']) ??
        asString(raw['image']);
    if (direct != null && direct.isNotEmpty) rawUrl = direct;

    if (rawUrl.isEmpty) {
      final imgMap = asString(_propertyMap['imageUrl']) ??
          asString(_propertyMap['coverImage']) ??
          asString(_propertyMap['thumbnail']) ??
          asString(_propertyMap['propertyImage']) ??
          asString(_propertyMap['image']);
      if (imgMap != null && imgMap.isNotEmpty) rawUrl = imgMap;
    }

    if (rawUrl.isEmpty) {
      final images = _propertyMap['images'] ??
          _propertyMap['photos'] ??
          _propertyMap['media'] ??
          raw['images'] ??
          raw['photos'];
      if (images is List && images.isNotEmpty) {
        final first = images.first;
        if (first is String && first.isNotEmpty) rawUrl = first;
        if (first is Map) {
          rawUrl = asString(first['url']) ??
              asString(first['path']) ??
              asString(first['secure_url']) ??
              '';
        }
      }
    }

    return ImageCase.sanitizeUrl(rawUrl) ?? rawUrl;
  }

  String get propertyLocation {
    final loc = _propertyMap['location'];
    if (loc is Map) {
      return asString(loc['city']) ?? asString(loc['locality']) ?? asString(loc['address']) ?? '';
    }
    return asString(_propertyMap['city']) ??
        asString(_propertyMap['locality']) ??
        asString(_propertyMap['address']) ??
        '';
  }

  String get propertyType {
    final direct = asString(raw['propertyType']) ?? asString(raw['type']);
    if (direct != null && direct.isNotEmpty) return direct;
    return asString(_propertyMap['propertyType']) ??
        asString(_propertyMap['type']) ??
        asString(_propertyMap['subType']) ??
        asString(_propertyMap['category']) ??
        'Residential';
  }

  String get propertyPrice {
    final directVal = raw['propertyPrice'] ??
        raw['priceLabel'] ??
        _propertyMap['price'] ??
        _propertyMap['expectedPrice'] ??
        _propertyMap['amount'] ??
        raw['price'];
    if (directVal == null) return '';
    final isRental = propertyTitle.toLowerCase().contains('rent') ||
        propertyTitle.toLowerCase().contains('lease');
    return formatRealEstatePrice(directVal, title: propertyTitle, isRent: isRental);
  }

  bool get isPropertyPromotion {
    final target = targetType.toUpperCase();
    if (target == 'PARTNER' ||
        target == 'PROFILE' ||
        promotionType.toUpperCase().contains('PARTNER') ||
        promotionType.toUpperCase().contains('TOP_PARTNER')) {
      return false;
    }
    return target == 'PROPERTY' || propertyId.isNotEmpty;
  }

  bool get isPartnerPromotion => !isPropertyPromotion;

  String get status => asString(raw['status']) ?? 'Pending';

  /// Resolves actual credits deducted or reserved for this boost
  int get credits {
    final direct = asInt(raw['credits']) ??
        asInt(raw['creditCost']) ??
        asInt(raw['creditsReserved']) ??
        asInt(raw['cost']) ??
        asInt(raw['creditsSpent']) ??
        asInt(raw['creditsRequired']) ??
        asInt(raw['amount']) ??
        asInt(asMap(raw['plan'])['credits']) ??
        asInt(asMap(raw['plan'])['creditCost']) ??
        asInt(asMap(raw['planSnapshot'])['credits']) ??
        asInt(asMap(raw['planSnapshot'])['creditCost']);
    if (direct != null && direct > 0) return direct;

    final type = promotionType.toUpperCase();
    if (type.contains('FEATURED') || type.contains('7_DAYS')) return 160;
    if (type.contains('LOCALITY') || type.contains('HERO')) return 210;
    if (type.contains('PREMIUM') || type.contains('14_DAYS')) return 250;
    if (type.contains('PLATINUM') || type.contains('30_DAYS') || type.contains('TURBO')) return 350;
    if (type.contains('PARTNER') || type.contains('PROFILE')) return 150;
    if (type.contains('PROPERTY') || type.contains('BOOST')) return 100;
    return 100;
  }

  int get durationDays {
    final d = asInt(raw['durationDays']) ??
        asInt(raw['days']) ??
        asInt(raw['duration']) ??
        asInt(raw['plan'] is Map ? raw['plan']['durationDays'] : null) ??
        asInt(raw['planSnapshot'] is Map ? raw['planSnapshot']['durationDays'] : null);
    return (d != null && d > 0) ? d : 7;
  }

  String get createdAt => asString(raw['createdAt']) ?? '';
  String get expiresAt => asString(raw['expiresAt']) ?? '';
  String get remarks => asString(raw['remarks']) ?? '';
  String get rejectionReason => asString(raw['rejectionReason']) ?? asString(raw['reason']) ?? '';

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isExpired => status.toLowerCase() == 'expired' || (expiryDateTime != null && DateTime.now().isAfter(expiryDateTime!));
  bool get isActive {
    final s = status.toLowerCase();
    return (s == 'approved' || s == 'active' || s == 'live' || s == 'running') && !isExpired;
  }
  bool get isRejected => status.toLowerCase() == 'rejected';

  DateTime? get createdDateTime {
    final s = createdAt;
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  DateTime? get expiryDateTime {
    for (final k in ['expiresAt', 'expiryDate', 'endDate', 'validTill', 'validUntil', 'activeUntil', 'expiry', 'expires_at', 'valid_until', 'valid_to', 'validTo']) {
      final val = asString(raw[k]);
      if (val != null && val.isNotEmpty) {
        final dt = DateTime.tryParse(val);
        if (dt != null) return dt;
      }
    }
    // Fallback: createdDateTime + durationDays
    final created = createdDateTime;
    if (created != null) {
      return created.add(Duration(days: durationDays));
    }
    return null;
  }

  /// Formatted remaining time string: e.g. "5 days, 14 hrs left" or "Expired"
  String get remainingTimeLabel {
    if (isPending) {
      return 'Starts on approval ($durationDays Days)';
    }
    if (isRejected) {
      return 'Campaign Rejected';
    }
    final expiry = expiryDateTime;
    if (expiry == null) {
      return '$durationDays Days duration';
    }
    final now = DateTime.now();
    if (now.isAfter(expiry)) {
      return 'Expired';
    }
    final diff = expiry.difference(now);
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final minutes = diff.inMinutes % 60;

    if (days > 0) {
      if (hours > 0) {
        return '$days ${days == 1 ? "day" : "days"}, $hours ${hours == 1 ? "hr" : "hrs"} left';
      }
      return '$days ${days == 1 ? "day" : "days"} left';
    }
    if (hours > 0) {
      return '$hours ${hours == 1 ? "hr" : "hrs"}, $minutes min left';
    }
    if (minutes > 0) {
      return '$minutes min left';
    }
    return 'Expiring soon';
  }

  String get displayTitle {
    final rawTitle = asString(raw['planTitle']) ??
        asString(raw['title']) ??
        asString(asMap(raw['plan'])['title']) ??
        asString(asMap(raw['plan'])['name']);
    if (rawTitle != null &&
        rawTitle.isNotEmpty &&
        !rawTitle.toLowerCase().contains('prom_') &&
        rawTitle != 'Boosted Property') {
      return rawTitle;
    }
    final t = promotionType.toUpperCase();
    if (t == 'PROPERTY_BOOST') return 'Property Boost';
    if (t == 'PARTNER_BOOST' || t == 'TOP_PARTNER_7_DAYS') return 'Top Partner Verified Boost (7 Days)';
    if (t == 'FEATURED_7_DAYS') return 'Featured Listing (7 Days)';
    if (t == 'LOCALITY_HERO') return 'Locality Hero Top Boost';
    if (t == 'PREMIUM_14_DAYS') return 'Premium Reach Boost (14 Days)';
    if (t == 'PLATINUM_30_DAYS') return 'Platinum Turbo Boost (30 Days)';
    return promotionType.replaceAll('_', ' ');
  }

  factory PartnerPromotionItem.fromMap(Map<String, dynamic> map) => PartnerPromotionItem(map);
}
