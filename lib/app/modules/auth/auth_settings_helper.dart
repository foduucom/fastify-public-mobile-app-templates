import 'package:get_storage/get_storage.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';

/// Helper class to manage authentication settings from API
class AuthSettingsHelper {
  static final _box = GetStorage();

  /// Get auth preference from storage
  static Map<String, dynamic>? getAuthPreference() {
    try {
      final data = _box.read('auth_preference');
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return null;
    } catch (e) {
      print('Error reading auth preference: $e');
      return null;
    }
  }

  /// Refresh the preference from the same public-settings endpoint used at
  /// startup. Auth screens call this with cache disabled so a saved admin
  /// change is applied before the customer submits the form.
  static Future<bool> refreshFromBackend() async {
    try {
      final response = await BasicProvider('public-settings')
          .getRequest(useCache: false);
      final settings = AppConfig.instance.applyPublicSettings(response);
      final preference = settings?['auth_preference'];
      if (preference is! Map) return false;
      // AppConfig also mirrors public settings into storage for legacy readers.
      // Await this write explicitly: auth controllers read the same key as soon
      // as this refresh completes, and must not observe the previous method.
      final normalizedPreference = Map<String, dynamic>.from(preference);
      await _box.write('auth_preference', normalizedPreference);
      final method = preference['auth_method']?.toString().trim().toLowerCase();
      final supported = method == 'mobile_otp' ||
          method == 'email_otp' ||
          method == 'email_password';
      return supported &&
          settings?['customer_auth_allowed'] != false &&
          settings?['provider_ready'] != false;
    } catch (e) {
      print('Could not refresh customer auth preference: $e');
      return false;
    }
  }

  /// Helper to safely parse dynamic boolean-like values
  static bool _toBool(dynamic value, bool defaultValue) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final lower = value.trim().toLowerCase();
      if (lower == 'true' || lower == '1') return true;
      if (lower == 'false' || lower == '0') return false;
    }
    return defaultValue;
  }

  /// Check if email OTP authentication is enabled
  static bool isEmailOtpEnabled() {
    final authPref = getAuthPreference();
    if (authPref == null) return true;
    final authMethod = authPref['auth_method']?.toString().toLowerCase().trim();
    if (authMethod == 'email_otp' || authMethod == 'otp') return true;
    if (authMethod != null && authMethod.isNotEmpty) return false;
    return _toBool(authPref['email_otp'], false);
  }

  /// Check if email/password authentication is enabled
  static bool isEmailPasswordEnabled() {
    final authPref = getAuthPreference();
    if (authPref == null) return false;
    final authMethod = authPref['auth_method']?.toString().toLowerCase().trim();
    if (authMethod == 'password' || authMethod == 'email_password') return true;
    if (authMethod != null && authMethod.isNotEmpty) return false;
    return _toBool(authPref['email_password'], false);
  }

  /// Check if mobile authentication is enabled
  static bool isMobileOtpEnabled() {
    final authPref = getAuthPreference();
    if (authPref == null) return false;
    final authMethod = authPref['auth_method']?.toString().toLowerCase().trim();
    if (authMethod == 'mobile_otp' || authMethod == 'phone_otp') return true;
    if (authMethod != null && authMethod.isNotEmpty) return false;
    return _toBool(authPref['phone_otp'] ?? authPref['mobile_otp'], false);
  }

  /// Get the current authentication type: 'otp', 'mobile_otp', or 'password'
  static String getAuthType() {
    final authPref = getAuthPreference();
    final authMethod = authPref?['auth_method']?.toString().toLowerCase().trim();

    if (authMethod == 'email_otp' || authMethod == 'otp') return 'otp';
    if (authMethod == 'mobile_otp' || authMethod == 'phone_otp') {
      return 'mobile_otp';
    }
    if (authMethod == 'password' || authMethod == 'email_password') {
      return 'password';
    }

    // Older APIs may omit auth_method; respect the explicit enabled flag.
    if (isMobileOtpEnabled()) return 'mobile_otp';
    if (isEmailPasswordEnabled()) return 'password';
    if (isEmailOtpEnabled()) return 'otp';

    return 'otp'; // safe passwordless default
  }

  /// Save auth preference to storage
  static void saveAuthPreference(Map<String, dynamic> authPref) {
    try {
      _box.write('auth_preference', authPref);
    } catch (e) {
      print('Error saving auth preference: $e');
    }
  }
}
