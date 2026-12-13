import 'dart:math' as math;
import 'package:diginiwas/features/buyer/presentation/select_city_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_adaptive_back_button.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/app_pill_search_bar.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../controllers/buyer_home_controller.dart';
import '../models/property_filter_model.dart';
import '../models/property_model.dart';
import 'explore_properties_screen.dart';

// ================================================================
// DESIGN TOKENS
// ================================================================
const Color _green = Color(0xFF0A5C4A);
const Color _ink = Color(0xFF0B1B2E);
const Color _muted = Color(0xFF5E7076);
const Color _softGreen = Color(0xFFE8F5F1);
const Color _border = Color(0xFFE8ECEF);
const Color _chipGrey = Color(0xFFF1F5F9);

List<BoxShadow> get _cardShadow => [
  BoxShadow(
    color: const Color(0xFF0B1B2E).withValues(alpha: 0.06),
    blurRadius: 18,
    offset: const Offset(0, 6),
  ),
];

TextStyle _t(double size, FontWeight w, Color c, {double? h, double? ls}) =>
    TextStyle(
      fontSize: size.sp,
      fontWeight: w,
      color: c,
      height: h,
      letterSpacing: ls,
    );

num _parsePriceNum(dynamic val) {
  if (val is num) return val;
  if (val == null) return 0;
  if (val is Map) {
    final amt = val['amount'] ?? val['price'] ?? val['value'];
    if (amt is num) return amt;
  }
  return num.tryParse(val.toString().replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
}

/// Robust image extractor that handles all backend schemas and sanitizes URLs
String? _extractImageUrl(dynamic item) {
  if (item == null) return null;
  if (item is PropertyModel) {
    return item.images.isNotEmpty ? item.images.first : null;
  }

  // 1. Try PropertyModel factory
  try {
    final model = PropertyModel.fromDynamic(item);
    if (model.images.isNotEmpty) return model.images.first;
  } catch (_) {}

  if (item is! Map) return null;

  // 2. Direct string keys
  for (final key in [
    'image',
    'imageUrl',
    'coverImage',
    'thumbnail',
    'photo',
    'cover',
    'mainImage',
    'featuredImage'
  ]) {
    final val = item[key];
    if (val is String && val.trim().isNotEmpty && val.trim().toLowerCase() != 'null') {
      return ImageCase.sanitizeUrl(val.trim());
    }
  }

  // 3. Image lists
  dynamic list = item['images'] ?? item['photos'] ?? item['gallery'];
  if (list is! List && item['media'] is Map) {
    list = item['media']['images'] ?? item['media']['photos'];
  }
  if (list is List && list.isNotEmpty) {
    final first = list.first;
    if (first is String && first.trim().isNotEmpty && first.trim().toLowerCase() != 'null') {
      return ImageCase.sanitizeUrl(first.trim());
    }
    if (first is Map) {
      for (final key in ['secure_url', 'url', 'imageUrl', 'image', 'path', 'src']) {
        final val = first[key];
        if (val is String && val.trim().isNotEmpty && val.trim().toLowerCase() != 'null') {
          return ImageCase.sanitizeUrl(val.trim());
        }
      }
    }
  }
  return null;
}

/// Normalizes any raw property object into a rich, complete Map containing ALL attributes.
Map<String, dynamic> _normalizePropertyMap(dynamic raw) {
  if (raw == null) return {};

  Map<String, dynamic> map = {};
  if (raw is PfPropertyData) {
    map = raw.toJson();
  } else if (raw is Map<String, dynamic>) {
    map = Map<String, dynamic>.from(raw);
  } else if (raw is Map) {
    map = Map<String, dynamic>.from(raw);
  } else if (raw is PropertyModel) {
    map = raw.toJson();
  }

  final model = PropertyModel.fromDynamic(map);

  final pId = model.id.isNotEmpty
      ? model.id
      : (map['_id'] ?? map['propertyId'] ?? map['id'] ?? map['propertyCode'] ?? '').toString();
  final pCode = model.propertyCode.isNotEmpty ? model.propertyCode : (map['propertyCode'] ?? '').toString();

  map['_id'] = pId;
  map['id'] = pId;
  map['propertyId'] = pId;
  map['propertyCode'] = pCode;
  map['title'] = model.title.isNotEmpty ? model.title : (map['title'] ?? map['name'] ?? 'Property').toString();
  map['name'] = map['title'];
  map['locality'] = model.locality.isNotEmpty ? model.locality : (map['locality'] ?? '').toString();
  map['city'] = model.city.isNotEmpty ? model.city : (map['city'] ?? '').toString();
  map['address'] = model.address.isNotEmpty ? model.address : (map['address'] ?? '').toString();
  map['price'] = model.rawPrice ?? model.priceAmount ?? map['price'];
  map['priceLabel'] = model.formattedPrice.isNotEmpty ? model.formattedPrice : formatPrice(map['price']);
  map['pricePerSqft'] = model.pricePerSqft.isNotEmpty ? model.pricePerSqft : (map['pricePerSqft']?.toString() ?? '');
  map['bedrooms'] = model.bedrooms != null && model.bedrooms.toString().isNotEmpty
      ? model.bedrooms.toString()
      : (map['bedrooms']?.toString() ?? '');
  map['bathrooms'] = model.bathrooms != null && model.bathrooms.toString().isNotEmpty
      ? model.bathrooms.toString()
      : (map['bathrooms']?.toString() ?? '');
  map['balconies'] = model.balconies != null && model.balconies.toString().isNotEmpty
      ? model.balconies.toString()
      : (map['balconies']?.toString() ?? '');
  map['furnishing'] = model.furnishing.isNotEmpty ? model.furnishing : (map['furnishing']?.toString() ?? 'Semi-Furnished');

  final areaVal = model.superBuiltUpArea?.toString() ??
      model.carpetArea?.toString() ??
      map['superBuiltupArea']?.toString() ??
      map['carpetArea']?.toString() ??
      map['area']?.toString() ??
      '';
  map['area'] = areaVal.isNotEmpty ? (areaVal.contains('sqft') ? areaVal : '$areaVal sqft') : 'Contact for Area';
  map['superBuiltupArea'] = map['area'];
  map['carpetArea'] = model.carpetArea ?? map['carpetArea'];
  map['floorNo'] = model.floorNo ?? map['floorNo'];
  map['totalFloors'] = model.totalFloors ?? map['totalFloors'];
  map['facing'] = model.facing.isNotEmpty ? model.facing : (map['facing']?.toString() ?? 'North-East');
  map['parking'] = model.parking.isNotEmpty ? model.parking : (map['parking']?.toString() ?? 'Available');
  map['category'] = model.category.isNotEmpty ? model.category : (map['category'] ?? map['propertyType'] ?? 'Residential').toString();
  map['transactionType'] = model.transactionType.isNotEmpty ? model.transactionType : (map['transactionType'] ?? 'Buy').toString();
  map['description'] = model.description.isNotEmpty ? model.description : (map['description']?.toString() ?? '');
  map['amenities'] = model.amenities.isNotEmpty ? model.amenities : (map['amenities'] is List ? List<String>.from(map['amenities']) : <String>[]);
  map['isVerified'] = model.isVerified || (map['isVerified'] == true) || (map['propertyVerificationStatus']?.toString().toLowerCase() == 'verified');
  map['verificationStatus'] = map['isVerified'] == true ? 'verified' : (map['propertyVerificationStatus']?.toString() ?? '');

  map['latitude'] = model.latitude ?? map['latitude'] ?? (map['location'] is Map ? map['location']['latitude'] : null);
  map['longitude'] = model.longitude ?? map['longitude'] ?? (map['location'] is Map ? map['location']['longitude'] : null);
  if (map['distanceKm'] == null && (map['distance'] is num)) {
    map['distanceKm'] = map['distance'];
  }

  if (model.images.isNotEmpty) {
    map['images'] = model.images.map((url) => {'url': url, 'secure_url': url}).toList();
    map['image'] = model.images.first;
    map['imageUrl'] = model.images.first;
  } else {
    final fallbackImg = _extractImageUrl(map);
    if (fallbackImg != null) {
      map['images'] = [{'url': fallbackImg, 'secure_url': fallbackImg}];
      map['image'] = fallbackImg;
      map['imageUrl'] = fallbackImg;
    }
  }

  return map;
}

/// Calculate geographic distance in kilometers using the Haversine formula
double _calculateDistanceKm(double lat1, double lon1, double lat2, double lon2) {
  const p = 0.017453292519943295; // Math.PI / 180
  final a = 0.5 -
      math.cos((lat2 - lat1) * p) / 2 +
      math.cos(lat1 * p) * math.cos(lat2 * p) * (1 - math.cos((lon2 - lon1) * p)) / 2;
  return 12742 * math.asin(math.sqrt(math.max(0.0, math.min(1.0, a))));
}

/// Extract or compute distance in km between user location and property
double? _extractDistance(Map<String, dynamic> map, double? userLat, double? userLng) {
  if (map['distanceKm'] is num) {
    return (map['distanceKm'] as num).toDouble();
  }
  if (userLat != null && userLng != null) {
    final latRaw = map['latitude'];
    final lngRaw = map['longitude'];
    final lat = (latRaw is num) ? latRaw.toDouble() : double.tryParse(latRaw?.toString() ?? '');
    final lng = (lngRaw is num) ? lngRaw.toDouble() : double.tryParse(lngRaw?.toString() ?? '');
    if (lat != null && lng != null && lat != 0 && lng != 0) {
      return _calculateDistanceKm(userLat, userLng, lat, lng);
    }
  }
  return null;
}

// ================================================================
// EXPLORE PROPERTY SCREEN
// ================================================================
class ExproleName extends StatelessWidget {
  const ExproleName({super.key});

  @override
  Widget build(BuildContext context) => const ExplorePropertiesScreen();
}

typedef ExploreMapScreen = ExproleName;

class _LegacyExprolePlaceholder extends StatefulWidget {
  const _LegacyExprolePlaceholder();

  @override
  State<_LegacyExprolePlaceholder> createState() => _ExproleNameState();
}

class _ExproleNameState extends State<_LegacyExprolePlaceholder> {
  final BuyerHomeController controller = Get.find<BuyerHomeController>();
  final TextEditingController searchController = TextEditingController();

  // Sorting
  String _selectedSort = 'Default';

  // Working Filters State
  String? _selectedTransactionType; // 'Buy' | 'Rent' | null (All)
  String? _selectedCategory; // 'Residential' | 'Commercial' | 'Plot' | null (All)
  String? _selectedCity;
  final Set<String> _selectedBhk = {}; // '1 BHK', '2 BHK', etc.
  num? _minPrice;
  num? _maxPrice;
  String? _selectedFurnishing; // 'Furnished' | 'Semi-Furnished' | 'Unfurnished'
  bool _onlyVerified = false;

  final Map<String, dynamic> _selectedForCompare = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (controller.userCurrentLocation.value.isEmpty ||
          controller.userCurrentLocation.value == 'Fetching location...') {
        controller.fetchUserLocation();
      }
      if (controller.homeFeed.value == null && !controller.isLoading.value) {
        controller.loadHomeFeed();
      }
      if (controller.filteredResultsList.isEmpty && !controller.filterLoading.value) {
        controller.applyPropertyFilters();
      }
    });
  }

  String? get _detectedCity {
    final loc = controller.userCurrentLocation.value.trim();
    if (loc.isEmpty || loc == 'India' || loc.toLowerCase().contains('fetching')) {
      return null;
    }
    return loc.split(',').first.trim();
  }

  String? get _detectedState {
    final loc = controller.userCurrentLocation.value.trim();
    final parts = loc.split(',');
    if (parts.length > 1) {
      return parts[1].trim();
    }
    return null;
  }

  int _proximityRank(Map<String, dynamic> prop) {
    final userCity = _detectedCity?.toLowerCase();
    final userState = _detectedState?.toLowerCase();
    final propCity = (prop['city'] ?? '').toString().toLowerCase();
    final propLocality = (prop['locality'] ?? '').toString().toLowerCase();
    final propAddress = (prop['address'] ?? '').toString().toLowerCase();

    // 1. Exact city / locality match
    if (userCity != null && userCity.isNotEmpty) {
      if (propCity == userCity || propCity.contains(userCity) || propLocality.contains(userCity)) {
        return 0;
      }
      if (propAddress.contains(userCity)) {
        return 1;
      }
    }

    // 2. Same State match
    if (userState != null && userState.isNotEmpty) {
      if (propCity.contains(userState) || propAddress.contains(userState)) {
        return 2;
      }
    }

    return 3;
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  int get _activeFilterCount {
    int count = 0;
    if (_selectedTransactionType != null && _selectedTransactionType != 'All') count++;
    if (_selectedCategory != null && _selectedCategory != 'All') count++;
    if (_selectedCity != null && _selectedCity!.isNotEmpty) count++;
    if (_selectedBhk.isNotEmpty) count++;
    if (_minPrice != null || _maxPrice != null) count++;
    if (_selectedFurnishing != null && _selectedFurnishing!.isNotEmpty) count++;
    if (_onlyVerified) count++;
    return count;
  }

  void _clearAllFilters() {
    setState(() {
      _selectedTransactionType = null;
      _selectedCategory = null;
      _selectedCity = null;
      _selectedBhk.clear();
      _minPrice = null;
      _maxPrice = null;
      _selectedFurnishing = null;
      _onlyVerified = false;
      _selectedSort = 'Default';
      searchController.clear();
    });
    controller.clearPropertyFilters();
    controller.searchProperties('');
  }

  void _triggerFilterFetch() {
    if (_activeFilterCount > 0) {
      controller.applyPropertyFilters(
        transactionType: _selectedTransactionType,
        category: _selectedCategory,
        city: _selectedCity,
        minPrice: _minPrice,
        maxPrice: _maxPrice,
        propertyVerificationStatus: _onlyVerified ? 'verified' : null,
      );
    }
  }

  void _onQuickFilterSelected(String filter) {
    setState(() {
      switch (filter) {
        case 'All':
          _clearAllFilters();
          break;
        case 'Near Me':
          _selectedCity = null;
          _selectedSort = 'Default';
          break;
        case 'Buy':
          _selectedTransactionType = (_selectedTransactionType == 'Buy') ? null : 'Buy';
          break;
        case 'Rent':
          _selectedTransactionType = (_selectedTransactionType == 'Rent') ? null : 'Rent';
          break;
        case 'Residential':
          _selectedCategory = (_selectedCategory == 'Residential') ? null : 'Residential';
          break;
        case 'Commercial':
          _selectedCategory = (_selectedCategory == 'Commercial') ? null : 'Commercial';
          break;
        case 'Plot':
          _selectedCategory = (_selectedCategory == 'Plot') ? null : 'Plot';
          break;
        case '1 BHK':
          if (_selectedBhk.contains('1 BHK')) {
            _selectedBhk.remove('1 BHK');
          } else {
            _selectedBhk.add('1 BHK');
          }
          break;
        case '2 BHK':
          if (_selectedBhk.contains('2 BHK')) {
            _selectedBhk.remove('2 BHK');
          } else {
            _selectedBhk.add('2 BHK');
          }
          break;
        case '3 BHK':
          if (_selectedBhk.contains('3 BHK')) {
            _selectedBhk.remove('3 BHK');
          } else {
            _selectedBhk.add('3 BHK');
          }
          break;
        case 'Verified':
          _onlyVerified = !_onlyVerified;
          break;
      }
    });
    _triggerFilterFetch();
  }

  List<dynamic> _filterProperties(List<dynamic> source) {
    final query = searchController.text.trim().toLowerCase();

    return source.where((raw) {
      final Map<String, dynamic> prop = _normalizePropertyMap(raw);

      // 1. Search Query
      if (query.isNotEmpty) {
        final title = (prop['title'] ?? prop['name'] ?? prop['propertyName'] ?? '').toString().toLowerCase();
        final locality = (prop['locality'] ?? prop['subLocality'] ?? '').toString().toLowerCase();
        final propCity = (prop['city'] ?? '').toString().toLowerCase();
        final address = (prop['address'] ?? prop['fullAddress'] ?? '').toString().toLowerCase();
        final propCategory = (prop['category'] ?? prop['propertyType'] ?? '').toString().toLowerCase();
        final code = (prop['propertyCode'] ?? prop['propertyId'] ?? '').toString().toLowerCase();
        final match = title.contains(query) ||
            locality.contains(query) ||
            propCity.contains(query) ||
            address.contains(query) ||
            propCategory.contains(query) ||
            code.contains(query);
        if (!match) return false;
      }

      // 2. Transaction Type (Buy / Rent)
      if (_selectedTransactionType != null && _selectedTransactionType != 'All') {
        final tx = (prop['transactionType'] ?? '').toString().toLowerCase();
        final title = (prop['title'] ?? '').toString().toLowerCase();
        final priceNum = _parsePriceNum(prop['price']);

        if (_selectedTransactionType!.toLowerCase() == 'rent') {
          final isRent = tx.contains('rent') || title.contains('rent') || (priceNum > 0 && priceNum <= 150000);
          if (!isRent && tx.isNotEmpty) return false;
        } else if (_selectedTransactionType!.toLowerCase() == 'buy') {
          final isBuy = tx.contains('buy') || tx.contains('sale') || title.contains('sale') || (priceNum > 150000);
          if (!isBuy && tx.isNotEmpty) return false;
        }
      }

      // 3. Category (Residential / Commercial / Plot)
      if (_selectedCategory != null && _selectedCategory != 'All') {
        final cat = (prop['category'] ?? prop['propertyType'] ?? '').toString().toLowerCase();
        final target = _selectedCategory!.toLowerCase();
        if (!cat.contains(target) && cat.isNotEmpty) return false;
      }

      // 4. City / Location
      if (_selectedCity != null && _selectedCity!.trim().isNotEmpty) {
        final propCity = (prop['city'] ?? '').toString().toLowerCase();
        final propLocality = (prop['locality'] ?? '').toString().toLowerCase();
        final propAddress = (prop['address'] ?? '').toString().toLowerCase();
        final target = _selectedCity!.trim().toLowerCase();
        if (!propCity.contains(target) && !propLocality.contains(target) && !propAddress.contains(target)) return false;
      }

      // 5. BHK / Bedrooms
      if (_selectedBhk.isNotEmpty) {
        final bedStr = (prop['bedrooms'] ?? '').toString().toLowerCase();
        final bedNum = int.tryParse(RegExp(r'\d+').firstMatch(bedStr)?.group(0) ?? '') ?? 0;
        bool matchesBhk = false;
        for (final bhk in _selectedBhk) {
          if (bhk.contains('1') && bedNum == 1) matchesBhk = true;
          if (bhk.contains('2') && bedNum == 2) matchesBhk = true;
          if (bhk.contains('3') && bedNum == 3) matchesBhk = true;
          if (bhk.contains('4') && bedNum >= 4) matchesBhk = true;
        }
        if (!matchesBhk) return false;
      }

      // 6. Budget (Min / Max Price)
      final price = _parsePriceNum(prop['price']);
      if (_minPrice != null && price > 0 && price < _minPrice!) return false;
      if (_maxPrice != null && price > 0 && price > _maxPrice!) return false;

      // 7. Furnishing
      if (_selectedFurnishing != null && _selectedFurnishing!.isNotEmpty && _selectedFurnishing != 'Any') {
        final propFurn = (prop['furnishing'] ?? '').toString().toLowerCase();
        if (!propFurn.contains(_selectedFurnishing!.toLowerCase())) return false;
      }

      // 8. Verified Only
      if (_onlyVerified) {
        final isVer = prop['isVerified'] == true ||
            (prop['verificationStatus'] ?? '').toString().toLowerCase() == 'verified' ||
            (prop['propertyVerificationStatus'] ?? '').toString().toLowerCase() == 'verified';
        if (!isVer) return false;
      }

      return true;
    }).toList();
  }

  List<dynamic> _applySorting(List<dynamic> list) {
    if (list.isEmpty) return list;
    final sortedList = List<dynamic>.from(list);

    num getPrice(dynamic item) {
      if (item is PfPropertyData) return item.price ?? 0;
      if (item is Map) return _parsePriceNum(item['price']);
      return 0;
    }

    int getBedrooms(dynamic item) {
      if (item is PfPropertyData) {
        return int.tryParse(RegExp(r'\d+').firstMatch(item.bedrooms ?? '')?.group(0) ?? '') ?? 0;
      } else if (item is Map) {
        final b = item['bedrooms'];
        if (b is num) return b.toInt();
        return int.tryParse(RegExp(r'\d+').firstMatch(b?.toString() ?? '')?.group(0) ?? '') ?? 0;
      }
      return 0;
    }

    String getTitle(dynamic item) {
      if (item is PfPropertyData) return item.title ?? '';
      if (item is Map) return item['title']?.toString() ?? item['name']?.toString() ?? '';
      return '';
    }

    switch (_selectedSort) {
      case 'Price: Low to High':
        sortedList.sort((a, b) => getPrice(a).compareTo(getPrice(b)));
        break;
      case 'Price: High to Low':
        sortedList.sort((a, b) => getPrice(b).compareTo(getPrice(a)));
        break;
      case 'Bedrooms: Most First':
        sortedList.sort((a, b) => getBedrooms(b).compareTo(getBedrooms(a)));
        break;
      case 'Name: A to Z':
        sortedList.sort((a, b) => getTitle(a).toLowerCase().compareTo(getTitle(b).toLowerCase()));
        break;
      case 'Default':
      default:
        // By default, prioritize properties near user's current location / city
        final userLat = controller.userCoordinates.value?.latitude;
        final userLng = controller.userCoordinates.value?.longitude;

        sortedList.sort((a, b) {
          final Map<String, dynamic> mapA = _normalizePropertyMap(a);
          final Map<String, dynamic> mapB = _normalizePropertyMap(b);

          final distA = _extractDistance(mapA, userLat, userLng);
          final distB = _extractDistance(mapB, userLat, userLng);

          if (distA != null && distB != null) {
            final cmp = distA.compareTo(distB);
            if (cmp != 0) return cmp;
          } else if (distA != null && distB == null) {
            return -1;
          } else if (distA == null && distB != null) {
            return 1;
          }

          final rankA = _proximityRank(mapA);
          final rankB = _proximityRank(mapB);
          if (rankA != rankB) {
            return rankA.compareTo(rankB);
          }
          return 0;
        });
        break;
    }
    return sortedList;
  }

  void _showSortBottomSheet(BuildContext context) {
    final options = [
      {'title': 'Default / Recommended', 'value': 'Default', 'icon': Icons.star_outline_rounded},
      {'title': 'Price: Low to High', 'value': 'Price: Low to High', 'icon': Icons.arrow_upward_rounded},
      {'title': 'Price: High to Low', 'value': 'Price: High to Low', 'icon': Icons.arrow_downward_rounded},
      {'title': 'Bedrooms: Most First', 'value': 'Bedrooms: Most First', 'icon': Icons.bed_outlined},
      {'title': 'Name: A to Z', 'value': 'Name: A to Z', 'icon': Icons.sort_by_alpha_rounded},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Sort Properties', style: _t(16, FontWeight.w800, _ink)),
                  if (_selectedSort != 'Default')
                    GestureDetector(
                      onTap: () {
                        setState(() => _selectedSort = 'Default');
                        Navigator.pop(ctx);
                      },
                      child: Text('Reset', style: _t(13, FontWeight.w700, _green)),
                    ),
                ],
              ),
              SizedBox(height: 12.h),
              ...options.map((opt) {
                final isSelected = _selectedSort == opt['value'];
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  leading: Container(
                    padding: EdgeInsets.all(8.r),
                    decoration: BoxDecoration(
                      color: isSelected ? _softGreen : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Icon(opt['icon'] as IconData, size: 18.sp, color: isSelected ? _green : _muted),
                  ),
                  title: Text(
                    opt['title'] as String,
                    style: _t(13.5, isSelected ? FontWeight.w700 : FontWeight.w500, isSelected ? _green : _ink),
                  ),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded, color: _green, size: 20.sp)
                      : null,
                  onTap: () {
                    setState(() => _selectedSort = opt['value'] as String);
                    Navigator.pop(ctx);
                  },
                );
              }),
              SizedBox(height: 14.h),
            ],
          ),
        );
      },
    );
  }

  void _openFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FilterBottomSheet(
        initialTransactionType: _selectedTransactionType,
        initialCategory: _selectedCategory,
        initialCity: _selectedCity,
        detectedCity: _detectedCity,
        initialBhk: _selectedBhk,
        initialMinPrice: _minPrice,
        initialMaxPrice: _maxPrice,
        initialFurnishing: _selectedFurnishing,
        initialOnlyVerified: _onlyVerified,
        onApply: (data) {
          setState(() {
            _selectedTransactionType = data['transactionType'];
            _selectedCategory = data['category'];
            _selectedCity = data['city'];
            _selectedBhk.clear();
            if (data['bhk'] is Set<String>) {
              _selectedBhk.addAll(data['bhk']);
            }
            _minPrice = data['minPrice'];
            _maxPrice = data['maxPrice'];
            _selectedFurnishing = data['furnishing'];
            _onlyVerified = data['onlyVerified'] == true;
          });
          _triggerFilterFetch();
        },
        onReset: () {
          _clearAllFilters();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFCFB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 54.w,
        leading: Padding(
          padding: EdgeInsets.only(left: 14.w),
          child: AppAdaptiveBackButton(
            size: 38,
            iconSize: 18,
            color: _ink,
            onPressed: () {
              if (controller.bottomNavIndex.value == 1) {
                controller.changeBottomNavIndex(0);
              } else {
                Get.back();
              }
            },
          ),
        ),
        title: Text('Explore Properties', style: _t(17, FontWeight.w800, _ink)),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: () async {
                if (searchController.text.trim().isNotEmpty) {
                  await controller.searchProperties(searchController.text);
                } else if (_activeFilterCount > 0) {
                  _triggerFilterFetch();
                } else {
                  await controller.loadHomeFeed();
                  await controller.applyPropertyFilters();
                }
              },
              color: _green,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: _HeaderSection(
                      searchController: searchController,
                      controller: controller,
                      currentSort: _selectedSort,
                      activeFilterCount: _activeFilterCount,
                      selectedCity: _selectedCity,
                      detectedCity: _detectedCity,
                      selectedTransactionType: _selectedTransactionType,
                      selectedCategory: _selectedCategory,
                      selectedBhk: _selectedBhk,
                      minPrice: _minPrice,
                      maxPrice: _maxPrice,
                      onlyVerified: _onlyVerified,
                      onSortTap: () => _showSortBottomSheet(context),
                      onFilterTap: () => _openFilterBottomSheet(context),
                      onCityTap: () async {
                        final selected = await Get.to<String>(() => SelectCityScreen(selectedCity: _selectedCity));
                        if (selected != null) {
                          setState(() {
                            _selectedCity = selected.trim().isEmpty ? null : selected.trim();
                          });
                          _triggerFilterFetch();
                        }
                      },
                      onQuickFilterSelected: _onQuickFilterSelected,
                      onRemoveFilter: (filterKey) {
                        setState(() {
                          switch (filterKey) {
                            case 'tx':
                              _selectedTransactionType = null;
                              break;
                            case 'cat':
                              _selectedCategory = null;
                              break;
                            case 'city':
                              _selectedCity = null;
                              break;
                            case 'bhk':
                              _selectedBhk.clear();
                              break;
                            case 'price':
                              _minPrice = null;
                              _maxPrice = null;
                              break;
                            case 'furnishing':
                              _selectedFurnishing = null;
                              break;
                            case 'verified':
                              _onlyVerified = false;
                              break;
                          }
                        });
                        _triggerFilterFetch();
                      },
                      onClearAll: _clearAllFilters,
                      onChanged: (keyword) {
                        setState(() {});
                        controller.searchProperties(keyword);
                      },
                      onClearSearch: () {
                        searchController.clear();
                        controller.searchProperties('');
                        setState(() {});
                      },
                    ),
                  ),

                  // Dynamic Results List Handler
                  Obx(() {
                    final isInitialLoading = controller.isLoading.value &&
                        controller.homeFeed.value == null &&
                        controller.filteredResultsList.isEmpty;

                    final isFilterLoading = controller.filterLoading.value &&
                        controller.filteredResultsList.isEmpty;

                    if (isInitialLoading || isFilterLoading) {
                      return const SliverToBoxAdapter(
                        child: PropertyListShimmer(itemCount: 4),
                      );
                    }

                    // Source selection
                    List<dynamic> rawSource = [];
                    if (searchController.text.trim().isNotEmpty && controller.searchResultsList.isNotEmpty) {
                      rawSource = controller.searchResultsList;
                    } else if (controller.filteredResultsList.isNotEmpty) {
                      rawSource = controller.filteredResultsList;
                    } else {
                      rawSource = controller.getAllKnownProperties();
                    }

                    // Apply active filters
                    final filteredResults = _filterProperties(rawSource);
                    final results = _applySorting(filteredResults);

                    if (results.isEmpty) {
                      return SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 30.h),
                            child: AppEmptyState(
                              type: searchController.text.isNotEmpty ? EmptyStateType.search : EmptyStateType.property,
                              title: searchController.text.isNotEmpty
                                  ? 'No Results For "${searchController.text.trim()}"'
                                  : 'No Properties Found',
                              message: 'Try clearing some filters or searching a different city or locality.',
                              actionLabel: 'Reset All Filters',
                              onAction: _clearAllFilters,
                            ),
                          ),
                        ),
                      );
                    }

                    return SliverList(
                      delegate: SliverChildBuilderDelegate(
                            (context, index) {
                          final rawProperty = results[index];
                          final Map<String, dynamic> property = _normalizePropertyMap(rawProperty);

                          final propId = (property['_id'] ??
                              property['propertyId'] ??
                              property['propertyCode'] ??
                              property['id'] ??
                              'prop_$index').toString();

                          final bool isItemCompared = _selectedForCompare.containsKey(propId);

                          return StaggeredItemEntrance(
                            index: index,
                            child: _PropertyCard(
                              property: property,
                              isCompared: isItemCompared,
                              controller: controller,
                              onCompareChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _selectedForCompare[propId] = property;
                                  } else {
                                    _selectedForCompare.remove(propId);
                                  }
                                });
                              },
                            ),
                          );
                        },
                        childCount: results.length,
                      ),
                    );
                  }),

                  const SliverToBoxAdapter(child: SizedBox(height: 90)),
                ],
              ),
            ),

            if (_selectedForCompare.isNotEmpty)
              Positioned(
                left: 16.w,
                right: 16.w,
                bottom: 16.h,
                child: _CompareFloatingBar(
                  count: _selectedForCompare.length,
                  onTapCompare: () {
                    Get.to(() => ComparePropertiesScreen(
                      comparedProperties: _selectedForCompare.values.toList(),
                    ));
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ================================================================
// CLEAN PROPERTY FILTER BOTTOM SHEET (ONLY WORKING FILTERS)
// ================================================================
class _FilterBottomSheet extends StatefulWidget {
  final String? initialTransactionType;
  final String? initialCategory;
  final String? initialCity;
  final String? detectedCity;
  final Set<String> initialBhk;
  final num? initialMinPrice;
  final num? initialMaxPrice;
  final String? initialFurnishing;
  final bool initialOnlyVerified;
  final ValueChanged<Map<String, dynamic>> onApply;
  final VoidCallback onReset;

  const _FilterBottomSheet({
    this.initialTransactionType,
    this.initialCategory,
    this.initialCity,
    this.detectedCity,
    required this.initialBhk,
    this.initialMinPrice,
    this.initialMaxPrice,
    this.initialFurnishing,
    required this.initialOnlyVerified,
    required this.onApply,
    required this.onReset,
  });

  @override
  State<_FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<_FilterBottomSheet> {
  late String? transactionType;
  late String? category;
  late TextEditingController cityController;
  final Set<String> selectedBhk = {};
  late TextEditingController minPriceController;
  late TextEditingController maxPriceController;
  String? selectedFurnishing;
  late bool onlyVerified;

  @override
  void initState() {
    super.initState();
    transactionType = widget.initialTransactionType;
    category = widget.initialCategory;
    cityController = TextEditingController(text: widget.initialCity ?? '');
    selectedBhk.addAll(widget.initialBhk);
    minPriceController = TextEditingController(
      text: widget.initialMinPrice != null ? widget.initialMinPrice.toString() : '',
    );
    maxPriceController = TextEditingController(
      text: widget.initialMaxPrice != null ? widget.initialMaxPrice.toString() : '',
    );
    selectedFurnishing = widget.initialFurnishing;
    onlyVerified = widget.initialOnlyVerified;
  }

  @override
  void dispose() {
    cityController.dispose();
    minPriceController.dispose();
    maxPriceController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      transactionType = null;
      category = null;
      cityController.clear();
      selectedBhk.clear();
      minPriceController.clear();
      maxPriceController.clear();
      selectedFurnishing = null;
      onlyVerified = false;
    });
    widget.onReset();
    Navigator.pop(context);
  }

  void _applyQuickBudget(num min, num? max) {
    setState(() {
      minPriceController.text = min.toString();
      maxPriceController.text = max != null ? max.toString() : '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: true,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.82,
        padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
        ),
        child: Column(
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 42.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            SizedBox(height: 14.h),

            // Top Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.tune_rounded, color: _green, size: 20.sp),
                    SizedBox(width: 8.w),
                    Text('Filter Properties', style: _t(18, FontWeight.w800, _ink)),
                  ],
                ),
                TextButton(
                  onPressed: _clearFilters,
                  child: Text('Reset All', style: _t(13, FontWeight.w700, Colors.red.shade700)),
                ),
              ],
            ),
            const Divider(height: 1, color: _border),

            // Scrollable Filters
            Expanded(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.symmetric(vertical: 14.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. TRANSACTION TYPE (Buy / Rent)
                    _sectionHeading('I want to'),
                    SizedBox(height: 8.h),
                    Row(
                      children: ['Buy', 'Rent'].map((tx) {
                        final selected = transactionType == tx;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: tx == 'Buy' ? 10.w : 0),
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  transactionType = selected ? null : tx;
                                });
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: EdgeInsets.symmetric(vertical: 11.h),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected ? _green : Colors.white,
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(
                                    color: selected ? _green : const Color(0xFFCBD5E1),
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  tx,
                                  style: _t(13, FontWeight.w700, selected ? Colors.white : _ink),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    SizedBox(height: 18.h),

                    // 2. CATEGORY (Residential / Commercial / Plot)
                    _sectionHeading('Property Category'),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: ['Residential', 'Commercial', 'Plot'].map((cat) {
                        final selected = category == cat;
                        return _chip(
                          cat,
                          selected,
                              () {
                            setState(() {
                              category = selected ? null : cat;
                            });
                          },
                        );
                      }).toList(),
                    ),

                    SizedBox(height: 18.h),

                    // 3. CITY / LOCATION
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _sectionHeading('City / Locality'),
                        if (widget.detectedCity != null && widget.detectedCity!.isNotEmpty)
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                cityController.text = widget.detectedCity!;
                              });
                            },
                            child: Row(
                              children: [
                                Icon(Icons.my_location_rounded, size: 13.sp, color: _green),
                                SizedBox(width: 4.w),
                                Text(
                                  'Use Current (${widget.detectedCity})',
                                  style: _t(11.5, FontWeight.w700, _green),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    TextField(
                      controller: cityController,
                      style: _t(13, FontWeight.w600, _ink),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF1F5F5),
                        hintText: widget.detectedCity != null
                            ? 'Default: Near ${widget.detectedCity}'
                            : 'e.g. Gurugram, Delhi, Mumbai...',
                        hintStyle: _t(12.5, FontWeight.w400, _muted),
                        prefixIcon: Icon(Icons.location_on_outlined, color: _green, size: 20.sp),
                        suffixIcon: cityController.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear_rounded, size: 16.sp, color: _muted),
                                onPressed: () => setState(() => cityController.clear()),
                              )
                            : null,
                        contentPadding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 12.w),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),

                    // 4. BEDROOMS (BHK) - Show for Residential or All
                    if (category == null || category == 'Residential') ...[
                      SizedBox(height: 18.h),
                      _sectionHeading('Bedrooms (BHK)'),
                      SizedBox(height: 8.h),
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: ['1 BHK', '2 BHK', '3 BHK', '4+ BHK'].map((bhk) {
                          final selected = selectedBhk.contains(bhk);
                          return _chip(
                            bhk,
                            selected,
                                () {
                              setState(() {
                                if (selected) {
                                  selectedBhk.remove(bhk);
                                } else {
                                  selectedBhk.add(bhk);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],

                    SizedBox(height: 18.h),

                    // 5. BUDGET / PRICE RANGE
                    _sectionHeading(transactionType == 'Rent' ? 'Monthly Rent Range' : 'Budget Range'),
                    SizedBox(height: 8.h),

                    // Quick Budget Chips
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: transactionType == 'Rent'
                          ? [
                        _budgetChip('< ₹15k', 0, 15000),
                        _budgetChip('₹15k - ₹30k', 15000, 30000),
                        _budgetChip('₹30k - ₹50k', 30000, 50000),
                        _budgetChip('> ₹50k', 50000, null),
                      ]
                          : [
                        _budgetChip('< ₹50L', 0, 5000000),
                        _budgetChip('₹50L - ₹1Cr', 5000000, 10000000),
                        _budgetChip('₹1Cr - ₹2Cr', 10000000, 20000000),
                        _budgetChip('> ₹2Cr', 20000000, null),
                      ],
                    ),

                    SizedBox(height: 10.h),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: minPriceController,
                            keyboardType: TextInputType.number,
                            style: _t(13, FontWeight.w600, _ink),
                            decoration: InputDecoration(
                              prefixText: '₹ ',
                              prefixStyle: _t(13, FontWeight.w700, _green),
                              hintText: 'Min Price',
                              hintStyle: _t(12, FontWeight.w400, _muted),
                              filled: true,
                              fillColor: const Color(0xFFF1F5F5),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10.r),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Text('to', style: _t(12, FontWeight.w600, _muted)),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: TextField(
                            controller: maxPriceController,
                            keyboardType: TextInputType.number,
                            style: _t(13, FontWeight.w600, _ink),
                            decoration: InputDecoration(
                              prefixText: '₹ ',
                              prefixStyle: _t(13, FontWeight.w700, _green),
                              hintText: 'Max Price',
                              hintStyle: _t(12, FontWeight.w400, _muted),
                              filled: true,
                              fillColor: const Color(0xFFF1F5F5),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10.r),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 18.h),

                    // 6. FURNISHING
                    _sectionHeading('Furnishing Status'),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: ['Furnished', 'Semi-Furnished', 'Unfurnished'].map((f) {
                        final selected = selectedFurnishing == f;
                        return _chip(
                          f,
                          selected,
                              () {
                            setState(() {
                              selectedFurnishing = selected ? null : f;
                            });
                          },
                        );
                      }).toList(),
                    ),

                    SizedBox(height: 18.h),

                    // 7. VERIFIED PROPERTIES TOGGLE
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                      decoration: BoxDecoration(
                        color: _softGreen,
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_user_rounded, color: _green, size: 22.sp),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('DigiNiwas Verified Only', style: _t(13, FontWeight.w700, _ink)),
                                Text('100% physically inspected properties', style: _t(11, FontWeight.w400, _muted)),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: onlyVerified,
                            activeTrackColor: _green,
                            onChanged: (v) => setState(() => onlyVerified = v),
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: 20.h),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Apply Button
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12.h),
                child: SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      final min = num.tryParse(minPriceController.text.trim());
                      final max = num.tryParse(maxPriceController.text.trim());

                      widget.onApply({
                        'transactionType': transactionType,
                        'category': category,
                        'city': cityController.text.trim().isEmpty ? null : cityController.text.trim(),
                        'bhk': selectedBhk,
                        'minPrice': min,
                        'maxPrice': max,
                        'furnishing': selectedFurnishing,
                        'onlyVerified': onlyVerified,
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                    ),
                    child: Text('Apply Filters', style: _t(14, FontWeight.w800, Colors.white)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeading(String title) {
    return Text(title, style: _t(13, FontWeight.w800, _ink));
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: selected ? _green : _chipGrey,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: selected ? _green : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: _t(12, selected ? FontWeight.w700 : FontWeight.w500, selected ? Colors.white : _ink),
        ),
      ),
    );
  }

  Widget _budgetChip(String label, num min, num? max) {
    final curMin = num.tryParse(minPriceController.text.trim());
    final curMax = num.tryParse(maxPriceController.text.trim());
    final isSelected = (curMin == min && curMax == max);

    return GestureDetector(
      onTap: () => _applyQuickBudget(min, max),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isSelected ? _softGreen : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8.r),
          border: Border.all(color: isSelected ? _green : Colors.transparent),
        ),
        child: Text(
          label,
          style: _t(11, isSelected ? FontWeight.w700 : FontWeight.w500, isSelected ? _green : _ink),
        ),
      ),
    );
  }
}

