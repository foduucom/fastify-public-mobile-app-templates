import 'package:flutter/widgets.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_settings_helper.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter/material.dart';

class RegisterController extends GetxController {
  var box = GetStorage();
  late TextEditingController mobileController,
      emailController,
      nameController,
      passwordController,
      countryCodeController;
  var isLoading = false.obs;
  var showPassword = false.obs;
  var isChecked = true.obs;

  // Auth settings
  var isOtpMode = false.obs;
  var isPasswordMode = true.obs;
  var isMobileOtpMode = false.obs;
  var authSettingsReady = false.obs;
  var authModeAvailable = false.obs;
  String? _redirectRoute;
  dynamic _redirectArgs;
  Map<String, String>? _redirectParameters;

  Map<String, dynamic> get authRedirectArguments => {
        if (_redirectRoute != null) 'redirectRoute': _redirectRoute,
        if (_redirectArgs != null) 'redirectArgs': _redirectArgs,
        if (_redirectParameters != null)
          'redirectParameters': _redirectParameters,
      };

  @override
  void onInit() {
    final args = Get.arguments;
    if (args is Map) {
      final route = args['redirectRoute']?.toString().trim();
      if (route != null && route.startsWith('/') && route != Routes.LOGIN) {
        _redirectRoute = route;
        _redirectArgs = args['redirectArgs'];
        final parameters = args['redirectParameters'];
        if (parameters is Map) {
          _redirectParameters = parameters.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          );
        }
      }
    }
    nameController = TextEditingController();
    mobileController = TextEditingController();
    emailController = TextEditingController();
    passwordController = TextEditingController();
    countryCodeController = TextEditingController(text: '+91');

    // Load auth settings
    final cachedMode = AuthSettingsHelper.getCachedAuthType();
    authModeAvailable.value = cachedMode != null;
    isMobileOtpMode.value = cachedMode == 'mobile_otp';
    isOtpMode.value = cachedMode == 'otp' || cachedMode == 'mobile_otp';
    isPasswordMode.value = cachedMode == 'password';
    refreshAuthSettings();
    super.onInit();
  }

  Future<void> refreshAuthSettings() async {
    authSettingsReady.value = false;
    final mode = await AuthSettingsHelper.refreshFromBackend();
    authModeAvailable.value = mode != null;
    isMobileOtpMode.value = mode == 'mobile_otp';
    isOtpMode.value = mode == 'otp' || mode == 'mobile_otp';
    isPasswordMode.value = mode == 'password';
    authSettingsReady.value = true;
  }

  void onChecked(val) {
    isChecked.value = val;
  }

  @override
  void onClose() {
    super.onClose();
    nameController.dispose();
    mobileController.dispose();
    emailController.dispose();
    passwordController.dispose();
    countryCodeController.dispose();
  }

  /// Main submit handler - routes to OTP or password flow
  Future<void> onSubmit(GlobalKey<FormState> formKey) async {
    if (isLoading.value) return;
    if (!authSettingsReady.value) {
      HelperFunctions().showSnackBarError(
        'Authentication settings are loading. Please try again.',
      );
      return;
    }
    if (!authModeAvailable.value) {
      HelperFunctions().showSnackBarError(
        'Store authentication settings could not be loaded. Try again when connected.',
      );
      return;
    }
    if (formKey.currentState!.validate()) {
      isLoading(true);

      try {
        final name = nameController.text.trim();
        final email = emailController.text.trim();
        final body = <String, dynamic>{
          'name': name,
          'device_details': await HelperFunctions.getDeviceDetails(),
        };
        var normalizedMobile = '';
        var normalizedCountryCode = '';
        if (isMobileOtpMode.value) {
          normalizedMobile =
              mobileController.text.replaceAll(RegExp(r'\D'), '');
          normalizedCountryCode =
              countryCodeController.text.replaceAll(RegExp(r'\D'), '');
          if (normalizedMobile.length < 7 ||
              normalizedMobile.length > 15 ||
              normalizedCountryCode.isEmpty ||
              normalizedCountryCode.length > 4 ||
              normalizedMobile.length + normalizedCountryCode.length > 15) {
            HelperFunctions().showSnackBarError(
              'Enter a valid mobile number and country dial code.',
            );
            return;
          }
          body.addAll({
            'mobile': normalizedMobile,
            'country_code': normalizedCountryCode,
          });
        } else {
          body['email'] = email;
          if (isPasswordMode.value) body['password'] = passwordController.text;
        }

        final response = await BasicProvider('auth/register').postRequest(body);
        if (response != null) {
          if (isMobileOtpMode.value) {
            final loginOtpResponse =
                await BasicProvider('auth/login').postRequest({
              'mobile': normalizedMobile,
              'country_code': normalizedCountryCode,
              'device_details': await HelperFunctions.getDeviceDetails(),
            });
            if (loginOtpResponse == null) return;
          }
          HelperFunctions().showSnackBarSuccess(response);
          if (isOtpMode.value) {
            Get.toNamed(Routes.OTP, arguments: {
              'email': isMobileOtpMode.value ? '' : email,
              'mobile': isMobileOtpMode.value ? normalizedMobile : '',
              'country_code':
                  isMobileOtpMode.value ? normalizedCountryCode : '',
              'name': name,
              'context': isMobileOtpMode.value ? 'login' : 'register',
              if (_redirectRoute != null) 'redirectRoute': _redirectRoute,
              if (_redirectArgs != null) 'redirectArgs': _redirectArgs,
              if (_redirectParameters != null)
                'redirectParameters': _redirectParameters,
            });
          } else {
            Get.offAllNamed(
              Routes.LOGIN,
              arguments: authRedirectArguments,
            );
          }
        }
      } catch (e) {
        print('Registration error: $e');
      } finally {
        isLoading(false);
      }
    }
  }
}
