
class AppConfig {
  AppConfig._();

  static String supportEmail = 'support@diginiwas.com';

  static String supportPhone = '';
  static String supportHours = '';

  static String websiteUrl = 'https://diginiwas.com';

  /// Empty -> that social icon is hidden.
  static String whatsappUrl = 'https://wa.me/919999999999';
  static String instagramUrl = 'https://instagram.com/diginiwas';
  static String facebookUrl = '';
  static String linkedinUrl = 'https://linkedin.com/company/diginiwas';
  static String socialHandle = '@diginiwas';

  /// Service-lead admin inbox. Empty -> lead is sent to backend only.
  static String adminLeadEmail = '';

  /// Niwas AI backend.
  static String niwasAiBaseUrl = 'http://187.127.140.51:8585';

  static bool get hasSupportPhone => supportPhone.trim().isNotEmpty;
  static bool get hasSocial =>
      whatsappUrl.isNotEmpty || instagramUrl.isNotEmpty || facebookUrl.isNotEmpty || linkedinUrl.isNotEmpty;

  /// Call with the JSON from a backend config endpoint (when available).
  static void update(Map<String, dynamic> json) {
    String s(String k, String current) {
      final v = json[k]?.toString().trim();
      return (v == null || v.isEmpty) ? current : v;
    }

    supportEmail = s('supportEmail', supportEmail);
    supportPhone = s('supportPhone', supportPhone);
    supportHours = s('supportHours', supportHours);
    websiteUrl = s('websiteUrl', websiteUrl);
    whatsappUrl = s('whatsappUrl', whatsappUrl);
    instagramUrl = s('instagramUrl', instagramUrl);
    facebookUrl = s('facebookUrl', facebookUrl);
    linkedinUrl = s('linkedinUrl', linkedinUrl);
    socialHandle = s('socialHandle', socialHandle);
    adminLeadEmail = s('adminLeadEmail', adminLeadEmail);
    niwasAiBaseUrl = s('niwasAiBaseUrl', niwasAiBaseUrl);
  }
}
