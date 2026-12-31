import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/network/api_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/utils/shimmer.dart';
import '../../../core/widgets/app_adaptive_back_button.dart';
import '../../../core/widgets/app_image.dart';
import '../controllers/buyer_home_controller.dart';
import '../data/home_repository.dart';
import '../models/home_feed_model.dart';

class ProjectsListScreen extends StatefulWidget {
  const ProjectsListScreen({
    super.key,
    this.initialProjects = const [],
    this.controller,
    this.title = 'Projects',
  });

  final List<ProjectItem> initialProjects;
  final BuyerHomeController? controller;
  final String title;

  @override
  State<ProjectsListScreen> createState() => _ProjectsListScreenState();
}

class _ProjectsListScreenState extends State<ProjectsListScreen> {
  static const Color _green = Color(0xFF0A5C4A);
  static const Color _scaffoldBg = Color(0xFFF4F7F6);

  late final HomeRepository _repo;
  List<ProjectItem> _projects = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repo = widget.controller?.homeRepository ??
        HomeRepository(ApiService.instance);
    if (widget.initialProjects.isNotEmpty) {
      _projects = List<ProjectItem>.from(widget.initialProjects);
    }
    _loadProjects();
  }

  Future<void> _loadProjects() async {
    setState(() {
      if (_projects.isEmpty) _isLoading = true;
      _error = null;
    });
    try {
      final list = await _repo.getHomeProjects();
      final filtered = List<ProjectItem>.from(list);
      widget.controller?.filterAndSortByActiveLocation(filtered);
      if (!mounted) return;
      setState(() {
        _projects = filtered;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('HomeFeedException: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const AppAdaptiveBackButton(),
        title: Text(
          widget.title,
          style: GoogleFonts.poppins(
            fontSize: 17.sp,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF10222B),
          ),
        ),
      ),
      body: RefreshIndicator(
        color: _green,
        onRefresh: _loadProjects,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _projects.isEmpty) {
      return AppSkeleton.propertyList(count: 4, cardHeight: 150.h);
    }

    if (_error != null && _projects.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: 140.h),
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_rounded,
                      size: 48.sp, color: const Color(0xFF8493A3)),
                  SizedBox(height: 12.h),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF10222B),
                    ),
                  ),
                  SizedBox(height: 14.h),
                  ElevatedButton(
                    onPressed: _loadProjects,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      'Retry',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (_projects.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: 140.h),
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.apartment_rounded,
                      size: 52.sp, color: const Color(0xFF8493A3)),
                  SizedBox(height: 12.h),
                  Text(
                    'No projects available',
                    style: GoogleFonts.poppins(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF10222B),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'Check back later for newly listed residential and commercial projects.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5.sp,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(16.w),
      itemCount: _projects.length,
      separatorBuilder: (_, __) => SizedBox(height: 14.h),
      itemBuilder: (_, idx) => _buildProjectCard(_projects[idx]),
    );
  }

  Widget _buildProjectCard(ProjectItem project) {
    final loc = project.displayLocation;
    final owner = project.ownerName?.trim() ?? '';
    final count = project.propertyCount ?? 0;

    return InkWell(
      borderRadius: BorderRadius.circular(20.r),
      onTap: () {
        final navId = project.navIdentifier;
        if (navId.isEmpty) return;
        Get.to(() => ProjectDetailsScreen(
              projectId: navId,
              initialProject: project,
              controller: widget.controller,
            ));
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF063B30).withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              child: SizedBox(
                height: 170.h,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ImageCase(
                      url: project.image,
                      width: double.infinity,
                      height: 170.h,
                      fit: BoxFit.cover,
                      fallbackIcon: Icons.apartment_rounded,
                    ),
                    Positioned(
                      top: 12.h,
                      right: 12.w,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 10.w, vertical: 5.h),
                        decoration: BoxDecoration(
                          color: _green,
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          '$count ${count == 1 ? 'Property' : 'Properties'}',
                          style: GoogleFonts.poppins(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.title?.trim().isNotEmpty == true
                        ? project.title!.trim()
                        : 'Project',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF10222B),
                    ),
                  ),
                  if (owner.isNotEmpty) ...[
                    SizedBox(height: 3.h),
                    Text(
                      'By $owner',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: _green,
                      ),
                    ),
                  ],
                  if (loc.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 14.sp, color: const Color(0xFF64748B)),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            loc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12.sp,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProjectDetailsScreen extends StatefulWidget {
  const ProjectDetailsScreen({
    super.key,
    required this.projectId,
    this.initialProject,
    this.controller,
  });

  final String projectId;
  final ProjectItem? initialProject;
  final BuyerHomeController? controller;

  @override
  State<ProjectDetailsScreen> createState() => _ProjectDetailsScreenState();
}

class _ProjectDetailsScreenState extends State<ProjectDetailsScreen> {
  static const Color _green = Color(0xFF0A5C4A);
  static const Color _scaffoldBg = Color(0xFFF4F7F6);

  late final HomeRepository _repo;
  ProjectItem? _project;
  bool _isLoading = true;
  String? _error;
  bool _isNotFound = false;

  @override
  void initState() {
    super.initState();
    _repo = widget.controller?.homeRepository ??
        HomeRepository(ApiService.instance);
    _project = widget.initialProject;
    _loadProjectDetails();
  }

  Future<void> _loadProjectDetails() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _isNotFound = false;
    });
    try {
      final details = await _repo.getProjectDetails(widget.projectId);
      if (!mounted) return;
      setState(() {
        _project = details;
        _isLoading = false;
      });
    } on HomeFeedException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isNotFound = e.isNotFound;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _extractImageUrl(Map<String, dynamic> prop) {
    final images = prop['images'];
    if (images is List && images.isNotEmpty) {
      final first = images.first;
      if (first is Map) {
        final raw = first['url']?.toString().trim() ?? '';
        if (raw.isNotEmpty) return ImageCase.sanitizeUrl(raw) ?? raw;
      } else if (first is String && first.trim().isNotEmpty) {
        return ImageCase.sanitizeUrl(first.trim()) ?? first.trim();
      }
    }
    final media = prop['media'];
    if (media is Map && media['images'] is List && (media['images'] as List).isNotEmpty) {
      final first = (media['images'] as List).first;
      if (first is Map) {
        final raw = first['url']?.toString().trim() ?? '';
        if (raw.isNotEmpty) return ImageCase.sanitizeUrl(raw) ?? raw;
      }
    }
    final fallback = prop['image']?.toString().trim() ?? prop['imageUrl']?.toString().trim() ?? '';
    return ImageCase.sanitizeUrl(fallback) ?? fallback;
  }

  String _formatAmount(dynamic value) {
    double? numVal;
    if (value is num) {
      numVal = value.toDouble();
    } else if (value is String) {
      numVal = double.tryParse(value.replaceAll(RegExp(r'[^0-9.]'), ''));
    }
    if (numVal == null || numVal <= 0) return '';
    if (numVal >= 10000000) {
      return '₹${(numVal / 10000000).toStringAsFixed(2)} Cr';
    }
    if (numVal >= 100000) {
      return '₹${(numVal / 100000).toStringAsFixed(2)} L';
    }
    if (numVal >= 1000) {
      return '₹${(numVal / 1000).toStringAsFixed(1)} K';
    }
    return '₹${numVal.toStringAsFixed(0)}';
  }

  String _extractPriceLabel(Map<String, dynamic> prop) {
    final price = prop['price'];
    if (price is Map) {
      final formatted = _formatAmount(price['amount']);
      if (formatted.isNotEmpty) return formatted;
    } else {
      final formatted = _formatAmount(price);
      if (formatted.isNotEmpty) return formatted;
    }

    final rent = prop['rent'];
    if (rent is Map) {
      final formatted = _formatAmount(rent['amount']);
      if (formatted.isNotEmpty) return '$formatted/mo';
    } else {
      final formatted = _formatAmount(rent);
      if (formatted.isNotEmpty) return '$formatted/mo';
    }
    return 'Price on request';
  }

  String _extractPropertyLocation(Map<String, dynamic> prop) {
    final loc = prop['location'];
    String locality = (prop['locality'] ?? '').toString().trim();
    String city = (prop['city'] ?? '').toString().trim();
    if (loc is Map) {
      if (locality.isEmpty) locality = (loc['locality'] ?? '').toString().trim();
      if (city.isEmpty) city = (loc['city'] ?? '').toString().trim();
    }
    return [locality, city].where((s) => s.isNotEmpty).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final projectTitle = _project?.title?.trim().isNotEmpty == true
        ? _project!.title!.trim()
        : 'Project Details';

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: const AppAdaptiveBackButton(),
        title: Text(
          projectTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 17.sp,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF10222B),
          ),
        ),
      ),
      body: RefreshIndicator(
        color: _green,
        onRefresh: _loadProjectDetails,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _project == null) {
      return AppSkeleton.propertyList(count: 3, cardHeight: 180.h);
    }

    if (_error != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: 140.h),
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isNotFound
                        ? Icons.domain_disabled_rounded
                        : Icons.cloud_off_rounded,
                    size: 52.sp,
                    color: const Color(0xFF8493A3),
                  ),
                  SizedBox(height: 12.h),
                  Text(
                    _isNotFound ? 'Project unavailable' : _error!,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF10222B),
                    ),
                  ),
                  SizedBox(height: 14.h),
                  ElevatedButton(
                    onPressed: _isNotFound
                        ? () => Get.back()
                        : _loadProjectDetails,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      _isNotFound ? 'Go Back' : 'Retry',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final project = _project;
    if (project == null) {
      return AppSkeleton.propertyList(count: 3, cardHeight: 180.h);
    }

    final properties = project.properties ?? const <Map<String, dynamic>>[];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(16.w),
      children: [
        _buildProjectHeader(project, properties.length),
        SizedBox(height: 18.h),
        Row(
          children: [
            Text(
              'Properties in this Project',
              style: GoogleFonts.poppins(
                fontSize: 15.sp,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF10222B),
              ),
            ),
            const Spacer(),
            if (_isLoading)
              SizedBox(
                width: 16.w,
                height: 16.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _green,
                ),
              ),
          ],
        ),
        SizedBox(height: 12.h),
        if (_isLoading && properties.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 40.h),
            child: const Center(
              child: CircularProgressIndicator(color: _green),
            ),
          )
        else if (properties.isEmpty)
          Container(
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Center(
              child: Text(
                'No live properties available in this project.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13.sp,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
          )
        else
          ...properties.map((prop) => Padding(
                padding: EdgeInsets.only(bottom: 14.h),
                child: _buildPropertyCard(prop),
              )),
      ],
    );
  }

  Widget _buildProjectHeader(ProjectItem project, int loadedCount) {
    final count = project.propertyCount ?? loadedCount;
    final loc = project.displayLocation;
    final owner = project.ownerName?.trim() ?? '';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF063B30).withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
            child: SizedBox(
              height: 180.h,
              width: double.infinity,
              child: ImageCase(
                url: project.image,
                width: double.infinity,
                height: 180.h,
                fit: BoxFit.cover,
                fallbackIcon: Icons.apartment_rounded,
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
                        project.title?.trim().isNotEmpty == true
                            ? project.title!.trim()
                            : 'Project',
                        style: GoogleFonts.poppins(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF10222B),
                        ),
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F3EF),
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      child: Text(
                        '$count ${count == 1 ? 'Property' : 'Properties'}',
                        style: GoogleFonts.poppins(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: _green,
                        ),
                      ),
                    ),
                  ],
                ),
                if (owner.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    'Developer / Owner: $owner',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5.sp,
                      fontWeight: FontWeight.w500,
                      color: _green,
                    ),
                  ),
                ],
                if (loc.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 14.sp, color: const Color(0xFF64748B)),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: Text(
                          loc,
                          style: GoogleFonts.poppins(
                            fontSize: 12.sp,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPropertyCard(Map<String, dynamic> prop) {
    final propId =
        (prop['_id'] ?? prop['id'] ?? prop['propertyId'] ?? '').toString();
    final title = (prop['title'] ?? 'Property').toString().trim();
    final imageUrl = _extractImageUrl(prop);
    final priceLabel = _extractPriceLabel(prop);
    final location = _extractPropertyLocation(prop);
    final propertyType = (prop['propertyType'] ?? '').toString().trim();
    final category = (prop['category'] ?? '').toString().trim();
    final badgeText = [propertyType, category]
        .where((s) => s.isNotEmpty)
        .join(' • ');

    return InkWell(
      borderRadius: BorderRadius.circular(18.r),
      onTap: () => Get.toNamed(
        AppRoutes.propertyDetails,
        arguments: {'property': prop},
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18.r),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF063B30).withValues(alpha: 0.07),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(18.r)),
                  child: SizedBox(
                    height: 165.h,
                    width: double.infinity,
                    child: ImageCase(
                      url: imageUrl,
                      width: double.infinity,
                      height: 165.h,
                      fit: BoxFit.cover,
                      fallbackIcon: Icons.home_work_outlined,
                    ),
                  ),
                ),
                if (badgeText.isNotEmpty)
                  Positioned(
                    top: 10.h,
                    left: 10.w,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 9.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        badgeText,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                if (widget.controller != null && propId.isNotEmpty)
                  Positioned(
                    top: 10.h,
                    right: 10.w,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Obx(() {
                          final isCompared =
                              widget.controller!.isCompareSelected(propId);
                          return GestureDetector(
                            onTap: () => widget.controller!
                                .toggleCompareProperty(propId),
                            child: Container(
                              padding: EdgeInsets.all(7.w),
                              decoration: BoxDecoration(
                                color: isCompared ? _green : Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.compare_arrows_rounded,
                                size: 16.sp,
                                color: isCompared
                                    ? Colors.white
                                    : const Color(0xFF10222B),
                              ),
                            ),
                          );
                        }),
                        SizedBox(width: 8.w),
                        Obx(() {
                          final isSaved =
                              widget.controller!.isPropertySaved(propId);
                          return GestureDetector(
                            onTap: () async {
                              final uid = await StorageService.instance.userId;
                              if (uid != null && uid.isNotEmpty) {
                                await widget.controller!
                                    .toggleSaveProperty(uid, propId);
                              }
                            },
                            child: Container(
                              padding: EdgeInsets.all(7.w),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isSaved
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 16.sp,
                                color: isSaved
                                    ? const Color(0xFFE11D48)
                                    : const Color(0xFF10222B),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
              ],
            ),
            Padding(
              padding: EdgeInsets.all(14.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    priceLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w800,
                      color: _green,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 14.5.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF10222B),
                    ),
                  ),
                  if (location.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 13.5.sp, color: const Color(0xFF64748B)),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12.sp,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