// ================================================================
// HEADER SECTION (SEARCH, ACTION BUTTONS, QUICK CHIPS, ACTIVE TAGS)
// ================================================================
class _SearchSuggestion {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final String value;
  final String type; // 'query' | 'city' | 'locality'

  const _SearchSuggestion({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.type,
  });
}

class _HeaderSection extends StatefulWidget {
  final TextEditingController searchController;
  final BuyerHomeController controller;
  final String currentSort;
  final int activeFilterCount;
  final String? selectedCity;
  final String? detectedCity;
  final String? selectedTransactionType;
  final String? selectedCategory;
  final Set<String> selectedBhk;
  final num? minPrice;
  final num? maxPrice;
  final bool onlyVerified;
  final VoidCallback onSortTap;
  final VoidCallback onFilterTap;
  final VoidCallback onCityTap;
  final ValueChanged<String> onQuickFilterSelected;
  final ValueChanged<String> onRemoveFilter;
  final VoidCallback onClearAll;
  final ValueChanged<String> onChanged;
  final VoidCallback onClearSearch;

  const _HeaderSection({
    required this.searchController,
    required this.controller,
    required this.currentSort,
    required this.activeFilterCount,
    required this.selectedCity,
    this.detectedCity,
    required this.selectedTransactionType,
    required this.selectedCategory,
    required this.selectedBhk,
    required this.minPrice,
    required this.maxPrice,
    required this.onlyVerified,
    required this.onSortTap,
    required this.onFilterTap,
    required this.onCityTap,
    required this.onQuickFilterSelected,
    required this.onRemoveFilter,
    required this.onClearAll,
    required this.onChanged,
    required this.onClearSearch,
  });

