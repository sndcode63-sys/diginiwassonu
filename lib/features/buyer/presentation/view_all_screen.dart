import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/buyer_home_controller.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/utils/animation_utils.dart';
import '../../../core/utils/app_layout.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/app_adaptive_back_button.dart';
import '../data/view_all_repository.dart';
import '../models/cms_service_model.dart';
import 'widgets/servies_story_screen.dart';

enum ViewAllType { property, popularArea, agent, service }

class ViewAllScreen extends StatefulWidget {
  const ViewAllScreen({
    super.key,
    required this.title,
    required this.type,
    this.propertyItems = const [],
    this.areaItems = const [],
    this.agentItems = const [],
    this.serviceItems = const [],
    this.section,
    this.badgeLabel,
    this.badgeColor,
    this.onAgentTap,
    this.controller,
  });

  final String title;
  final ViewAllType type;
  final List<Map<String, dynamic>> propertyItems;
  final List<Map<String, dynamic>> areaItems;
  final List<dynamic> agentItems;
  final List<CmsServiceModel> serviceItems;
  final ViewAllSection? section;
  final String? badgeLabel;
  final Color? badgeColor;
  final void Function(BuildContext context, dynamic agent)? onAgentTap;
  final BuyerHomeController? controller;

  @override
  State<ViewAllScreen> createState() => _ViewAllScreenState();
}

class _ViewAllScreenState extends State<ViewAllScreen> {
  final ViewAllRepository _repository = ViewAllRepository();

  bool _isLoading = false;
  String? _error;
  List<Map<String, dynamic>> _fetchedItems = [];

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _greenDark = Color(0xFF063B30);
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

  bool get _usesSection => widget.section != null;

