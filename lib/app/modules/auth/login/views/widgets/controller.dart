import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '/app/controllers/api_exception_handle_controller.dart';
import '/app/data/basic_provider.dart';
// ✅ added
import '/app/modules/auth/auth_settings_helper.dart';
import '/app/routes/app_pages.dart';
import '/app/routes/auth_navigation.dart';
import '/constants/helper_functions.dart';

class CreateAccountController extends GetxController with BaseController {
  // ── State ────────────────────────────────────────────────────
  final obscureText = true.obs;
  final isLoading = false.obs;
  final isOtpMode = true.obs; // Safe default is OTP

  // ── Form ─────────────────────────────────────────────────────
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  late TextEditingController emailController;
  late TextEditingController passwordController;

  final box = GetStorage();
  Function()? _authListener;

  @override
  void onInit() {
    super.onInit();
    emailController = TextEditingController();
    passwordController = TextEditingController();
    _loadAuthSettings();

    // Listen for background settings changes
    _authListener =
        box.listenKey('auth_preference', (_) => _loadAuthSettings());
  }

  @override
  void onClose() {
    _authListener?.call();
    emailController.dispose();
    passwordController.dispose();
    super.onClose();
  }

  // ── Auth Settings ─────────────────────────────────────────────
  void _loadAuthSettings() {
    isOtpMode.value = AuthSettingsHelper.isEmailOtpEnabled();
    debugPrint('Login mode updated (otpEnabled=${isOtpMode.value}).');
  }

  void togglePassword() => obscureText.toggle();

  // ── Skip (guest) ──────────────────────────────────────────────
  void skipLogin() {
    // Guest skips login — no token, no socket connection needed
    Get.offAllNamed('/bottombar');
  }

  // ── Validators ────────────────────────────────────────────────
  String? validEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your email';
    }
    if (!GetUtils.isEmail(value.trim())) {
      return 'Please provide a valid email!';
    }
    return null;
  }

  String? validPassword(String? value) {
    if (isOtpMode.value) return null; // Password not required in OTP mode
    if (value == null || value.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  // ── Submit ────────────────────────────────────────────────────
  Future<void> onSubmit() async {
    if (isLoading.value) return;
    if (formKey.currentState != null && !formKey.currentState!.validate()) {
      return;
    }

    isLoading(true);

    try {
      final deviceDetails = await HelperFunctions.getDeviceDetails().catchError(
        (_) => <String, dynamic>{
          'type': 'unknown',
          'mobile_name': 'unknown',
          'version': 'unknown',
        },
      );
      final form = <String, dynamic>{
        'email': emailController.text.trim(),
        'device_details': deviceDetails,
      };

      if (!isOtpMode.value) {
        form['password'] = passwordController.text;
      }

      final response = await BasicProvider('auth/login')
          .postRequest(form)
          .catchError(handleError);

      if (response == null) {
        HelperFunctions()
            .showSnackBarError('We could not start sign-in. Please try again.');
        return;
      }
      final status = response is Map
          ? int.tryParse(
              (response['status'] ?? response['statusCode'] ?? '').toString())
          : null;
      if (status != null && status >= 400) {
        HelperFunctions().showSnackBarError(
          (response['message'] ??
                  response['error'] ??
                  'Sign-in was not accepted.')
              .toString(),
        );
        return;
      }

      if (response != null) {
        String message = 'OTP sent successfully!';
        if (response is Map) {
          message = response['message'] ??
              response['msg'] ??
              response['data'] ??
              message;
        } else if (response is String) {
          message = response;
        }
        HelperFunctions().showSnackBarSuccess(message);

        // ✅ Go to OTP — socket connects AFTER OTP success in OTP controller
        Get.toNamed(Routes.OTP, arguments: {
          'email': emailController.text.trim(),
          'context': 'login',
          ...AuthNavigation.carryRedirectArguments(Get.arguments),
        });
      }
    } catch (e) {
      debugPrint('Login request failed (${e.runtimeType}).');
      HelperFunctions().showSnackBarError(
        e.toString().replaceFirst('Exception:', '').trim(),
      );
    } finally {
      isLoading(false);
    }
  }
}
