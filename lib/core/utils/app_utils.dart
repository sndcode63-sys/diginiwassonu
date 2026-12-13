String formatPrice(dynamic priceValue) => formatRealEstatePrice(priceValue);

/// Formats real estate property price into clean Indian currency denominations
/// (Cr, L, K) with precise decimal points and rental extensions (/ mo).
String formatRealEstatePrice(
  dynamic priceValue, {
  String? title,
  bool isRent = false,
}) {
  if (priceValue == null) return '';

  if (priceValue is Map) {
    final amount = priceValue['amount'] ??
        priceValue['price'] ??
        priceValue['expectedPrice'] ??
        priceValue['value'];
    if (amount == null) return '';
    priceValue = amount;
  }

  String priceStr = priceValue.toString().trim();
  if (priceStr.isEmpty ||
      priceStr == 'null' ||
      priceStr.toLowerCase() == 'n/a' ||
      priceStr.toLowerCase() == 'negotiable' ||
      priceStr == '0') {
    return '';
  }

  final isRental = isRent ||
      (title != null &&
          (title.toLowerCase().contains('rent') ||
              title.toLowerCase().contains('lease') ||
              title.toLowerCase().contains('pg')));
  final suffix = isRental ? ' / mo' : '';

  // Clean currency symbols, commas, and labels
  String clean = priceStr
      .replaceAll('₹', '')
      .replaceAll('INR', '')
      .replaceAll('Rs.', '')
      .replaceAll('Rs', '')
      .replaceAll(',', '')
      .trim();

  // If already contains denomination (Cr, L, K, etc.)
  final unitMatch = RegExp(
    r'^([\d\.]+)\s*(cr|crore|crores|l|lac|lakh|lakhs|k|thousand)?',
    caseSensitive: false,
  ).firstMatch(clean);
  if (unitMatch != null) {
    final numVal = double.tryParse(unitMatch.group(1) ?? '');
    final unit = (unitMatch.group(2) ?? '').toLowerCase();

    if (numVal != null && numVal > 0) {
      if (unit.startsWith('cr')) {
        return '₹${numVal.toStringAsFixed(2)} Cr$suffix';
      } else if (unit.startsWith('l')) {
        if (numVal >= 100) {
          final cr = numVal / 100;
          return '₹${cr.toStringAsFixed(2)} Cr$suffix';
        }
        return '₹${numVal.toStringAsFixed(2)} L$suffix';
      } else if (unit.startsWith('k') || unit.startsWith('th')) {
        return '₹${numVal.toStringAsFixed(2)} K$suffix';
      }
    }
  }

  // Pure numeric parsing
  final numVal = double.tryParse(clean);
  if (numVal != null && numVal > 0) {
    if (numVal >= 10000000) {
      final cr = numVal / 10000000;
      return '₹${cr.toStringAsFixed(2)} Cr$suffix';
    } else if (numVal >= 100000) {
      final lakh = numVal / 100000;
      if (lakh >= 100) {
        final cr = lakh / 100;
        return '₹${cr.toStringAsFixed(2)} Cr$suffix';
      }
      return '₹${lakh.toStringAsFixed(2)} L$suffix';
    } else if (numVal >= 1000) {
      final k = numVal / 1000;
      return '₹${k.toStringAsFixed(2)} K$suffix';
    }
    return '₹${numVal.toStringAsFixed(0)}$suffix';
  }

  return '₹$clean$suffix';
}

String formatPropertyLocation({
  String? locality,
  String? city,
  String? address,
  dynamic distanceKm,
  bool? sameCity,
  String fallback = '',
}) {
  final hasLoc = locality != null && locality.trim().isNotEmpty && locality.trim() != 'null';
  final hasCity = city != null && city.trim().isNotEmpty && city.trim() != 'null';

  if (hasLoc && hasCity) {
    if (locality.trim().toLowerCase() == city.trim().toLowerCase()) {
      return city.trim();
    }
    return '${locality.trim()}, ${city.trim()}';
  } else if (hasLoc) {
    return locality.trim();
  } else if (hasCity) {
    return city.trim();
  }

  if (address != null && address.trim().isNotEmpty && address.trim() != 'null') {
    return address.trim();
  }

  if (distanceKm != null) {
    final d = num.tryParse(distanceKm.toString());
    if (d != null) {
      return '${d.toStringAsFixed(1)} km away';
    }
  }

  return fallback;
}

String formatBedrooms(
  dynamic bedrooms, {
  String? category,
  dynamic bathrooms,
  String? propertyType,
  String? title,
}) {
  final cat = (category ?? '').toString().trim().toLowerCase();
  final pType = (propertyType ?? '').toString().trim().toLowerCase();
  final t = (title ?? '').toString().trim().toLowerCase();

  if (cat.contains('plot') ||
      cat.contains('land') ||
      pType.contains('plot') ||
      pType.contains('land') ||
      t.contains('plot') ||
      t.contains('land')) {
    return 'Plot';
  }
  if (cat.contains('commercial') ||
      cat.contains('office') ||
      cat.contains('shop') ||
      pType.contains('commercial') ||
      pType.contains('office') ||
      pType.contains('shop') ||
      t.contains('commercial') ||
      t.contains('office') ||
      t.contains('shop')) {
    return 'Commercial';
  }

  final bStr = bedrooms?.toString().trim();
  if (bStr != null && bStr.isNotEmpty && bStr != 'null' && bStr != '0') {
    return bStr.toLowerCase().contains('bhk') ? bStr : '$bStr BHK';
  }

  final bathStr = bathrooms?.toString().trim();
  if (bathStr != null && bathStr.isNotEmpty && bathStr != 'null' && bathStr != '0') {
    return '$bathStr Bath';
  }

  if (cat.isNotEmpty && cat != 'null' && cat != 'residential') {
    return category!.toString().trim();
  }

  return '';
}

String formatFurnishing(dynamic furnishing, {String fallback = 'Ready to Move'}) {
  if (furnishing == null) return fallback;
  if (furnishing is Map) {
    final status = furnishing['status'] ?? furnishing['name'];
    if (status != null && status.toString().trim().isNotEmpty && status.toString() != 'null') {
      return status.toString().trim();
    }
  }
  final str = furnishing.toString().trim();
  if (str.isEmpty || str == 'null') return fallback;
  return str;
}

