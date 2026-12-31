import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../models/notification_property_model.dart';
import '../routes/app_transitions.dart';
import 'app_image.dart';
import 'notification_property_gallery.dart';

/// Property card shown inside a notification item.
///
/// Binds the enriched `data.propertyDetails` payload: cover thumbnail,
/// display code, title, classification, price or rent, location, area,
/// and the image/video gallery. Absent fields are hidden.
/// When `snapshotOnly` is true the listing is treated as unavailable and
/// the "View Property" action is disabled.
class NotificationPropertyCard extends StatelessWidget {
  final NotificationPropertyDetails property;
  final Color accentColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color titleColor;
  final Color mutedColor;
  final VoidCallback? onViewProperty;
  final String viewLabel;
  final bool alwaysShowAction;

  const NotificationPropertyCard({
    super.key,
    required this.property,
    this.accentColor = const Color(0xFF0A5C4A),
    this.surfaceColor = const Color(0xFFF8FAFC),
    this.borderColor = const Color(0xFFE2E8F0),
    this.titleColor = const Color(0xFF0F172A),
    this.mutedColor = const Color(0xFF64748B),
    this.onViewProperty,
    this.viewLabel = 'View Property',
    this.alwaysShowAction = false,
  });

  void _openGallery(BuildContext context, int index) {
    Navigator.of(context).push(
      AppPageTransitions.mediaRoute(
        NotificationPropertyGalleryScreen(
          property: property,
          initialIndex: index,
        ),
      ),
    );
  }

  String _typeBadge() {
    if (property.listingType.isNotEmpty) return property.listingType;
    if (property.propertyType.isNotEmpty) return property.propertyType;
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final cover = property.coverImageUrl;
    final badge = _typeBadge();
    final chips = <String>[
      if (property.buildingType.isNotEmpty) property.buildingType,
      if (property.propertyType.isNotEmpty && property.propertyType != badge)
        property.propertyType,
      if (property.bhk.isNotEmpty) property.bhk,
      if (property.status.isNotEmpty) property.status,
    ];

    final facts = <String>[
      if (property.priceLabel.isNotEmpty) property.priceLabel,
      if (property.areaLabel.isNotEmpty) property.areaLabel,
      if (property.maintenanceLabel.isNotEmpty) property.maintenanceLabel,
      if (property.depositLabel.isNotEmpty) property.depositLabel,
    ];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: property.hasGallery && !property.snapshotOnly
          ? () => _openGallery(context, 0)
          : null,
      child: Container(
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: borderColor),
        ),
        padding: EdgeInsets.all(10.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.r),
                  child: SizedBox(
                    width: 72.w,
                    height: 72.w,
                    child: cover.isNotEmpty
                        ? ImageCase(
                            url: cover,
                            width: 72.w,
                            height: 72.w,
                            fit: BoxFit.cover,
                            fallbackIcon: Icons.home_work_rounded,
                          )
                        : Container(
                            color: accentColor.withValues(alpha: 0.08),
                            child: Icon(
                              Icons.home_work_rounded,
                              color: accentColor,
                              size: 26.sp,
                            ),
                          ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (badge.isNotEmpty)
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                              child: Text(
                                badge.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9.sp,
                                  fontWeight: FontWeight.w700,
                                  color: accentColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          if (property.snapshotOnly) ...[
                            SizedBox(width: 6.w),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(4.r),
                                border: Border.all(color: const Color(0xFFFECACA)),
                              ),
                              child: Text(
                                'UNAVAILABLE',
                                style: TextStyle(
                                  fontSize: 8.5.sp,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFB91C1C),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        property.title.isNotEmpty ? property.title : 'Property',
                        style: TextStyle(
                          fontSize: 12.5.sp,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (property.propertyCode.isNotEmpty) ...[
                        SizedBox(height: 2.h),
                        Text(
                          'ID: ${property.propertyCode}',
                          style: TextStyle(
                            fontSize: 9.5.sp,
                            color: mutedColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      if (property.locationLabel.isNotEmpty) ...[
                        SizedBox(height: 3.h),
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined, size: 11.sp, color: mutedColor),
                            SizedBox(width: 2.w),
                            Expanded(
                              child: Text(
                                property.locationLabel,
                                style: TextStyle(fontSize: 10.5.sp, color: mutedColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
            if (chips.isNotEmpty) ...[
              SizedBox(height: 8.h),
              Wrap(
                spacing: 6.w,
                runSpacing: 4.h,
                children: chips
                    .map(
                      (c) => Container(
                        padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(color: borderColor),
                        ),
                        child: Text(
                          c,
                          style: TextStyle(fontSize: 9.5.sp, color: mutedColor),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (facts.isNotEmpty) ...[
              SizedBox(height: 8.h),
              Text(
                facts.first,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w800,
                  color: accentColor,
                ),
              ),
              if (facts.length > 1) ...[
                SizedBox(height: 2.h),
                Text(
                  facts.skip(1).join(' • '),
                  style: TextStyle(fontSize: 10.sp, color: mutedColor),
                ),
              ],
            ],
            if (property.images.isNotEmpty && !property.snapshotOnly) ...[
              SizedBox(height: 8.h),
              SizedBox(
                height: 52.w,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: property.images.length,
                  separatorBuilder: (_, __) => SizedBox(width: 6.w),
                  itemBuilder: (context, i) {
                    final img = property.images[i];
                    return GestureDetector(
                      onTap: () => _openGallery(context, i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: ImageCase(
                          url: img.url,
                          width: 52.w,
                          height: 52.w,
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.image_outlined,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            if (property.snapshotOnly) ...[
              SizedBox(height: 8.h),
              Text(
                'This listing is no longer available.',
                style: TextStyle(
                  fontSize: 10.5.sp,
                  color: const Color(0xFFB91C1C),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ] else if (onViewProperty != null &&
                (alwaysShowAction || property.propertyMongoId.isNotEmpty)) ...[
              SizedBox(height: 8.h),
              Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap: onViewProperty,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        viewLabel,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                      SizedBox(width: 2.w),
                      Icon(Icons.arrow_forward_ios_rounded, size: 9.sp, color: accentColor),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
