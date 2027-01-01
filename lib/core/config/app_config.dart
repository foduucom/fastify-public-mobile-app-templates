import 'package:flutter/foundation.dart';
import 'package:get_storage/get_storage.dart';

/// Runtime tenant configuration shared by native builds and the web emulator.
/// Web query parameters take priority, then build-time defines, then (web only)
/// the saved tenant snapshot, then the target app's existing defaults. Native
/// builds never take the domain, access key or socket URL from storage, so a changed default
/// reaches installed apps.
class AppConfig {
  AppConfig._();

  static final AppConfig instance = AppConfig._();

  static const _domainDefine = String.fromEnvironment('DOMAIN_NAME');
  static const _keyDefine = String.fromEnvironment('ACCESS_KEY');
  static const _socketDefine = String.fromEnvironment('SOCKET_URL');
  static const _appModeDefine = String.fromEnvironment('APP_MODE');
  static const _appNameDefine = String.fromEnvironment('APP_NAME');
  static const _supportEmailDefine = String.fromEnvironment('SUPPORT_EMAIL');
  static const _supportContactDefine =
      String.fromEnvironment('SUPPORT_CONTACT');
  static const _defaultDomain = 'jewel-ecomm.foduu.store';
  static const _defaultAccessKey =
      '6e47b6eac8cef5eb41ed04c194762f4da3edc0d0aaee79fc';
  static const _defaultSocketUrl = 'https://studio.foduu.store/';
  static const _storageKey = 'tenant_config';

  String websiteDomain = _defaultDomain;
  String accessKey = _defaultAccessKey;
  String socketUrl = _defaultSocketUrl;
  String initialSlug = 'home';
  String appMode = _appModeDefine.isNotEmpty ? _appModeDefine : 'test';
  String appName = _appNameDefine.isNotEmpty ? _appNameDefine : 'JewelCraft';
  String supportEmail = _supportEmailDefine.isNotEmpty
      ? _supportEmailDefine
      : 'support@vbought.com';
  String supportContact = _supportContactDefine.isNotEmpty
      ? _supportContactDefine
      : '1-800-570-7777';
  bool isOtpLogin = false;

  String get url => 'https://$websiteDomain/';
  String get apiUrl => '${url}api/';
  String get assetUrl => '${url}images/';

  static Future<AppConfig> init() async {
    final config = instance;
    final box = GetStorage();
    final saved = box.read(_storageKey);
    final savedMap = saved is Map ? saved : const <dynamic, dynamic>{};

    final web = kIsWeb ? _readWebParameters() : const <String, String>{};
    final savedDomain =
        _cleanDomain(savedMap['websiteDomain']?.toString() ?? '');
    final selectedDomain = _cleanDomain(_firstNonEmpty([
      web['domain_name'],
      web['domain'],
      _domainDefine,
      if (kIsWeb) savedDomain,
      _defaultDomain,
    ])!);
    final savedTenantMatches = savedDomain == selectedDomain;
    config.websiteDomain = selectedDomain;
    config.accessKey = _firstNonEmpty([
          web['api_key'],
          web['access_key'],
          _keyDefine,
          if (kIsWeb && savedTenantMatches) savedMap['accessKey'],
          if (selectedDomain == _defaultDomain) _defaultAccessKey,
        ]) ??
        '';
    config.socketUrl = _normalizeUrl(_firstNonEmpty([
      web['socket_url'],
      web['studio_url'],
      _socketDefine,
      if (kIsWeb && savedTenantMatches) savedMap['socketUrl'],
      _defaultSocketUrl,
    ])!);
    config.initialSlug = _firstNonEmpty([
      web['slug'],
      if (savedTenantMatches) savedMap['initialSlug'],
      'home',
    ])!;
    config.appMode = _firstNonEmpty([
      web['app_mode'],
      _appModeDefine,
      savedMap['appMode'],
      'test',
    ])!;
    config.appName = _firstNonEmpty([
      _appNameDefine,
      // 'Store' was the old built-in default that installs have saved.
      if (savedMap['appName'] != 'Store') savedMap['appName'],
      'JewelCraft',
    ])!;
    config.supportEmail = _firstNonEmpty([
      _supportEmailDefine,
      savedMap['supportEmail'],
      'support@vbought.com',
    ])!;
    config.supportContact = _firstNonEmpty([
      _supportContactDefine,
      savedMap['supportContact'],
      '1-800-570-7777',
    ])!;

    final priorDomain = savedDomain;
    final priorKey = savedMap['accessKey']?.toString() ?? '';
    final hasTenantSnapshot = priorDomain.isNotEmpty && priorKey.isNotEmpty;
    final tenantChanged = !hasTenantSnapshot ||
        priorDomain != config.websiteDomain ||
        priorKey != config.accessKey;
    if (tenantChanged) {
      // Legacy auth keys are global. Invalidate them before any network-owning
      // service starts so credentials from an unknown/previous tenant cannot
      // be sent to the resolved tenant.
      await box.remove('isLogin');
      await box.remove('token');
      await box.remove('tokenExpiry');
      await box.remove('userData');
      await box.remove('auth_preference');
      config.isOtpLogin = false;
    } else if (savedMap['authPreference'] is Map) {
      await box.write('auth_preference', savedMap['authPreference']);
      config.isOtpLogin = _resolveOtpLogin(
        Map<String, dynamic>.from(savedMap['authPreference'] as Map),
      );
    } else {
      await box.remove('auth_preference');
      config.isOtpLogin = false;
    }

    // Emulator deployments may host Studio's socket on the same origin.
    if (kIsWeb &&
        web['socket_url'] == null &&
        web['studio_url'] == null &&
        _socketDefine.isEmpty &&
        Uri.base.hasAuthority &&
        Uri.base.path.contains('/owner/emulator')) {
      config.socketUrl = _normalizeUrl(Uri.base.origin);
    }

    await box.write(_storageKey, {
      'websiteDomain': config.websiteDomain,
      'accessKey': config.accessKey,
      'socketUrl': config.socketUrl,
      'initialSlug': config.initialSlug,
      'appMode': config.appMode,
      'appName': config.appName,
      'supportEmail': config.supportEmail,
      'supportContact': config.supportContact,
      if (!tenantChanged && savedMap['authPreference'] is Map)
        'authPreference': savedMap['authPreference'],
    });
    return config;
  }

