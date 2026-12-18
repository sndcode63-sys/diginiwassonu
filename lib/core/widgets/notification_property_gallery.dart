import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/notification_property_model.dart';
import 'app_image.dart';
import 'app_toast.dart';

/// Full-screen gallery for notification property images and videos.
/// Images load lazily through [PageView.builder], so only the visible page
/// (and its neighbour) is fetched.
class NotificationPropertyGalleryScreen extends StatefulWidget {
  final NotificationPropertyDetails property;
  final int initialIndex;

  const NotificationPropertyGalleryScreen({
    super.key,
    required this.property,
    this.initialIndex = 0,
  });

  @override
  State<NotificationPropertyGalleryScreen> createState() =>
      _NotificationPropertyGalleryScreenState();
}

class _NotificationPropertyGalleryScreenState
    extends State<NotificationPropertyGalleryScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    final count = widget.property.images.length;
    _currentIndex = count == 0 ? 0 : widget.initialIndex.clamp(0, count - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openVideo(NotificationPropertyVideo video) async {
    var ok = false;
    try {
      final uri = Uri.tryParse(video.url);
      if (uri != null) {
        ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      ok = false;
    }
    if (!ok && mounted) {
      AppToast.error(context, 'Could not open video');
    }
  }

  @override
  Widget build(BuildContext context) {
    final property = widget.property;
    final images = property.images;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          images.isEmpty
              ? (property.title.isNotEmpty ? property.title : 'Gallery')
              : '${_currentIndex + 1} / ${images.length}',
          style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: images.isEmpty
                  ? const Center(
                      child: Icon(Icons.image_not_supported_outlined,
                          color: Colors.white38, size: 48),
                    )
                  : PageView.builder(
                      controller: _pageController,
                      itemCount: images.length,
                      onPageChanged: (i) => setState(() => _currentIndex = i),
                      itemBuilder: (context, index) {
                        final img = images[index];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: InteractiveViewer(
                                minScale: 1,
                                maxScale: 4,
                                child: Center(
                                  child: ImageCase(
                                    url: img.url,
                                    width: double.infinity,
                                    height: double.infinity,
                                    fit: BoxFit.contain,
                                    fallbackIcon: Icons.image_outlined,
                                  ),
                                ),
                              ),
                            ),
                            if (img.caption.isNotEmpty)
                              Padding(
                                padding: EdgeInsets.all(12.w),
                                child: Text(
                                  img.caption,
                                  style: TextStyle(color: Colors.white70, fontSize: 12.sp),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
            ),
            if (property.videos.isNotEmpty)
              Container(
                width: double.infinity,
                color: const Color(0xFF111111),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Videos',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    SizedBox(
                      height: 36.h,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: property.videos.length,
                        separatorBuilder: (_, __) => SizedBox(width: 8.w),
                        itemBuilder: (context, i) {
                          final v = property.videos[i];
                          return ActionChip(
                            avatar: const Icon(Icons.play_circle_fill_rounded,
                                color: Colors.white, size: 18),
                            backgroundColor: const Color(0xFF0A5C4A),
                            label: Text(
                              v.title.isNotEmpty ? v.title : 'Video ${i + 1}',
                              style: TextStyle(color: Colors.white, fontSize: 11.sp),
                            ),
                            onPressed: () => _openVideo(v),
                          );
                        },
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
