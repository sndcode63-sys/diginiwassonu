import '../../../core/widgets/app_toast.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/buyer_home_controller.dart';
import '../models/property_model.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/app_adaptive_back_button.dart';
import 'compare_properties_screen.dart';
import 'select_city_screen.dart';

class SavedPropertiesScreen extends StatelessWidget {
  SavedPropertiesScreen({super.key});

  final BuyerHomeController controller = Get.find<BuyerHomeController>();

  // Selection state for side-by-side comparison
  final RxMap<String, bool> _comparedSelectionMap = <String, bool>{}.obs;

  // Sort & Quick Filter states
  final RxString _sortOption = 'Recently Saved'.obs;
  final RxString _selectedLocality = 'All Localities'.obs;

  // Full Filter states
  final RxnString _filterTransactionType = RxnString();
  final RxnString _filterCategory = RxnString();
  final RxnString _filterPropertyType = RxnString();
  final RxList<String> _filterBhks = <String>[].obs;
  final RxnString _filterFurnishing = RxnString();
  final RxString _filterCity = ''.obs;
  final Rxn<num> _filterMinPrice = Rxn<num>();
  final Rxn<num> _filterMaxPrice = Rxn<num>();
  final RxBool _filterVerifiedOnly = false.obs;

  static const int _minCompareCount = 2;

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _deepGreen = Color(0xFF063B30);
  static const Color _navy = Color(0xFF0B1B2E);
  static const Color _muted = Color(0xFF5B6B7C);
  static const Color _softGreen = Color(0xFFE8F3EF);

  int get _selectedCount =>
      _comparedSelectionMap.values.where((selected) => selected == true).length;

  bool get _isAnyAdvancedFilterActive =>
      _filterTransactionType.value != null ||
          _filterCategory.value != null ||
          _filterPropertyType.value != null ||
          _filterBhks.isNotEmpty ||
          _filterFurnishing.value != null ||
          _filterCity.value.trim().isNotEmpty ||
          _filterMinPrice.value != null ||
          _filterMaxPrice.value != null ||
          _filterVerifiedOnly.value == true;

  String _getPropertyId(dynamic item) {
    if (item is PropertyModel && item.id.isNotEmpty) return item.id;
    if (item is Map) {
      if (item['property'] is Map) {
        final p = item['property'];
        for (final key in ['_id', 'id', 'propertyId', 'propertyCode']) {
          final val = p[key]?.toString();
          if (val != null && val.trim().isNotEmpty) return val.trim();
        }
      }
      if (item['propertySnapshot'] is Map) {
        final snap = item['propertySnapshot'];
        for (final key in ['_id', 'id', 'propertyId', 'propertyCode']) {
          final val = snap[key]?.toString();
          if (val != null && val.trim().isNotEmpty) return val.trim();
        }
      }
      for (final key in ['propertyId', 'propertyCode', '_id', 'id']) {
        final val = item[key]?.toString();
        if (val != null && val.trim().isNotEmpty) return val.trim();
      }
    }
    final model = PropertyModel.fromDynamic(item);
    if (model.id.isNotEmpty) return model.id;
    if (model.propertyCode.isNotEmpty) return model.propertyCode;
    return 'prop_${identityHashCode(item)}';
  }

  void _openComparisonScreen(BuildContext context, List<dynamic> savedList) {
    final selectedItems = savedList.where((item) {
      final id = _getPropertyId(item);
      return id.isNotEmpty && _comparedSelectionMap[id] == true;
    }).toList();

    if (selectedItems.length < _minCompareCount) {
      AppToast.showWarning('Please select at least 2 properties to compare.');
      return;
    }

    Get.to(() => ComparePropertiesScreen(comparedProperties: selectedItems));
  }

  void _toggleCompareAll(List<dynamic> savedList) {
    final bool selectAll = _selectedCount != savedList.length;
    for (var item in savedList) {
      final id = _getPropertyId(item);
      if (id.isNotEmpty) {
        _comparedSelectionMap[id] = selectAll;
      }
    }
  }

  void _clearAllFilters() {
    _selectedLocality.value = 'All Localities';
    _filterTransactionType.value = null;
    _filterCategory.value = null;
    _filterPropertyType.value = null;
    _filterBhks.clear();
    _filterFurnishing.value = null;
    _filterCity.value = '';
    _filterMinPrice.value = null;
    _filterMaxPrice.value = null;
    _filterVerifiedOnly.value = false;
  }

  Future<String?> _getBuyerId() async {
    String? buyerId = await StorageService.instance.buyerId;
    if (buyerId == null || buyerId.isEmpty) {
      buyerId = await StorageService.instance.userId;
    }
    if (buyerId == null || buyerId.isEmpty) {
      final userJson = await SecureStorageService.instance.getUserData();
      if (userJson != null && userJson.isNotEmpty) {
        try {
          final userMap = jsonDecode(userJson) as Map<String, dynamic>;
          buyerId = userMap['id']?.toString() ??
              userMap['_id']?.toString() ??
              userMap['buyerId']?.toString();
        } catch (_) {}
      }
    }
    return buyerId;
  }

