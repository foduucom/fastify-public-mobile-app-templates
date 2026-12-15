import 'package:flutter/material.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import '/app/data/basic_provider.dart';
import '/app/routes/app_pages.dart';
import '/app/routes/auth_navigation.dart';
import '/constants/helper_functions.dart';
import '/app/modules/auth/auth_settings_helper.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class LoginController extends GetxController with BaseController {
  var obsecuretext = true.obs;
  var isLoading = false.obs;
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  late TextEditingController emailController, passwordController;
  var email = "";
  var password = "";

  final box = GetStorage();
  // Auth type from settings
  var isOtpMode = true.obs;

  @override
  void onInit() {
    super.onInit();
    emailController = TextEditingController();
    passwordController = TextEditingController();

    // Load auth settings
    loadAuthSettings();
    box.listenKey('auth_preference', (_) => loadAuthSettings());
  }

  void loadAuthSettings() {
    isOtpMode.value = AuthSettingsHelper.isEmailOtpEnabled();
    printInfo(info: 'Login mode updated (otpEnabled=${isOtpMode.value}).');
  }

  // Validate email format
  String? validEmail(String value) {
    if (!GetUtils.isEmail(value)) {
      return "Please provide a valid email!";
    }
    return null;
  }

  // Validate password
  String? validPassword(String value) {
    if (value.isEmpty || value.length < 6) {
      return "Password must be at least 6 characters long.";
    }
    return null;
  }

  /// Main submit handler - routes based on auth type
  Future<void> onSubmit() async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) return;

    isLoading(true);

    try {
      var form = {
        'email': emailController.text,
        'device_details': await HelperFunctions.getDeviceDetails(),
      };

      if (!isOtpMode.value) {
        form['password'] = passwordController.text;
      }

      var response = await BasicProvider('auth/login')
          .postRequest(form)
          .catchError(handleError);

      if (response != null) {
        final routeArgs = Get.arguments;
        final redirectRoute = routeArgs is Map
            ? AuthNavigation.validatedRedirect(routeArgs['redirectRoute'])
            : null;
        final redirectArgs =
            routeArgs is Map ? routeArgs['redirectArgs'] : null;
        final redirectParameters = routeArgs is Map &&
                routeArgs['redirectParameters'] is Map
            ? Map<String, String>.from(routeArgs['redirectParameters'] as Map)
            : null;
        if (!isOtpMode.value) {
          HelperFunctions().showSnackBarSuccess(response);
          Get.toNamed(Routes.OTP, arguments: {
            'email': emailController.text,
            if (redirectRoute != null) 'redirectRoute': redirectRoute,
            if (redirectArgs != null) 'redirectArgs': redirectArgs,
            if (redirectParameters != null)
              'redirectParameters': redirectParameters,
          });
        } else {
          // Get.toNamed(Routes.BOTTOMBAR);
          HelperFunctions().showSnackBarSuccess(response);
          Get.toNamed(Routes.OTP, arguments: {
            'email': emailController.text,
            if (redirectRoute != null) 'redirectRoute': redirectRoute,
            if (redirectArgs != null) 'redirectArgs': redirectArgs,
            if (redirectParameters != null)
              'redirectParameters': redirectParameters,
          });
        }
      }

      // if (response != null) {
      //   box.write('isLogin', true);
      //   Get.offAllNamed(Routes.BOTTOMBAR);
      // }
    } catch (e) {
      printInfo(info: 'Login request failed (${e.runtimeType}).');
    } finally {
      isLoading(false);
    }
  }

  @override
  void onClose() {
    // emailController.dispose();
    // passwordController.dispose();
    super.onClose();
  }
}
