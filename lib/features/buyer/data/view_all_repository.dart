import '../../../core/network/api_service.dart';
import 'home_repository.dart';

/// Which "View All" section was tapped on the buyer home screen. Each value
/// maps to exactly one dedicated backend endpoint (see [ViewAllRepository])
/// — tapping "View All" on one section only ever calls that section's own
/// API, never mixes in another section's data.
enum ViewAllSection { boosted, newListings, popularAreas, recommended }

/// Single place that owns every "View All" API call. The View All screen
/// just says *which* section was opened (via [ViewAllSection]) and this
/// class does the right GET request + response normalization — the screen
/// doesn't need to know which endpoint or model class is behind each
/// section.
///
/// Endpoints used:
/// - [ViewAllSection.boosted]      -> GET /v1/properties/boosted
/// - [ViewAllSection.newListings]  -> GET /v1/properties/new-listings
/// - [ViewAllSection.popularAreas] -> GET /v1/locations/popular
/// - [ViewAllSection.recommended]  -> Live properties / recommendations
class ViewAllRepository {
  ViewAllRepository({HomeRepository? repository}) : _repository = repository ?? HomeRepository(ApiService.instance);

  final HomeRepository _repository;
  Map<String, Map<String, dynamic>>? _livePropertiesCache;

  Future<Map<String, Map<String, dynamic>>> _getLiveMap() async {
    if (_livePropertiesCache != null) return _livePropertiesCache!;
    try {
      final list = await _repository.getLiveProperties();
      final map = <String, Map<String, dynamic>>{};
      for (final p in list) {
        final id = p['_id']?.toString() ?? p['id']?.toString();
        final pId = p['propertyId']?.toString();
        if (id != null && id.isNotEmpty) map[id] = p;
        if (pId != null && pId.isNotEmpty) map[pId] = p;
      }
      _livePropertiesCache = map;
      return map;
    } catch (_) {
      return {};
    }
  }

  /// Single entry point the View All screen calls — routes to the right
  /// API for [section] and returns an already-normalized list.
  Future<List<Map<String, dynamic>>> fetchProperties(ViewAllSection section) {
    switch (section) {
      case ViewAllSection.boosted:
        return _fetchBoosted();
      case ViewAllSection.newListings:
        return _fetchNewListings();
      case ViewAllSection.popularAreas:
        return _fetchPopularAreas();
      case ViewAllSection.recommended:
        return _fetchRecommended();
    }
  }

  /// GET /v1/properties/boosted
  Future<List<Map<String, dynamic>>> _fetchBoosted() async {
    final result = await _repository.getBoostedPropertiesList();
    return _mapPropertyLikeList(result.properties ?? []);
  }

  /// GET /v1/properties/new-listings
  Future<List<Map<String, dynamic>>> _fetchNewListings() async {
    final result = await _repository.getNewListingsList();
    return _mapPropertyLikeList(result.properties ?? []);
  }

  /// Recommended properties
  Future<List<Map<String, dynamic>>> _fetchRecommended() async {
    final live = await _repository.getLiveProperties();
    if (live.isNotEmpty) {
      return _mapPropertyLikeList(live);
    }
    final result = await _repository.getNewListingsList();
    return _mapPropertyLikeList(result.properties ?? []);
  }

  /// GET /v1/locations/popular
  Future<List<Map<String, dynamic>>> _fetchPopularAreas() async {
    final result = await _repository.getPopularLocations();
    final areas = result.areas ?? [];
    return areas.map<Map<String, dynamic>>((a) {
      return {
        'locality': a.locality,
        'image': a.sampleImage,
        'propertyCount': a.propertyCount,
        'city': a.city ?? '',
        'properties': (a.properties ?? []).map<Map<String, dynamic>>((p) => {
          '_id': p.mongoId ?? p.id,
          'propertyId': p.propertyId ?? p.id,
          'title': p.title,
          'price': p.price,
          'locality': a.locality,
          'city': a.city,
          'images': p.image != null ? [{'url': p.image}] : [],
        }).toList(),
      };
    }).toList();
  }

