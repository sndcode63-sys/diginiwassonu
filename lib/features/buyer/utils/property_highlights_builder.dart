import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/property_model.dart';

/// Single highlight card entry displayed at the top of the Property Details
/// screen (above the Overview / Features / Amenities tabs).
class PropertyHighlightItem {
  const PropertyHighlightItem({
    required this.icon,
    required this.value,
    required this.fieldKey,
  });

  final IconData icon;
  final String value;
  final String fieldKey;
}

enum _HighlightCategory {
  apartment,
  villa,
  plot,
  builderFloor,
  penthouse,
  independentHouse,
  officeSpace,
  shop,
  land,
  showroom,
  warehouse,
  industrialPlot,
  coworkingSpace,
}

/// Builds category-specific top highlight cards in exact left-to-right order
/// per the DigiNiwas Property Highlights UI Specification:
/// - Only populated, live values are returned (never dummy or assumed defaults).
/// - Uses configured fallback fields where applicable without duplicating cards.
/// - Capped at 6 cards per property; fewer are returned if data is unavailable.
class PropertyHighlightsBuilder {
  PropertyHighlightsBuilder._();

  static const int maxCards = 6;

  static List<PropertyHighlightItem> build(
    PropertyModel model,
    Map<String, dynamic> rawMap,
  ) {
    final sources = _collectSourceMaps(model, rawMap);
    final category = _resolveCategory(model, sources);

    final extractor = _SpecExtractor(
      model: model,
      sources: sources,
      rawMap: rawMap,
    );

    final items = <PropertyHighlightItem>[];
    final usedKeys = <String>{};

    void addItem(PropertyHighlightItem? item) {
      if (item == null || items.length >= maxCards) return;
      final cleanVal = item.value.trim();
      if (cleanVal.isEmpty) return;
      if (usedKeys.contains(item.fieldKey)) return;
      usedKeys.add(item.fieldKey);
      items.add(
        PropertyHighlightItem(
          icon: item.icon,
          value: cleanVal,
          fieldKey: item.fieldKey,
        ),
      );
    }

    switch (category) {
      case _HighlightCategory.apartment:
        addItem(extractor.bhk());
        addItem(extractor.bathrooms());
        addItem(extractor.carpetArea(allowGenericFallback: true));
        addItem(extractor.floor());
        addItem(extractor.parking());
        addItem(extractor.furnishing());
        for (final fb in [
          () => extractor.builtUpArea(avoidSameAsKey: 'carpet_area'),
          extractor.totalFloors,
          extractor.facing,
          extractor.balconies,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.villa:
        addItem(extractor.bhk());
        addItem(extractor.bathrooms());
        addItem(extractor.plotArea());
        addItem(
          extractor.builtUpArea(
            allowGenericFallback: !usedKeys.contains('plot_area'),
            avoidSameAsKey: 'plot_area',
          ),
        );
        addItem(extractor.parking());
        addItem(extractor.furnishing());
        for (final fb in [
          () => extractor.carpetArea(
            allowGenericFallback: false,
            avoidSameAsKey: 'built_up_area',
          ),
          extractor.totalFloors,
          extractor.facing,
          extractor.privateTerrace,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.plot:
        addItem(extractor.plotArea(allowGenericFallback: true));
        addItem(extractor.dimensions());
        addItem(extractor.facing());
        addItem(extractor.roadWidth());
        addItem(extractor.cornerPlot());
        addItem(extractor.boundaryWall());
        for (final fb in [
          extractor.openSides,
          extractor.gatedColony,
          extractor.landUse,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.builderFloor:
        addItem(extractor.bhk());
        addItem(extractor.bathrooms());
        addItem(extractor.builtUpArea(allowGenericFallback: true));
        addItem(extractor.floor());
        addItem(extractor.parking());
        addItem(extractor.furnishing());
        for (final fb in [
          () => extractor.carpetArea(avoidSameAsKey: 'built_up_area'),
          extractor.totalFloors,
          extractor.facing,
          extractor.balconies,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.penthouse:
        addItem(extractor.bhk());
        addItem(extractor.bathrooms());
        addItem(extractor.carpetArea(allowGenericFallback: true));
        addItem(extractor.floor());
        addItem(extractor.privateTerrace());
        addItem(extractor.furnishing());
        for (final fb in [
          () => extractor.builtUpArea(avoidSameAsKey: 'carpet_area'),
          extractor.parking,
          extractor.facing,
          extractor.balconies,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.independentHouse:
        addItem(extractor.bhk());
        addItem(extractor.bathrooms());
        addItem(extractor.plotArea());
        addItem(
          extractor.builtUpArea(
            allowGenericFallback: !usedKeys.contains('plot_area'),
            avoidSameAsKey: 'plot_area',
          ),
        );
        addItem(extractor.totalFloors());
        addItem(extractor.parking());
        for (final fb in [
          extractor.furnishing,
          extractor.facing,
          extractor.privateTerrace,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.officeSpace:
        addItem(extractor.carpetArea(allowGenericFallback: true));
        addItem(extractor.workstations());
        addItem(extractor.cabins());
        addItem(extractor.floor());
        addItem(extractor.furnishing());
        addItem(extractor.parking());
        for (final fb in [
          extractor.meetingRooms,
          extractor.washroom,
          extractor.facing,
          () => extractor.builtUpArea(avoidSameAsKey: 'carpet_area'),
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.shop:
        addItem(extractor.carpetArea(allowGenericFallback: true));
        addItem(extractor.frontage());
        addItem(extractor.floor());
        addItem(extractor.roadWidth());
        addItem(extractor.washroom());
        addItem(extractor.furnishing());
        for (final fb in [
          extractor.parking,
          extractor.facing,
          extractor.ceilingHeight,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.land:
        addItem(extractor.landArea(allowGenericFallback: true));
        addItem(extractor.dimensions());
        addItem(extractor.landUse(defaultCommercialFallback: true));
        addItem(extractor.facing());
        addItem(extractor.roadWidth());
        addItem(extractor.roadAccess());
        for (final fb in [
          extractor.cornerPlot,
          extractor.boundaryWall,
          extractor.openSides,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.showroom:
        addItem(extractor.carpetArea(allowGenericFallback: true));
        addItem(extractor.frontage());
        addItem(extractor.ceilingHeight());
        addItem(extractor.floor());
        addItem(extractor.roadWidth());
        addItem(extractor.parking());
        for (final fb in [
          extractor.furnishing,
          extractor.washroom,
          extractor.facing,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.warehouse:
        addItem(extractor.builtUpArea(allowGenericFallback: true));
        addItem(extractor.ceilingHeight(labelForClearHeight: true));
        addItem(extractor.loadingBays());
        addItem(extractor.truckAccess());
        addItem(extractor.flooring());
        addItem(extractor.powerSupply());
        for (final fb in [
          extractor.roadWidth,
          extractor.facing,
          extractor.parking,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.industrialPlot:
        addItem(extractor.plotArea(allowGenericFallback: true));
        addItem(extractor.dimensions());
        addItem(extractor.landUse(defaultIndustrialFallback: true));
        addItem(extractor.roadWidth());
        addItem(extractor.powerAvailability());
        addItem(extractor.waterAvailability());
        for (final fb in [
          extractor.facing,
          extractor.cornerPlot,
          extractor.boundaryWall,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;

      case _HighlightCategory.coworkingSpace:
        addItem(extractor.workstations(fieldKey: 'available_seats'));
        addItem(extractor.cabins(fieldKey: 'private_cabins'));
        addItem(extractor.meetingRooms());
        addItem(extractor.floor());
        addItem(extractor.internet());
        addItem(extractor.access24x7());
        for (final fb in [
          () => extractor.carpetArea(allowGenericFallback: true),
          extractor.parking,
          extractor.furnishing,
        ]) {
          if (items.length >= maxCards) break;
          addItem(fb());
        }
        break;
    }

    return items;
  }

  static List<Map<String, dynamic>> _collectSourceMaps(
    PropertyModel model,
    Map<String, dynamic> rawMap,
  ) {
    final maps = <Map<String, dynamic>>[];

    void addNested(Map<String, dynamic> m) {
      if (m.isEmpty) return;
      maps.add(m);
      for (final nestedKey in [
        'specifications',
        'propertySnapshot',
        'property',
        'details',
        'features',
      ]) {
        final sub = m[nestedKey];
        if (sub is Map) {
          maps.add(Map<String, dynamic>.from(sub));
        }
      }
    }

    addNested(rawMap);
    if (model.rawJson.isNotEmpty) {
      addNested(model.rawJson);
    }
    return maps;
  }

  static _HighlightCategory _resolveCategory(
    PropertyModel model,
    List<Map<String, dynamic>> sources,
  ) {
    String pickString(List<String> keys) {
      for (final m in sources) {
        for (final k in keys) {
          final v = m[k];
          if (v != null) {
            final s = v.toString().trim();
            if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
          }
        }
      }
      return '';
    }

    final pType = (model.propertyType.isNotEmpty
            ? model.propertyType
            : pickString(['propertyType', 'property_type', 'subCategory', 'type']))
        .toLowerCase();
    final buildingType =
        pickString(['buildingType', 'propertyCategory', 'category'])
            .toLowerCase();
    final cat = model.category.toLowerCase();
    final title = model.title.toLowerCase();

    final combinedType = '$pType $buildingType $cat'.trim();
    final isCommercial = combinedType.contains('commercial') ||
        pType.contains('office') ||
        pType.contains('it/sez') ||
        pType.contains('sez') ||
        pType.contains('shop') ||
        pType.contains('retail') ||
        pType.contains('showroom') ||
        pType.contains('warehouse') ||
        pType.contains('industrial') ||
        pType.contains('co-working') ||
        pType.contains('coworking');

    // Commercial categories (check specific subtypes first)
    if ((pType.contains('industrial') &&
            (pType.contains('plot') || pType.contains('land'))) ||
        (pType.contains('industrial') &&
            !pType.contains('shed') &&
            !pType.contains('warehouse'))) {
      return _HighlightCategory.industrialPlot;
    }
    if (pType.contains('warehouse') ||
        pType.contains('godown') ||
        pType.contains('industrial shed') ||
        (pType.contains('shed') && isCommercial)) {
      return _HighlightCategory.warehouse;
    }
    if (pType.contains('co-working') ||
        pType.contains('coworking') ||
        pType.contains('co working')) {
      return _HighlightCategory.coworkingSpace;
    }
    if (pType.contains('office') ||
        pType.contains('it/sez') ||
        pType.contains('it park') ||
        pType.contains('sez')) {
      return _HighlightCategory.officeSpace;
    }
    if (pType.contains('showroom')) {
      return _HighlightCategory.showroom;
    }
    if (pType.contains('shop') || pType.contains('retail')) {
      return _HighlightCategory.shop;
    }
    if (pType.contains('commercial land') ||
        pType == 'land' ||
        (isCommercial && (pType.contains('land') || pType.contains('plot')))) {
      return _HighlightCategory.land;
    }

    // Residential categories
    if (pType.contains('penthouse')) {
      return _HighlightCategory.penthouse;
    }
    if (pType.contains('builder')) {
      return _HighlightCategory.builderFloor;
    }
    if (pType.contains('independent house') ||
        pType == 'house' ||
        (pType.contains('house') && !pType.contains('villa'))) {
      return _HighlightCategory.independentHouse;
    }
    if (pType.contains('villa') || pType.contains('farmhouse')) {
      return _HighlightCategory.villa;
    }
    if (pType.contains('plot') || pType.contains('land')) {
      return _HighlightCategory.plot;
    }
    if (pType.contains('apartment') ||
        pType.contains('flat') ||
        pType.contains('studio') ||
        pType.contains('1 rk')) {
      return _HighlightCategory.apartment;
    }

    // Title / category fallbacks when propertyType was omitted
    if (title.contains('industrial plot') ||
        title.contains('industrial land')) {
      return _HighlightCategory.industrialPlot;
    }
    if (title.contains('warehouse') || title.contains('godown')) {
      return _HighlightCategory.warehouse;
    }
    if (title.contains('co-working') || title.contains('coworking')) {
      return _HighlightCategory.coworkingSpace;
    }
    if (title.contains('showroom')) {
      return _HighlightCategory.showroom;
    }
    if (title.contains('shop') || title.contains('retail')) {
      return _HighlightCategory.shop;
    }
    if (title.contains('office')) {
      return _HighlightCategory.officeSpace;
    }
    if (title.contains('penthouse')) {
      return _HighlightCategory.penthouse;
    }
    if (title.contains('builder floor')) {
      return _HighlightCategory.builderFloor;
    }
    if (title.contains('independent house')) {
      return _HighlightCategory.independentHouse;
    }
    if (title.contains('villa')) {
      return _HighlightCategory.villa;
    }
    if (isCommercial && (title.contains('land') || title.contains('plot'))) {
      return _HighlightCategory.land;
    }
    if (cat.contains('plot') ||
        cat.contains('land') ||
        title.contains('plot')) {
      return _HighlightCategory.plot;
    }
    if (isCommercial) {
      return _HighlightCategory.officeSpace;
    }
    return _HighlightCategory.apartment;
  }
}

class _SpecExtractor {
  _SpecExtractor({
    required this.model,
    required this.sources,
    required this.rawMap,
  });

  final PropertyModel model;
  final List<Map<String, dynamic>> sources;
  final Map<String, dynamic> rawMap;

  final Map<String, String> _recordedAreaSignatures = {};

  static const Set<String> _emptyTokens = {
    '',
    'null',
    'none',
    'n/a',
    'na',
    '—',
    '-',
    'not specified',
    'not available',
  };

  bool _isMeaningful(dynamic v, {bool allowZero = false}) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return allowZero ? true : v > 0;
    final s = v.toString().trim();
    final lower = s.toLowerCase();
    if (_emptyTokens.contains(lower)) return false;
    if (!allowZero && (s == '0' || s == '0.0')) return false;
    return true;
  }

  dynamic _raw(List<String> keys) {
    for (final m in sources) {
      for (final k in keys) {
        if (m.containsKey(k) && m[k] != null) {
          return m[k];
        }
      }
    }
    return null;
  }

  String _str(List<String> keys, {bool allowZero = false}) {
    for (final m in sources) {
      for (final k in keys) {
        final v = m[k];
        if (v == null || v is Map || v is List) continue;
        if (_isMeaningful(v, allowZero: allowZero)) {
          return v.toString().trim();
        }
      }
    }
    return '';
  }

  bool? _bool(List<String> keys) {
    for (final m in sources) {
      for (final k in keys) {
        final v = m[k];
        if (v is bool) return v;
        if (v is num) return v > 0;
        if (v is String) {
          final l = v.trim().toLowerCase();
          if (l == 'true' ||
              l == 'yes' ||
              l == 'available' ||
              l == 'constructed' ||
              l == 'direct') {
            return true;
          }
          if (l == 'false' ||
              l == 'no' ||
              l == 'none' ||
              l == 'not constructed' ||
              l == 'not available') {
            return false;
          }
        }
      }
    }
    return null;
  }

  bool _hasAmenityOrTagKeyword(List<String> keywords) {
    final pool = <String>[
      ...model.amenities,
      ...model.tags,
    ];
    for (final m in sources) {
      for (final listKey in [
        'amenities',
        'tags',
        'propertyHighlights',
        'additionalSpaces',
      ]) {
        final v = m[listKey];
        if (v is List) {
          pool.addAll(v.map((e) => e?.toString() ?? ''));
        } else if (v is String && v.isNotEmpty) {
          pool.addAll(v.split(','));
        }
      }
    }
    for (final item in pool) {
      final lower = item.toLowerCase();
      if (keywords.any((kw) => lower.contains(kw))) {
        return true;
      }
    }
    return false;
  }

  List<Map<String, dynamic>> _areaEntries() {
    for (final m in sources) {
      final list = m['areaDetails'];
      if (list is List && list.isNotEmpty) {
        return list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }

  String _formatAreaNumber(String rawNum) {
    final cleaned = rawNum.replaceAll(',', '').trim();
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed <= 0) return rawNum;
    if (parsed == parsed.roundToDouble()) {
      return NumberFormat('#,##,###').format(parsed.toInt());
    }
    return NumberFormat('#,##,###.##').format(parsed);
  }

  String _normalizeAreaUnit(String rawUnit) {
    final u = rawUnit.trim().toLowerCase();
    if (u.isEmpty || u == 'null') return 'sq.ft.';
    if (u.contains('yd') || u.contains('yard') || u.contains('gaj')) {
      return 'sq. yd.';
    }
    if (u.contains('m') && !u.contains('marla')) return 'sq.m.';
    if (u.contains('acre')) return 'Acre';
    if (u.contains('hect')) return 'Hectare';
    if (u.contains('marla')) return 'Marla';
    if (u.contains('kanal')) return 'Kanal';
    if (u.contains('ft') || u.contains('sq')) return 'sq.ft.';
    return rawUnit.trim();
  }

  String _formatArea(dynamic rawValue, [String? explicitUnit]) {
    if (rawValue == null) return '';
    if (rawValue is Map) {
      final v = rawValue['value'] ?? rawValue['area'] ?? rawValue['size'];
      final u = rawValue['unit']?.toString() ?? explicitUnit;
      return _formatArea(v, u);
    }
    final str = rawValue.toString().trim();
    if (!_isMeaningful(str)) return '';

    final match = RegExp(r'^([\d,\.]+)\s*(.*)$').firstMatch(str);
    if (match != null) {
      final numPart = match.group(1) ?? '';
      final restUnit = (match.group(2) ?? '').trim();
      final numVal = double.tryParse(numPart.replaceAll(',', ''));
      if (numVal == null || numVal <= 0) return '';
      final formattedNum = _formatAreaNumber(numPart);
      final unit = restUnit.isNotEmpty
          ? _normalizeAreaUnit(restUnit)
          : _normalizeAreaUnit(explicitUnit ?? _str(['areaUnit', 'sizeUnit']));
      return '$formattedNum $unit';
    }
    return str;
  }

  String _extractNumericPortion(String text) {
    final m = RegExp(r'[\d]+(?:\.[\d]+)?').firstMatch(text.replaceAll(',', ''));
    return m?.group(0) ?? '';
  }

  // ---------------- Primary Field Extractors ----------------

  PropertyHighlightItem? bhk() {
    final rawBhk = _str(['bhk', 'configuration', 'bedrooms']);
    String val = '';
    if (rawBhk.isNotEmpty) {
      final upper = rawBhk.toUpperCase();
      if (upper.contains('BHK') ||
          upper.contains('RK') ||
          upper.contains('STUDIO')) {
        val = rawBhk;
      } else {
        final numVal = int.tryParse(_extractNumericPortion(rawBhk));
        if (numVal != null && numVal > 0) {
          val = '$numVal BHK';
        }
      }
    } else if (model.bedrooms != null && _isMeaningful(model.bedrooms)) {
      final s = model.bedrooms.toString().trim();
      val = s.toUpperCase().contains('BHK') ? s : '$s BHK';
    }
    if (val.isEmpty) return null;
    return PropertyHighlightItem(
      icon: Icons.bed_outlined,
      value: val,
      fieldKey: 'bhk',
    );
  }

  PropertyHighlightItem? bathrooms() {
    final rawBath = _str(['bathrooms', 'baths']);
    final src = rawBath.isNotEmpty
        ? rawBath
        : (_isMeaningful(model.bathrooms) ? model.bathrooms.toString() : '');
    if (src.isEmpty) return null;
    final lower = src.toLowerCase();
    if (lower.contains('bath')) {
      return PropertyHighlightItem(
        icon: Icons.bathtub_outlined,
        value: src,
        fieldKey: 'bathrooms',
      );
    }
    final digits = int.tryParse(src.replaceAll('+', '').trim());
    if (digits != null) {
      if (digits <= 0) return null;
      final label = src.contains('+')
          ? '$src Baths'
          : (digits == 1 ? '1 Bath' : '$digits Baths');
      return PropertyHighlightItem(
        icon: Icons.bathtub_outlined,
        value: label,
        fieldKey: 'bathrooms',
      );
    }
    return PropertyHighlightItem(
      icon: Icons.bathtub_outlined,
      value: src,
      fieldKey: 'bathrooms',
    );
  }

  PropertyHighlightItem? _areaItem({
    required String fieldKey,
    required List<String> areaDetailTypeKeywords,
    required List<String> directKeys,
    required bool allowGenericFallback,
    String? avoidSameAsKey,
  }) {
    String formatted = '';

    // 1. Check structured areaDetails list matching specific type
    for (final entry in _areaEntries()) {
      final type = (entry['type'] ?? '').toString().toLowerCase();
      if (areaDetailTypeKeywords.any((kw) => type.contains(kw))) {
        final cand = _formatArea(entry['value'], entry['unit']?.toString());
        if (cand.isNotEmpty) {
          formatted = cand;
          break;
        }
      }
    }

    // 2. Direct field keys
    if (formatted.isEmpty) {
      final raw = _raw(directKeys);
      if (raw != null) {
        formatted = _formatArea(raw);
      }
    }

    // 3. Generic fallback (e.g. primary areaDetails[0], sqft, propertySize, superBuiltUpArea)
    if (formatted.isEmpty && allowGenericFallback) {
      for (final entry in _areaEntries()) {
        final cand = _formatArea(entry['value'], entry['unit']?.toString());
        if (cand.isNotEmpty) {
          formatted = cand;
          break;
        }
      }
      if (formatted.isEmpty) {
        final rawFallback = _raw([
          'superBuiltUpArea',
          'superBuiltupArea',
          'builtUpArea',
          'carpetArea',
          'propertySize',
          'sqft',
          'area',
        ]);
        formatted = _formatArea(
          rawFallback ?? model.superBuiltUpArea ?? model.carpetArea,
        );
      }
    }

    if (formatted.isEmpty) return null;

    // Avoid duplicating the exact same area value when Villa / Independent House
    // tries both Plot area & Built-up area from a single shared backend number.
    final sig = _extractNumericPortion(formatted);
    if (avoidSameAsKey != null &&
        _recordedAreaSignatures[avoidSameAsKey] == sig &&
        sig.isNotEmpty) {
      return null;
    }

    _recordedAreaSignatures[fieldKey] = sig;
    return PropertyHighlightItem(
      icon: Icons.open_in_full_rounded,
      value: formatted,
      fieldKey: fieldKey,
    );
  }

  PropertyHighlightItem? carpetArea({
    bool allowGenericFallback = false,
    String? avoidSameAsKey,
  }) {
    return _areaItem(
      fieldKey: 'carpet_area',
      areaDetailTypeKeywords: const ['carpet'],
      directKeys: const ['carpetArea', 'carpet_area'],
      allowGenericFallback: allowGenericFallback,
      avoidSameAsKey: avoidSameAsKey,
    );
  }

  PropertyHighlightItem? builtUpArea({
    bool allowGenericFallback = false,
    String? avoidSameAsKey,
  }) {
    return _areaItem(
      fieldKey: 'built_up_area',
      areaDetailTypeKeywords: const ['built-up', 'built up', 'super built'],
      directKeys: const [
        'builtUpArea',
        'built_up_area',
        'superBuiltUpArea',
        'superBuiltupArea',
        'super_built_up_area',
        'coveredArea',
      ],
      allowGenericFallback: allowGenericFallback,
      avoidSameAsKey: avoidSameAsKey,
    );
  }

  PropertyHighlightItem? plotArea({bool allowGenericFallback = false}) {
    return _areaItem(
      fieldKey: 'plot_area',
      areaDetailTypeKeywords: const ['plot', 'land'],
      directKeys: const ['plotArea', 'plot_area', 'landArea', 'land_area'],
      allowGenericFallback: allowGenericFallback,
    );
  }

  PropertyHighlightItem? landArea({bool allowGenericFallback = false}) {
    return _areaItem(
      fieldKey: 'land_area',
      areaDetailTypeKeywords: const ['land', 'plot'],
      directKeys: const ['landArea', 'land_area', 'plotArea', 'plot_area'],
      allowGenericFallback: allowGenericFallback,
    );
  }

  PropertyHighlightItem? floor() {
    String raw = _str([
      'propertyFloor',
      'floorNo',
      'floor',
      'floorNumber',
      'retailFloorLocation',
    ]);
    if (raw.isEmpty && model.floorNo != null) {
      final fStr = model.floorNo.toString().trim();
      if (_isMeaningful(fStr)) raw = fStr;
    }
    if (raw.isEmpty) return null;

    final lower = raw.toLowerCase();
    String formatted;
    if (lower.contains('ground')) {
      formatted = 'Ground Floor';
    } else if (lower.contains('basement')) {
      formatted = 'Basement';
    } else if (lower.contains('top')) {
      formatted = 'Top Floor';
    } else if (lower.contains('first')) {
      formatted = '1st Floor';
    } else if (lower.contains('second')) {
      formatted = '2nd Floor';
    } else if (lower.contains('third')) {
      formatted = '3rd Floor';
    } else if (lower.contains('upper')) {
      formatted = 'Upper Floor';
    } else {
      // Handle "2 of 10" or numeric "2" or "10+"
      final ofMatch = RegExp(r'^(\d+)\s*(?:of|/)\s*(\d+)', caseSensitive: false)
          .firstMatch(raw);
      final plusMatch = RegExp(r'^(\d+)\+$').firstMatch(raw);
      if (ofMatch != null) {
        final f = int.tryParse(ofMatch.group(1)!) ?? 0;
        final t = int.tryParse(ofMatch.group(2)!) ?? 0;
        if (f <= 0) return null;
        if (t > 0 && f == t && model.propertyType.toLowerCase().contains('penthouse')) {
          formatted = 'Top Floor';
        } else {
          formatted = '${_ordinal(f)} Floor';
        }
      } else if (plusMatch != null) {
        formatted = '${plusMatch.group(1)}+ Floor';
      } else {
        final numVal = int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));
        if (numVal != null && numVal > 0 && !lower.contains('floor')) {
          formatted = '${_ordinal(numVal)} Floor';
        } else {
          formatted = lower.contains('floor') ? raw : '$raw Floor';
        }
      }
    }

    return PropertyHighlightItem(
      icon: Icons.layers_outlined,
      value: formatted,
      fieldKey: 'floor',
    );
  }

  PropertyHighlightItem? totalFloors() {
    String raw = _str([
      'totalFloors',
      'totalFloorCount',
      'total_floors',
      'villaFloors',
      'floorsConstructed',
    ]);
    if (raw.isEmpty && _isMeaningful(model.totalFloors)) {
      raw = model.totalFloors.toString().trim();
    }
    if (raw.isEmpty) return null;

    final lower = raw.toLowerCase();
    String formatted;
    final parenFloors = RegExp(r'\((\d+\s*Floors?)\)', caseSensitive: false).firstMatch(raw);
    if (parenFloors != null) {
      formatted = parenFloors.group(1)!;
    } else if (lower.contains('single storey')) {
      formatted = '1 Floor';
    } else {
      final numVal = int.tryParse(raw);
      if (numVal != null) {
        if (numVal <= 0) return null;
        formatted = numVal == 1 ? '1 Floor' : '$numVal Floors';
      } else {
        formatted = lower.contains('floor') ? raw : '$raw Floors';
      }
    }

    return PropertyHighlightItem(
      icon: Icons.layers_outlined,
      value: formatted,
      fieldKey: 'total_floors',
    );
  }

  PropertyHighlightItem? parking() {
    String raw = _str([
      'parking',
      'parkingSlots',
      'carParking',
      'carPorch',
      'carPorchCapacity',
      'customerParking',
      'retailCustomerParking',
    ]);

    if (raw.isEmpty) {
      final cov = int.tryParse(_raw(['coveredParking'])?.toString() ?? '') ?? 0;
      final open = int.tryParse(_raw(['openParking'])?.toString() ?? '') ?? 0;
      final sum = cov + open;
      if (sum > 0) raw = '$sum';
    }
    if (raw.isEmpty && _isMeaningful(model.parking)) {
      raw = model.parking.trim();
    }
    if (raw.isEmpty) return null;

    final lower = raw.toLowerCase();
    if (lower == 'none' || lower == 'no' || lower == '0') return null;

    String formatted;
    final numOnly = int.tryParse(raw);
    if (numOnly != null) {
      if (numOnly <= 0) return null;
      formatted = '$numOnly Parking';
    } else if (lower == 'available' || lower == 'yes') {
      formatted = 'Parking Available';
    } else if (lower.contains('car') && !lower.contains('parking')) {
      final n = int.tryParse(_extractNumericPortion(raw));
      formatted = n != null && n > 0 ? '$n Parking' : raw;
    } else if (lower.contains('parking')) {
      formatted = raw;
    } else {
      formatted = '$raw Parking';
    }

    return PropertyHighlightItem(
      icon: Icons.local_parking_rounded,
      value: formatted,
      fieldKey: 'parking',
    );
  }

  PropertyHighlightItem? furnishing() {
    String val = '';
    final furnObj = _raw(['furnishing']);
    if (furnObj is Map) {
      val = (furnObj['status'] ?? furnObj['furnishingStatus'] ?? furnObj['name'] ?? '')
          .toString()
          .trim();
    } else if (furnObj is String && _isMeaningful(furnObj)) {
      val = furnObj.trim();
    }

    if (val.isEmpty) {
      val = _str([
        'furnishingStatus',
        'furnishStatus',
        'statusFurnishing',
        'officeFitout',
        'fitoutStatus',
      ]);
    }
    if (val.isEmpty && _isMeaningful(model.furnishing)) {
      val = model.furnishing.trim();
    }

    // Never treat possession/listing status ("Ready to Move", "Submitted") as furnishing.
    final lower = val.toLowerCase();
    if (!_isMeaningful(val) ||
        lower.contains('ready') ||
        lower.contains('submitted') ||
        lower.contains('under construction') ||
        lower == 'live') {
      return null;
    }

    if (lower.contains('semi')) {
      val = 'Semi-Furnished';
    } else if (lower.contains('unfurnished')) {
      val = 'Unfurnished';
    } else if (lower.contains('fully furnished') || lower == 'furnished') {
      val = 'Furnished';
    }

    return PropertyHighlightItem(
      icon: Icons.chair_outlined,
      value: val,
      fieldKey: 'furnishing',
    );
  }

  PropertyHighlightItem? dimensions() {
    // 1. Check plotFrontWidth & plotDepthLength
    final frontW = _str(['plotFrontWidth', 'frontWidth']);
    final depthL = _str(['plotDepthLength', 'depthLength']);
    if (frontW.isNotEmpty && depthL.isNotEmpty) {
      final fClean = _cleanDimNumber(frontW);
      final dClean = _cleanDimNumber(depthL);
      if (fClean.isNotEmpty && dClean.isNotEmpty) {
        return PropertyHighlightItem(
          icon: Icons.open_in_full_rounded,
          value: '$fClean × $dClean ft',
          fieldKey: 'dimensions',
        );
      }
    }

    // 2. Check plotDimensions string
    final rawDims = _str(['plotDimensions', 'dimensions']);
    if (rawDims.isNotEmpty) {
      return PropertyHighlightItem(
        icon: Icons.open_in_full_rounded,
        value: rawDims.replaceAll(RegExp(r'\s*[xX×]\s*'), ' × '),
        fieldKey: 'dimensions',
      );
    }

    // 3. Check propertyLength & propertyWidth + dimensionUnit
    final pLen = _raw(['propertyLength', 'length']);
    final pWid = _raw(['propertyWidth', 'width']);
    final lenVal = pLen is num ? pLen.toDouble() : double.tryParse(pLen?.toString() ?? '');
    final widVal = pWid is num ? pWid.toDouble() : double.tryParse(pWid?.toString() ?? '');
    if (lenVal != null && lenVal > 0 && widVal != null && widVal > 0) {
      final unitRaw = _str(['dimensionUnit']).toLowerCase();
      final unit = unitRaw.contains('meter') || unitRaw == 'm' ? 'm' : 'ft';
      final lStr = lenVal == lenVal.roundToDouble() ? '${lenVal.toInt()}' : '$lenVal';
      final wStr = widVal == widVal.roundToDouble() ? '${widVal.toInt()}' : '$widVal';
      return PropertyHighlightItem(
        icon: Icons.open_in_full_rounded,
        value: '$lStr × $wStr $unit',
        fieldKey: 'dimensions',
      );
    }

    return null;
  }

  PropertyHighlightItem? facing() {
    String raw = _str(['facing', 'facingDirection', 'direction']);
    if (raw.isEmpty && _isMeaningful(model.facing)) {
      raw = model.facing.trim();
    }
    if (raw.isEmpty) return null;
    final val = raw.toLowerCase().contains('facing') ? raw : '$raw Facing';
    return PropertyHighlightItem(
      icon: Icons.explore_outlined,
      value: val,
      fieldKey: 'facing',
    );
  }

  PropertyHighlightItem? roadWidth() {
    final conn = _raw(['connectingRoadWidth']);
    String raw = '';
    String unit = 'ft';

    if (conn is Map) {
      final v = conn['value'];
      if (_isMeaningful(v)) {
        raw = v.toString().trim();
        final u = (conn['unit'] ?? '').toString().toLowerCase();
        if (u.contains('meter') || u == 'm') unit = 'm';
      }
    } else if (_isMeaningful(conn)) {
      raw = conn.toString().trim();
    }

    if (raw.isEmpty) {
      raw = _str(['roadWidth', 'plotRoadWidth', 'facingRoadWidth']);
    }
    if (raw.isEmpty) return null;

    final lower = raw.toLowerCase();
    String val;
    if (lower.contains('road')) {
      val = raw;
    } else if (lower.contains('ft') || lower.contains('feet') || lower.contains('m')) {
      val = '$raw Road';
    } else {
      val = '$raw $unit Road';
    }

    return PropertyHighlightItem(
      icon: Icons.add_road_rounded,
      value: val,
      fieldKey: 'road_width',
    );
  }

  PropertyHighlightItem? cornerPlot() {
    final isCorner = _bool(['isCornerPlot', 'cornerPlot', 'cornerLocation']);
    if (isCorner == true) {
      return const PropertyHighlightItem(
        icon: Icons.crop_free_rounded,
        value: 'Corner Plot',
        fieldKey: 'corner_plot',
      );
    }
    final openSidesVal = _str(['openSides']).toLowerCase();
    if (openSidesVal.contains('corner')) {
      return const PropertyHighlightItem(
        icon: Icons.crop_free_rounded,
        value: 'Corner Plot',
        fieldKey: 'corner_plot',
      );
    }
    if (_hasAmenityOrTagKeyword(['corner plot', 'corner location'])) {
      return const PropertyHighlightItem(
        icon: Icons.crop_free_rounded,
        value: 'Corner Plot',
        fieldKey: 'corner_plot',
      );
    }
    return null;
  }

  PropertyHighlightItem? boundaryWall() {
    final hasWall = _bool(['hasBoundaryWall', 'boundaryWall']);
    if (hasWall == true) {
      return const PropertyHighlightItem(
        icon: Icons.fence_rounded,
        value: 'Boundary Wall',
        fieldKey: 'boundary_wall',
      );
    }
    if (_hasAmenityOrTagKeyword(['boundary wall'])) {
      return const PropertyHighlightItem(
        icon: Icons.fence_rounded,
        value: 'Boundary Wall',
        fieldKey: 'boundary_wall',
      );
    }
    return null;
  }

  PropertyHighlightItem? openSides() {
    final raw = _str(['openSides']);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    final val = lower.contains('open')
        ? raw
        : (raw == '1' ? '1 Side Open' : '$raw Sides Open');
    return PropertyHighlightItem(
      icon: Icons.crop_free_rounded,
      value: val,
      fieldKey: 'open_sides',
    );
  }

  PropertyHighlightItem? gatedColony() {
    if (_bool(['isGatedColony', 'gatedColony']) == true ||
        _hasAmenityOrTagKeyword(['gated community', 'gated colony'])) {
      return const PropertyHighlightItem(
        icon: Icons.security_rounded,
        value: 'Gated Colony',
        fieldKey: 'gated_colony',
      );
    }
    return null;
  }

  PropertyHighlightItem? privateTerrace() {
    final hasTerrace = _bool(['privateTerrace', 'hasPrivateTerrace']);
    if (hasTerrace == true ||
        _hasAmenityOrTagKeyword(['private terrace', 'terrace'])) {
      return const PropertyHighlightItem(
        icon: Icons.roofing_rounded,
        value: 'Private Terrace',
        fieldKey: 'private_terrace',
      );
    }
    return null;
  }

  PropertyHighlightItem? balconies() {
    final raw = _str(['balconies', 'balcony']);
    final src = raw.isNotEmpty
        ? raw
        : (_isMeaningful(model.balconies) ? model.balconies.toString() : '');
    if (src.isEmpty) return null;
    final n = int.tryParse(src.replaceAll('+', '').trim());
    if (n != null) {
      if (n <= 0) return null;
      return PropertyHighlightItem(
        icon: Icons.balcony_rounded,
        value: n == 1 ? '1 Balcony' : '$src Balconies',
        fieldKey: 'balconies',
      );
    }
    return PropertyHighlightItem(
      icon: Icons.balcony_rounded,
      value: src,
      fieldKey: 'balconies',
    );
  }

  PropertyHighlightItem? workstations({String fieldKey = 'workstations'}) {
    final raw = _str([
      'workstations',
      'officeWorkstations',
      'availableSeats',
      'seats',
    ]);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    final val = lower.contains('seat') || lower.contains('workstation')
        ? raw
        : '$raw Seats';
    return PropertyHighlightItem(
      icon: Icons.event_seat_outlined,
      value: val,
      fieldKey: fieldKey,
    );
  }

  PropertyHighlightItem? cabins({String fieldKey = 'cabins'}) {
    final raw = _str(['cabins', 'officeCabins', 'privateCabins']);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    final val = lower.contains('cabin')
        ? raw
        : (raw == '1' ? '1 Cabin' : '$raw Cabins');
    return PropertyHighlightItem(
      icon: Icons.view_quilt_outlined,
      value: val,
      fieldKey: fieldKey,
    );
  }

  PropertyHighlightItem? meetingRooms() {
    final raw = _raw(['meetingRooms', 'hasMeetingRooms', 'conferenceRooms']);
    if (raw == null) return null;
    if (raw is bool) {
      if (!raw) return null;
      return const PropertyHighlightItem(
        icon: Icons.meeting_room_outlined,
        value: 'Meeting Rooms',
        fieldKey: 'meeting_rooms',
      );
    }
    final s = raw.toString().trim();
    if (!_isMeaningful(s)) return null;
    final lower = s.toLowerCase();
    if (lower == 'false' || lower == 'no' || lower == 'none') return null;
    if (lower == 'true' || lower == 'yes' || lower == 'available') {
      return const PropertyHighlightItem(
        icon: Icons.meeting_room_outlined,
        value: 'Meeting Rooms',
        fieldKey: 'meeting_rooms',
      );
    }
    final n = int.tryParse(s);
    final val = n != null
        ? (n == 1 ? '1 Meeting Room' : '$n Meeting Rooms')
        : (lower.contains('room') ? s : '$s Meeting Rooms');
    return PropertyHighlightItem(
      icon: Icons.meeting_room_outlined,
      value: val,
      fieldKey: 'meeting_rooms',
    );
  }

  PropertyHighlightItem? frontage() {
    final raw = _str(['frontage', 'retailFrontage', 'frontWidth']);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    String val;
    if (lower.contains('front')) {
      val = raw;
    } else if (lower.contains('ft') || lower.contains('m')) {
      val = '$raw Front';
    } else {
      val = '$raw ft Front';
    }
    return PropertyHighlightItem(
      icon: Icons.open_in_full_rounded,
      value: val,
      fieldKey: 'frontage',
    );
  }

  PropertyHighlightItem? washroom() {
    final raw = _str([
      'washrooms',
      'retailWashrooms',
      'officeWashrooms',
      'washroomType',
      'bathrooms',
    ]);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    if (lower == 'none' || lower == 'no' || lower == '0') return null;

    final n = int.tryParse(raw);
    String val;
    if (n != null) {
      if (n <= 0) return null;
      val = n == 1 ? '1 Washroom' : '$n Washrooms';
    } else if (lower.contains('washroom')) {
      val = raw;
    } else if (lower.contains('yes')) {
      val = 'Washroom';
    } else {
      val = '$raw Washroom';
    }
    return PropertyHighlightItem(
      icon: Icons.bathtub_outlined,
      value: val,
      fieldKey: 'washroom',
    );
  }

  PropertyHighlightItem? landUse({
    bool defaultCommercialFallback = false,
    bool defaultIndustrialFallback = false,
  }) {
    String raw = _str([
      'permittedLandUse',
      'landUse',
      'zoning',
      'landUseType',
    ]);
    if (raw.isEmpty) {
      if (defaultIndustrialFallback &&
          model.propertyType.toLowerCase().contains('industrial')) {
        raw = 'Industrial';
      } else if (defaultCommercialFallback &&
          (model.propertyType.toLowerCase().contains('commercial') ||
              model.isCommercial)) {
        raw = 'Commercial';
      }
    }
    if (raw.isEmpty) return null;
    return PropertyHighlightItem(
      icon: Icons.description_outlined,
      value: raw,
      fieldKey: 'land_use',
    );
  }

  PropertyHighlightItem? roadAccess() {
    final raw = _str(['roadAccess', 'approachRoad', 'highwayAccess']);
    if (raw.isEmpty) return null;
    return PropertyHighlightItem(
      icon: Icons.add_road_rounded,
      value: raw,
      fieldKey: 'road_access',
    );
  }

  PropertyHighlightItem? ceilingHeight({bool labelForClearHeight = false}) {
    final raw = _str([
      'clearHeight',
      'ceilingHeight',
      'warehouseCeilingHeight',
    ]);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    String val;
    if (lower.contains('height')) {
      val = raw;
    } else if (lower.contains('ft') || lower.contains('m')) {
      val = '$raw Height';
    } else {
      val = '$raw ft Height';
    }
    return PropertyHighlightItem(
      icon: Icons.height_rounded,
      value: val,
      fieldKey: labelForClearHeight ? 'clear_height' : 'ceiling_height',
    );
  }

  PropertyHighlightItem? loadingBays() {
    final raw = _str([
      'loadingBays',
      'loadingDocks',
      'warehouseLoadingDocks',
    ]);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    final n = int.tryParse(raw);
    String val;
    if (n != null) {
      if (n <= 0) return null;
      val = n == 1 ? '1 Loading Bay' : '$n Loading Bays';
    } else if (lower.contains('bay') || lower.contains('dock')) {
      val = raw;
    } else {
      val = '$raw Loading Bays';
    }
    return PropertyHighlightItem(
      icon: Icons.warehouse_outlined,
      value: val,
      fieldKey: 'loading_bays',
    );
  }

  PropertyHighlightItem? truckAccess() {
    final b = _bool(['truckAccess', 'truckContainerAccess']);
    if (b == true) {
      return const PropertyHighlightItem(
        icon: Icons.local_shipping_outlined,
        value: 'Truck Access',
        fieldKey: 'truck_access',
      );
    }
    final raw = _str(['truckAccess', 'truckContainerAccess']);
    if (raw.isNotEmpty && b != false) {
      return PropertyHighlightItem(
        icon: Icons.local_shipping_outlined,
        value: raw.toLowerCase().contains('truck') ? raw : 'Truck Access',
        fieldKey: 'truck_access',
      );
    }
    if (_hasAmenityOrTagKeyword(['truck', 'trailer', 'loading'])) {
      return const PropertyHighlightItem(
        icon: Icons.local_shipping_outlined,
        value: 'Truck Access',
        fieldKey: 'truck_access',
      );
    }
    return null;
  }

  PropertyHighlightItem? flooring() {
    final raw = _str(['flooringType', 'flooring', 'warehouseFlooring']);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    final val = lower.contains('floor') ? raw : '$raw Flooring';
    return PropertyHighlightItem(
      icon: Icons.grid_view_outlined,
      value: val,
      fieldKey: 'flooring',
    );
  }

  PropertyHighlightItem? powerSupply() {
    final raw = _str([
      'powerSupply',
      'powerLoad',
      'warehousePowerLoad',
    ]);
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    final val = lower.contains('power') ||
            lower.contains('kw') ||
            lower.contains('kva') ||
            lower.contains('phase')
        ? raw
        : '$raw Power';
    return PropertyHighlightItem(
      icon: Icons.bolt_rounded,
      value: val,
      fieldKey: 'power_supply',
    );
  }

  PropertyHighlightItem? powerAvailability() {
    final pLoad = _str(['powerLoad', 'powerSupply']);
    if (pLoad.isNotEmpty) {
      return PropertyHighlightItem(
        icon: Icons.bolt_rounded,
        value: pLoad.toLowerCase().contains('power') ? pLoad : '$pLoad Power',
        fieldKey: 'power_availability',
      );
    }
    final b = _bool(['powerAvailable', 'powerAvailability']);
    if (b == true) {
      return const PropertyHighlightItem(
        icon: Icons.bolt_rounded,
        value: 'Power Available',
        fieldKey: 'power_availability',
      );
    }
    final s = _str(['powerAvailability']);
    if (s.isNotEmpty && b != false) {
      return PropertyHighlightItem(
        icon: Icons.bolt_rounded,
        value: s,
        fieldKey: 'power_availability',
      );
    }
    if (_hasAmenityOrTagKeyword(['power', 'electricity'])) {
      return const PropertyHighlightItem(
        icon: Icons.bolt_rounded,
        value: 'Power Available',
        fieldKey: 'power_availability',
      );
    }
    return null;
  }

  PropertyHighlightItem? waterAvailability() {
    final b = _bool(['waterAvailable', 'waterAvailability']);
    if (b == true) {
      return const PropertyHighlightItem(
        icon: Icons.water_drop_outlined,
        value: 'Water Available',
        fieldKey: 'water_availability',
      );
    }
    final raw = _str(['waterAvailability', 'waterSupply']);
    if (raw.isNotEmpty && b != false) {
      return PropertyHighlightItem(
        icon: Icons.water_drop_outlined,
        value: raw.toLowerCase().contains('water') ? raw : '$raw Water',
        fieldKey: 'water_availability',
      );
    }
    if (_hasAmenityOrTagKeyword(['water'])) {
      return const PropertyHighlightItem(
        icon: Icons.water_drop_outlined,
        value: 'Water Available',
        fieldKey: 'water_availability',
      );
    }
    return null;
  }

  PropertyHighlightItem? internet() {
    final raw = _str(['internet', 'wifi', 'internetSpeed']);
    if (raw.isNotEmpty && _bool(['internet', 'wifi']) != false) {
      return PropertyHighlightItem(
        icon: Icons.wifi_rounded,
        value: raw.toLowerCase() == 'yes' || raw.toLowerCase() == 'available'
            ? 'High-speed Wi-Fi'
            : raw,
        fieldKey: 'internet',
      );
    }
    if (_bool(['internet', 'wifi', 'highSpeedWifi']) == true ||
        _hasAmenityOrTagKeyword(['wi-fi', 'wifi', 'internet'])) {
      return const PropertyHighlightItem(
        icon: Icons.wifi_rounded,
        value: 'High-speed Wi-Fi',
        fieldKey: 'internet',
      );
    }
    return null;
  }

  PropertyHighlightItem? access24x7() {
    final b = _bool(['access24x7', '24x7Access', 'twentyFourSevenAccess']);
    if (b == true ||
        _hasAmenityOrTagKeyword(['24x7', '24×7', '24/7', '24 x 7'])) {
      return const PropertyHighlightItem(
        icon: Icons.schedule_rounded,
        value: '24×7 Access',
        fieldKey: 'access_24x7',
      );
    }
    return null;
  }

  // ---------------- Small String Helpers ----------------

  String _cleanDimNumber(String input) {
    return input.replaceAll(RegExp(r'\s*(ft|feet|m|meter).*', caseSensitive: false), '').trim();
  }

  String _ordinal(int number) {
    final mod100 = number % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${number}th';
    switch (number % 10) {
      case 1:
        return '${number}st';
      case 2:
        return '${number}nd';
      case 3:
        return '${number}rd';
      default:
        return '${number}th';
    }
  }
}