  @override
  State<_HeaderSection> createState() => _HeaderSectionState();
}

class _HeaderSectionState extends State<_HeaderSection> {
  final FocusNode _focusNode = FocusNode();
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() {
        _showSuggestions = _focusNode.hasFocus && widget.searchController.text.trim().isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  List<_SearchSuggestion> _computeSuggestions(String query) {
    if (query.trim().isEmpty) return [];
    final q = query.toLowerCase().trim();
    final List<_SearchSuggestion> list = [];

    list.add(_SearchSuggestion(
      title: 'Search "$query"',
      subtitle: 'in all properties',
      icon: Icons.search_rounded,
      iconColor: _green,
      value: query,
      type: 'query',
    ));

    final matchingCities = SelectCityScreen.popularCities
        .followedBy(SelectCityScreen.allCities)
        .toSet()
        .where((c) => c.toLowerCase().contains(q))
        .take(3);
    for (final city in matchingCities) {
      list.add(_SearchSuggestion(
        title: city,
        subtitle: 'City',
        icon: Icons.location_city_rounded,
        iconColor: const Color(0xFFEF4444),
        value: city,
        type: 'city',
      ));
    }

    final allProps = widget.controller.getAllKnownProperties();
    final seenLocalities = <String>{};
    for (final prop in allProps) {
      final locality = prop['locality']?.toString() ?? '';
      final city = prop['city']?.toString() ?? '';
      if (locality.isNotEmpty &&
          locality.toLowerCase().contains(q) &&
          !seenLocalities.contains(locality.toLowerCase())) {
        seenLocalities.add(locality.toLowerCase());
        list.add(_SearchSuggestion(
          title: locality,
          subtitle: city.isNotEmpty ? 'Locality in $city' : 'Locality',
          icon: Icons.place_outlined,
          iconColor: const Color(0xFF3B82F6),
          value: locality,
          type: 'locality',
        ));
        if (list.length >= 6) break;
      }
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 6.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search Pill
          AppPillSearchBar(
            controller: widget.searchController,
            focusNode: _focusNode,
            autofocus: false,
            hintText: 'Search locality, property, city...',
            onChanged: (val) {
              setState(() {
                _showSuggestions = val.trim().isNotEmpty;
              });
              widget.onChanged(val);
            },
            onClear: () {
              setState(() {
                _showSuggestions = false;
              });
              _focusNode.unfocus();
              widget.onClearSearch();
            },
          ),

          // Search Suggestions Dropdown
          if (_showSuggestions && widget.searchController.text.trim().isNotEmpty) ...[
            Builder(
              builder: (context) {
                final suggestions = _computeSuggestions(widget.searchController.text);
                if (suggestions.isEmpty) return const SizedBox.shrink();
                return Container(
                  margin: EdgeInsets.only(top: 8.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: suggestions.asMap().entries.map((entry) {
                      final index = entry.key;
                      final s = entry.value;
                      return Column(
                        children: [
                          InkWell(
                            onTap: () {
                              widget.searchController.text = s.value;
                              setState(() {
                                _showSuggestions = false;
                              });
                              _focusNode.unfocus();
                              if (s.type == 'city') {
                                widget.controller.applyPropertyFilters(city: s.value);
                              } else {
                                widget.controller.searchProperties(s.value);
                              }
                            },
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                              child: Row(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(7.r),
                                    decoration: BoxDecoration(
                                      color: s.iconColor.withValues(alpha: 0.1),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(s.icon, size: 16.sp, color: s.iconColor),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(s.title, style: _t(13, FontWeight.w600, _ink)),
                                        if (s.subtitle != null)
                                          Text(s.subtitle!, style: _t(11, FontWeight.w400, _muted)),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.north_west_rounded, size: 14.sp, color: _muted),
                                ],
                              ),
                            ),
                          ),
                          if (index < suggestions.length - 1)
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        ],
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ],

          SizedBox(height: 12.h),

          // Primary Filter Buttons Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: Row(
              children: [
                // Filter Button with Badge
                _buildFilterButton(
                  icon: Icons.tune_rounded,
                  label: widget.activeFilterCount > 0 ? 'Filters (${widget.activeFilterCount})' : 'Filters',
                  isSelected: widget.activeFilterCount > 0,
                  onTap: widget.onFilterTap,
                ),
                SizedBox(width: 8.w),

                // Sort Button
                _buildFilterButton(
                  icon: Icons.sort_rounded,
                  label: widget.currentSort == 'Default' ? 'Sort' : widget.currentSort,
                  isSelected: widget.currentSort != 'Default',
                  onTap: widget.onSortTap,
                ),
                SizedBox(width: 8.w),

                // City Button
                _buildFilterButton(
                  icon: widget.selectedCity != null && widget.selectedCity!.isNotEmpty
                      ? Icons.location_on_rounded
                      : Icons.near_me_rounded,
                  label: widget.selectedCity != null && widget.selectedCity!.isNotEmpty
                      ? widget.selectedCity!
                      : (widget.detectedCity != null && widget.detectedCity!.isNotEmpty
                          ? 'Near ${widget.detectedCity}'
                          : 'Near You'),
                  isSelected: widget.selectedCity != null && widget.selectedCity!.isNotEmpty,
                  onTap: widget.onCityTap,
                ),
                SizedBox(width: 8.w),

                // Map View Shortcut
                _buildFilterButton(
                  icon: Icons.map_outlined,
                  label: 'Map View',
                  isPrimary: true,
                  onTap: () => Get.toNamed(AppRoutes.exploreMap),
                ),
              ],
            ),
          ),

          SizedBox(height: 10.h),

          // Quick Filter Chips Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: Row(
              children: [
                _buildQuickChip('All', Icons.grid_view_rounded, isSelected: widget.activeFilterCount == 0 && widget.selectedCity == null),
                SizedBox(width: 6.w),
                if (widget.detectedCity != null && widget.detectedCity!.isNotEmpty) ...[
                  _buildQuickChip(
                    'Near Me',
                    Icons.my_location_rounded,
                    isSelected: widget.selectedCity == null,
                  ),
                  SizedBox(width: 6.w),
                ],
                _buildQuickChip('Buy', Icons.shopping_bag_outlined, isSelected: widget.selectedTransactionType == 'Buy'),
                SizedBox(width: 6.w),
                _buildQuickChip('Rent', Icons.key_outlined, isSelected: widget.selectedTransactionType == 'Rent'),
                SizedBox(width: 6.w),
                _buildQuickChip('Residential', Icons.apartment_rounded, isSelected: widget.selectedCategory == 'Residential'),
                SizedBox(width: 6.w),
                _buildQuickChip('Commercial', Icons.storefront_outlined, isSelected: widget.selectedCategory == 'Commercial'),
                SizedBox(width: 6.w),
                _buildQuickChip('Plot', Icons.landscape_outlined, isSelected: widget.selectedCategory == 'Plot'),
                SizedBox(width: 6.w),
                _buildQuickChip('1 BHK', Icons.bed_outlined, isSelected: widget.selectedBhk.contains('1 BHK')),
                SizedBox(width: 6.w),
                _buildQuickChip('2 BHK', Icons.bed_outlined, isSelected: widget.selectedBhk.contains('2 BHK')),
                SizedBox(width: 6.w),
                _buildQuickChip('3 BHK', Icons.bed_outlined, isSelected: widget.selectedBhk.contains('3 BHK')),
                SizedBox(width: 6.w),
                _buildQuickChip('Verified', Icons.verified_user_outlined, isSelected: widget.onlyVerified),
              ],
            ),
          ),

          // Active Removable Filter Pills
          if (widget.activeFilterCount > 0) ...[
            SizedBox(height: 10.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: Row(
                children: [
                  if (widget.selectedTransactionType != null)
                    _buildActiveTag(widget.selectedTransactionType!, () => widget.onRemoveFilter('tx')),
                  if (widget.selectedCategory != null)
                    _buildActiveTag(widget.selectedCategory!, () => widget.onRemoveFilter('cat')),
                  if (widget.selectedCity != null && widget.selectedCity!.isNotEmpty)
                    _buildActiveTag(widget.selectedCity!, () => widget.onRemoveFilter('city')),
                  if (widget.selectedBhk.isNotEmpty)
                    _buildActiveTag(widget.selectedBhk.join(', '), () => widget.onRemoveFilter('bhk')),
                  if (widget.minPrice != null || widget.maxPrice != null)
                    _buildActiveTag(
                      '₹${formatPrice(widget.minPrice ?? 0)} - ₹${widget.maxPrice != null ? formatPrice(widget.maxPrice!) : 'Max'}',
                          () => widget.onRemoveFilter('price'),
                    ),
                  if (widget.onlyVerified)
                    _buildActiveTag('Verified Only', () => widget.onRemoveFilter('verified')),

                  GestureDetector(
                    onTap: widget.onClearAll,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      child: Text(
                        'Clear all',
                        style: _t(11.5, FontWeight.w700, Colors.red.shade700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveTag(String text, VoidCallback onRemove) {
    return Container(
      margin: EdgeInsets.only(right: 6.w),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: _softGreen,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: _green.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, style: _t(11, FontWeight.w700, _green)),
          SizedBox(width: 4.w),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close_rounded, size: 14.sp, color: _green),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(String label, IconData icon, {required bool isSelected}) {
    return GestureDetector(
      onTap: () => widget.onQuickFilterSelected(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isSelected ? _green : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: isSelected ? _green : const Color(0xFFE2E8F0),
            width: 1.1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.sp,
              color: isSelected ? Colors.white : _muted,
            ),
            SizedBox(width: 4.w),
            Text(
              label,
              style: _t(11.5, isSelected ? FontWeight.w700 : FontWeight.w500, isSelected ? Colors.white : _ink),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isSelected = false,
    bool isPrimary = false,
  }) {
    Color bgColor;
    Color textColor;
    Border border;

    if (isPrimary) {
      bgColor = _ink;
      textColor = Colors.white;
      border = Border.all(color: Colors.transparent);
    } else if (isSelected) {
      bgColor = _softGreen;
      textColor = _green;
      border = Border.all(color: _green, width: 1.2);
    } else {
      bgColor = Colors.white;
      textColor = _ink;
      border = Border.all(color: const Color(0xFFE2E8F0), width: 1.1);
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.5.h),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(18.r),
          border: border,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14.sp, color: textColor),
            SizedBox(width: 5.w),
            Text(label, style: _t(12, FontWeight.w700, textColor)),
          ],
        ),
      ),
    );
  }
}

// ================================================================
// PROPERTY CARD (CLEAN, COMPLETE DETAILS & ROBUST IMAGES)
// ================================================================
class _PropertyCard extends StatelessWidget {
  final Map<String, dynamic> property;
  final bool? isCompared;
  final BuyerHomeController controller;
  final ValueChanged<bool?> onCompareChanged;

  const _PropertyCard({
    required this.property,
    this.isCompared,
    required this.controller,
    required this.onCompareChanged,
  });

  @override
  Widget build(BuildContext context) {
    final title = (property['title'] ?? property['name'] ?? 'Property').toString();
    final locality = (property['locality'] ?? '').toString();
    final city = (property['city'] ?? '').toString();
    final rawPrice = property['price'];
    final formattedPriceStr = (property['priceLabel'] != null && property['priceLabel'].toString().isNotEmpty)
        ? property['priceLabel'].toString()
        : formatPrice(rawPrice);

    final bedroomsRaw = (property['bedrooms'] ?? '').toString().trim();
    final bedrooms = bedroomsRaw.isNotEmpty ? (bedroomsRaw.contains('BHK') ? bedroomsRaw : '$bedroomsRaw BHK') : '1 BHK';

    final furnishingRaw = (property['furnishing'] ?? '').toString().trim();
    final furnishing = furnishingRaw.isNotEmpty ? furnishingRaw : 'Semi-Furnished';

    final areaRaw = (property['area'] ?? property['superBuiltupArea'] ?? '').toString().trim();
    final area = areaRaw.isNotEmpty ? (areaRaw.contains('sqft') ? areaRaw : '$areaRaw sqft') : 'Area on request';

    final bool effectiveIsCompared = isCompared ?? (property['isCompared'] == true);
    final isVerified = property['isVerified'] == true ||
        (property['verificationStatus']?.toString().toLowerCase() == 'verified');

    final txType = (property['transactionType'] ?? '').toString();
    final bool isRent = txType.toLowerCase().contains('rent') ||
        title.toLowerCase().contains('rent') ||
        (_parsePriceNum(rawPrice) > 0 && _parsePriceNum(rawPrice) <= 150000);

    final propId = (property['_id'] ?? property['propertyId'] ?? property['propertyCode'] ?? '').toString();
    final imageUrl = _extractImageUrl(property);

    void openDetails() {
      Get.toNamed(
        AppRoutes.propertyDetails,
        arguments: {
          'property': property,
          'propertyId': propId,
          ...property,
        },
      );
    }

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: _border, width: 1),
        boxShadow: _cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(18.r),
          onTap: openDetails,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Block with Badges
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(18.r)),
                    child: ImageCase(
                      url: imageUrl,
                      height: 165.h,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      fallbackIcon: Icons.home_work_rounded,
                    ),
                  ),

                  // Verified Tag
                  if (isVerified)
                    Positioned(
                      top: 10.h,
                      left: 10.w,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 6),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_rounded, size: 13.sp, color: _green),
                            SizedBox(width: 4.w),
                            Text('Verified', style: _t(10.5, FontWeight.w700, _green)),
                          ],
                        ),
                      ),
                    ),

