import 'package:intl/intl.dart';

import '../widgets/app_image.dart';

/// One gallery image from `data.propertyDetails.media.images[]`.
class NotificationPropertyImage {
  final String url;
  final bool isCover;
  final String caption;

  const NotificationPropertyImage({
    required this.url,
    this.isCover = false,
    this.caption = '',
  });
}

/// One gallery video from `data.propertyDetails.media.videos[]`.
class NotificationPropertyVideo {
  final String url;
  final String title;

  const NotificationPropertyVideo({required this.url, this.title = ''});
}

/// One area row from `data.propertyDetails.areaDetails[]`.
class NotificationPropertyArea {
  final num? value;
  final String type;
  final String unit;

  const NotificationPropertyArea({this.value, this.type = '', this.unit = ''});

  String get label {
    if (value == null || value == 0) return '';
    final v = NotificationPropertyDetails.formatNumber(value!);
    final parts = <String>[
      if (type.isNotEmpty) type,
      '$v${unit.isNotEmpty ? ' $unit' : ''}',
    ];
    return parts.join(' • ');
  }
}

/// Parses and exposes the enriched property payload that the notification API
/// now returns inside each notification's `data` object.
///
/// Only present, meaningful values are exposed. Missing fields return empty
/// strings so the UI can hide them instead of showing null / NaN.
class NotificationPropertyDetails {
  final String propertyMongoId; // Mongo ID used in routes
  final String propertyCode; // Display code e.g. DWRS-6867610282
  final String title;
  final String listingType;
  final String buildingType;
  final String propertyType;
  final String locality;
  final String city;
  final String state;
  final num? priceAmount;
  final String priceUnit;
  final num? rentAmount;
  final String rentFrequency;
  final num? maintenanceAmount;
  final num? securityDepositAmount;
  final List<NotificationPropertyArea> areas;
  final List<NotificationPropertyImage> images;
  final List<NotificationPropertyVideo> videos;
  final String fallbackImage;
  final String status;
  final String bhk;
  final bool snapshotOnly;

  const NotificationPropertyDetails({
    required this.propertyMongoId,
    required this.propertyCode,
    required this.title,
    required this.listingType,
    required this.buildingType,
    required this.propertyType,
    required this.locality,
    required this.city,
    required this.state,
    required this.priceAmount,
    required this.priceUnit,
    required this.rentAmount,
    required this.rentFrequency,
    required this.maintenanceAmount,
    required this.securityDepositAmount,
    required this.areas,
    required this.images,
    required this.videos,
    required this.fallbackImage,
    required this.status,
    required this.bhk,
    required this.snapshotOnly,
  });

