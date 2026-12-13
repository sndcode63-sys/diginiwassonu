class PropertyAiDescriptionResult {
  const PropertyAiDescriptionResult({
    required this.title,
    required this.description,
    required this.propertyDataJson,
  });

  final String title;
  final String description;
  final Map<String, dynamic> propertyDataJson;
}

class PropertyAiDescriptionHelper {
  static PropertyAiDescriptionResult generate({
    required String listingType,
    required String buildingType,
    required String propertyType,
    required String city,
    String? locality,
    num? areaValue,
    String? areaType,
    String? areaUnit,
    String? bhk,
    String? bathrooms,
    String? balconies,
    String? floor,
    String? totalFloors,
    String? facing,
    String? furnishing,
    num? priceAmount,
    String? rentalFrequency,
    num? maintenanceAmount,
    bool maintenanceIncluded = false,
    String? securityDepositType,
    num? securityDepositAmount,
    String? availability,
    String? possessionStatus,
    bool negotiable = false,
    String? dimensions,
    String? roadWidth,
    bool cornerPlot = false,
    String? workstations,
    String? cabins,
    String? pantryType,
    String? washrooms,
    int? coveredParking,
    String? frontage,
    String? ceilingHeight,
    String? truckAccess,
    String? loadingDocks,
    String? powerLoad,
    String? pgAvailableFor,
    String? pgRoomType,
    bool? pgFoodIncluded,
    bool privateGarden = false,
    bool privateTerrace = false,
    String? carPorch,
  }) {
    final isRent = listingType.toLowerCase().contains('rent') ||
        listingType.toLowerCase().contains('lease');
    final isCommercial = buildingType.toLowerCase().contains('commercial');
    final pLower = propertyType.toLowerCase();

    final isPlot = pLower.contains('plot') || pLower.contains('land');
    final isVilla = pLower.contains('villa') ||
        pLower.contains('independent house') ||
        pLower.contains('house');
    final isPenthouse = pLower.contains('penthouse');
    final isPg = pLower.contains('pg') ||
        pLower.contains('studio') ||
        pLower.contains('1 rk') ||
        pLower.contains('1rk');
    final isOffice = pLower.contains('office');
    final isShop = pLower.contains('shop') ||
        pLower.contains('booth') ||
        pLower.contains('showroom') ||
        pLower.contains('retail');
    final isWarehouse = pLower.contains('warehouse') ||
        pLower.contains('godown') ||
        pLower.contains('industrial');

    final cleanLoc = (locality ?? '').trim();
    final cleanCity = city.trim();
    final place = [cleanLoc, cleanCity].where((e) => e.isNotEmpty).join(', ');

    final num? confirmedDeposit = (securityDepositType ?? '')
            .toLowerCase()
            .contains('zero')
        ? 0
        : (securityDepositAmount != null && securityDepositAmount > 0
            ? securityDepositAmount
            : null);

    final propertyDataJson = <String, dynamic>{
      'listing_type': isRent ? 'rent' : 'sell',
      'building_type': isCommercial ? 'commercial' : 'residential',
      'property_type': propertyType.trim(),
      'locality': cleanLoc.isNotEmpty ? cleanLoc : null,
      'city': cleanCity.isNotEmpty ? cleanCity : null,
      'area': (areaValue != null && areaValue > 0) ? areaValue : null,
      'area_type': (areaType ?? '').trim().isNotEmpty ? areaType!.trim() : null,
      'area_unit': (areaUnit ?? '').trim().isNotEmpty ? areaUnit!.trim() : null,
      if (!isPlot && !isCommercial) ...{
        'bhk': (bhk ?? '').trim().isNotEmpty ? bhk!.trim() : null,
        'bathrooms':
            (bathrooms ?? '').trim().isNotEmpty ? bathrooms!.trim() : null,
        'balconies':
            (balconies ?? '').trim().isNotEmpty ? balconies!.trim() : null,
      },
      'floor': (floor ?? '').trim().isNotEmpty ? floor!.trim() : null,
      'total_floors':
          (totalFloors ?? '').trim().isNotEmpty ? totalFloors!.trim() : null,
      'facing': (facing ?? '').trim().isNotEmpty ? facing!.trim() : null,
      if (!isPlot)
        'furnishing':
            (furnishing ?? '').trim().isNotEmpty ? furnishing!.trim() : null,
      if (isRent) ...{
        'monthly_rent':
            (priceAmount != null && priceAmount > 0) ? priceAmount : null,
        'rent_frequency': (rentalFrequency ?? '').trim().isNotEmpty
            ? rentalFrequency!.trim()
            : null,
        'security_deposit': confirmedDeposit,
        'maintenance': (maintenanceAmount != null && maintenanceAmount > 0)
            ? maintenanceAmount
            : null,
        'availability':
            (availability ?? '').trim().isNotEmpty ? availability!.trim() : null,
      } else ...{
        'asking_price':
            (priceAmount != null && priceAmount > 0) ? priceAmount : null,
        'negotiable': negotiable,
        'possession_status': (possessionStatus ?? '').trim().isNotEmpty
            ? possessionStatus!.trim()
            : null,
      },
      if (isPlot) ...{
        'dimensions':
            (dimensions ?? '').trim().isNotEmpty ? dimensions!.trim() : null,
        'road_width':
            (roadWidth ?? '').trim().isNotEmpty ? roadWidth!.trim() : null,
        'corner_plot': cornerPlot,
      },
      if (isOffice) ...{
        'workstations':
            (workstations ?? '').trim().isNotEmpty ? workstations!.trim() : null,
        'cabins': (cabins ?? '').trim().isNotEmpty ? cabins!.trim() : null,
        'pantry':
            (pantryType ?? '').trim().isNotEmpty ? pantryType!.trim() : null,
        'washrooms':
            (washrooms ?? '').trim().isNotEmpty ? washrooms!.trim() : null,
      },
    };

    // Build Title (<= 90 chars)
    final titleParts = <String>[];
    if (!isPlot && !isCommercial && (bhk ?? '').trim().isNotEmpty) {
      titleParts.add(bhk!.trim());
    } else if ((areaValue != null && areaValue > 0)) {
      titleParts.add('${_fmtNum(areaValue)} ${areaUnit ?? 'Sq. Ft.'}');
    }
    if (!isPlot &&
        !isCommercial &&
        (furnishing ?? '').trim().isNotEmpty &&
        furnishing!.toLowerCase() != 'unfurnished') {
      titleParts.add(furnishing.trim());
    }
    if (isPlot && cornerPlot) {
      titleParts.add('Corner');
    }
    titleParts.add(propertyType.trim().isNotEmpty ? propertyType.trim() : 'Property');
    titleParts.add(isRent ? (isCommercial ? 'for Lease' : 'for Rent') : 'for Sale');
    if (place.isNotEmpty) {
      titleParts.add('in $place');
    }

    String title = titleParts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (title.length > 90 && cleanLoc.isNotEmpty && cleanCity.isNotEmpty) {
      title = title.replaceFirst('in $place', 'in $cleanCity');
    }
    if (title.length > 90) {
      title = '${title.substring(0, 87).trimRight()}...';
    }

    // Build Description (40-100 words using only confirmed values)
    final sentences = <String>[];
    final facingStr = (facing ?? '').trim().isNotEmpty && facing != 'Select'
        ? '${facing!.trim().toLowerCase()}-facing'
        : '';
    final furnStr = !isPlot &&
            (furnishing ?? '').trim().isNotEmpty &&
            furnishing != 'Select'
        ? furnishing!.trim().toLowerCase()
        : '';
    final inPlace = place.isNotEmpty ? ' in $place' : '';

    if (isPlot) {
      final areaText = (areaValue != null && areaValue > 0)
          ? '${_fmtNum(areaValue)} ${areaUnit ?? 'Sq. Ft.'} '
          : '';
      final cornerText = cornerPlot ? 'corner ' : '';
      final fText = facingStr.isNotEmpty ? '$facingStr ' : '';
      final label = isCommercial ? 'commercial plot' : 'residential plot';
      var s1 = 'This $areaText$fText$cornerText$label$inPlace';
      final plotSpecs = <String>[];
      if ((dimensions ?? '').trim().isNotEmpty) {
        plotSpecs.add('measures ${dimensions!.trim()}');
      }
      if ((roadWidth ?? '').trim().isNotEmpty) {
        plotSpecs.add('fronts a ${roadWidth!.trim()} ft wide road');
      }
      if (plotSpecs.isNotEmpty) {
        s1 += ' ${plotSpecs.join(' and ')}';
      }
      sentences.add('$s1.');
    } else if (isOffice) {
      final areaText = (areaValue != null && areaValue > 0)
          ? '${_fmtNum(areaValue)} ${areaUnit ?? 'Sq. Ft.'} '
          : '';
      var s1 = 'This $areaText${furnStr.isNotEmpty ? '$furnStr ' : ''}commercial office space$inPlace';
      if ((floor ?? '').trim().isNotEmpty) {
        s1 += ' is situated on the ${_ordinalFloor(floor!.trim())}';
      }
      sentences.add('$s1.');
      final officeSpecs = <String>[];
      if ((workstations ?? '').trim().isNotEmpty && workstations != '0') {
        officeSpecs.add('$workstations workstations');
      }
      if ((cabins ?? '').trim().isNotEmpty && cabins != '0') {
        officeSpecs.add('$cabins cabins');
      }
      if ((pantryType ?? '').trim().isNotEmpty &&
          pantryType!.toLowerCase() != 'none') {
        officeSpecs.add('${pantryType.toLowerCase()} pantry');
      }
      if ((washrooms ?? '').trim().isNotEmpty &&
          washrooms!.toLowerCase() != 'none') {
        officeSpecs.add('${washrooms.toLowerCase()} washrooms');
      }
      if (coveredParking != null && coveredParking > 0) {
        officeSpecs.add('$coveredParking covered parking');
      }
      if (officeSpecs.isNotEmpty) {
        sentences.add('It includes ${officeSpecs.join(', ')}.');
      }
    } else if (isShop) {
      final areaText = (areaValue != null && areaValue > 0)
          ? '${_fmtNum(areaValue)} ${areaUnit ?? 'Sq. Ft.'} '
          : '';
      var s1 = 'This $areaText${propertyType.trim().toLowerCase()}$inPlace';
      final shopSpecs = <String>[];
      if ((frontage ?? '').trim().isNotEmpty) {
        shopSpecs.add('offers ${frontage!.trim()} ft frontage');
      }
      if ((floor ?? '').trim().isNotEmpty) {
        shopSpecs.add('is located on the ${_ordinalFloor(floor!.trim())}');
      }
      if (shopSpecs.isNotEmpty) {
        s1 += ' ${shopSpecs.join(' and ')}';
      }
      sentences.add('$s1.');
    } else if (isWarehouse) {
      final areaText = (areaValue != null && areaValue > 0)
          ? '${_fmtNum(areaValue)} ${areaUnit ?? 'Sq. Ft.'} '
          : '';
      var s1 = 'This $areaText${propertyType.trim().toLowerCase()}$inPlace';
      final wSpecs = <String>[];
      if ((ceilingHeight ?? '').trim().isNotEmpty) {
        wSpecs.add('${ceilingHeight!.trim()} ft ceiling height');
      }
      if ((loadingDocks ?? '').trim().isNotEmpty && loadingDocks != '0') {
        wSpecs.add('$loadingDocks loading docks');
      }
      if ((powerLoad ?? '').trim().isNotEmpty) {
        wSpecs.add('${powerLoad!.trim()} power load');
      }
      if ((truckAccess ?? '').trim().isNotEmpty) {
        wSpecs.add('$truckAccess access');
      }
      if (wSpecs.isNotEmpty) {
        s1 += ' provides ${wSpecs.join(', ')}';
      }
      sentences.add('$s1.');
    } else if (isPg) {
      final occ = (pgAvailableFor ?? '').trim().isNotEmpty
          ? ' for ${pgAvailableFor!.trim()}'
          : '';
      final room = (pgRoomType ?? '').trim().isNotEmpty
          ? ' with ${pgRoomType!.trim().toLowerCase()} occupancy'
          : '';
      var s1 = 'This ${furnStr.isNotEmpty ? '$furnStr ' : ''}${propertyType.trim()}$occ$room$inPlace';
      if (pgFoodIncluded == true) {
        s1 += ' includes meal facilities';
      }
      sentences.add('$s1.');
    } else {
      // Apartment / Builder floor / Villa / Penthouse
      final leadAdjs = [facingStr, furnStr].where((s) => s.isNotEmpty).join(', ');
      final bhkStr = (bhk ?? '').trim().isNotEmpty ? '${bhk!.trim()} ' : '';
      final pName = propertyType.trim().isNotEmpty
          ? propertyType.trim().toLowerCase()
          : 'residence';
      var s1 = 'This ${leadAdjs.isNotEmpty ? '$leadAdjs ' : ''}$bhkStr$pName$inPlace';

      final indoorSpecs = <String>[];
      if ((bathrooms ?? '').trim().isNotEmpty && bathrooms != '0') {
        indoorSpecs.add('$bathrooms ${bathrooms == '1' ? 'bathroom' : 'bathrooms'}');
      }
      if ((balconies ?? '').trim().isNotEmpty && balconies != '0') {
        indoorSpecs.add('$balconies ${balconies == '1' ? 'balcony' : 'balconies'}');
      }
      if (areaValue != null && areaValue > 0) {
        final aLabel = (areaType ?? '').trim().isNotEmpty
            ? ' ${areaType!.trim().toLowerCase()}'
            : '';
        indoorSpecs.add('${_fmtNum(areaValue)} ${areaUnit ?? 'Sq. Ft.'}$aLabel');
      }
      if (indoorSpecs.isNotEmpty) {
        s1 += ' features ${indoorSpecs.join(', ')}';
      }
      sentences.add('$s1.');

      final floorAndPrivate = <String>[];
      if (!isVilla && (floor ?? '').trim().isNotEmpty) {
        final tot = (totalFloors ?? '').trim().isNotEmpty
            ? ' of $totalFloors floors'
            : '';
        floorAndPrivate.add('located on the ${_ordinalFloor(floor!.trim())}$tot');
      } else if (isVilla && (totalFloors ?? '').trim().isNotEmpty) {
        floorAndPrivate.add('built across $totalFloors floors');
      }
      if (isVilla || isPenthouse) {
        if (privateTerrace) floorAndPrivate.add('with a private terrace');
        if (privateGarden) floorAndPrivate.add('with a private garden');
        if ((carPorch ?? '').trim().isNotEmpty && carPorch != 'None') {
          floorAndPrivate.add('and $carPorch parking');
        }
      }
      if (floorAndPrivate.isNotEmpty) {
        final joined = floorAndPrivate.join(' ');
        sentences.add('${joined[0].toUpperCase()}${joined.substring(1)}.');
      }
    }

    // Listing terms sentence (Price / Rent)
    if (isRent) {
      final rentTerms = <String>[];
      if ((availability ?? '').trim().isNotEmpty) {
        rentTerms.add('available ${availability!.trim().toLowerCase()}');
      } else {
        rentTerms.add('available for rent');
      }
      if (priceAmount != null && priceAmount > 0) {
        final freq = (rentalFrequency ?? 'Per Month').toLowerCase();
        rentTerms.add('at ${_fmtCurrency(priceAmount)} $freq');
      }
      if (confirmedDeposit == 0) {
        rentTerms.add('with zero security deposit');
      } else if (confirmedDeposit != null && confirmedDeposit > 0) {
        rentTerms.add('with ${_fmtCurrency(confirmedDeposit)} security deposit');
      }
      if (maintenanceIncluded) {
        rentTerms.add('and maintenance included');
      } else if (maintenanceAmount != null && maintenanceAmount > 0) {
        rentTerms.add('plus ${_fmtCurrency(maintenanceAmount)} maintenance');
      }
      sentences.add('The property is ${rentTerms.join(' ')}.');
    } else {
      final saleTerms = <String>[];
      if ((possessionStatus ?? '').trim().isNotEmpty) {
        saleTerms.add(possessionStatus!.trim());
      }
      if (priceAmount != null && priceAmount > 0) {
        final neg = negotiable ? ' (negotiable)' : '';
        saleTerms.add('offered for sale at ${_fmtCurrency(priceAmount)}$neg');
      } else {
        saleTerms.add('available for sale');
      }
      sentences.add('It is ${saleTerms.join(', ')}.');
    }

    final description = sentences.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    return PropertyAiDescriptionResult(
      title: title,
      description: description,
      propertyDataJson: propertyDataJson,
    );
  }

  static String _fmtNum(num v) {
    if (v % 1 == 0) return v.toInt().toString();
    return v.toStringAsFixed(1);
  }

  static String _fmtCurrency(num amount) {
    if (amount >= 10000000) {
      final cr = amount / 10000000;
      return '₹${cr % 1 == 0 ? cr.toInt() : cr.toStringAsFixed(2)} Cr';
    }
    if (amount >= 100000) {
      final l = amount / 100000;
      return '₹${l % 1 == 0 ? l.toInt() : l.toStringAsFixed(2)} Lakh';
    }
    final s = amount.toInt().toString();
    if (s.length <= 3) return '₹$s';
    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final formattedRest = rest.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{2})+$)'),
      (m) => '${m[1]},',
    );
    return '₹$formattedRest,$last3';
  }

  static String _ordinalFloor(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('ground')) return 'ground floor';
    final n = int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));
    if (n == null) return '$raw floor';
    if (n == 0) return 'ground floor';
    if (n % 100 >= 11 && n % 100 <= 13) return '${n}th floor';
    switch (n % 10) {
      case 1:
        return '${n}st floor';
      case 2:
        return '${n}nd floor';
      case 3:
        return '${n}rd floor';
      default:
        return '${n}th floor';
    }
  }
}