                  // For Sale / Rent Tag & Save Button
                  Positioned(
                    top: 10.h,
                    right: 10.w,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: _ink.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isRent ? 'For Rent' : 'For Sale',
                            style: _t(10.5, FontWeight.w700, Colors.white),
                          ),
                        ),
                        if (propId.isNotEmpty) ...[
                          SizedBox(width: 6.w),
                          Obx(() {
                            final isSaved = controller.savedPropertyIds.contains(propId);
                            return GestureDetector(
                              onTap: () async {
                                final buyerId = await StorageService.instance.getBuyerId();
                                if (buyerId != null && buyerId.isNotEmpty) {
                                  controller.toggleSaveProperty(buyerId, propId);
                                }
                              },
                              child: Container(
                                padding: EdgeInsets.all(5.r),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 6),
                                  ],
                                ),
                                child: Icon(
                                  isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                  size: 16.sp,
                                  color: isSaved ? Colors.red : _muted,
                                ),
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                ],
              ),

              // Details Block
              Padding(
                padding: EdgeInsets.all(14.r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Price & Title
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _t(15, FontWeight.w800, _ink),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          formattedPriceStr,
                          style: _t(16, FontWeight.w800, _green),
                        ),
                      ],
                    ),
                    SizedBox(height: 3.h),

                    // Locality & City + Distance
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined, size: 14.sp, color: _muted),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            locality.isNotEmpty
                                ? (city.isNotEmpty ? '$locality, $city' : locality)
                                : (city.isNotEmpty ? city : 'Location on request'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _t(11.5, FontWeight.w500, _muted),
                          ),
                        ),
                        Builder(builder: (ctx) {
                          final userLat = controller.userCoordinates.value?.latitude;
                          final userLng = controller.userCoordinates.value?.longitude;
                          final dist = _extractDistance(property, userLat, userLng);
                          if (dist != null && dist < 1000) {
                            final distText = dist < 1
                                ? '${(dist * 1000).round()}m away'
                                : '${dist.toStringAsFixed(1)} km away';
                            return Padding(
                              padding: EdgeInsets.only(left: 6.w),
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                decoration: BoxDecoration(
                                  color: _softGreen,
                                  borderRadius: BorderRadius.circular(6.r),
                                ),
                                child: Text(
                                  distText,
                                  style: _t(10.5, FontWeight.w700, _green),
                                ),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        }),
                      ],
                    ),
                    SizedBox(height: 10.h),

                    // Spec Chips (BHK, Area, Furnishing)
                    Row(
                      children: [
                        _buildSpecPill(Icons.bed_outlined, bedrooms),
                        SizedBox(width: 8.w),
                        _buildSpecPill(Icons.straighten_rounded, area),
                        SizedBox(width: 8.w),
                        _buildSpecPill(Icons.chair_outlined, furnishing),
                      ],
                    ),

                    SizedBox(height: 12.h),
                    const Divider(height: 1, color: _border),
                    SizedBox(height: 10.h),

                    // Action Row: Compare & View Details
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => onCompareChanged(!effectiveIsCompared),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: effectiveIsCompared ? _green : const Color(0xFFCBD5E1)),
                              backgroundColor: effectiveIsCompared ? _softGreen : Colors.transparent,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                              padding: EdgeInsets.symmetric(vertical: 9.h),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: 16.sp,
                                  width: 16.sp,
                                  child: Checkbox(
                                    value: effectiveIsCompared,
                                    onChanged: onCompareChanged,
                                    activeColor: _green,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                                SizedBox(width: 6.w),
                                Text('Compare', style: _t(12, FontWeight.w700, effectiveIsCompared ? _green : _ink)),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: openDetails,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _green,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                              padding: EdgeInsets.symmetric(vertical: 10.h),
                              elevation: 0,
                            ),
                            child: Text('View Details', style: _t(12, FontWeight.w800, Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpecPill(IconData icon, String text) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: _chipGrey,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: _muted),
          SizedBox(width: 4.w),
          Text(text, style: _t(10.5, FontWeight.w600, _ink)),
        ],
      ),
    );
  }
}

