/// Models that power the Seller Home dashboard screen.
///
/// The backend doesn't document an exact shape for a property returned by
/// `GET /v1/sellers/:id/properties`, a lead returned by
/// `GET /v1/leads/partner/:partnerId`, or a visit returned by
/// `GET /v1/visits/partner/:partnerId` — so, matching the defensive-parsing
/// convention already used across this codebase (see `agent_repo.dart`,
/// `lead_model.dart`), every field here is read with several fallback key
/// names and never throws on a missing/renamed field.
library seller_home_feed_model;

/// Normalized property review stages shown on the Seller Home progress
/// tracker (Submitted → Partner Review → Verified → Live).
enum SellerPropertyStage { submitted, partnerReview, verified, live }

SellerPropertyStage _stageFromRaw(String? raw, {bool hasPartner = false, Map<String, dynamic>? json}) {
  final value = (raw ?? '').toLowerCase().trim();

  // 1. Explicit review / submitted / pending / verification checks FIRST
  if (value == 'submitted' ||
      value == 'pending' ||
      value.contains('review') ||
      value.contains('verification') ||
      value.contains('progress') ||
      value.contains('assign') ||
      value.contains('partner') ||
      value.contains('allocated')) {
    return hasPartner ? SellerPropertyStage.partnerReview : SellerPropertyStage.submitted;
  }

  // 2. Verified / Approved check
  final isApproved = json != null && json['isApproved'] == true;
  if (value.contains('verified') || value == 'approved' || isApproved) {
    return SellerPropertyStage.verified;
  }

  // 3. Live check: ONLY if explicitly live or published AND not in review/draft/submitted
  final isExplicitLive = value == 'live' ||
      value.contains('publish') ||
      (json != null && (json['isLive'] == true || json['isPublished'] == true));
  if (isExplicitLive) {
    return SellerPropertyStage.live;
  }

  if (hasPartner) {
    return SellerPropertyStage.partnerReview;
  }

  return SellerPropertyStage.submitted;
}

String stageLabel(SellerPropertyStage stage) {
  switch (stage) {
    case SellerPropertyStage.submitted:
      return 'Submitted';
    case SellerPropertyStage.partnerReview:
      return 'Partner Review';
    case SellerPropertyStage.verified:
      return 'Verified';
    case SellerPropertyStage.live:
      return 'Live';
  }
}

/// A lightweight view of one seller property, enough to drive the Home
/// screen's stat cards, progress tracker, and assigned-partner section.
class SellerPropertyBrief {
  final String id;
  final String title;
  final String? imageUrl;
  final String rawStatus;
  final SellerPropertyStage stage;
  final DateTime? updatedAt;
  final bool documentsPending;

  final String? partnerId;
  final String? partnerName;
  final String? partnerAvatarUrl;
  final String? partnerPhone;
  final String? partnerLocality;
  final bool partnerVerified;
  final bool? partnerOnline;

  // ---------------------------------------------------------------------
  // Listing details — used by "My Properties" cards & Seller Insights.
  // Field names aren't documented anywhere for this endpoint either, so
  // every value below is parsed defensively from the same key aliases
  // used across the rest of this codebase (see property_new_listing.dart /
  // property_filter_model.dart) and simply comes back null/0 if the
  // backend doesn't send it — screens must render gracefully either way.
  // ---------------------------------------------------------------------
  final num? price;
  final String? bedrooms;
  final String? bathrooms;
  final String? area; // formatted, e.g. "1,850 sq.ft"
  final String? category;
  final String? transactionType;
  final String? city;
  final String? locality;
  final String? verificationStatus;

  /// Best-effort engagement counters straight off the property document,
  /// if the backend includes them (e.g. `views`, `viewsCount`, `saves`,
  /// `savedCount`). Defaults to 0 — screens should treat 0 as "no data
  /// yet", not necessarily "zero views".
  final int views;
  final int saves;
  final Map<String, dynamic>? raw;

  String get mongoId {
    if (raw != null) {
      final candidates = [
        raw!['_id'],
        raw!['id'],
        raw!['propertyId'],
        raw!['property'] is Map ? raw!['property']['_id'] : null,
        raw!['property'] is Map ? raw!['property']['id'] : null,
      ];
      for (final c in candidates) {
        final s = c?.toString() ?? '';
        if (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(s)) return s;
      }
      for (final c in candidates) {
        final s = c?.toString() ?? '';
        if (s.isNotEmpty) return s;
      }
    }
    if (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(id)) return id;
    return id.isNotEmpty ? id : '';
  }