  Future<void> persistAuthPreference(dynamic preference) async {
    if (preference is! Map) return;
    final normalized = Map<String, dynamic>.from(preference);
    await GetStorage().write('auth_preference', normalized);
    isOtpLogin = _resolveOtpLogin(normalized);
    await GetStorage().write(_storageKey, {
      'websiteDomain': websiteDomain,
      'accessKey': accessKey,
      'socketUrl': socketUrl,
      'initialSlug': initialSlug,
      'appMode': appMode,
      'appName': appName,
      'supportEmail': supportEmail,
      'supportContact': supportContact,
      'authPreference': normalized,
    });
  }

  static Map<String, String> _readWebParameters() {
    final parameters = <String, String>{};
    parameters.addAll(Uri.base.queryParameters);
    if (Uri.base.fragment.isNotEmpty) {
      try {
        final fragment = Uri.parse(Uri.base.fragment);
        fragment.queryParameters.forEach((key, value) {
          parameters.putIfAbsent(key, () => value);
        });
      } catch (_) {
        // Malformed fragment parameters do not invalidate query parameters.
      }
    }
    return parameters;
  }

  static String? _firstNonEmpty(Iterable<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  static bool _resolveOtpLogin(Map<String, dynamic> preference) {
    final method = (preference['auth_method'] ??
            preference['auth_type'] ??
            preference['login_type'] ??
            '')
        .toString()
        .trim()
        .toLowerCase();
    if (method.isNotEmpty) {
      return method == 'otp' ||
          method == 'email_otp' ||
          method == 'mobile_otp' ||
          method == 'phone_otp' ||
          method == 'mobile';
    }

    final otpEnabled = _asBool(preference['otp_login']) ||
        _asBool(preference['mobile_login']) ||
        _asBool(preference['phone_login']) ||
        _asBool(preference['mobile_otp']) ||
        _asBool(preference['phone_otp']) ||
        _asBool(preference['email_otp']) ||
        _asBool(preference['email_mobile']);
    final passwordEnabled = _asBool(preference['email_login']) ||
        _asBool(preference['password_login']) ||
        _asBool(preference['email_password']);
    return otpEnabled && !passwordEnabled;
  }

  static bool _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    return const {'true', '1', 'yes', 'enabled'}
        .contains(value?.toString().trim().toLowerCase());
  }

  static String _cleanDomain(String value) {
    var domain = value.trim().replaceFirst(RegExp(r'^https?://'), '');
    while (domain.endsWith('/')) {
      domain = domain.substring(0, domain.length - 1);
    }
    return domain;
  }

  static String _normalizeUrl(String value) {
    final normalized = value.trim();
    return normalized.endsWith('/') ? normalized : '$normalized/';
  }
}