// ================================================================
// COMPARE FLOATING BAR
// ================================================================
class _CompareFloatingBar extends StatelessWidget {
  final int count;
  final VoidCallback onTapCompare;

  const _CompareFloatingBar({required this.count, required this.onTapCompare});

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: _green,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12.r,
                backgroundColor: Colors.white,
                child: Text('$count', style: _t(11, FontWeight.w800, _green)),
              ),
              SizedBox(width: 10.w),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Compare properties', style: _t(13, FontWeight.w800, Colors.white)),
                  Text('Side by side analysis', style: _t(10, FontWeight.w400, Colors.white70)),
                ],
              ),
            ],
          ),
          ElevatedButton(
            onPressed: onTapCompare,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _green,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              minimumSize: Size.zero,
            ),
            child: Text('Compare →', style: _t(12, FontWeight.w800, _green)),
          ),
        ],
      ),
    );
  }
}

// ================================================================
// COMPARE PROPERTIES SCREEN (SIDE BY SIDE - FULL DATA & IMAGES)
// ================================================================
class ComparePropertiesScreen extends StatefulWidget {
  final List<dynamic> comparedProperties;

  const ComparePropertiesScreen({
    super.key,
    required this.comparedProperties,
  });

  @override
  State<ComparePropertiesScreen> createState() => _ComparePropertiesScreenState();
}