  String? get propertySellerId {
    if (raw == null) return null;
    final createdBy = raw!['createdBy'];
    final addedBy = raw!['addedBy'];
    final candidates = [
      if (createdBy is Map) createdBy['id'] ?? createdBy['userId'],
      if (addedBy is Map) addedBy['userId'] ?? addedBy['id'],
      raw!['sellerId'],
      if (raw!['seller'] is Map) raw!['seller']['_id'] ?? raw!['seller']['id'],
      if (raw!['seller'] is String) raw!['seller'],
    ];

    for (final c in candidates) {
      final s = (c?.toString() ?? '').trim();
      if (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(s)) return s;
    }
    for (final c in candidates) {
      final s = (c?.toString() ?? '').trim();
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  SellerPropertyBrief({
    required this.id,
    required this.title,
    this.imageUrl,
    required this.rawStatus,
    required this.stage,
    this.updatedAt,
    this.documentsPending = false,
    this.partnerId,
    this.partnerName,
    this.partnerAvatarUrl,
    this.partnerPhone,
    this.partnerLocality,
    this.partnerVerified = false,
    this.partnerOnline,
    this.price,
    this.bedrooms,
    this.bathrooms,
    this.area,
    this.category,
    this.transactionType,
    this.city,
    this.locality,
    this.verificationStatus,
    this.views = 0,
    this.saves = 0,
    this.raw,
  });

  SellerPropertyBrief copyWith({
    String? id,
    String? title,
    String? imageUrl,
    String? rawStatus,
    SellerPropertyStage? stage,
    DateTime? updatedAt,
    bool? documentsPending,
    String? partnerId,
    String? partnerName,
    String? partnerAvatarUrl,
    String? partnerPhone,
    String? partnerLocality,
    bool? partnerVerified,
    bool? partnerOnline,
    num? price,
    String? bedrooms,
    String? bathrooms,
    String? area,
    String? category,
    String? transactionType,
    String? city,
    String? locality,
    String? verificationStatus,
    int? views,
    int? saves,
  }) {
    return SellerPropertyBrief(
      id: id ?? this.id,
      title: title ?? this.title,
      imageUrl: imageUrl ?? this.imageUrl,
      rawStatus: rawStatus ?? this.rawStatus,
      stage: stage ?? this.stage,
      updatedAt: updatedAt ?? this.updatedAt,
      documentsPending: documentsPending ?? this.documentsPending,
      partnerId: partnerId ?? this.partnerId,
      partnerName: partnerName ?? this.partnerName,
      partnerAvatarUrl: partnerAvatarUrl ?? this.partnerAvatarUrl,
      partnerPhone: partnerPhone ?? this.partnerPhone,
      partnerLocality: partnerLocality ?? this.partnerLocality,
      partnerVerified: partnerVerified ?? this.partnerVerified,
      partnerOnline: partnerOnline ?? this.partnerOnline,
      price: price ?? this.price,
      bedrooms: bedrooms ?? this.bedrooms,
      bathrooms: bathrooms ?? this.bathrooms,
      area: area ?? this.area,
      category: category ?? this.category,
      transactionType: transactionType ?? this.transactionType,
      city: city ?? this.city,
      locality: locality ?? this.locality,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      views: views ?? this.views,
      saves: saves ?? this.saves,
    );
  }

  /// "3 BHK" style label, or null if bedrooms weren't returned.
  String? get bhkLabel {
    if (bedrooms == null || bedrooms!.trim().isEmpty) return null;
    final trimmed = bedrooms!.trim();
    return trimmed.toUpperCase().contains('BHK') ? trimmed : '$trimmed BHK';
  }

  /// "Model Town, Ambala" style address label built from whatever
  /// locality/city fields are present.
  String? get addressLabel {
    final parts = [locality, city].where((p) => p != null && p.trim().isNotEmpty).toList();
    if (parts.isEmpty) return null;
    return parts.join(', ');
  }

  bool get isVerifiedListing {
    final v = (verificationStatus ?? '').toLowerCase();
    return v.contains('verified') || v.contains('approved');
  }

  /// One line shown under the progress tracker.
  String get statusNote {
    switch (stage) {
      case SellerPropertyStage.submitted:
        return 'Your submission is queued for partner review.';
      case SellerPropertyStage.partnerReview:
        return '${partnerName ?? 'Your DigiNiwas Partner'} is reviewing your property details.';
      case SellerPropertyStage.verified:
        return 'Verified! Your listing is being prepared to go live.';
      case SellerPropertyStage.live:
        return 'Your property is live and visible to buyers.';
    }
  }

  factory SellerPropertyBrief.fromJson(Map<String, dynamic> json) {
    final partnerMap = _extractPartnerMap(json);
    final pId = _extractCleanPartnerId(json, partnerMap);
    final hasPartner = pId != null && pId.isNotEmpty;

    final explicitStatus = json['status'] ??
        json['propertyStatus'] ??
        json['applicationStatus'] ??
        json['reviewStatus'] ??
        json['verificationStatus'] ??
        json['stage'];

    final rawStatusLower = (explicitStatus ?? '').toString().toLowerCase().trim();
    final isPendingOrReview = rawStatusLower == 'submitted' ||
        rawStatusLower == 'pending' ||
        rawStatusLower.contains('review') ||
        rawStatusLower.contains('verification') ||
        rawStatusLower.contains('draft');

    final isLiveBool = !isPendingOrReview &&
        (json['isLive'] == true || json['isPublished'] == true || rawStatusLower == 'live');
    final isApprovedBool = !isPendingOrReview &&
        (json['isApproved'] == true || rawStatusLower == 'approved' || rawStatusLower == 'verified');

    final rawStatus = (explicitStatus != null && explicitStatus.toString().trim().isNotEmpty
            ? explicitStatus
            : (isLiveBool ? 'Live' : (isApprovedBool ? 'Verified' : (hasPartner ? 'Partner Review' : 'In Review'))))
        .toString();

    String? pickUrlFromDynamic(dynamic v) {
      if (v == null) return null;
      if (v is String) {
        final s = v.trim();
        if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
        return null;
      }
      if (v is Map) {
        for (final k in ['url', 'secure_url', 'imageUrl', 'path', 'src']) {
          final s = v[k]?.toString().trim() ?? '';
          if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
        }
      }
      return null;
    }

    String? imageUrl;
    final imgCandidates = <dynamic>[
      json['images'],
      if (json['media'] is Map) (json['media'] as Map)['images'],
      if (json['media'] is List) json['media'],
      json['photos'],
      json['imageUrls'],
    ];
    for (final list in imgCandidates) {
      if (list is List && list.isNotEmpty) {
        for (final item in list) {
          final picked = pickUrlFromDynamic(item);
          if (picked != null) {
            imageUrl = picked;
            break;
          }
        }
      }
      if (imageUrl != null) break;
    }
    imageUrl ??= pickUrlFromDynamic(json['image']) ??
        pickUrlFromDynamic(json['coverImage']) ??
        pickUrlFromDynamic(json['thumbnail']) ??
        pickUrlFromDynamic(json['cover']) ??
        pickUrlFromDynamic(json['photo']);

    dynamic area = json['superBuiltupArea'] ??
        json['carpetArea'] ??
        json['builtUpArea'] ??
        json['area'] ??
        json['propertySize'] ??
        json['sqft'];
    if ((area == null || area.toString().trim().isEmpty) && json['areaDetails'] is List && (json['areaDetails'] as List).isNotEmpty) {
      final firstArea = (json['areaDetails'] as List).first;
      if (firstArea is Map) area = firstArea['value'];
    }

    final loc = json['location'];
    String? city = json['city']?.toString();
    if (city == null || city.isEmpty) {
      if (loc is Map) city = loc['city']?.toString();
    }
    String? locality = (json['locality'] ?? json['address'])?.toString();
    if (locality == null || locality.isEmpty) {
      if (loc is Map) locality = (loc['locality'] ?? loc['address'])?.toString();
    }

    final specs = json['specifications'];
    String? bedrooms = (json['bedrooms'] ?? json['bhk'])?.toString();
    if (bedrooms == null || bedrooms.isEmpty) {
      if (specs is Map) bedrooms = (specs['bedrooms'] ?? specs['bhk'])?.toString();
    }
    String? bathrooms = json['bathrooms']?.toString();
    if (bathrooms == null || bathrooms.isEmpty) {
      if (specs is Map) bathrooms = specs['bathrooms']?.toString();
    }

    final price = _toNum(
      json['price'] ??
      json['rent'] ??
      json['pricing'] ??
      json['expectedPrice'] ??
      json['askingPrice'] ??
      json['monthlyRent'] ??
      json['rentAmount'] ??
      json['expectedRent'] ??
      json['amount'],
    );

    String? partnerName = (partnerMap?['name'] ??
            partnerMap?['fullName'] ??
            (partnerMap?['partnerId'] is Map ? (partnerMap!['partnerId'] as Map)['name'] : null) ??
            json['partnerName'] ??
            json['agentName'])
        ?.toString();
    if ((partnerName == null || partnerName.trim().isEmpty) && hasPartner) {
      partnerName = 'DigiNiwas Partner';
    }

    return SellerPropertyBrief(
      id: (json['_id'] ?? json['id'] ?? json['propertyId'] ?? '').toString(),
      title: (json['title'] ?? json['projectName'] ?? json['name'] ?? 'Untitled Property')
          .toString(),
      imageUrl: imageUrl,
      rawStatus: rawStatus,
      stage: _stageFromRaw(rawStatus, hasPartner: hasPartner, json: json),
      updatedAt: _parseDate(json['updatedAt'] ?? json['createdAt']),
      documentsPending: _computeDocumentsPending(json),
      partnerId: pId,
      partnerName: partnerName,
      partnerAvatarUrl: (partnerMap?['avatar'] ??
              partnerMap?['photo'] ??
              partnerMap?['profilePicture'] ??
              (partnerMap?['partnerId'] is Map ? (partnerMap!['partnerId'] as Map)['avatar'] : null) ??
              json['partnerAvatar'] ??
              json['partnerPhoto'])
          ?.toString(),
      partnerPhone: (partnerMap?['phone'] ??
              partnerMap?['mobile'] ??
              (partnerMap?['contact'] is Map ? (partnerMap!['contact'] as Map)['phone'] : null) ??
              (partnerMap?['partnerId'] is Map ? (partnerMap!['partnerId'] as Map)['phone'] : null) ??
              json['partnerPhone'] ??
              json['agentPhone'])
          ?.toString(),
      partnerLocality: _partnerLocality(partnerMap) ?? json['partnerLocality']?.toString(),
      partnerVerified: partnerMap?['isVerified'] == true || partnerMap?['status'] == 'verified' || json['partnerVerified'] == true,
      partnerOnline: partnerMap?['isOnline'] is bool ? partnerMap!['isOnline'] as bool : null,
      price: price,
      bedrooms: bedrooms,
      bathrooms: bathrooms,
      area: (area != null && area.toString().trim().isNotEmpty) ? '$area sq.ft' : null,
      category: (json['category'] ?? json['propertyType'])?.toString(),
      transactionType: json['transactionType']?.toString(),
      city: city,
      locality: locality,
      verificationStatus: (json['propertyVerificationStatus'] ?? json['verificationStatus'])?.toString(),
      views: _toInt(json['views'] ?? json['viewsCount'] ?? json['viewCount'] ?? json['totalViews']),
      saves: _toInt(json['saves'] ?? json['savesCount'] ?? json['savedCount'] ?? json['wishlistCount']),
      raw: json,
    );
  }

  static String? _extractCleanPartnerId(Map<String, dynamic> json, Map<String, dynamic>? partnerMap) {
    dynamic raw = json['partnerId'] ??
        json['assignedPartnerId'] ??
        json['assignedPartner'] ??
        json['partner'] ??
        json['agentId'] ??
        json['assignedAgent'] ??
        json['assignedTo'] ??
        json['allocatedPartner'] ??
        partnerMap?['partnerId'] ??
        partnerMap?['_id'] ??
        partnerMap?['id'] ??
        partnerMap?['partnerCode'];
    if (raw is Map) {
      raw = raw['_id'] ?? raw['id'] ?? raw['partnerId'] ?? raw['partnerCode'];
    }
    if (raw == null) return null;
    final str = raw.toString().trim();
    if (str.isEmpty || str.startsWith('{') || str.toLowerCase() == 'null') return null;
    return str;
  }

  static num? _toNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v > 0 ? v : null;
    if (v is Map) {
      final amt = v['amount'] ??
          v['price'] ??
          v['value'] ??
          v['total'] ??
          v['totalPrice'] ??
          v['expectedPrice'] ??
          v['askingPrice'];
      return _toNum(amt);
    }
    final s = v.toString().replaceAll(',', '').trim();
    if (s.isEmpty) return null;
    final direct = num.tryParse(s);
    if (direct != null) return direct > 0 ? direct : null;
    final match = RegExp(r'[0-9]+(?:\.[0-9]+)?').firstMatch(s);
    if (match == null) return null;
    final parsed = num.tryParse(match.group(0)!);
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  static int _toInt(dynamic v) {
    if (v == null) return 0;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  static Map<String, dynamic>? _extractPartnerMap(Map<String, dynamic> json) {
    Map<String, dynamic>? pObj;
    for (final key in [
      'partner',
      'assignedPartner',
      'partnerDetails',
      'partnerSnapshot',
      'agent',
      'assignedAgent',
      'assignedTo',
      'allocatedPartner',
      'assignedPartnerDetails',
    ]) {
      final v = json[key];
      if (v is Map) {
        pObj = Map<String, dynamic>.from(v);
        break;
      }
    }

    if (pObj != null) {
      // If partnerId inside assignedPartner is a populated object, unwrap and merge its fields
      final nested = pObj['partnerId'];
      if (nested is Map) {
        final nestedMap = Map<String, dynamic>.from(nested);
        for (final entry in nestedMap.entries) {
          if (!pObj.containsKey(entry.key) || pObj[entry.key] == null || pObj[entry.key] is Map) {
            pObj[entry.key] = entry.value;
          }
        }
        pObj['partnerId'] = (nestedMap['_id'] ?? nestedMap['id'] ?? nestedMap['partnerId'] ?? nestedMap['partnerCode'])?.toString();
      }
      return pObj;
    }

    // If partner is passed as a string ID
    for (final key in [
      'partner',
      'assignedPartner',
      'partnerId',
      'assignedPartnerId',
      'agentId',
      'assignedAgent',
      'assignedTo',
      'allocatedPartner',
    ]) {
      final val = json[key];
      if (val != null && val is! Map && val.toString().trim().isNotEmpty) {
        final pStr = val.toString().trim();
        if (!pStr.startsWith('{') && pStr.toLowerCase() != 'null') {
          return {'_id': pStr};
        }
      }
    }
    return null;
  }

  static String? _partnerLocality(Map<String, dynamic>? partnerMap) {
    if (partnerMap == null) return null;
    dynamic location = partnerMap['location'];
    if (location is! Map && partnerMap['partnerId'] is Map) {
      location = (partnerMap['partnerId'] as Map)['location'];
    }
    if (location is Map) {
      return (location['city'] ?? location['address'])?.toString();
    }
    return partnerMap['city']?.toString() ?? partnerMap['locality']?.toString();
  }

  static bool _computeDocumentsPending(Map<String, dynamic> json) {
    final docs = json['documents'];
    if (docs is List && docs.isEmpty) return true;
    final verification = (json['verificationStatus'] ?? json['kycStatus'])?.toString().toLowerCase();
    if (verification != null &&
        (verification.contains('pending') ||
            verification.contains('missing') ||
            verification.contains('required'))) {
      return true;
    }
    final pendingDocs = json['pendingDocuments'] ?? json['missingDocuments'];
    if (pendingDocs is List && pendingDocs.isNotEmpty) return true;
    return false;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

/// Kind of item in the "Recent Partner Updates" feed — decides which icon
/// is shown in the UI.
enum SellerUpdateKind { visit, lead, offer, property, generic }

class SellerUpdateItem {
  final SellerUpdateKind kind;
  final String title;
  final DateTime timestamp;

  SellerUpdateItem({
    required this.kind,
    required this.title,
    required this.timestamp,
  });
}

/// "Today" / "2 hours ago" / "Yesterday" / "12 Sep" style label, matching
/// the design's relative-time formatting.
String timeAgoLabel(DateTime time) {
  final now = DateTime.now();
  final diff = now.difference(time);

  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min${diff.inMinutes == 1 ? '' : 's'} ago';
  if (diff.inHours < 24 && now.day == time.day) {
    return '${diff.inHours} hour${diff.inHours == 1 ? '' : 's'} ago';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (time.year == yesterday.year && time.month == yesterday.month && time.day == yesterday.day) {
    return 'Yesterday';
  }
  if (diff.inDays < 7) return '${diff.inDays} day${diff.inDays == 1 ? '' : 's'} ago';

  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${time.day} ${months[time.month - 1]}';
}

/// "8 Aug, 11:00 AM" style label for an upcoming/appointment date-time,
/// used by the My Partner screen's "Next appointment" notice.
String formatVisitDateTime(DateTime time) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final hour24 = time.hour;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final ampm = hour24 >= 12 ? 'PM' : 'AM';
  return '${time.day} ${months[time.month - 1]}, $hour12:$minute $ampm';
}