  @override
  void initState() {
    super.initState();
    if (_usesSection) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      var result = await _repository.fetchProperties(widget.section!);
      if (result.isEmpty && widget.section != ViewAllSection.recommended) {
        if (widget.type == ViewAllType.popularArea && widget.areaItems.isNotEmpty) {
          result = List<Map<String, dynamic>>.from(widget.areaItems);
        } else if (widget.type == ViewAllType.property && widget.propertyItems.isNotEmpty) {
          result = List<Map<String, dynamic>>.from(widget.propertyItems);
        }
      }
      if (widget.controller != null &&
          (widget.type == ViewAllType.property || widget.type == ViewAllType.popularArea)) {
        result = List<Map<String, dynamic>>.from(result);
        widget.controller!.filterAndSortByActiveLocation(result);
      }
      if (!mounted) return;
      setState(() {
        _fetchedItems = result;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      if (widget.type == ViewAllType.popularArea && widget.areaItems.isNotEmpty) {
        setState(() {
          _fetchedItems = widget.areaItems;
          _isLoading = false;
        });
        return;
      }
      if (widget.section != ViewAllSection.recommended &&
          widget.type == ViewAllType.property &&
          widget.propertyItems.isNotEmpty) {
        setState(() {
          _fetchedItems = widget.propertyItems;
          _isLoading = false;
        });
        return;
      }
      setState(() {
        _error = 'Could not load this list. Please try again.';
        _isLoading = false;
      });
    }
  }

  int get _count {
    if (_usesSection) return _fetchedItems.length;
    switch (widget.type) {
      case ViewAllType.property:
        return widget.propertyItems.length;
      case ViewAllType.popularArea:
        return widget.areaItems.length;
      case ViewAllType.agent:
        return widget.agentItems.length;
      case ViewAllType.service:
        return widget.serviceItems.length;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          Get.back();
        }
      },
      child: Scaffold(
        backgroundColor: _scaffoldBg,
        appBar: _buildAppBar(context),
        body: SafeArea(
          top: false,
          bottom: true,
          child: _buildBody(context),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: _green,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_greenDark, _green],
          ),
        ),
      ),
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leadingWidth: 48.w + 10.w,
      leading: Padding(
        padding: EdgeInsets.only(left: 10.w),
        child: AppAdaptiveBackButton(
          color: Colors.white,
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Get.back();
            }
          },
        ),
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          if (!_isLoading && _error == null && _count > 0) ...[
            SizedBox(width: 8.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Text(
                '$_count',
                style: GoogleFonts.poppins(
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
      centerTitle: true,
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const PropertyListShimmer();
    }
    if (_error != null) {
      return _buildErrorState();
    }
    if (_count == 0) {
      return _buildEmpty();
    }
    if (_usesSection) {
      return RefreshIndicator(
        color: _green,
        backgroundColor: Colors.white,
        onRefresh: _load,
        child: _buildVerticalList(context),
      );
    }
    return _buildVerticalList(context);
  }

  Widget _buildErrorState() {
    return Padding(
      padding: EdgeInsets.all(16.w),
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 28.h),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22.r),
            boxShadow: _cardShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(12.r),
                decoration: const BoxDecoration(
                  color: Color(0xFFFEE2E2),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.error_outline_rounded, color: const Color(0xFFC62828), size: 30.sp),
              ),
              SizedBox(height: 12.h),
              Text(
                _error ?? 'Something went wrong.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13.sp, color: const Color(0xFF64748B)),
              ),
              SizedBox(height: 16.h),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                onPressed: _load,
                child: Text(
                  'Retry',
                  style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    final type = widget.type == ViewAllType.agent
        ? EmptyStateType.agent
        : (widget.type == ViewAllType.popularArea
        ? EmptyStateType.locations
        : (widget.section == ViewAllSection.boosted
        ? EmptyStateType.boosted
        : (widget.section == ViewAllSection.newListings
        ? EmptyStateType.noListings
        : EmptyStateType.property)));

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
            type: type,
            title: 'No Items Found',
            message: 'There are no items listed under "${widget.title}" at this moment.',
            actionLabel: _usesSection ? 'Retry' : null,
            onAction: _usesSection ? _load : null,
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalList(BuildContext context) {
    final propertyList = _usesSection ? _fetchedItems : widget.propertyItems;
    final areaList = _usesSection ? _fetchedItems : widget.areaItems;

    return Stack(
      children: [
        Container(
          height: 28.h,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_greenDark, _green],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24.r)),
          ),
        ),
        ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, AppLayout.pageBottom),
          itemCount: _count,
          separatorBuilder: (_, __) => SizedBox(height: 16.h),
          itemBuilder: (context, index) {
            final Widget itemWidget;
            switch (widget.type) {
              case ViewAllType.agent:
                itemWidget = _AgentRow(
                  agent: widget.agentItems[index],
                  onTap: widget.onAgentTap,
                );
                break;
              case ViewAllType.popularArea:
                itemWidget = _AreaCard(area: areaList[index]);
                break;
              case ViewAllType.property:
                itemWidget = _PropertyCard(
                  data: propertyList[index],
                  controller: widget.controller,
                  badgeLabel: widget.badgeLabel,
                  badgeColor: widget.badgeColor,
                );
                break;
              case ViewAllType.service:
                itemWidget = _ServiceCardItem(
                  service: widget.serviceItems[index],
                  allServices: widget.serviceItems,
                  index: index,
                );
                break;
            }

            return StaggeredItemEntrance(
              index: index,
              child: itemWidget,
            );
          },
        ),
      ],
    );
  }
}

List<String> _extractImageUrls(dynamic rawImages, [Map<String, dynamic>? data]) {
  final List<String> result = [];
  dynamic list = rawImages;
  if ((list is! List || list.isEmpty) && data != null) {
    if (data['media'] is Map) {
      final m = data['media'] as Map;
      list = m['images'] ?? m['photos'];
    }
    if (list is! List || list.isEmpty) {
      list = data['photos'] ?? data['gallery'];
    }
  }

  if (list is List) {
    for (final item in list) {
      if (item is String && item.trim().isNotEmpty && item.trim().toLowerCase() != 'null') {
        final u = ImageCase.sanitizeUrl(item.trim());
        if (u != null) result.add(u);
      } else if (item is Map) {
        final url = item['secure_url'] ??
            item['url'] ??
            item['imageUrl'] ??
            item['image'] ??
            item['path'] ??
            item['src'];
        final s = url?.toString().trim() ?? '';
        if (s.isNotEmpty && s.toLowerCase() != 'null') {
          final u = ImageCase.sanitizeUrl(s);
          if (u != null) result.add(u);
        }
      }
    }
  }

  if (result.isEmpty && data != null) {
    for (final k in ['image', 'imageUrl', 'coverImage', 'thumbnail', 'photo']) {
      final v = data[k];
      if (v != null) {
        final u = ImageCase.sanitizeUrl(v.toString());
        if (u != null && u.isNotEmpty) {
          result.add(u);
          break;
        }
      }
    }
  }

  return result;
}

