
class AuthConfig {
  AuthConfig._();

  /// Master switch for the Firebase phone-login flow.
  static const bool firebaseEnabled = true;


  static const Set<String> firebaseRoles = {'buyer', 'seller', 'partner'};

  static bool useFirebaseFor(String role) =>
      firebaseEnabled && firebaseRoles.contains(role.trim().toLowerCase());

  /// Firebase ko phone number E.164 format me chahiye.
  static const String countryCode = '+91';

  /// PDF me role lowercase hai ("buyer" / "seller" / "partner").
  /// Agar backend purana "Buyer" format maange to isse false karo.
  static const bool lowercaseRole = true;

  /// Console prints on/off (sirf debug builds me chalte hain).
  static const bool debugPrints = true;

  static String roleForApi(String role) =>
      lowercaseRole ? role.trim().toLowerCase() : role;

  static String e164(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+')) return digits;
    return '$countryCode$digits';
  }
}