  /// Normalizes any property-like list into plain maps and enriches images
  /// and details from live property data so images are never empty.
  Future<List<Map<String, dynamic>>> _mapPropertyLikeList(List items) async {
    final liveMap = await _getLiveMap();
    return items.map<Map<String, dynamic>>((p) {
      final pId = (p is Map) ? (p['propertyId'] ?? p['_id'])?.toString() : p.propertyId ?? p.id;
      final mId = (p is Map) ? (p['_id'] ?? p['id'])?.toString() : p.id;
      final liveMatch = liveMap[pId] ?? liveMap[mId];

      final imgs = <String>[];
      final rawImages = (p is Map) ? (p['images'] ?? p['media']) : p.images;
      if (rawImages is List) {
        for (var img in rawImages) {
          final u = (img is Map) ? img['url'] : (img.url ?? img.toString());
          if (u != null && u.toString().isNotEmpty) imgs.add(u.toString());
        }
      }

      if (imgs.isEmpty && liveMatch != null) {
        final liveMedia = liveMatch['media'];
        if (liveMedia is Map && liveMedia['images'] is List) {
          for (var img in liveMedia['images']) {
            final u = (img is Map) ? img['url'] : img.toString();
            if (u != null && u.isNotEmpty) imgs.add(u.toString());
          }
        }
        if (imgs.isEmpty && liveMatch['images'] is List) {
          for (var img in liveMatch['images']) {
            final u = (img is Map) ? img['url'] : img.toString();
            if (u != null && u.isNotEmpty) imgs.add(u.toString());
          }
        }
      }

      final dynamic rawPrice = (p is Map)
          ? (p['price'] ?? liveMatch?['pricing']?['expectedPrice'] ?? liveMatch?['price'] ?? 0)
          : ((p.price != null && p.price != 0) ? p.price : (liveMatch?['pricing']?['expectedPrice'] ?? liveMatch?['price'] ?? 0));

      final locality = (p is Map)
          ? (p['locality'] ?? liveMatch?['location']?['locality'] ?? liveMatch?['locality'] ?? '')
          : ((p.locality != null && p.locality.toString().isNotEmpty) ? p.locality : (liveMatch?['location']?['locality'] ?? liveMatch?['locality'] ?? ''));

      final city = (p is Map)
          ? (p['city'] ?? liveMatch?['location']?['city'] ?? liveMatch?['city'] ?? '')
          : ((p.city != null && p.city.toString().isNotEmpty) ? p.city : (liveMatch?['location']?['city'] ?? liveMatch?['city'] ?? ''));

      final jsonMap = (p is Map)
          ? Map<String, dynamic>.from(p)
          : Map<String, dynamic>.from(p.toJson());

      if (liveMatch != null) {
        liveMatch.forEach((k, v) {
          jsonMap.putIfAbsent(k, () => v);
        });
      }
      if (imgs.isNotEmpty) {
        jsonMap['images'] = imgs.map((u) => {'url': u}).toList();
        jsonMap['media'] = {'images': imgs.map((u) => {'url': u}).toList()};
      }

      final title = (p is Map)
          ? (p['title'] ?? liveMatch?['title'] ?? 'Property')
          : (p.title ?? liveMatch?['title'] ?? 'Property');

      final bedrooms = (p is Map) ? p['bedrooms'] : p.bedrooms;
      final furnishing = (p is Map) ? p['furnishing'] : p.furnishing;

      return {
        'id': mId ?? pId,
        'propertyId': pId ?? mId,
        'title': title,
        'locality': locality,
        'city': city,
        'bedrooms': bedrooms ?? liveMatch?['bedrooms'],
        'furnishing': furnishing ?? liveMatch?['furnishing'],
        'price': rawPrice,
        'images': imgs,
        'json': jsonMap,
      };
    }).toList();
  }
}
