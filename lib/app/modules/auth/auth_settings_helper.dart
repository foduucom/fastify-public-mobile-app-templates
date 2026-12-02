import 'package:get_storage/get_storage.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';
import 'package:http/http.dart' as http;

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
  static Future<AuthPreferenceRefreshResult> refreshFromBackend() async {
    try {
      dynamic response;
      try {
        response =
            await BasicProvider('public-settings').getRequest(useCache: false);
      } catch (apiError) {
        // The storefront form remains a usable configuration source during a
        // public-settings outage; do not hide a working sign-in form because
        // this endpoint is temporarily unavailable.
        print('Could not load public auth settings: $apiError');
      }
      final settings = AppConfig.instance.applyPublicSettings(response);
      final preference = settings?['auth_preference'];
      final storefrontMode = await _readRenderedStorefrontAuth();
      final apiMethod = preference is Map
          ? _normalizeAuthType(preference['auth_method']?.toString())
          : null;
      // An explicit auth_method from the backend is the source of truth.
      // The rendered storefront form is only a fallback for older APIs that
      // omit the method (or when public-settings is unavailable).
      final method = apiMethod ?? storefrontMode?.authType;
      if (method == null) {
        return const AuthPreferenceRefreshResult.unavailable();
      }
      print(
        'Customer auth mode resolved to $method from '
        '${apiMethod != null ? 'public-settings' : 'storefront fallback'}.',
      );

      // Persist the resolved mode so Login, Registration, and Checkout render
      // the same authentication form.
      final normalizedPreference = preference is Map
          ? Map<String, dynamic>.from(preference)
          : <String, dynamic>{};
      normalizedPreference.addAll({
        'auth_method': method == 'password'
            ? 'email_password'
            : method == 'otp'
                ? 'email_otp'
                : 'mobile_otp',
        'email_otp': method == 'otp',
        'email_password': method == 'password',
        'mobile_otp': method == 'mobile_otp',
      });
      await _box.write('auth_preference', normalizedPreference);
      final apiAvailabilityKnown =
          settings?.containsKey('customer_auth_allowed') == true &&
              settings?.containsKey('provider_ready') == true;
      final apiAllowsAuth = apiAvailabilityKnown &&
          _toBool(settings?['customer_auth_allowed'], false) &&
          _toBool(settings?['provider_ready'], false);
      final apiExplicitlyBlocksAuth =
          (settings?.containsKey('customer_auth_allowed') == true &&
                  !_toBool(settings?['customer_auth_allowed'], false)) ||
              (settings?.containsKey('provider_ready') == true &&
                  !_toBool(settings?['provider_ready'], false));
      return AuthPreferenceRefreshResult(
        authType: method,
        available: apiExplicitlyBlocksAuth
            ? false
            : apiAvailabilityKnown
                ? apiAllowsAuth
                : storefrontMode?.available ?? apiAllowsAuth,
      );
    } catch (e) {
      print('Could not refresh customer auth preference: $e');
      return const AuthPreferenceRefreshResult.unavailable();
    }
  }

  /// Read the customer sign-in form as rendered by the parent storefront.
  /// This is used to bridge the backend's stale public-settings cache until
  /// its cache-key bug is corrected.
  static Future<AuthPreferenceRefreshResult?>
      _readRenderedStorefrontAuth() async {
    try {
      final uri = Uri.https(AppConfig.instance.websiteDomain, '/');
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final html = response.body;
      if (html.contains('Customer Logins Disabled')) {
        return const AuthPreferenceRefreshResult.unavailable();
      }

      final formStart = html.indexOf('id="customerLoginForm"');
      if (formStart < 0) return null;
      final formEnd = html.indexOf('</form>', formStart);
      if (formEnd < 0) return null;
      final form = html.substring(formStart, formEnd);
      final isMobile = RegExp(r'<input[^>]+name="mobile"', caseSensitive: false)
          .hasMatch(form);
      final hasPassword = RegExp(
        r'<input[^>]+(?:id="loginPassword"|name="password")',
        caseSensitive: false,
      ).hasMatch(form);
      return AuthPreferenceRefreshResult(
        authType: isMobile
            ? 'mobile_otp'
            : hasPassword
                ? 'password'
                : 'otp',
        available: true,
      );
    } catch (e) {
      print('Could not read storefront login mode: $e');
      return null;
    }
  }

  static String? _normalizeAuthType(String? value) {
    final rawMethod = value?.trim().toLowerCase();
    return switch (rawMethod) {
      'mobile_otp' || 'phone_otp' => 'mobile_otp',
      'email_otp' || 'otp' => 'otp',
      'email_password' || 'password' => 'password',
      _ => null,
    };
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
    final authMethod =
        authPref?['auth_method']?.toString().toLowerCase().trim();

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

class AuthPreferenceRefreshResult {
  final String? authType;
  final bool available;

  const AuthPreferenceRefreshResult({
    required this.authType,
    required this.available,
  });

  const AuthPreferenceRefreshResult.unavailable()
      : authType = null,
        available = false;
}