class _PropertyCard extends StatefulWidget {
  const _PropertyCard({required this.data, this.controller, this.badgeLabel, this.badgeColor});

  final Map<String, dynamic> data;
  final BuyerHomeController? controller;
  final String? badgeLabel;
  final Color? badgeColor;

  @override
  State<_PropertyCard> createState() => _PropertyCardState();
}

class _PropertyCardState extends State<_PropertyCard> {
  late final PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _greenSoft = Color(0xFFE8F3EF);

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

  @override
  void initState() {
    super.initState();
    _pageController = PageController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final images = _extractImageUrls(
        widget.data['images'] ?? widget.data['photos'] ?? widget.data['gallery'],
        widget.data,
      );
      if (images.length > 1) {
        _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
          if (!mounted) return;
          if (_pageController.hasClients) {
            _currentPage = (_currentPage + 1) % images.length;
            _pageController.animateToPage(
              _currentPage,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOut,
            );
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = _extractImageUrls(
      widget.data['images'] ?? widget.data['photos'] ?? widget.data['gallery'],
      widget.data,
    );
    final rawJson = (widget.data['json'] is Map) ? widget.data['json'] as Map : widget.data;
    final propertyId = rawJson['_id']?.toString() ?? rawJson['propertyId']?.toString();
    final bhk = (widget.data['bedrooms'] ?? widget.data['bhk'] ?? rawJson['bedrooms'] ?? rawJson['bhk'])?.toString();
    final area = (widget.data['area'] ?? widget.data['sqft'] ?? rawJson['area'] ?? rawJson['sqft'])?.toString();
    final locality = (widget.data['locality'] ?? '').toString().trim();
    final city = (widget.data['city'] ?? '').toString().trim();
    final location = [locality, city].where((s) => s.isNotEmpty).join(', ');

    return ScaleTap(
      onTap: () => Get.toNamed(AppRoutes.propertyDetails, arguments: {'property': widget.data['json'] ?? widget.data}),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22.r),
          boxShadow: _cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
                  child: SizedBox(
                    height: 180.h,
                    width: double.infinity,
                    child: images.isNotEmpty
                        ? PageView.builder(
                      controller: _pageController,
                      onPageChanged: (idx) => setState(() => _currentPage = idx),
                      itemCount: images.length,
                      itemBuilder: (context, index) {
                        return ImageCase(
                          url: images[index],
                          width: double.infinity,
                          height: 180.h,
                          fallbackIcon: Icons.home_work_rounded,
                        );
                      },
                    )
                        : const ImageCase(
                      url: null,
                      width: double.infinity,
                      height: 180,
                      fallbackIcon: Icons.home_work_rounded,
                    ),
                  ),
                ),
                if (widget.badgeLabel != null)
                  Positioned(
                    top: 12.h,
                    left: 12.w,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: widget.badgeColor ?? const Color(0xFFE5A000),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        widget.badgeLabel!,
                        style: GoogleFonts.poppins(fontSize: 10.sp, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  ),
                if (images.length > 1)
                  Positioned(
                    bottom: 10.h,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(images.length, (i) {
                        final active = i == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: EdgeInsets.symmetric(horizontal: 2.5.w),
                          width: active ? 16.w : 6.w,
                          height: 6.h,
                          decoration: BoxDecoration(
                            color: active ? Colors.white : Colors.white.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                        );
                      }),
                    ),
                  ),
                if (widget.controller != null && propertyId != null)
                  Positioned(
                    top: 10.h,
                    right: 10.w,
                    child: Obx(() {
                      final isSaved = widget.controller!.savedPropertyIds.contains(propertyId);
                      return InkWell(
                        onTap: () async {
                          String? buyerId = await StorageService.instance.buyerId;
                          buyerId ??= await StorageService.instance.userId;
                          if (buyerId != null && buyerId.isNotEmpty) {
                            widget.controller!.toggleSaveProperty(buyerId, propertyId);
                          }
                        },
                        child: Container(
                          padding: EdgeInsets.all(8.w),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            size: 16.sp,
                            color: isSaved ? const Color(0xFFE11D48) : const Color(0xFF64748B),
                          ),
                        ),
                      );
                    }),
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
                          (widget.data['title'] as String?) ?? 'Property',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 14.5.sp,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      if (widget.data['price'] != null) ...[
                        SizedBox(width: 8.w),
                        Text(
                          '₹ ${widget.data['price']}',
                          style: GoogleFonts.poppins(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w800,
                            color: _green,
                          ),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: 3.h),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 13.sp, color: const Color(0xFF64748B)),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: Text(
                          location.isNotEmpty ? location : 'India',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(fontSize: 11.sp, color: const Color(0xFF64748B)),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  const Divider(height: 1, thickness: 0.8, color: Color(0xFFF1F5F9)),
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      if (bhk != null && bhk.isNotEmpty) ...[
                        _specPill(Icons.bed_outlined, '$bhk BHK'),
                        SizedBox(width: 8.w),
                      ],
                      if (area != null && area.isNotEmpty) ...[
                        _specPill(Icons.square_foot_rounded, '$area sq.ft'),
                        SizedBox(width: 8.w),
                      ],
                      const Spacer(),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                        decoration: BoxDecoration(
                          color: _greenSoft,
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'View Details',
                              style: GoogleFonts.poppins(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w600,
                                color: _green,
                              ),
                            ),
                            SizedBox(width: 3.w),
                            Icon(Icons.arrow_forward_ios_rounded, size: 10.sp, color: _green),
                          ],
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
    );
  }

