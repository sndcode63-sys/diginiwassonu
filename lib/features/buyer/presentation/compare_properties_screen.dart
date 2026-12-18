import '../../../core/config/app_config.dart';
import '../../../core/utils/app_layout.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/app_adaptive_back_button.dart';
import '../../../core/network/api_service.dart';
import '../data/home_repository.dart';
import '../data/niwas_ai_service.dart';
import '../models/property_model.dart';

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
  late List<dynamic> _properties;
  String? _aiComparisonText;
  bool _isAiComparing = false;

  final ScreenshotController _screenshotController = ScreenshotController();
  final ScrollController _cardsScrollController = ScrollController();
  final ScrollController _tableScrollController = ScrollController();
  bool _isSyncingScroll = false;

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _greenDark = Color(0xFF063B30);
  static const Color _greenSoft = Color(0xFFE8F3EF);
  static const Color _scaffoldBg = Color(0xFFF4F7F6);

  static const List<BoxShadow> _cardShadow = [
    BoxShadow(
      color: Color(0x12063B30),
      blurRadius: 24,
      spreadRadius: -4,
      offset: Offset(0, 10),
    ),
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  Map<String, dynamic> _normalizeProperty(dynamic raw) {
    return PropertyModel.fromDynamic(raw).toJson();
  }

  void _syncScroll(ScrollController source, ScrollController target) {
    if (_isSyncingScroll || !source.hasClients || !target.hasClients) return;
    final sourceMax = source.position.maxScrollExtent;
    final targetMax = target.position.maxScrollExtent;
    if (sourceMax <= 0 || targetMax <= 0) return;

    _isSyncingScroll = true;
    final ratio = (source.offset / sourceMax).clamp(0.0, 1.0);
    target.jumpTo(ratio * targetMax);
    _isSyncingScroll = false;
  }

  @override
  void initState() {
    super.initState();
    _properties = widget.comparedProperties.map((p) => _normalizeProperty(p)).toList();
    _cardsScrollController.addListener(
      () => _syncScroll(_cardsScrollController, _tableScrollController),
    );
    _tableScrollController.addListener(
      () => _syncScroll(_tableScrollController, _cardsScrollController),
    );
    _enrichPropertiesFromApi();
    _fetchAiComparison();
  }

  Future<void> _enrichPropertiesFromApi() async {
    if (_properties.isEmpty) return;
    final repo = HomeRepository(ApiService.instance);
    bool changed = false;

    await Future.wait(
      List.generate(_properties.length, (index) async {
        final cur = _properties[index];
        final m = PropertyModel.fromDynamic(cur);
        final lookupId = m.id.isNotEmpty
            ? m.id
            : (m.propertyCode.isNotEmpty ? m.propertyCode : '');
        if (lookupId.isEmpty) return;
        try {
          final fullData = await repo.getPropertyById(lookupId);
          if (fullData != null && fullData.isNotEmpty && mounted) {
            final merged = Map<String, dynamic>.from(
              cur is Map ? cur : <String, dynamic>{},
            );
            fullData.forEach((k, v) {
              if (v != null &&
                  !(v is String && v.trim().isEmpty) &&
                  !(v is List && v.isEmpty) &&
                  !(v is Map && v.isEmpty)) {
                merged[k] = v;
              }
            });
            if (index < _properties.length) {
              _properties[index] = _normalizeProperty(merged);
              changed = true;
            }
          }
        } catch (_) {}
      }),
    );

    if (changed && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _cardsScrollController.dispose();
    _tableScrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchAiComparison() async {
    if (_properties.isEmpty) return;
    setState(() {
      _isAiComparing = true;
    });

    try {
      final buffer = StringBuffer();
      buffer.writeln(
          'Please compare the following ${_properties.length} properties for a prospective home buyer or real estate investor:');
      for (int i = 0; i < _properties.length; i++) {
        final p = _properties[i];
        final title = p['title'] ?? p['name'] ?? 'Property ${i + 1}';
        final locality = p['locality'] ?? p['address'] ?? '';
        final city = p['city'] ?? '';
        final price = p['price']?.toString() ?? p['price_label'] ?? '';
        final bhk = (p['bedrooms'] ?? p['bhk'] ?? '').toString().trim();
        final area = (p['area'] ?? p['size'] ?? '').toString().trim();
        final propId = p['propertyCode'] ?? p['propertyId'] ?? p['property_id'] ?? '';

        buffer.writeln(
            '${i + 1}. $title (Code: $propId) in $locality, $city.'
                '${price.toString().isNotEmpty ? ' Price: ₹$price,' : ''}'
                '${bhk.isNotEmpty ? ' Configuration: $bhk BHK,' : ''}'
                '${area.isNotEmpty ? ' Area: $area.' : ''}');
      }
      buffer.writeln('\nPlease provide a clear 3-point comparative summary:');
      buffer.writeln('1. Price & Value: Which listing gives better value per sqft or fits budget better.');
      buffer.writeln('2. Locality & Amenities: Key locational / lifestyle differences.');
      buffer.writeln('3. Verdict: Clear recommendation on which property suits which buyer persona.');

      final response = await NiwasAiService.instance.sendChatMessage(
        message: buffer.toString(),
      );

      if (response['success'] == true && response['reply'] != null) {
        final reply = response['reply'].toString().trim();
        if (reply.isNotEmpty) {
          setState(() {
            _aiComparisonText = reply;
          });
          return;
        }
      }
      setState(() {
        _aiComparisonText = 'AI comparative insight is currently unavailable for these properties.';
      });
    } catch (_) {
      setState(() {
        _aiComparisonText = 'AI comparative insight is currently unavailable for these properties.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isAiComparing = false;
        });
      }
    }
  }

  void _removeProperty(int index) {
    setState(() {
      _properties.removeAt(index);
    });
    if (_properties.isNotEmpty) {
      _fetchAiComparison();
    }
  }

  Future<void> _shareComparison() async {
    if (_properties.isEmpty) return;

    try {
      final imageUint8List = await _screenshotController.capture(
        delay: const Duration(milliseconds: 300),
        pixelRatio: 2.5,
      );

      if (imageUint8List != null) {
        final directory = await getTemporaryDirectory();
        final imagePath = await File('${directory.path}/property_comparison.png').create();
        await imagePath.writeAsBytes(imageUint8List);

        await Share.shareXFiles(
          [XFile(imagePath.path)],
          text: 'Check out this property comparison table on DigiNiwas!\nExplore more properties on: ${AppConfig.websiteUrl}',
          subject: 'Property Comparison Table',
        );
      }
    } catch (e) {
      debugPrint('Error sharing comparison screenshot: $e');
    }
  }

  String _getTitle(dynamic item) => item['title'] ?? item['name'] ?? 'Property';

  String _getLocality(dynamic item) {
    final loc = PropertyModel.fromDynamic(item).formattedLocation;
    return loc.isNotEmpty ? loc : '-';
  }

  String _getPrice(dynamic item) {
    return PropertyModel.fromDynamic(item).formattedPrice;
  }

  String _getBhk(dynamic item) {
    return PropertyModel.fromDynamic(item).bhkLabel;
  }

  String _getArea(dynamic item) {
    final a = PropertyModel.fromDynamic(item).areaDisplay;
    return a.isNotEmpty ? a : '-';
  }

  String _getPossession(dynamic item) {
    return PropertyModel.fromDynamic(item).furnishingLabel;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildAppBar(context),
      body: SafeArea(
        top: false,
        bottom: true,
        child: _properties.isEmpty
            ? _buildEmptyState()
            : Screenshot(
          controller: _screenshotController,
          child: Container(
            color: _scaffoldBg,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: EdgeInsets.only(bottom: AppLayout.pageBottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeroAndPropertyCards(),
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionTitle('Specification Matrix'),
                        SizedBox(height: 10.h),
                        _buildComparisonTable(),
                        SizedBox(height: 20.h),
                        _buildAiInsightCard(),
                        SizedBox(height: 18.h),
                        _buildNeedHelpCard(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return BuyerAppBar(
      title: 'Compare Properties',
      actions: [
        if (_properties.isNotEmpty)
          Container(
            margin: EdgeInsets.only(right: 8.w),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(Icons.share_outlined, color: Colors.white, size: 19.sp),
              onPressed: _shareComparison,
            ),
          ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 15.sp,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
          decoration: BoxDecoration(
            color: _greenSoft,
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Text(
            '${_properties.length} Selected',
            style: GoogleFonts.poppins(
              fontSize: 10.sp,
              fontWeight: FontWeight.w700,
              color: _green,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroAndPropertyCards() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 86.h,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_greenDark, _green],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28.r)),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
          child: _buildPropertyCardsRow(),
        ),
      ],
    );
  }

  Widget _buildPropertyCardsRow() {
    if (_properties.length == 2) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _buildPropertyCardItem(_properties[0], 0)),
          SizedBox(width: 12.w),
          Expanded(child: _buildPropertyCardItem(_properties[1], 1)),
        ],
      );
    } else if (_properties.length == 1) {
      return Center(
        child: SizedBox(
          width: 0.62.sw,
          child: _buildPropertyCardItem(_properties[0], 0),
        ),
      );
    }

    return SingleChildScrollView(
      controller: _cardsScrollController,
      scrollDirection: Axis.horizontal,
      physics: const ClampingScrollPhysics(),
      clipBehavior: Clip.none,
      child: Row(
        children: List.generate(_properties.length, (index) {
          return Container(
            width: 162.w,
            margin: EdgeInsets.only(right: index == _properties.length - 1 ? 0 : 12.w),
            child: _buildPropertyCardItem(_properties[index], index),
          );
        }),
      ),
    );
  }

  Widget _buildPropertyCardItem(dynamic item, int index) {
    final title = _getTitle(item);
    final locality = _getLocality(item);
    final price = _getPrice(item);

    String? imageUrl;
    final images = item['images'] ??
        (item['media'] is Map ? (item['media']['images'] ?? item['media']['photos']) : null) ??
        item['photos'] ??
        item['gallery'];
    if (images is List && images.isNotEmpty) {
      imageUrl = images.first is Map
          ? (images.first['secure_url']?.toString() ??
          images.first['url']?.toString() ??
          images.first['imageUrl']?.toString() ??
          images.first['image']?.toString())
          : images.first?.toString();
    }
    if ((imageUrl == null || imageUrl.isEmpty) && item['image'] is String) {
      imageUrl = item['image'];
    }
    if ((imageUrl == null || imageUrl.isEmpty) && item['imageUrl'] is String) {
      imageUrl = item['imageUrl'];
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: _cardShadow,
      ),
      padding: EdgeInsets.all(9.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14.r),
                child: ImageCase(
                  url: imageUrl,
                  height: 108.h,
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
                    padding: EdgeInsets.all(5.r),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.48),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded, size: 12.sp, color: Colors.white),
                  ),
                ),
              ),
              Positioned(
                bottom: 6.h,
                left: 6.w,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded, size: 10.sp, color: _green),
                      SizedBox(width: 3.w),
                      Text(
                        'Verified',
                        style: GoogleFonts.poppins(
                          fontSize: 8.5.sp,
                          fontWeight: FontWeight.w600,
                          color: _green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 9.h),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 12.5.sp,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 2.h),
          Row(
            children: [
              Icon(Icons.location_on_rounded, size: 11.sp, color: _green),
              SizedBox(width: 2.w),
              Expanded(
                child: Text(
                  locality.isNotEmpty ? locality : '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 9.5.sp,
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Text(
            price,
            style: GoogleFonts.poppins(
              fontSize: 13.5.sp,
              fontWeight: FontWeight.w800,
              color: _green,
            ),
          ),
        ],
      ),
    );
  }

  String _formatAreaValue(dynamic area) {
    if (area == null) return '';
    final str = area.toString().trim();
    if (str.isEmpty || str == '0' || str.toLowerCase() == 'null') return '';
    final lower = str.toLowerCase();
    final hasUnit = lower.contains('sq') ||
        lower.contains('ft') ||
        lower.contains('yd') ||
        lower.contains('yard') ||
        lower.contains('acre') ||
        lower.contains('hect') ||
        lower.contains('gaj');
    return hasUnit ? str : '$str sq.ft';
  }

  String _formatMoney(String val, {String suffix = ''}) {
    final s = val.trim();
    if (s.isEmpty || s == '0' || s.toLowerCase() == 'null') return '';
    return s.startsWith('₹') ? '$s$suffix' : '₹$s$suffix';
  }

  Widget _buildComparisonTable() {
    final bool isTwo = _properties.length <= 2;
    final models = _properties.map((e) => PropertyModel.fromDynamic(e)).toList();

    final List<({
      IconData icon,
      String label,
      List<String> values,
      bool alwaysShow,
      bool isPrice,
      bool isVerified,
      bool isMultiLine,
    })> candidates = [
      (
        icon: Icons.apartment_rounded,
        label: 'Property Type',
        values: models.map((m) {
          final t = m.propertyType.isNotEmpty
              ? m.propertyType
              : (m.category.isNotEmpty ? m.category : m.bhkLabel);
          return t.isNotEmpty ? t : '—';
        }).toList(),
        alwaysShow: true,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.swap_horiz_rounded,
        label: 'Listing For',
        values: models.map((m) => m.transactionType).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.grid_view_rounded,
        label: 'Configuration',
        values: models.map((m) {
          final v = m.bhkLabel.trim();
          return v.isNotEmpty ? v : '—';
        }).toList(),
        alwaysShow: true,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.crop_square_rounded,
        label: 'Carpet Area',
        values: models.map((m) {
          final c = _formatAreaValue(m.carpetArea);
          if (c.isNotEmpty) return c;
          return m.areaDisplay.isNotEmpty ? m.areaDisplay : '—';
        }).toList(),
        alwaysShow: true,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.aspect_ratio_rounded,
        label: 'Super Built-up',
        values: models.map((m) => _formatAreaValue(m.superBuiltUpArea)).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.sell_rounded,
        label: 'Price',
        values: models.map((m) => m.formattedPrice).toList(),
        alwaysShow: true,
        isPrice: true,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.calculate_outlined,
        label: 'Price / Sq.Ft',
        values: models.map((m) => m.formattedPricePerSqft).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.calendar_today_rounded,
        label: 'Possession',
        values: models.map((m) {
          if (m.status.isNotEmpty && m.status.toLowerCase() != 'null') {
            return m.status;
          }
          return m.isReadyToMove ? 'Ready to Move' : 'Under Construction';
        }).toList(),
        alwaysShow: true,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.chair_outlined,
        label: 'Furnishing',
        values: models.map((m) => m.furnishingLabel).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.bathtub_outlined,
        label: 'Bathrooms',
        values: models.map((m) {
          final b = m.bathrooms?.toString().trim() ?? '';
          return (b.isNotEmpty && b != '0' && b.toLowerCase() != 'null') ? b : '';
        }).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.balcony_outlined,
        label: 'Balconies',
        values: models.map((m) {
          final b = m.balconies?.toString().trim() ?? '';
          return (b.isNotEmpty && b != '0' && b.toLowerCase() != 'null') ? b : '';
        }).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.layers_outlined,
        label: 'Floor',
        values: models.map((m) {
          final f = m.floorNo?.toString().trim() ?? '';
          final tf = m.totalFloors?.toString().trim() ?? '';
          if (f.isNotEmpty && f != '0' && f.toLowerCase() != 'null') {
            if (tf.isNotEmpty && tf != '0' && tf.toLowerCase() != 'null') {
              return '$f of $tf';
            }
            return f;
          }
          return '';
        }).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.explore_outlined,
        label: 'Facing',
        values: models.map((m) => m.facing).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.local_parking_outlined,
        label: 'Parking',
        values: models.map((m) => m.parking).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.build_outlined,
        label: 'Maintenance',
        values: models.map((m) => _formatMoney(m.maintenance, suffix: ' / mo')).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.account_balance_wallet_outlined,
        label: 'Booking Amt',
        values: models.map((m) => _formatMoney(m.bookingAmount)).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.business_outlined,
        label: 'Project',
        values: models.map((m) => m.projectName).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: true,
      ),
      (
        icon: Icons.engineering_outlined,
        label: 'Developer',
        values: models.map((m) => m.developerName).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: true,
      ),
      (
        icon: Icons.gavel_rounded,
        label: 'RERA',
        values: models.map((m) {
          if (m.reraNumber.isNotEmpty) return m.reraNumber;
          return m.hasRera ? 'Registered' : '';
        }).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: false,
      ),
      (
        icon: Icons.location_on_rounded,
        label: 'Locality',
        values: models.map((m) => m.formattedLocation).toList(),
        alwaysShow: true,
        isPrice: false,
        isVerified: false,
        isMultiLine: true,
      ),
      (
        icon: Icons.star_outline_rounded,
        label: 'Amenities',
        values: models.map((m) {
          if (m.amenities.isEmpty) return '';
          final shown = m.amenities.take(5).join(', ');
          return m.amenities.length > 5
              ? '$shown (+${m.amenities.length - 5} more)'
              : shown;
        }).toList(),
        alwaysShow: false,
        isPrice: false,
        isVerified: false,
        isMultiLine: true,
      ),
      (
        icon: Icons.verified_rounded,
        label: 'Verification',
        values: models.map((m) {
          final v = m.propertyVerificationStatus;
          return v.isNotEmpty ? v : 'Verified';
        }).toList(),
        alwaysShow: true,
        isPrice: false,
        isVerified: true,
        isMultiLine: false,
      ),
    ];

    final activeRows = candidates.where((row) {
      if (row.alwaysShow) return true;
      return row.values.any((v) => v.trim().isNotEmpty && v.trim() != '—');
    }).toList();

    final tableWidget = Column(
      children: List.generate(activeRows.length, (idx) {
        final row = activeRows[idx];
        final normalizedValues = row.values
            .map((v) => v.trim().isNotEmpty ? v.trim() : '—')
            .toList();
        return _buildTableRowItem(
          icon: row.icon,
          label: row.label,
          values: normalizedValues,
          isPrice: row.isPrice,
          isVerified: row.isVerified,
          isMultiLine: row.isMultiLine,
          isLast: idx == activeRows.length - 1,
          isTwoColumns: isTwo,
          rowIndex: idx,
        );
      }),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: _cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: isTwo
          ? tableWidget
          : SingleChildScrollView(
              controller: _tableScrollController,
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: tableWidget,
            ),
    );
  }

  Widget _buildTableRowItem({
    required IconData icon,
    required String label,
    required List<String> values,
    bool isPrice = false,
    bool isVerified = false,
    bool isMultiLine = false,
    bool isLast = false,
    bool isTwoColumns = true,
    required int rowIndex,
  }) {
    final bool isEven = rowIndex % 2 == 0;
    return Container(
      decoration: BoxDecoration(
        color: isEven ? const Color(0xFFFAFCFB) : Colors.white,
        border: Border(
          bottom: isLast ? BorderSide.none : const BorderSide(color: Color(0xFFF1F5F9), width: 1),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            SizedBox(
              width: 112.w,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 13.h),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(5.r),
                      decoration: BoxDecoration(
                        color: _greenSoft,
                        borderRadius: BorderRadius.circular(7.r),
                      ),
                      child: Icon(icon, size: 13.sp, color: _green),
                    ),
                    SizedBox(width: 7.w),
                    Expanded(
                      child: Text(
                        label,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5.sp,
                          color: const Color(0xFF334155),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(width: 1, color: const Color(0xFFF1F5F9)),
            if (isTwoColumns)
              ...List.generate(values.length, (i) {
                return Expanded(
                  child: Row(
                    children: [
                      if (i > 0) Container(width: 1, color: const Color(0xFFF1F5F9)),
                      Expanded(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 13.h),
                            child: _buildCellValue(
                              values[i],
                              isPrice: isPrice,
                              isVerified: isVerified,
                              isMultiLine: isMultiLine,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              })
            else
              ...List.generate(values.length, (i) {
                return Row(
                  children: [
                    if (i > 0) Container(width: 1, color: const Color(0xFFF1F5F9)),
                    SizedBox(
                      width: 145.w,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 13.h),
                          child: _buildCellValue(
                            values[i],
                            isPrice: isPrice,
                            isVerified: isVerified,
                            isMultiLine: isMultiLine,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildCellValue(
    String text, {
    bool isPrice = false,
    bool isVerified = false,
    bool isMultiLine = false,
  }) {
    if (isVerified) {
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
        decoration: BoxDecoration(
          color: _greenSoft,
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_rounded, size: 12.sp, color: _green),
            SizedBox(width: 4.w),
            Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 10.sp,
                fontWeight: FontWeight.w700,
                color: _green,
              ),
            ),
          ],
        ),
      );
    }

    return Text(
      text,
      textAlign: TextAlign.center,
      maxLines: isMultiLine ? 4 : 2,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.poppins(
        fontSize: isPrice ? 12.5.sp : 11.sp,
        fontWeight: isPrice ? FontWeight.w800 : FontWeight.w600,
        color: isPrice ? _green : const Color(0xFF1E293B),
      ),
    );
  }

  Widget _buildAiInsightCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: _cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_greenDark, _green],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _green.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 19.sp),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Niwas AI Insight',
                              style: GoogleFonts.poppins(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w800,
                                color: _green,
                              ),
                            ),
                            SizedBox(width: 6.w),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                color: _greenSoft,
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Text(
                                'SMART SUMMARY',
                                style: GoogleFonts.poppins(
                                  fontSize: 8.sp,
                                  fontWeight: FontWeight.w700,
                                  color: _green,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!_isAiComparing)
                          GestureDetector(
                            onTap: _fetchAiComparison,
                            child: Container(
                              padding: EdgeInsets.all(5.r),
                              decoration: const BoxDecoration(
                                color: _greenSoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.refresh_rounded, size: 15.sp, color: _green),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    if (_isAiComparing)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 6.h),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 14.w,
                              height: 14.w,
                              child: const CircularProgressIndicator(strokeWidth: 2, color: _green),
                            ),
                            SizedBox(width: 8.w),
                            Text(
                              'Evaluating properties with Niwas AI...',
                              style: GoogleFonts.poppins(
                                fontSize: 11.sp,
                                color: _green,
                                fontStyle: FontStyle.italic,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Text(
                        _aiComparisonText ?? 'Evaluating properties with Niwas AI...',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5.sp,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF1E293B),
                          height: 1.5,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          const Divider(color: Color(0xFFF1F5F9), thickness: 1, height: 1),
          SizedBox(height: 10.h),
          Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 12.sp, color: const Color(0xFF64748B)),
              SizedBox(width: 5.w),
              Expanded(
                child: Text(
                  'Use this guidance alongside official property documents & site inspection.',
                  style: GoogleFonts.poppins(
                    fontSize: 9.5.sp,
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNeedHelpCard() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: _cardShadow,
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(12.r),
            decoration: const BoxDecoration(
              color: _greenSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.support_agent_rounded, color: _green, size: 24.sp),
          ),
          SizedBox(height: 10.h),
          Text(
            'Need local expert help?',
            style: GoogleFonts.poppins(
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            'Connect with a verified DigiNiwas partner for layout verification, price negotiation & site visits.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 10.5.sp,
              color: const Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          SizedBox(height: 16.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                String? partnerPhone;
                for (final p in _properties) {
                  final phone = (p['partner'] is Map ? (p['partner'] as Map)['phone'] : null) ??
                      p['partnerPhone'] ??
                      p['contactNumber'];
                  if (phone != null && phone.toString().trim().isNotEmpty) {
                    partnerPhone = phone.toString().trim();
                    break;
                  }
                }
                if (partnerPhone != null && partnerPhone.isNotEmpty) {
                  final uri = Uri.parse('tel:$partnerPhone');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                } else {
                  Get.snackbar(
                    'Partner Support',
                    'Partner contact details will be shared once you request a site visit.',
                    snackPosition: SnackPosition.BOTTOM,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 13.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                elevation: 0,
                shadowColor: Colors.transparent,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Connect with DigiNiwas Partner',
                    style: GoogleFonts.poppins(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Icon(Icons.arrow_forward_rounded, size: 15.sp),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: EdgeInsets.all(16.w),
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 28.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22.r),
            boxShadow: _cardShadow,
          ),
          child: AppEmptyState(
            type: EmptyStateType.property,
            title: 'No Properties To Compare',
            message:
            'Select two or more properties from your saved wishlist or listings to compare features, price, and localities side by side.',
            actionLabel: 'Browse Saved Properties',
            onAction: () => Get.back(),
          ),
        ),
      ),
    );
  }
}