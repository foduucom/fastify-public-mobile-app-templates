import 'dart:async';

import 'package:foddu/app/controllers/api_exception_handle_controller.dart';
import 'package:foddu/app/data/basic_provider.dart';
import 'package:foddu/app/routes/app_pages.dart';
import 'package:foddu/app/data/services/session_service.dart';
import 'package:foddu/constants/dynamic_theme.dart';
import 'package:foddu/core/config/app_config.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class SplashScreenController extends GetxController with BaseController {
  // Make these reactive using Rx
  var isLoading = true.obs;
  var progressValue = 0.0.obs; // Observable progress value
  List list = [];
  final box = GetStorage();

  @override
  void onInit() {
    super.onInit();
    unawaited(_initializeSplash());
  }

  Future<void> _initializeSplash() async {
    // Theme storage is optional. Continue to settings and route selection if
    // cached preferences cannot be read.
    try {
      await Get.find<ThemeController>().initThemeManager();
    } catch (error) {
      Get.log('Splash theme initialization skipped: $error');
    }
    await fetchSettings();
  }

  Future<void> fetchSettings() async {
    try {
      // Start progress
      progressValue.value = 0.1;
      await Future.delayed(
          const Duration(milliseconds: 100)); // Small delay for visual feedback

      progressValue.value = 0.3;
      // Startup configuration should not hold the splash indefinitely when the
      // backend is offline. Other requests keep their normal retry policy.
      final response = await BasicProvider('public-settings')
          .getRequest(retry: false)
          .timeout(const Duration(seconds: 8));

      progressValue.value = 0.6;

      if (response != null) {
        progressValue.value = 0.8;

        final settings = AppConfig.instance.applyPublicSettings(response);
        if (settings == null) {
          throw StateError('Store settings were missing from the response.');
        }

        final authPreference = settings['auth_preference'];

        // Save auth preference for use throughout the app
        box.write('auth_preference', authPreference);
        Get.log('Store settings loaded.');

        final palette = AppConfig.instance.extractThemePalette(settings);
        if (palette != null) {
          DynamicThemeManager().updateFromApi(palette);

          // Trigger app-wide theme rebuild
          Get.find<ThemeController>().refreshTheme();
        }

        progressValue.value = 0.9;

        await _routeAfterSettings();

        progressValue.value = 1.0; // Complete
      } else {
        throw Exception('Failed to load settings');
      }
    } catch (e) {
      Get.log('Error fetching store settings: $e');
      // A settings outage must not bypass validation of a stored session.
      await _routeAfterSettings();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _routeAfterSettings() async {
    final rawLogin = box.read('isLogin');
    final hasStoredLogin = rawLogin == true || rawLogin == 'true';
    final sessionIsValid =
        hasStoredLogin ? await SessionService.validateAtLaunch() : false;

    if (sessionIsValid) {
      Get.offAllNamed(Routes.BOTTOMBAR);
      return;
    }

    if (SessionService.pendingNotice != null) {
      Get.offAllNamed(Routes.LOGIN);
      Future.delayed(
          const Duration(milliseconds: 900), SessionService.showPendingNotice);
      return;
    }

    Get.offAllNamed(Routes.ONBOARDING);
  }
}