  Widget _specPill(IconData icon, String label) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.sp, color: const Color(0xFF64748B)),
          SizedBox(width: 4.w),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10.sp,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}

class _AreaCard extends StatelessWidget {
  const _AreaCard({required this.area});

  final Map<String, dynamic> area;

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _greenSoft = Color(0xFFE8F3EF);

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

  @override
  Widget build(BuildContext context) {
    return ScaleTap(
      onTap: () {
        final items = (area['properties'] is List)
            ? List<Map<String, dynamic>>.from(
          (area['properties'] as List).map((e) => Map<String, dynamic>.from(e as Map)),
        )
            : <Map<String, dynamic>>[];
        if (items.isEmpty) return;
        Get.to(() => ViewAllScreen(
        title: '${area['locality'] ?? ''} Properties'.trim(),
        type: ViewAllType.property,
        propertyItems: items,
        ));
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22.r),
          boxShadow: _cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
                  child: ImageCase(
                    url: area['image'] as String?,
                    width: double.infinity,
                    height: 155.h,
                    fallbackIcon: Icons.location_city_rounded,
                  ),
                ),
                Positioned(
                  top: 10.h,
                  left: 10.w,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.trending_up_rounded, size: 12.sp, color: _green),
                        SizedBox(width: 4.w),
                        Text(
                          'Popular Locality',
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
              ],
            ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (area['locality'] as String?) ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 15.sp,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 3.h),
                        Text(
                          area['propertyCount'] == null ? '' : '${area['propertyCount']} Properties Available',
                          style: GoogleFonts.poppins(color: const Color(0xFF64748B), fontSize: 11.5.sp),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 11.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: _greenSoft,
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Explore',
                          style: GoogleFonts.poppins(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                            color: _green,
                          ),
                        ),
                        SizedBox(width: 3.w),
                        Icon(Icons.arrow_forward_ios_rounded, size: 10.sp, color: _green),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgentRow extends StatelessWidget {
  const _AgentRow({required this.agent, this.onTap});

  final dynamic agent;
  final void Function(BuildContext context, dynamic agent)? onTap;

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _greenSoft = Color(0xFFE8F3EF);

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

  @override
  Widget build(BuildContext context) {
    final name = (agent.name as String?) ?? 'Agent';
    final initial = name.trim().isNotEmpty ? name.trim().substring(0, 1).toUpperCase() : 'A';
    final avatar = agent.avatar as String?;
    final businessName = agent.business?.businessName as String?;
    final isVerified = agent.isVerified == true;
    final distance = agent.distanceKm;

    return ScaleTap(
      onTap: () => onTap?.call(context, agent),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22.r),
          boxShadow: _cardShadow,
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(28.r),
              child: (avatar?.isNotEmpty == true)
                  ? ImageCase(url: avatar, width: 54.w, height: 54.w, fallbackIcon: Icons.person)
                  : CircleAvatar(
                radius: 27.r,
                backgroundColor: _greenSoft,
                child: Text(
                  initial,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w800,
                    color: _green,
                    fontSize: 17.sp,
                  ),
                ),
              ),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5.sp,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    businessName?.isNotEmpty == true
                        ? businessName!
                        : (distance != null
                        ? '${distance is double ? distance.toStringAsFixed(1) : distance} km away'
                        : 'Real Estate Agent'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(fontSize: 11.5.sp, color: const Color(0xFF64748B)),
                  ),
                  if (isVerified) ...[
                    SizedBox(height: 6.h),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.5.h),
                      decoration: BoxDecoration(
                        color: _greenSoft,
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_rounded, size: 12.sp, color: _green),
                          SizedBox(width: 4.w),
                          Text(
                            'Verified Partner',
                            style: GoogleFonts.poppins(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w700,
                              color: _green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.all(8.r),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.arrow_forward_ios_rounded, size: 13.sp, color: const Color(0xFF475569)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceCardItem extends StatelessWidget {
  const _ServiceCardItem({
    required this.service,
    required this.allServices,
    required this.index,
  });

  final CmsServiceModel service;
  final List<CmsServiceModel> allServices;
  final int index;

  static const Color _green = Color(0xFF0A5C4A);
  static const Color _greenDark = Color(0xFF063B30);
  static const Color _greenSoft = Color(0xFFE8F3EF);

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

  @override
  Widget build(BuildContext context) {
    return ScaleTap(
      onTap: () {
        Get.to(() => ServiceStoryScreen(services: allServices, initialIndex: index));
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22.r),
          boxShadow: _cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (service.heroImage.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
                child: ImageCase(
                  url: service.heroImage,
                  width: double.infinity,
                  height: 165.h,
                  fallbackIcon: Icons.home_repair_service_rounded,
                ),
              )
            else
              Container(
                height: 125.h,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_greenDark, _green],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
                ),
                child: Center(
                  child: Icon(
                    Icons.home_repair_service_rounded,
                    size: 48.sp,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          service.title,
                          style: GoogleFonts.poppins(
                            fontSize: 15.5.sp,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      if (service.isNew)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                            color: _greenSoft,
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Text(
                            'NEW OFFER',
                            style: GoogleFonts.poppins(
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w700,
                              color: _green,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (service.heading.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(
                      service.heading,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w600,
                        color: _green,
                      ),
                    ),
                  ],
                  if (service.shortDescription.isNotEmpty) ...[
                    SizedBox(height: 6.h),
                    Text(
                      service.shortDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5.sp,
                        color: const Color(0xFF64748B),
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (service.features.isNotEmpty) ...[
                    SizedBox(height: 10.h),
                    Wrap(
                      spacing: 6.w,
                      runSpacing: 6.h,
                      children: service.features.take(3).map((f) {
                        return Container(
                          padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_rounded, size: 12.sp, color: _green),
                              SizedBox(width: 4.w),
                              Text(
                                f,
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5.sp,
                                  color: const Color(0xFF334155),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  SizedBox(height: 14.h),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Get.to(() => ServiceStoryScreen(services: allServices, initialIndex: index));
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 11.h),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            service.ctaText.isNotEmpty ? service.ctaText : 'Explore Offer',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5.sp,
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
            ),
          ],
        ),
      ),
    );
  }
}