  dynamic _propertyDataOf(dynamic item) {
    return (item is Map && item['propertySnapshot'] != null)
        ? item['propertySnapshot']
        : (item is Map && item['property'] != null ? item['property'] : item);
  }

  DateTime? _savedDateOf(dynamic item) {
    dynamic raw;
    if (item is Map) {
      raw = item['createdAt'] ?? item['savedAt'] ?? item['updatedAt'];
      if (raw == null) {
        final propertyData = _propertyDataOf(item);
        if (propertyData is Map) {
          raw = propertyData['createdAt'] ?? propertyData['savedAt'];
        }
      }
    }
    if (raw == null) return null;
    try {
      return DateTime.parse(raw.toString());
    } catch (_) {
      return null;
    }
  }

  String _localityOf(dynamic item) {
    final model = PropertyModel.fromDynamic(item);
    if (model.locality.isNotEmpty && model.locality != 'Unknown') {
      return model.locality;
    }
    if (model.city.isNotEmpty && model.city != 'Unknown') {
      return model.city;
    }
    if (model.address.isNotEmpty && model.address != 'Unknown') {
      return model.address;
    }
    final propertyData = _propertyDataOf(item);
    final locality = (propertyData is Map)
        ? (propertyData['locality'] ?? propertyData['city'] ?? propertyData['address'])
            ?.toString()
            .trim()
        : null;
    return (locality == null || locality.isEmpty) ? 'Unknown' : locality;
  }

  num? _priceOf(dynamic item) {
    final model = PropertyModel.fromDynamic(item);
    if (model.priceAmount != null && model.priceAmount! > 0) {
      return model.priceAmount;
    }
    final propertyData = _propertyDataOf(item);
    final raw = (propertyData is Map) ? propertyData['price'] : null;
    if (raw == null) return null;
    return num.tryParse(raw.toString());
  }

  String _formatShortCurrency(num amount) {
    if (amount >= 10000000) {
      return '₹${(amount / 10000000).toStringAsFixed(2)} Cr';
    } else if (amount >= 100000) {
      return '₹${(amount / 100000).toStringAsFixed(1)} L';
    } else if (amount >= 1000) {
      return '₹${(amount / 1000).toStringAsFixed(0)}K';
    }
    return '₹${amount.toStringAsFixed(0)}';
  }

  List<String> _availableLocalities(List<dynamic> savedList) {
    final Set<String> localities = {};
    for (var item in savedList) {
      localities.add(_localityOf(item));
    }
    final sorted = localities.toList()..sort();
    return ['All Localities', ...sorted];
  }

