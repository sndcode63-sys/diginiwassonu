import '../../../core/widgets/app_image.dart';

class CmsServiceModel {
  final String id;
  final String title;
  final String slug;
  final String shortDescription;
  final String description;
  final String heading;
  final String heroImage;
  final List<String> imageTags;
  final String icon;
  final String? videoUrl;
  final List<String> features;
  final List<String> benefits;
  final String ctaText;
  final String ctaLink;
  final bool isNew;
  final List<Map<String, String>> faqs;

  const CmsServiceModel({
    required this.id,
    required this.title,
    required this.slug,
    this.shortDescription = '',
    this.description = '',
    this.heading = '',
    this.heroImage = '',
    this.imageTags = const [],
    this.icon = '',
    this.videoUrl,
    this.features = const [],
    this.benefits = const [],
    this.ctaText = 'Enquire Now',
    this.ctaLink = '',
    this.isNew = false,
    this.faqs = const [],
  });

  factory CmsServiceModel.fromJson(Map<String, dynamic> json) {
    final imageTagsRaw = json['imageTags'];
    final featuresRaw = json['features'];
    final benefitsRaw = json['benefits'];
    final faqsRaw = json['faqs'];

    List<String> parseStringList(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e?.toString() ?? '').where((s) => s.isNotEmpty).toList();
      }
      return [];
    }

    List<Map<String, String>> parseFaqs(dynamic raw) {
      if (raw is List) {
        return raw.whereType<Map>().map((f) {
          return {
            'question': f['question']?.toString() ?? '',
            'answer': f['answer']?.toString() ?? '',
          };
        }).toList();
      }
      return [];
    }

    String extractMedia(dynamic raw) {
      if (raw == null) return '';
      if (raw is String) return raw.trim();
      if (raw is Map) {
        return (raw['url'] ?? raw['secure_url'] ?? raw['path'] ?? raw['location'] ?? raw['src'] ?? '')?.toString().trim() ?? '';
      }
      return '';
    }

    bool isVideoFormat(String u) {
      final s = u.toLowerCase();
      return s.endsWith('.mp4') ||
          s.endsWith('.mov') ||
          s.endsWith('.webm') ||
          s.endsWith('.m4v') ||
          s.endsWith('.mkv') ||
          s.endsWith('.avi') ||
          s.contains('/video/') ||
          s.contains('type=video');
    }

    final id = json['_id']?.toString() ?? json['id']?.toString() ?? json['slug']?.toString() ?? '';
    final title = json['title']?.toString() ?? json['name']?.toString() ?? json['heading']?.toString() ?? 'Special Offer';
    final slug = json['slug']?.toString() ?? '';
    final shortDesc = json['shortDescription']?.toString() ?? json['subheading']?.toString() ?? json['subtitle']?.toString() ?? json['caption']?.toString() ?? '';
    final desc = json['description']?.toString() ?? shortDesc;
    final heading = json['heading']?.toString() ??
        json['overviewHeading']?.toString() ??
        json['heroCardTitle']?.toString() ??
        title;

    var rawVideo = extractMedia(json['videoUrl']);
    if (rawVideo.isEmpty) rawVideo = extractMedia(json['video']);
    if (rawVideo.isEmpty) rawVideo = extractMedia(json['video_url']);
    if (rawVideo.isEmpty) rawVideo = extractMedia(json['clip']);
    if (rawVideo.isEmpty) rawVideo = extractMedia(json['videoPath']);

    var rawHero = extractMedia(json['heroImage']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['overviewImage']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['photo']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['imageUrl']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['image']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['banner']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['mediaUrl']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['media']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['file']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['filePath']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['thumbnail']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['poster']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['url']);
    if (rawHero.isEmpty) rawHero = extractMedia(json['secure_url']);
    if (rawHero.isEmpty && json['photos'] is List && (json['photos'] as List).isNotEmpty) {
      rawHero = extractMedia((json['photos'] as List).first);
    }

    var rawThumbnail = extractMedia(json['thumbnail']);
    if (rawThumbnail.isEmpty) rawThumbnail = extractMedia(json['poster']);
    if (rawThumbnail.isEmpty) rawThumbnail = extractMedia(json['coverImage']);

    // Check if rawHero or media is actually a video file
    if (rawVideo.isEmpty && isVideoFormat(rawHero)) {
      rawVideo = rawHero;
      rawHero = rawThumbnail;
    }

    // Check if type/mediaType is video
    final mediaType = json['mediaType']?.toString().toLowerCase() ?? json['type']?.toString().toLowerCase() ?? '';
    if (mediaType == 'video' && rawVideo.isEmpty && rawHero.isNotEmpty) {
      rawVideo = rawHero;
      if (rawThumbnail.isNotEmpty) {
        rawHero = rawThumbnail;
      }
    }

    // Ensure rawHero is never left empty if rawThumbnail or rawVideo is available
    if (rawHero.isEmpty && rawThumbnail.isNotEmpty) {
      rawHero = rawThumbnail;
    }
    if (rawHero.isEmpty && rawVideo.isNotEmpty) {
      rawHero = rawVideo;
    }

    final hero = ImageCase.sanitizeUrl(rawHero) ?? rawHero;
    final icon = extractMedia(json['icon']);
    final video = rawVideo.isNotEmpty ? (ImageCase.sanitizeUrl(rawVideo) ?? rawVideo) : null;
    final ctaText = json['ctaText']?.toString() ?? 'Enquire Now';
    final ctaLink = json['ctaLink']?.toString() ?? '';
    final isNew = json['isNew'] == true || json['badge'] == 'New';

    return CmsServiceModel(
      id: id,
      title: title,
      slug: slug,
      shortDescription: shortDesc,
      description: desc,
      heading: heading,
      heroImage: hero,
      imageTags: parseStringList(imageTagsRaw),
      icon: icon,
      videoUrl: video,
      features: parseStringList(featuresRaw),
      benefits: parseStringList(benefitsRaw),
      ctaText: ctaText,
      ctaLink: ctaLink,
      isNew: isNew,
      faqs: parseFaqs(faqsRaw),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'slug': slug,
      'shortDescription': shortDescription,
      'description': description,
      'heading': heading,
      'heroImage': heroImage,
      'imageTags': imageTags,
      'icon': icon,
      'videoUrl': videoUrl,
      'features': features,
      'benefits': benefits,
      'ctaText': ctaText,
      'ctaLink': ctaLink,
      'isNew': isNew,
      'faqs': faqs,
    };
  }

  /// Default services (empty by default to avoid mock data)
  static List<CmsServiceModel> get defaultServices => const [];
}
