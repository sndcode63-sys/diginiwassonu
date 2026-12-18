/// Canonical seller insights counts from `GET /api/v1/sellers/me/insights`.
class SellerInsightsModel {
  final String period;
  final String timezone;
  final String? from;
  final String? to;
  final int propertyViews;
  final int savedByBuyers;
  final int enquiries;
  final int siteVisits;
  final int scheduledVisits;
  final int completedVisits;
  final int totalVisits;
  final int activeOffers;

  const SellerInsightsModel({
    required this.period,
    required this.timezone,
    this.from,
    this.to,
    required this.propertyViews,
    required this.savedByBuyers,
    required this.enquiries,
    required this.siteVisits,
    required this.scheduledVisits,
    required this.completedVisits,
    required this.totalVisits,
    required this.activeOffers,
  });

  factory SellerInsightsModel.fromJson(Map<String, dynamic> json) {
    String? str(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty || s.toLowerCase() == 'null' ? null : s;
    }

    int count(dynamic v) {
      if (v is int) return v < 0 ? 0 : v;
      if (v is num) return v < 0 ? 0 : v.toInt();
      final parsed = int.tryParse(v?.toString().trim() ?? '');
      return (parsed != null && parsed > 0) ? parsed : 0;
    }

    return SellerInsightsModel(
      period: str(json['period']) ?? '30d',
      timezone: str(json['timezone']) ?? 'Asia/Kolkata',
      from: str(json['from']),
      to: str(json['to']),
      propertyViews: count(json['propertyViews']),
      savedByBuyers: count(json['savedByBuyers']),
      enquiries: count(json['enquiries']),
      siteVisits: count(json['siteVisits']),
      scheduledVisits: count(json['scheduledVisits']),
      completedVisits: count(json['completedVisits']),
      totalVisits: count(json['totalVisits']),
      activeOffers: count(json['activeOffers']),
    );
  }
}
