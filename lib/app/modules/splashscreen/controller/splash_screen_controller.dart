import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/data/services/session_service.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class SplashScreenController extends GetxController with BaseController {
  final isLoading = true.obs;
  final progressValue = 0.0.obs;
  final statusMessage = 'Preparing your store…'.obs;
  final startupError = RxnString();
  final box = GetStorage();

  @override
  void onInit() {
    super.onInit();
    fetchSettings();
  }

  Future<void> fetchSettings() async {
    if (isLoading.value && progressValue.value > 0) return;

    isLoading.value = true;
    startupError.value = null;
    progressValue.value = 0.08;
    statusMessage.value = 'Checking your session…';

    try {
      // Session validation is bounded and preserves a stored session on
      // transient network failures. Complete it before choosing an entry route.
      if (AuthDetails.isUserLogin()) {
        await SessionService.validateAtLaunch();
      }

      progressValue.value = 0.32;
      statusMessage.value = 'Loading store settings…';

      // BasicProvider can return its stale cache when offline. Disable its long
      // retry loop here so Splash can present a retry action promptly.
      final response = await BasicProvider('public-settings')
          .getRequest(retry: false)
          .timeout(const Duration(seconds: 18));

      progressValue.value = 0.72;
      final settings = AppConfig.instance.applyPublicSettings(response);
      if (settings == null) {
        throw StateError('Store settings were missing from the response.');
      }

      final palette = AppConfig.instance.extractThemePalette(settings);
      if (palette != null && DynamicThemeManager().updateFromApi(palette)) {
        Get.find<ThemeController>().refreshTheme();
      }
      // An absent or invalid palette does not block startup: ThemeManager
      // supplies its neutral shell palette until a valid store theme is loaded.

      progressValue.value = 1;
      statusMessage.value = 'Ready';
      _routeFromResolvedState();
    } catch (error) {
      startupError.value =
          'We couldn’t load the latest store settings. Check your connection and retry, or continue with saved settings.';
      statusMessage.value = 'Store setup needs attention';
      // Fail closed for guest access when no saved policy exists. Continuing
      // still opens the appropriate onboarding/login path instead of trapping
      // the customer behind a theme-only screen.
      Get.log('Splash startup settings failed: $error');
    } finally {
      isLoading.value = false;
      if (SessionService.pendingNotice != null) {
        Future.delayed(const Duration(milliseconds: 400),
            SessionService.showPendingNotice);
      }
    }
  }

  void continueWithSavedSettings() {
    if (isLoading.value) return;
    _routeFromResolvedState();
  }

  void _routeFromResolvedState() {
    if (AuthDetails.isUserLogin()) {
      Get.offAllNamed(Routes.BOTTOMBAR);
      return;
    }

    // With guest checkout disabled (or not yet known), every unauthenticated
    // launch goes through Onboarding before Login, including returning users.
    if (!AppConfig.instance.isGuestCheckoutEnabled) {
      Get.offAllNamed(Routes.ONBOARDING);
      return;
    }

    final hasCompletedOnboarding = box.read('isIntroViewed') == true;
    Get.offAllNamed(
      hasCompletedOnboarding ? Routes.BOTTOMBAR : Routes.ONBOARDING,
    );
  }
}
