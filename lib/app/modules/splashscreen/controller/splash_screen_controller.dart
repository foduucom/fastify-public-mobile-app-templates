import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';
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

    // 1. Initialize the Theme Manager (delayed from main.dart)
    Get.find<ThemeController>().initThemeManager().then((_) {
      // 2. Then proceed to fetch the latest settings and route
      fetchSettings();
    });
  }

  Future<void> fetchSettings() async {
    try {
      // Start progress
      progressValue.value = 0.1;
      await Future.delayed(
          Duration(milliseconds: 100)); // Small delay for visual feedback

      progressValue.value = 0.3;
      var response = await BasicProvider('public-settings').getRequest();

      progressValue.value = 0.6;

      if (response != null) {
        progressValue.value = 0.8;

        final storeSettings = AppConfig.instance.applyPublicSettings(response);
        if (storeSettings != null) {
          final palette = AppConfig.instance.extractThemePalette(storeSettings);
          if (palette != null) {
            final themeUpdated = DynamicThemeManager().updateFromApi(palette);
            if (themeUpdated) Get.find<ThemeController>().refreshTheme();
          }
        }

        progressValue.value = 0.9;

        // Route logged-in users and returning guests straight to the main app
        bool isLogin = box.read('isLogin') == true || box.read('isLogin') == 'true';
        bool isIntroViewed = box.read('isIntroViewed') == true;

        if (isLogin || isIntroViewed) {
          Get.offAllNamed(Routes.BOTTOMBAR);
        } else {
          // Route first-time unauthenticated users to onboarding
          Get.offAllNamed(Routes.ONBOARDING);
        }

        progressValue.value = 1.0; // Complete
      } else {
        throw Exception('Failed to load settings');
      }
    } catch (e) {
      print('Error fetching settings: $e');
      // A server hiccup must never sign a returning user out or force login.
      final isLogin = box.read('isLogin') == true || box.read('isLogin') == 'true';
      final isIntroViewed = box.read('isIntroViewed') == true;
      if (isLogin || isIntroViewed) {
        Get.offAllNamed(Routes.BOTTOMBAR);
      } else {
        Get.offAllNamed(Routes.ONBOARDING);
      }
    } finally {
      isLoading.value = false;
    }
  }
}