  /// Returns null when the notification has no property details to show.
  static NotificationPropertyDetails? fromNotification(Map raw) {
    final data = raw['data'] is Map ? Map<String, dynamic>.from(raw['data'] as Map) : null;
    final pdRaw = data?['propertyDetails'];
    final pd = pdRaw is Map ? Map<String, dynamic>.from(pdRaw) : null;
    if (pd == null || pd.isEmpty) return null;

    final location = pd['location'] is Map ? pd['location'] as Map : const {};
    final media = pd['media'] is Map ? pd['media'] as Map : const {};

    final mongoId = resolveNotificationPropertyMongoId(raw);
    final snapshotOnly = isNotificationSnapshotOnly(raw);

    // Deduplicate gallery images by exact URL (query strings preserved).
    final seen = <String>{};
    final images = <NotificationPropertyImage>[];
    final rawImages = media['images'];
    if (rawImages is List) {
      for (final e in rawImages) {
        String? rawUrl;
        bool isCover = false;
        String caption = '';
        if (e is Map) {
          rawUrl = _str(e['url']) ?? _str(e['imageUrl']);
          isCover = e['isCover'] == true || e['isCoverImage'] == true;
          caption = _str(e['caption']) ?? '';
        } else {
          rawUrl = _str(e);
        }
        final url = _validUrl(rawUrl);
        if (url == null || !seen.add(url)) continue;
        images.add(NotificationPropertyImage(url: url, isCover: isCover, caption: caption));
      }
    }

    final videos = <NotificationPropertyVideo>[];
    final seenVideos = <String>{};
    final rawVideos = media['videos'];
    if (rawVideos is List) {
      for (final e in rawVideos) {
        String? rawUrl;
        String title = '';
        if (e is Map) {
          rawUrl = _str(e['url']) ?? _str(e['videoUrl']);
          title = _str(e['title']) ?? '';
        } else {
          rawUrl = _str(e);
        }
        final url = _validUrl(rawUrl);
        if (url == null || !seenVideos.add(url)) continue;
        videos.add(NotificationPropertyVideo(url: url, title: title));
      }
    }

    final areas = <NotificationPropertyArea>[];
    final rawAreas = pd['areaDetails'];
    if (rawAreas is List) {
      for (final e in rawAreas) {
        if (e is! Map) continue;
        final area = NotificationPropertyArea(
          value: _num(e['value']),
          type: _str(e['type']) ?? '',
          unit: _str(e['unit']) ?? '',
        );
        if (area.label.isNotEmpty) areas.add(area);
      }
    }

    final price = pd['price'];
    num? priceAmount;
    String priceUnit = '';
    if (price is Map) {
      priceAmount = _num(price['amount'] ?? price['value']);
      priceUnit = _str(price['unit']) ?? '';
    } else {
      priceAmount = _num(price);
    }

    final rent = pd['rent'];
    num? rentAmount;
    String rentFrequency = '';
    if (rent is Map) {
      rentAmount = _num(rent['amount'] ?? rent['value']);
      rentFrequency = _str(rent['frequency']) ?? _str(rent['unit']) ?? '';
    } else {
      rentAmount = _num(rent);
    }

    final maintenance = pd['maintenance'];
    final deposit = pd['securityDeposit'];

    return NotificationPropertyDetails(
      propertyMongoId: mongoId,
      propertyCode: _str(pd['propertyId']) ?? '',
      title: _str(pd['title']) ?? '',
      listingType: _str(pd['listingType']) ?? '',
      buildingType: _str(pd['buildingType']) ?? '',
      propertyType: _str(pd['propertyType']) ?? '',
      locality: _str(location['locality']) ?? '',
      city: _str(location['city']) ?? '',
      state: _str(location['state']) ?? '',
      priceAmount: (priceAmount != null && priceAmount > 0) ? priceAmount : null,
      priceUnit: priceUnit,
      rentAmount: (rentAmount != null && rentAmount > 0) ? rentAmount : null,
      rentFrequency: rentFrequency,
      maintenanceAmount: maintenance is Map ? _positive(_num(maintenance['amount'])) : _positive(_num(maintenance)),
      securityDepositAmount: deposit is Map ? _positive(_num(deposit['amount'])) : _positive(_num(deposit)),
      areas: areas,
      images: images,
      videos: videos,
      fallbackImage: _validUrl(_str(data?['propertyImage'])) ??
          _validUrl(_str(pd['image'])) ??
          '',
      status: _str(pd['status']) ?? '',
      bhk: _str(pd['bhk']) ?? '',
      snapshotOnly: snapshotOnly,
    );
  }

  /// Cover thumbnail: `data.propertyImage`, then `propertyDetails.image`,
  /// then the cover-marked gallery image, then the first gallery image.
  String get coverImageUrl {
    if (fallbackImage.isNotEmpty) return fallbackImage;
    for (final img in images) {
      if (img.isCover) return img.url;
    }
    return images.isNotEmpty ? images.first.url : '';
  }

  String get locationLabel {
    final parts = <String>[
      if (locality.isNotEmpty) locality,
      if (city.isNotEmpty) city,
      if (state.isNotEmpty) state,
    ];
    return parts.join(', ');
  }

  String get areaLabel {
    if (areas.isEmpty) return '';
    return areas.first.label;
  }

  bool get hasRent => rentAmount != null;

  /// Price or rent label. Rent is never mixed with a sale price.
  String get priceLabel {
    if (hasRent) {
      final base = _formatInr(rentAmount!);
      return rentFrequency.isNotEmpty ? '$base / $rentFrequency' : base;
    }
    if (priceAmount != null) {
      final base = _formatInr(priceAmount!);
      return priceUnit.isNotEmpty ? '$base • $priceUnit' : base;
    }
    return '';
  }