  List<dynamic> _applyFiltersAndSort(List<dynamic> savedList) {
    List<dynamic> result = List<dynamic>.from(savedList);

    if (_selectedLocality.value != 'All Localities') {
      result = result
          .where((item) => _localityOf(item) == _selectedLocality.value)
          .toList();
    }

    if (_filterTransactionType.value != null) {
      final tFilter = _filterTransactionType.value!.toLowerCase();
      result = result.where((item) {
        final model = PropertyModel.fromDynamic(item);
        if (model.transactionType.toLowerCase() == tFilter) return true;
        final propertyData = _propertyDataOf(item);
        final t = (propertyData is Map)
            ? propertyData['transactionType']?.toString()
            : null;
        return t?.toLowerCase() == tFilter;
      }).toList();
    }

    if (_filterCategory.value != null) {
      final cFilter = _filterCategory.value!.toLowerCase();
      result = result.where((item) {
        final model = PropertyModel.fromDynamic(item);
        if (model.category.toLowerCase().contains(cFilter)) return true;
        final propertyData = _propertyDataOf(item);
        final c =
        (propertyData is Map) ? propertyData['category']?.toString() : null;
        return c?.toLowerCase().contains(cFilter) ?? false;
      }).toList();
    }

    if (_filterPropertyType.value != null) {
      final ptFilter = _filterPropertyType.value!.toLowerCase();
      result = result.where((item) {
        final model = PropertyModel.fromDynamic(item);
        if (model.propertyType.toLowerCase().contains(ptFilter)) return true;
        final propertyData = _propertyDataOf(item);
        final pt = (propertyData is Map)
            ? propertyData['propertyType']?.toString()
            : null;
        return pt?.toLowerCase().contains(ptFilter) ?? false;
      }).toList();
    }

    if (_filterBhks.isNotEmpty) {
      result = result.where((item) {
        final model = PropertyModel.fromDynamic(item);
        final bhkVal = model.bedrooms.toLowerCase().trim();
        return _filterBhks.any((sel) => bhkVal.contains(sel.toLowerCase()));
      }).toList();
    }

    if (_filterFurnishing.value != null) {
      final fFilter = _filterFurnishing.value!.toLowerCase();
      result = result.where((item) {
        final model = PropertyModel.fromDynamic(item);
        return model.furnishing.toLowerCase().contains(fFilter);
      }).toList();
    }

    if (_filterCity.value.trim().isNotEmpty) {
      final query = _filterCity.value.trim().toLowerCase();
      result = result.where((item) {
        final model = PropertyModel.fromDynamic(item);
        final city = model.city.toLowerCase();
        final address = model.address.toLowerCase();
        final locality = model.locality.toLowerCase();
        final location = model.formattedLocation.toLowerCase();

        String rawCity = '';
        String rawAddress = '';
        String rawLocality = '';
        if (item is Map) {
          final prop = item['property'] is Map ? item['property'] : null;
          final snap =
          item['propertySnapshot'] is Map ? item['propertySnapshot'] : null;
          rawCity = (prop?['city'] ?? snap?['city'] ?? item['city'])
              ?.toString()
              .toLowerCase() ??
              '';
          rawAddress = (prop?['address'] ?? snap?['address'] ?? item['address'])
              ?.toString()
              .toLowerCase() ??
              '';
          rawLocality =
              (prop?['locality'] ?? snap?['locality'] ?? item['locality'])
                  ?.toString()
                  .toLowerCase() ??
                  '';
        }

        return city.contains(query) ||
            address.contains(query) ||
            locality.contains(query) ||
            location.contains(query) ||
            rawCity.contains(query) ||
            rawAddress.contains(query) ||
            rawLocality.contains(query);
      }).toList();
    }

    if (_filterMinPrice.value != null) {
      result = result.where((item) {
        final price = _priceOf(item);
        return price != null && price >= _filterMinPrice.value!;
      }).toList();
    }

    if (_filterMaxPrice.value != null) {
      result = result.where((item) {
        final price = _priceOf(item);
        return price != null && price <= _filterMaxPrice.value!;
      }).toList();
    }

    if (_filterVerifiedOnly.value == true) {
      result = result.where((item) {
        final model = PropertyModel.fromDynamic(item);
        if (model.isVerified) return true;
        final propertyData = _propertyDataOf(item);
        final status = (propertyData is Map)
            ? propertyData['propertyVerificationStatus']?.toString()
            : null;
        return status?.toLowerCase() == 'verified';
      }).toList();
    }

    final bool anyDateAvailable =
    savedList.any((item) => _savedDateOf(item) != null);

    if (anyDateAvailable) {
      result.sort((a, b) {
        final da = _savedDateOf(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final db = _savedDateOf(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return _sortOption.value == 'Recently Saved'
            ? db.compareTo(da)
            : da.compareTo(db);
      });
    } else {
      if (_sortOption.value == 'Recently Saved') {
        result = result.reversed.toList();
      }
    }

    return result;
  }

  void _openFilterSheet(BuildContext context, List<dynamic> savedList) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SavedFilterBottomSheet(
        initialTransactionType: _filterTransactionType.value,
        initialCategory: _filterCategory.value,
        initialPropertyType: _filterPropertyType.value,
        initialBhks: _filterBhks.toList(),
        initialFurnishing: _filterFurnishing.value,
        initialCity: _filterCity.value,
        initialMinPrice: _filterMinPrice.value,
        initialMaxPrice: _filterMaxPrice.value,
        initialVerifiedOnly: _filterVerifiedOnly.value,
        onReset: _clearAllFilters,
        onApply: ({
          required String? transactionType,
          required String? category,
          required String? propertyType,
          required List<String> bhks,
          required String? furnishing,
          required String city,
          required num? minPrice,
          required num? maxPrice,
          required bool verifiedOnly,
        }) {
          _filterTransactionType.value = transactionType;
          _filterCategory.value = category;
          _filterPropertyType.value = propertyType;
          _filterBhks.assignAll(bhks);
          _filterFurnishing.value = furnishing;
          _filterCity.value = city;
          _filterMinPrice.value = minPrice;
          _filterMaxPrice.value = maxPrice;
          _filterVerifiedOnly.value = verifiedOnly;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (controller.bottomNavIndex.value == 3) return;
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFB),
        appBar: _buildTopAppBar(context),
        body: SafeArea(
          top: false,
          bottom: true,
          child: Obx(() {
            if (controller.savedPropertiesLoading.value) {
              return const SavedPropertyShimmer();
            }

            final savedList = controller.savedPropertiesList;

            if (savedList.isEmpty) {
              return AppEmptyState(
                type: EmptyStateType.saved,
                title: 'No Saved Properties Yet',
                message:
                'Tap the heart icon on any property to save it here for quick access and side-by-side comparison.',
                actionLabel: 'Explore Properties',
                onAction: () => controller.changeBottomNavIndex(0),
              );
            }

            final displayList = _applyFiltersAndSort(savedList);
            // This screen is a tab inside the buyer home shell when the Saved
            // tab is active. It can also be pushed as a standalone page from
            // Niwas AI, where no bottom nav is present.
            final inTabShell = controller.bottomNavIndex.value == 3;

            return Stack(
              children: [
                SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    16.w,
                    12.h,
                    16.w,
                    inTabShell ? AppLayout.tabNavClearance : AppLayout.pageBottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(context, savedList, displayList),
                      SizedBox(height: 12.h),
                      _buildAiPortfolioInsight(displayList),
                      SizedBox(height: 16.h),
                      if (displayList.isEmpty)
                        _buildNoMatchState()
                      else
                        ...displayList.asMap().entries.map(
                              (entry) => StaggeredItemEntrance(
                            index: entry.key,
                            child: _buildSavedPropertyCard(
                                context, entry.value),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_selectedCount >= _minCompareCount)
                  Positioned(
                    left: 16.w,
                    right: 16.w,
                    bottom: 24.h,
                    child: _buildComparisonBar(context, displayList),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildNoMatchState() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 24.h),
      child: AppEmptyState(
        type: EmptyStateType.search,
        imageSize: 90,
        title: 'No Matching Saved Properties',
        message:
        'No saved properties match your active filters or selected locality.',
        actionLabel: 'Clear All Filters',
        onAction: _clearAllFilters,
      ),
    );
  }

  PreferredSizeWidget _buildTopAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: _green,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_deepGreen, _green],
          ),
        ),
      ),
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leadingWidth: 38.w + 20.w,
      leading: Padding(
        padding: EdgeInsets.only(left: 10.w),
        child: AppAdaptiveBackButton(
          color: Colors.white,
          onPressed: () {
            if (controller.bottomNavIndex.value == 3) {
              controller.changeBottomNavIndex(0);
            } else if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Get.back();
            }
          },
        ),
      ),
      title: Text(
        'Saved Properties',
        style: GoogleFonts.poppins(
          fontSize: 17.sp,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      centerTitle: true,
      actions: [
        SizedBox(width: 10.w),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, List<dynamic> savedList,
      List<dynamic> displayList) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(
                        () => Text(
                      displayList.length == savedList.length
                          ? '${savedList.length} Properties Saved'
                          : '${displayList.length} of ${savedList.length} Saved',
                      style: GoogleFonts.poppins(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    'Curated wishlist • Tap checkbox to compare',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5.sp,
                      color: _muted,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: () => _toggleCompareAll(displayList),
              borderRadius: BorderRadius.circular(20.r),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 7.h),
                decoration: BoxDecoration(
                  color: _navy,
                  borderRadius: BorderRadius.circular(20.r),
                  boxShadow: [
                    BoxShadow(
                      color: _navy.withValues(alpha: 0.16),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.compare_arrows_rounded,
                        color: Colors.white, size: 14.sp),
                    SizedBox(width: 4.w),
                    Obx(
                          () => Text(
                        _selectedCount == displayList.length &&
                            displayList.isNotEmpty
                            ? 'Deselect'
                            : 'Compare All (${displayList.length})',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          child: Row(
            children: [
              _buildSortDropdownChip(),
              SizedBox(width: 8.w),
              _buildLocalityDropdownChip(savedList),
              SizedBox(width: 8.w),
              _buildCityDropdownChip(context),
              SizedBox(width: 8.w),
              _buildFiltersChip(context, savedList),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSortDropdownChip() {
    return PopupMenuButton<String>(
      onSelected: (value) => _sortOption.value = value,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      itemBuilder: (context) => [
        _popupMenuItem('Recently Saved', Icons.history_rounded),
        _popupMenuItem('Oldest Saved', Icons.hourglass_bottom_rounded),
      ],
      child: Obx(() => _dropdownChipContent(
        _sortOption.value,
        active: _sortOption.value != 'Recently Saved',
      )),
    );
  }

  Widget _buildLocalityDropdownChip(List<dynamic> savedList) {
    return PopupMenuButton<String>(
      onSelected: (value) => _selectedLocality.value = value,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      itemBuilder: (context) => _availableLocalities(savedList)
          .map((locality) =>
          _popupMenuItem(locality, Icons.location_on_outlined))
          .toList(),
      child: Obx(() => _dropdownChipContent(
        _selectedLocality.value == 'All Localities'
            ? 'Locality'
            : _selectedLocality.value,
        active: _selectedLocality.value != 'All Localities',
      )),
    );
  }

  Widget _buildCityDropdownChip(BuildContext context) {
    return Obx(() {
      final city = _filterCity.value.trim();
      final bool hasCity = city.isNotEmpty;
      final Color borderColor =
      hasCity ? _green : const Color(0xFFCBD5E1);
      final Color bgColor = hasCity ? _softGreen : Colors.white;
      final Color textColor = hasCity ? _green : const Color(0xFF334155);
      final Color iconColor = hasCity ? _green : const Color(0xFF64748B);

      return Container(
        padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                final selectedCity = await Get.to<String>(
                        () => SelectCityScreen(selectedCity: city));
                if (selectedCity != null) {
                  _filterCity.value = selectedCity;
                }
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_city_outlined,
                      size: 13.5.sp, color: iconColor),
                  SizedBox(width: 4.w),
                  Text(
                    hasCity ? city : 'City',
                    style: GoogleFonts.poppins(
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
            if (hasCity) ...[
              SizedBox(width: 6.w),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _filterCity.value = '',
                child: Icon(Icons.close_rounded, size: 14.sp, color: textColor),
              ),
            ] else ...[
              SizedBox(width: 4.w),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  final selectedCity = await Get.to<String>(
                          () => SelectCityScreen(selectedCity: city));
                  if (selectedCity != null) {
                    _filterCity.value = selectedCity;
                  }
                },
                child: Icon(Icons.keyboard_arrow_down_rounded,
                    size: 14.sp, color: iconColor),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _buildFiltersChip(BuildContext context, List<dynamic> savedList) {
    return GestureDetector(
      onTap: () => _openFilterSheet(context, savedList),
      child: Obx(() {
        final active = _isAnyAdvancedFilterActive;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: active ? _softGreen : Colors.white,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(
                color: active ? _green : const Color(0xFFCBD5E1)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune_rounded,
                  size: 13.5.sp,
                  color: active ? _green : const Color(0xFF64748B)),
              SizedBox(width: 4.w),
              Text(
                active ? 'Filters •' : 'Filters',
                style: GoogleFonts.poppins(
                  fontSize: 11.sp,
                  fontWeight: FontWeight.w600,
                  color: active ? _green : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  PopupMenuItem<String> _popupMenuItem(String label, IconData icon) {
    return PopupMenuItem<String>(
      value: label,
      child: Row(
        children: [
          Icon(icon, size: 15.sp, color: _green),
          SizedBox(width: 8.w),
          Text(
            label,
            style: GoogleFonts.poppins(fontSize: 12.sp, color: _navy),
          ),
        ],
      ),
    );
  }

  Widget _dropdownChipContent(String label, {bool active = false}) {
    final Color borderColor =
    active ? _green : const Color(0xFFCBD5E1);
    final Color bgColor = active ? _softGreen : Colors.white;
    final Color textColor = active ? _green : const Color(0xFF334155);
    final Color iconColor = active ? _green : const Color(0xFF64748B);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          SizedBox(width: 4.w),
          Icon(Icons.keyboard_arrow_down_rounded, size: 14.sp, color: iconColor),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  //  DYNAMIC NIWAS AI PORTFOLIO INSIGHT
  // ---------------------------------------------------------------
  Widget _buildAiPortfolioInsight(List<dynamic> displayList) {
    num total = 0;
    int validCount = 0;
    final Map<String, int> locFreq = {};

    for (final item in displayList) {
      final p = _priceOf(item);
      if (p != null && p > 0) {
        total += p;
        validCount++;
      }
      final loc = _localityOf(item);
      if (loc != 'Unknown') {
        locFreq[loc] = (locFreq[loc] ?? 0) + 1;
      }
    }

    final avgText =
    validCount > 0 ? _formatShortCurrency(total / validCount) : '—';
    String topLoc = '';
    if (locFreq.isNotEmpty) {
      final sorted = locFreq.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      topLoc = sorted.first.key;
    }

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE8F7F2), Color(0xFFD6EFE7)],
        ),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: _green.withValues(alpha: 0.28),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: _green.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(7.r),
            decoration: const BoxDecoration(
              color: _green,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.auto_awesome_rounded,
                color: Colors.white, size: 14.sp),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Niwas AI Saved Portfolio Insight',
                        style: GoogleFonts.poppins(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w800,
                          color: _deepGreen,
                        ),
                      ),
                    ),
                    if (validCount > 0)
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 8.w, vertical: 2.5.h),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          'Avg. $avgText',
                          style: GoogleFonts.poppins(
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w800,
                            color: _green,
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 3.h),
                Text(
                  topLoc.isNotEmpty
                      ? 'Top locality in your wishlist is $topLoc. Select any 2+ homes to compare specs side-by-side.'
                      : 'Review your saved properties and schedule free site visits directly with verified agents.',
                  style: GoogleFonts.poppins(
                    fontSize: 10.5.sp,
                    color: const Color(0xFF28433D),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  //  SAVED PROPERTY CARD
  // ---------------------------------------------------------------
  Widget _buildSavedPropertyCard(BuildContext context, dynamic item) {
    final model = PropertyModel.fromDynamic(item);
    final propertyData = model.toJson();
    final propertyId = _getPropertyId(item);
    final title = model.title;
    final rawLocation = model.formattedLocation.trim();
    final location = rawLocation.isNotEmpty
        ? rawLocation
        : (model.pincode.isNotEmpty ? 'Pin: ${model.pincode}' : 'Location not specified');
    final price = model.formattedPrice;
    final imageUrl = model.primaryImageUrl;
    final txType = model.transactionType.isNotEmpty
        ? model.transactionType
        : (model.category.isNotEmpty ? model.category : 'Buy');

    return Obx(() {
      final bool isCompared = _comparedSelectionMap[propertyId] ?? false;

      return Container(
        margin: EdgeInsets.only(bottom: 16.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          border: Border.all(
            color: isCompared ? _green : const Color(0xFFE6ECF0),
            width: isCompared ? 1.8 : 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x160A5C4A),
              blurRadius: 22,
              spreadRadius: -4,
              offset: Offset(0, 9),
            ),
            BoxShadow(
              color: Color(0x0A0B1B2E),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                GestureDetector(
                  onTap: () {
                    Get.toNamed(
                      AppRoutes.propertyDetails,
                      arguments: {'property': propertyData},
                    );
                  },
                  child: ImageCase(
                    url: imageUrl,
                    width: double.infinity,
                    height: 170.h,
                    fit: BoxFit.cover,
                    borderRadius:
                    BorderRadius.vertical(top: Radius.circular(17.r)),
                  ),
                ),
                Positioned(
                  top: 10.h,
                  left: 10.w,
                  child: Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(20.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_outlined,
                            size: 11.5.sp, color: _green),
                        SizedBox(width: 3.w),
                        Text(
                          'Verified',
                          style: GoogleFonts.poppins(
                            fontSize: 9.5.sp,
                            fontWeight: FontWeight.w700,
                            color: _green,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 10.h,
                  left: 10.w,
                  child: Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.5.h),
                    decoration: BoxDecoration(
                      color: _navy.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      txType.toUpperCase(),
                      style: GoogleFonts.poppins(
                        fontSize: 9.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
                // Heart Icon - Tap to Unsave
                Positioned(
                  top: 10.h,
                  right: 10.w,
                  child: GestureDetector(
                    onTap: () async {
                      final buyerId = await _getBuyerId();
                      if (buyerId != null &&
                          buyerId.isNotEmpty &&
                          propertyId.isNotEmpty) {
                        await controller.toggleSaveProperty(buyerId, propertyId);
                      }
                    },
                    child: Container(
                      width: 34.w,
                      height: 34.w,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.favorite_rounded,
                          color: Color(0xFFE11D48),
                          size: 17,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                            color: _navy,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        price,
                        style: GoogleFonts.poppins(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w800,
                          color: _green,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3.h),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 13.sp, color: _muted),
                      SizedBox(width: 3.w),
                      Expanded(
                        child: Text(
                          location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5.sp,
                            color: _muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  GestureDetector(
                    onTap: () {
                      _comparedSelectionMap[propertyId] = !isCompared;
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 10.w, vertical: 7.h),
                      decoration: BoxDecoration(
                        color: isCompared
                            ? _softGreen
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(
                          color: isCompared
                              ? _green.withValues(alpha: 0.4)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 18.w,
                            height: 18.w,
                            decoration: BoxDecoration(
                              color: isCompared ? _green : Colors.white,
                              borderRadius: BorderRadius.circular(5.r),
                              border: Border.all(
                                color: isCompared
                                    ? _green
                                    : const Color(0xFF94A3B8),
                                width: 1.5,
                              ),
                            ),
                            child: isCompared
                                ? Icon(Icons.check_rounded,
                                size: 13.sp, color: Colors.white)
                                : null,
                          ),
                          SizedBox(width: 8.w),
                          Text(
                            isCompared
                                ? 'Selected for Comparison'
                                : 'Add to Compare',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5.sp,
                              fontWeight: isCompared
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isCompared
                                  ? _green
                                  : const Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Get.toNamed(
                          AppRoutes.propertyDetails,
                          arguments: {'property': propertyData},
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r)),
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'View Details',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(width: 5.w),
                          Icon(Icons.arrow_forward_rounded, size: 15.sp),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildComparisonBar(BuildContext context, List<dynamic> savedList) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30.r),
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: _green.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(6.w),
            decoration: const BoxDecoration(
              color: _softGreen,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.balance_rounded, color: _green, size: 16.sp),
          ),
          SizedBox(width: 8.w),
          Text(
            '$_selectedCount Selected',
            style: GoogleFonts.poppins(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w700,
              color: _navy,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => _comparedSelectionMap.clear(),
            style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 8.w),
              minimumSize: const Size(0, 32),
            ),
            child: Text(
              'Clear',
              style: GoogleFonts.poppins(
                fontSize: 11.5.sp,
                fontWeight: FontWeight.w600,
                color: _muted,
              ),
            ),
          ),
          SizedBox(width: 4.w),
          ElevatedButton(
            onPressed: _selectedCount >= _minCompareCount
                ? () => _openComparisonScreen(context, savedList)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF94A3B8),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 9.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24.r),
              ),
              elevation: 0,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 13.sp, color: Colors.white),
                SizedBox(width: 5.w),
                Text(
                  'Compare',
                  style: GoogleFonts.poppins(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 4.w),
                Icon(Icons.arrow_forward_rounded,
                    size: 13.sp, color: Colors.white),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// Filter Bottom Sheet
// =====================================================================
class _SavedFilterBottomSheet extends StatefulWidget {
  final String? initialTransactionType;
  final String? initialCategory;
  final String? initialPropertyType;
  final List<String> initialBhks;
  final String? initialFurnishing;
  final String initialCity;
  final num? initialMinPrice;
  final num? initialMaxPrice;
  final bool initialVerifiedOnly;
  final VoidCallback onReset;
  final void Function({
  required String? transactionType,
  required String? category,
  required String? propertyType,
  required List<String> bhks,
  required String? furnishing,
  required String city,
  required num? minPrice,
  required num? maxPrice,
  required bool verifiedOnly,
  }) onApply;

  const _SavedFilterBottomSheet({
    required this.initialTransactionType,
    required this.initialCategory,
    required this.initialPropertyType,
    required this.initialBhks,
    required this.initialFurnishing,
    required this.initialCity,
    required this.initialMinPrice,
    required this.initialMaxPrice,
    required this.initialVerifiedOnly,
    required this.onReset,
    required this.onApply,
  });

  @override
  State<_SavedFilterBottomSheet> createState() =>
      _SavedFilterBottomSheetState();
}

class _SavedFilterBottomSheetState extends State<_SavedFilterBottomSheet> {
  String? transactionType;
  String? category;
  String? propertyType;
  final Set<String> selectedBhk = {};
  String? furnishing;
  bool onlyVerified = false;
  late final TextEditingController cityController;
  late final TextEditingController minPriceController;
  late final TextEditingController maxPriceController;

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _ink = Color(0xFF10222B);
  static const Color _muted = Color(0xFF5E7076);
  static const Color _softGreen = Color(0xFFE3F1ED);

  @override
  void initState() {
    super.initState();
    transactionType = widget.initialTransactionType;
    category = widget.initialCategory;
    propertyType = widget.initialPropertyType;
    selectedBhk.addAll(widget.initialBhks);
    furnishing = widget.initialFurnishing;
    onlyVerified = widget.initialVerifiedOnly;
    cityController = TextEditingController(text: widget.initialCity);
    minPriceController =
        TextEditingController(text: widget.initialMinPrice?.toString() ?? '');
    maxPriceController =
        TextEditingController(text: widget.initialMaxPrice?.toString() ?? '');
  }

  @override
  void dispose() {
    cityController.dispose();
    minPriceController.dispose();
    maxPriceController.dispose();
    super.dispose();
  }

  List<String> _getPropertyTypeOptions() {
    switch (category) {
      case 'Residential':
        return [
          'Flat',
          'House',
          'Villa',
          'Builder Floor',
          'Studio',
          'Penthouse',
          'Duplex'
        ];
      case 'Commercial':
        return [
          'Office',
          'Shop',
          'Showroom',
          'Commercial Building',
          'Restaurant Space',
          'Hotel'
        ];
      case 'Plot':
      case 'Plot & Land':
        return [
          'Residential Plot',
          'Commercial Plot',
          'Industrial Plot',
          'Mixed-use Plot'
        ];
      case 'Agricultural':
        return ['Agricultural Land', 'Farmhouse', 'Plantation'];
      case 'Industrial':
        return ['Warehouse/Godown', 'Factory', 'Industrial Shed'];
      case 'PG / Co-living':
        return ['PG', 'Co-living', 'Shared Accommodation'];
      default:
        return ['Flat', 'House', 'Villa', 'Plot'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final availablePropertyTypes = _getPropertyTypeOptions();

    return SafeArea(
      top: false,
      bottom: true,
      child: Container(
        height: MediaQuery.of(context).size.height * 0.85,
        padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                width: 42.w,
                height: 4.h,
                margin: EdgeInsets.only(bottom: 12.h),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4.r),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Filter Saved Properties',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        color: _ink)),
                TextButton(
                  onPressed: () {
                    setState(() {
                      transactionType = null;
                      category = null;
                      propertyType = null;
                      selectedBhk.clear();
                      furnishing = null;
                      onlyVerified = false;
                      cityController.clear();
                      minPriceController.clear();
                      maxPriceController.clear();
                    });
                    widget.onReset();
                  },
                  child: Text('Reset',
                      style: GoogleFonts.plusJakartaSans(
                          color: _green,
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const Divider(height: 1, color: Color(0xFFEEF2F1)),
            Expanded(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.symmetric(vertical: 14.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Transaction Type',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w800,
                            color: _ink)),
                    SizedBox(height: 8.h),
                    Row(
                      children: ['Buy', 'Rent', 'Lease'].map((t) {
                        final selected = transactionType == t;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4.w),
                            child: GestureDetector(
                              onTap: () => setState(
                                      () => transactionType = selected ? null : t),
                              child: Container(
                                padding: EdgeInsets.symmetric(vertical: 11.h),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected ? _green : Colors.white,
                                  borderRadius: BorderRadius.circular(14.r),
                                  border: Border.all(
                                      color: selected
                                          ? _green
                                          : const Color(0xFFE2E8F0)),
                                ),
                                child: Text(t,
                                    style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w700,
                                        color:
                                        selected ? Colors.white : _ink)),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 18.h),
                    Text('Category',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w800,
                            color: _ink)),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: [
                        'Residential',
                        'Commercial',
                        'Plot',
                        'Agricultural',
                        'Industrial',
                        'PG / Co-living'
                      ].map((c) {
                        final selected = category == c;
                        return _chip(c, selected, () {
                          setState(() {
                            category = selected ? null : c;
                            propertyType = null;
                          });
                        });
                      }).toList(),
                    ),
                    SizedBox(height: 18.h),
                    if (category != null) ...[
                      Text('Property Type',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w800,
                              color: _ink)),
                      SizedBox(height: 8.h),
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: availablePropertyTypes.map((pt) {
                          final selected = propertyType == pt;
                          return _chip(pt, selected, () {
                            setState(
                                    () => propertyType = selected ? null : pt);
                          });
                        }).toList(),
                      ),
                      SizedBox(height: 18.h),
                    ],
                    if (category == 'Residential' || category == null) ...[
                      Text('Bedrooms (BHK)',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.w800,
                              color: _ink)),
                      SizedBox(height: 8.h),
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: [
                          'Studio',
                          '1 BHK',
                          '2 BHK',
                          '3 BHK',
                          '4 BHK',
                          '5+ BHK'
                        ].map((bhk) {
                          final selected = selectedBhk.contains(bhk);
                          return _chip(bhk, selected, () {
                            setState(() {
                              if (selected) {
                                selectedBhk.remove(bhk);
                              } else {
                                selectedBhk.add(bhk);
                              }
                            });
                          });
                        }).toList(),
                      ),
                      SizedBox(height: 18.h),
                    ],
                    Text('City',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w800,
                            color: _ink)),
                    SizedBox(height: 8.h),
                    InkWell(
                      onTap: () async {
                        final chosen = await Get.to<String>(() =>
                            SelectCityScreen(selectedCity: cityController.text));
                        if (chosen != null) {
                          setState(() => cityController.text = chosen);
                        }
                      },
                      child: IgnorePointer(
                        child: TextField(
                          controller: cityController,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w600,
                              color: _ink),
                          decoration: InputDecoration(
                            hintText: 'Select city',
                            hintStyle: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5.sp, color: _muted),
                            filled: true,
                            fillColor: const Color(0xFFF8F9FA),
                            prefixIcon: Icon(Icons.location_on_outlined,
                                color: _green, size: 20.sp),
                            suffixIcon: Icon(
                                Icons.keyboard_arrow_right_rounded,
                                color: _muted,
                                size: 20.sp),
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12.w, vertical: 10.h),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14.r),
                                borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0))),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 18.h),
                    Text('Price Range',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w800,
                            color: _ink)),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: minPriceController,
                            keyboardType: TextInputType.number,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: _ink),
                            decoration: InputDecoration(
                              hintText: 'Min',
                              hintStyle: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.sp, color: _muted),
                              filled: true,
                              fillColor: const Color(0xFFF8F9FA),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12.w, vertical: 10.h),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10.r)),
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Text('to',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: _muted)),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: TextField(
                            controller: maxPriceController,
                            keyboardType: TextInputType.number,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: _ink),
                            decoration: InputDecoration(
                              hintText: 'Max',
                              hintStyle: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.sp, color: _muted),
                              filled: true,
                              fillColor: const Color(0xFFF8F9FA),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12.w, vertical: 10.h),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10.r)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 18.h),
                    Text('Furnishing Status',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5.sp,
                            fontWeight: FontWeight.w800,
                            color: _ink)),
                    SizedBox(height: 8.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: [
                        'Unfurnished',
                        'Semi-furnished',
                        'Fully-furnished'
                      ].map((f) {
                        final selected = furnishing == f;
                        return _chip(f, selected, () {
                          setState(() => furnishing = selected ? null : f);
                        });
                      }).toList(),
                    ),
                    SizedBox(height: 18.h),
                    Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 14.w, vertical: 10.h),
                      decoration: BoxDecoration(
                          color: _softGreen,
                          borderRadius: BorderRadius.circular(16.r)),
                      child: Row(
                        children: [
                          Icon(Icons.verified_user_outlined,
                              color: _green, size: 20.sp),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Verified Only',
                                    style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w700,
                                        color: _ink)),
                                Text('Show physically verified saved items',
                                    style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11.sp, color: _muted)),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: onlyVerified,
                            activeTrackColor: _green,
                            onChanged: (v) =>
                                setState(() => onlyVerified = v),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),
                  ],
                ),
              ),
            ),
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
                      widget.onApply(
                        transactionType: transactionType,
                        category: category,
                        propertyType: propertyType,
                        bhks: selectedBhk.toList(),
                        furnishing: furnishing,
                        city: cityController.text.trim(),
                        minPrice: num.tryParse(minPriceController.text.trim()),
                        maxPrice: num.tryParse(maxPriceController.text.trim()),
                        verifiedOnly: onlyVerified,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r)),
                      elevation: 0,
                    ),
                    child: Text('Apply Filters',
                        style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.sp)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: selected ? _softGreen : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
              color: selected ? _green : const Color(0xFFE2E8F0),
              width: selected ? 1.5 : 1),
        ),
        child: Text(
          label,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 12.sp,
              color: selected ? _green : _ink,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
    );
  }
}