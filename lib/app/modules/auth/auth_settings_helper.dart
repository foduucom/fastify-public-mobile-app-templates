import 'package:get_storage/get_storage.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';

/// Helper class to manage authentication settings from API
class AuthSettingsHelper {
  static final _box = GetStorage();

  /// Get auth preference from storage
  static Map<String, dynamic>? getAuthPreference() {
    try {
      final value = _box.read('auth_preference');
      return value is Map ? Map<String, dynamic>.from(value) : null;
    } catch (e) {
      print('Error reading auth preference: $e');
      return null;
    }
  }

  /// Refreshes the customer login mode from the storefront's public settings.
  /// Cached settings remain available if the request fails.
  static Future<String?> refreshFromBackend() async {
    try {
      final response = await BasicProvider('public-settings')
          .getRequest(useCache: false, retry: false);
      final settings = response is Map
          ? (response['storeSettings'] is Map
              ? response['storeSettings']
              : response['data'] is Map
                  ? response['data']
                  : response)
          : null;
      final preference = settings is Map
          ? settings['auth_preference'] ?? settings['authPreference']
          : null;
      final normalized = _normalize(preference);
      if (normalized != null) {
        await AppConfig.instance.persistAuthPreference(normalized);
        return _mode(normalized);
      }
    } catch (error) {
      print('Could not refresh public auth settings: $error');
    }
    return getCachedAuthType();
  }

  static Map<String, dynamic>? _normalize(dynamic value) {
    if (value is! Map) return null;
    final preference = Map<String, dynamic>.from(value);
    final raw = (preference['auth_method'] ?? preference['auth_type'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final mode = switch (raw) {
      'mobile_otp' || 'phone_otp' => 'mobile_otp',
      'email_otp' || 'otp' => 'email_otp',
      'email_password' || 'password' => 'password',
      _ => _bool(preference['mobile_otp'] ??
              preference['phone_otp'] ??
              preference['email_mobile'])
          ? 'mobile_otp'
          : _bool(preference['email_otp'])
              ? 'email_otp'
              : _bool(preference['email_password'])
                  ? 'password'
                  : null,
    };
    if (mode == null) return null;
    preference.addAll({
      'auth_method': mode,
      'mobile_otp': mode == 'mobile_otp',
      'email_otp': mode == 'email_otp',
      'email_password': mode == 'password',
    });
    return preference;
  }

  static bool _bool(dynamic value) =>
      value == true ||
      value == 1 ||
      const {'true', '1', 'yes', 'enabled'}
          .contains(value?.toString().trim().toLowerCase());

  static String _mode(Map<String, dynamic> preference) {
    final method = preference['auth_method']?.toString();
    if (method == 'mobile_otp') return 'mobile_otp';
    if (method == 'email_otp') return 'otp';
    return 'password';
  }

  /// Check if email OTP authentication is enabled
  static bool isEmailOtpEnabled() {
    final authPref = getAuthPreference();
    if (authPref?['auth_method'] != null) {
      return _mode(authPref!) == 'otp';
    }
    return authPref?['email_otp'] ?? false;
  }

  /// Check if email/password authentication is enabled
  static bool isEmailPasswordEnabled() {
    final authPref = getAuthPreference();
    if (authPref?['auth_method'] != null) {
      return _mode(authPref!) == 'password';
    }
    return authPref?['email_password'] ?? true;
  }

  /// Check if mobile authentication is enabled
  static bool isEmailMobileEnabled() {
    final authPref = getAuthPreference();
    return authPref?['mobile_otp'] == true ||
        authPref?['phone_otp'] == true ||
        authPref?['email_mobile'] == true ||
        _bool(authPref?['mobile_otp'] ??
            authPref?['phone_otp'] ??
            authPref?['email_mobile']) ||
        authPref?['auth_method'] == 'mobile_otp';
  }

  /// Get the current authentication type
  static String getAuthType() {
    return getCachedAuthType() ?? 'password';
  }

  /// Returns a mode only when it belongs to the active tenant's cached
  /// preference. Callers can fail closed when no matching tenant setting is
  /// available and the public-settings request fails.
  static String? getCachedAuthType() {
    final preference = getAuthPreference();
    if (preference == null) return null;
    final normalized = _normalize(preference);
    return normalized == null ? null : _mode(normalized);
  }

  /// Save auth preference to storage
  static void saveAuthPreference(Map<String, dynamic> authPref) {
    try {
      AppConfig.instance.persistAuthPreference(authPref);
    } catch (e) {
      print('Error saving auth preference: $e');
    }
  }
}