  String get maintenanceLabel =>
      maintenanceAmount != null ? 'Maintenance ${_formatInr(maintenanceAmount!)}' : '';

  String get depositLabel =>
      securityDepositAmount != null ? 'Deposit ${_formatInr(securityDepositAmount!)}' : '';

  bool get hasGallery => images.isNotEmpty || videos.isNotEmpty;

  static String _formatInr(num amount) {
    String trimDec(double val) =>
        val.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    if (amount >= 10000000) {
      return '₹${trimDec(amount / 10000000)} Cr';
    }
    if (amount >= 100000) {
      return '₹${trimDec(amount / 100000)} L';
    }
    if (amount >= 1000) {
      return '₹${trimDec(amount / 1000)} K';
    }
    final fmt = amount == amount.roundToDouble()
        ? NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0)
        : NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
    return fmt.format(amount);
  }

  static String formatNumber(num value) {
    final fmt = value == value.roundToDouble()
        ? NumberFormat('#,##0', 'en_IN')
        : NumberFormat('#,##0.##', 'en_IN');
    return fmt.format(value);
  }

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null' || s.toLowerCase() == 'undefined') return null;
    return s;
  }

  static num? _num(dynamic v) {
    if (v == null) return null;
    if (v is num) return v;
    return num.tryParse(v.toString().trim());
  }

  static num? _positive(num? v) => (v != null && v > 0) ? v : null;

  static String? _validUrl(String? raw) {
    final sanitized = ImageCase.sanitizeUrl(raw);
    if (sanitized == null || sanitized.isEmpty) return null;
    final lower = sanitized.toLowerCase();
    if (!lower.startsWith('http://') && !lower.startsWith('https://')) return null;
    return sanitized;
  }
}

/// Mongo ObjectId format: exactly 24 hex characters.
final RegExp _mongoObjectIdPattern = RegExp(r'^[a-fA-F0-9]{24}$');

bool isMongoObjectId(String value) => _mongoObjectIdPattern.hasMatch(value);

/// True only for a raw FCM data map (has `notificationId`, no REST `_id` and
/// no nested REST `data` item).
bool _isFcmDataMap(Map raw) {
  final notificationId = raw['notificationId']?.toString().trim() ?? '';
  if (notificationId.isEmpty) return false;
  if (raw['_id'] != null) return false;
  if (raw['data'] is Map) return false;
  return true;
}

/// Resolves the property Mongo ID from notification data (or notification data
/// nested under `data`). Never returns the display code.
///
/// Explicit fields (`data.propertyMongoId`, `propertyDetails._id`,
/// `propertyDetails.propertyMongoId`) are trusted. The FCM-only `propertyId`
/// field is accepted only when it comes from an FCM data map, is a valid Mongo
/// ObjectId, and is not the same as a non-property event's `entityId`. This
/// prevents a visit, lead or promotion ID from opening property details.
String resolveNotificationPropertyMongoId(Map raw) {
  final data = raw['data'] is Map ? raw['data'] as Map : const {};
  final pd = data['propertyDetails'] is Map ? data['propertyDetails'] as Map : const {};
  final explicit = [
    data['propertyMongoId'],
    pd['_id'],
    pd['propertyMongoId'],
  ];
  for (final c in explicit) {
    final s = c?.toString().trim() ?? '';
    if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
  }

  if (_isFcmDataMap(raw)) {
    final linked = data['propertyId']?.toString().trim() ?? '';
    final entityId = raw['entityId']?.toString().trim() ?? '';
    final entityType = raw['entityType']?.toString().trim().toLowerCase() ?? '';
    final isPropertyEntity = entityType == 'property' || entityType == 'newproperty';
    final sameAsNonPropertyEvent =
        !isPropertyEntity && entityId.isNotEmpty && linked == entityId;
    if (isMongoObjectId(linked) && !sameAsNonPropertyEvent) {
      return linked;
    }
  }
  return '';
}

bool isNotificationSnapshotOnly(Map raw) {
  final data = raw['data'] is Map ? raw['data'] as Map : const {};
  final pd = data['propertyDetails'] is Map ? data['propertyDetails'] as Map : const {};
  return data['snapshotOnly'] == true || pd['snapshotOnly'] == true || raw['snapshotOnly'] == true;
}