class _ComparePropertiesScreenState extends State<ComparePropertiesScreen> {
  late List<Map<String, dynamic>> _properties;

  @override
  void initState() {
    super.initState();
    _properties = widget.comparedProperties.map((p) => _normalizePropertyMap(p)).toList();
  }

  void _removeProperty(int index) {
    setState(() {
      _properties.removeAt(index);
    });
  }

  String _generateAiInsight() {
    if (_properties.isEmpty) return '';
    if (_properties.length == 1) {
      final title = _properties[0]['title'] ?? _properties[0]['name'] ?? 'Property';
      final locality = _properties[0]['locality'] ?? _properties[0]['address'] ?? '';
      return '$title is a verified property in $locality.';
    }
    final t1 = _properties[0]['title'] ?? 'First property';
    final t2 = _properties[1]['title'] ?? 'Second property';
    return '$t1 offers excellent value, while $t2 provides premium amenities across ${_properties.length} compared properties.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFCFB),
      appBar: _buildAppBar(context),
      body: _properties.isEmpty
          ? _buildEmptyState()
          : SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTopPropertyCards(),
            SizedBox(height: 20.h),
            _buildComparisonTable(),
            SizedBox(height: 20.h),
            _buildAiInsightCard(),
            SizedBox(height: 20.h),
            _buildNeedHelpCard(),
            SizedBox(height: 30.h),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: Padding(
        padding: EdgeInsets.all(8.r),
        child: AppAdaptiveBackButton(
          size: 38,
          iconSize: 18,
          color: _ink,
          onPressed: () => Get.back(),
        ),
      ),
      title: Text('Compare (${_properties.length}) Properties', style: _t(16, FontWeight.w800, _ink)),
      centerTitle: true,
    );
  }

  Widget _buildTopPropertyCards() {
    final bool isMultiScroll = _properties.length > 2;

    if (isMultiScroll) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: Row(
          children: List.generate(_properties.length, (index) {
            return Container(
              width: 175.w,
              margin: EdgeInsets.only(right: 12.w),
              child: _buildPropertyCardItem(_properties[index], index),
            );
          }),
        ),
      );
    }

    return Row(
      children: List.generate(_properties.length, (index) {
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(
              right: index == 0 && _properties.length > 1 ? 12.w : 0,
            ),
            child: _buildPropertyCardItem(_properties[index], index),
          ),
        );
      }),
    );
  }

  Widget _buildPropertyCardItem(Map<String, dynamic> item, int index) {
    final title = (item['title'] ?? item['name'] ?? 'Property').toString();
    final locality = (item['locality'] ?? '').toString();
    final city = (item['city'] ?? '').toString();
    final fullLoc = locality.isNotEmpty ? (city.isNotEmpty ? '$locality, $city' : locality) : (city.isNotEmpty ? city : 'India');
    final priceStr = formatPrice(item['price']);
    final imageUrl = _extractImageUrl(item);
    final propId = (item['_id'] ?? item['propertyId'] ?? '').toString();

    return GestureDetector(
      onTap: () {
        Get.toNamed(
          AppRoutes.propertyDetails,
          arguments: {
            'property': item,
            'propertyId': propId,
            ...item,
          },
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: _cardShadow,
        ),
        padding: EdgeInsets.all(8.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.r),
                  child: ImageCase(
                    url: imageUrl,
                    height: 105.h,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    fallbackIcon: Icons.home_work_rounded,
                  ),
                ),
                Positioned(
                  top: 6.h,
                  right: 6.w,
                  child: GestureDetector(
                    onTap: () => _removeProperty(index),
                    child: Container(
                      padding: EdgeInsets.all(3.r),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close_rounded, size: 14.sp, color: _ink),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12.5, FontWeight.w800, _ink)),
            SizedBox(height: 2.h),
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 11.sp, color: _muted),
                SizedBox(width: 2.w),
                Expanded(
                  child: Text(fullLoc, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(10, FontWeight.w400, _muted)),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(priceStr, style: _t(14, FontWeight.w800, _green)),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonTable() {
    final bool isMulti = _properties.length > 2;

    Widget tableContent = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: _border, width: 1),
      ),
      child: Column(
        children: [
          // 1. Price
          _buildDynamicTableRow(
            icon: Icons.sell_outlined,
            label: 'Price',
            values: _properties.map((e) => formatPrice(e['price'])).toList(),
            isHighlighted: true,
            isFirst: true,
          ),
          // 2. Configuration (BHK)
          _buildDynamicTableRow(
            icon: Icons.grid_view_rounded,
            label: 'Configuration',
            values: _properties.map((e) {
              final b = (e['bedrooms'] ?? '').toString().trim();
              if (b.isEmpty || b == '0') return '1 BHK / Studio';
              return b.contains('BHK') ? b : '$b BHK';
            }).toList(),
          ),
          // 3. Built-up Area
          _buildDynamicTableRow(
            icon: Icons.crop_square_rounded,
            label: 'Built-up Area',
            values: _properties.map((e) {
              final a = (e['area'] ?? e['superBuiltupArea'] ?? e['carpetArea'] ?? '').toString().trim();
              if (a.isEmpty) return 'On Request';
              return a.contains('sqft') ? a : '$a sqft';
            }).toList(),
          ),
          // 4. Bathrooms
          _buildDynamicTableRow(
            icon: Icons.shower_outlined,
            label: 'Bathrooms',
            values: _properties.map((e) {
              final b = (e['bathrooms'] ?? '').toString().trim();
              if (b.isEmpty || b == '0') return '1 Bath';
              return b.contains('Bath') ? b : '$b Baths';
            }).toList(),
          ),
          // 5. Furnishing
          _buildDynamicTableRow(
            icon: Icons.chair_outlined,
            label: 'Furnishing',
            values: _properties.map((e) {
              final f = (e['furnishing'] ?? '').toString().trim();
              return f.isNotEmpty ? f : 'Semi-Furnished';
            }).toList(),
          ),
          // 6. Property Category
          _buildDynamicTableRow(
            icon: Icons.apartment_rounded,
            label: 'Property Type',
            values: _properties.map((e) {
              final c = (e['category'] ?? e['propertyType'] ?? '').toString().trim();
              return c.isNotEmpty ? c : 'Residential';
            }).toList(),
          ),
          // 7. Transaction
          _buildDynamicTableRow(
            icon: Icons.swap_horiz_rounded,
            label: 'Transaction',
            values: _properties.map((e) {
              final t = (e['transactionType'] ?? '').toString().trim();
              return t.isNotEmpty ? (t.toLowerCase().contains('rent') ? 'For Rent' : 'For Sale') : 'For Sale';
            }).toList(),
          ),
          // 8. Locality & City
          _buildDynamicTableRow(
            icon: Icons.location_on_outlined,
            label: 'Location',
            values: _properties.map((e) {
              final loc = (e['locality'] ?? '').toString().trim();
              final city = (e['city'] ?? '').toString().trim();
              if (loc.isNotEmpty && city.isNotEmpty) return '$loc, $city';
              if (loc.isNotEmpty) return loc;
              if (city.isNotEmpty) return city;
              return 'Local Area';
            }).toList(),
          ),
          // 9. Floor
          _buildDynamicTableRow(
            icon: Icons.layers_outlined,
            label: 'Floor',
            values: _properties.map((e) {
              final f = (e['floorNo'] ?? '').toString().trim();
              final tf = (e['totalFloors'] ?? '').toString().trim();
              if (f.isNotEmpty && tf.isNotEmpty) return '$f of $tf Floors';
              if (f.isNotEmpty) return 'Floor $f';
              return 'Middle Floor';
            }).toList(),
          ),
          // 10. Parking
          _buildDynamicTableRow(
            icon: Icons.directions_car_outlined,
            label: 'Parking',
            values: _properties.map((e) {
              final p = (e['parking'] ?? '').toString().trim();
              return p.isNotEmpty ? p : 'Available';
            }).toList(),
          ),
          // 11. Verification
          _buildDynamicTableRow(
            icon: Icons.verified_user_outlined,
            label: 'Verification',
            values: _properties.map((e) => (e['isVerified'] == true || e['verificationStatus']?.toString().toLowerCase() == 'verified') ? 'Verified' : 'Under Review').toList(),
            isVerifiedTag: true,
            isLast: true,
          ),
        ],
      ),
    );

    if (isMulti) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: SizedBox(
          width: 120.w + (_properties.length * 125.w),
          child: tableContent,
        ),
      );
    }

    return tableContent;
  }

  Widget _buildDynamicTableRow({
    required IconData icon,
    required String label,
    required List<String> values,
    bool isHighlighted = false,
    bool isVerifiedTag = false,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: isLast ? BorderSide.none : const BorderSide(color: _border),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            SizedBox(
              width: 110.w,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.h),
                child: Row(
                  children: [
                    Icon(icon, size: 14.sp, color: _muted),
                    SizedBox(width: 6.w),
                    Expanded(
                      child: Text(label, style: _t(10.5, FontWeight.w600, _muted)),
                    ),
                  ],
                ),
              ),
            ),
            ...List.generate(values.length, (i) {
              return Expanded(
                child: Row(
                  children: [
                    Container(width: 1, color: _border),
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 12.h),
                          child: isVerifiedTag
                              ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline_rounded, size: 12.sp, color: _green),
                              SizedBox(width: 2.w),
                              Text(values[i], style: _t(10.5, FontWeight.w700, _green)),
                            ],
                          )
                              : Text(
                            values[i],
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _t(11, isHighlighted ? FontWeight.w800 : FontWeight.w600, isHighlighted ? _green : _ink),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildAiInsightCard() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: _softGreen,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFBCE7DA)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32.w,
                height: 32.w,
                decoration: const BoxDecoration(
                  color: _green,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text('AI', style: _t(11, FontWeight.w800, Colors.white)),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Niwas AI Insight', style: _t(12.5, FontWeight.w800, _green)),
                    SizedBox(height: 3.h),
                    Text(_generateAiInsight(), style: _t(11.5, FontWeight.w700, _ink, h: 1.3)),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          const Divider(color: Color(0xFFBCE7DA), thickness: 0.8),
          SizedBox(height: 4.h),
          Text(
            'Use this guidance with property documents and a site inspection.',
            style: _t(9.5, FontWeight.w400, _muted),
          ),
        ],
      ),
    );
  }

  Widget _buildNeedHelpCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 18.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(8.r),
            decoration: const BoxDecoration(
              color: _softGreen,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.people_outline_rounded, color: _green, size: 20.sp),
          ),
          SizedBox(height: 8.h),
          Text('Need local help?', style: _t(13.5, FontWeight.w800, _ink)),
          SizedBox(height: 4.h),
          Text(
            'Connect with a verified DigiNiwas\npartner for property details and availability.',
            textAlign: TextAlign.center,
            style: _t(10.5, FontWeight.w400, _muted, h: 1.3),
          ),
          SizedBox(height: 14.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 10.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Connect with DigiNiwas Partner', style: _t(11.5, FontWeight.w700, Colors.white)),
                  SizedBox(width: 4.w),
                  Icon(Icons.arrow_forward_rounded, size: 14.sp),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.compare_arrows_rounded, size: 48.sp, color: _muted),
          SizedBox(height: 8.h),
          Text('No properties selected to compare', style: _t(13, FontWeight.w500, _muted)),
        ],
      ),
    );
  }
}
