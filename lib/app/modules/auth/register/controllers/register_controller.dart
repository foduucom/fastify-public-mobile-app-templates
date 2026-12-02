import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_settings_helper.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_phone_helper.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../provider/register_provider.dart';

class RegisterController extends GetxController {
  final box = GetStorage();

  late TextEditingController emailController;
  late TextEditingController nameController;
  late TextEditingController mobileController;
  late TextEditingController passwordController;
  late TextEditingController confirmPasswordController;
  final countryCode = '91'.obs;
  final countryIsoCode = 'IN'.obs;

  final isLoading = false.obs;
  final isChecked = false.obs;
  final isOtpMode = true.obs;
  final isMobileOtpMode = false.obs;
  final isPasswordMode = false.obs;
  final isPasswordVisible = false.obs;
  final isConfirmPasswordVisible = false.obs;
  final authSettingsReady = false.obs;
  final customerAuthAvailable = true.obs;

  final RegisterProvider registerProvider = RegisterProvider();
  Function()? _authListener;

  @override
  void onInit() {
    nameController = TextEditingController();
    emailController = TextEditingController();
    mobileController = TextEditingController();
    passwordController = TextEditingController();
    confirmPasswordController = TextEditingController();
    isChecked.value = false;
    _authListener = box.listenKey('auth_preference', (_) => loadAuthSettings());
    refreshAuthSettings();
    super.onInit();
  }

  Future<void> refreshAuthSettings() async {
    authSettingsReady.value = false;
    final refreshed = await AuthSettingsHelper.refreshFromBackend();
    customerAuthAvailable.value = refreshed.available;
    final type = refreshed.authType;
    if (type != null) {
      isMobileOtpMode.value = type == 'mobile_otp';
      isPasswordMode.value = type == 'password';
      isOtpMode.value = type != 'password';
    }
    authSettingsReady.value = true;
  }

  void loadAuthSettings() {
    final type = AuthSettingsHelper.getAuthType();
    isMobileOtpMode.value = type == 'mobile_otp';
    isPasswordMode.value = type == 'password';
    isOtpMode.value = type != 'password';
  }

  void toggleCheckbox() {
    isChecked.value = !isChecked.value;
  }

  String? validName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) {
      return 'Please enter your full name';
    }
    // Do not restrict customers to ASCII names. Reject numeric-only typos but
    // allow accents, non-Latin scripts, apostrophes, and hyphens.
    if (name.runes.length < 2 || RegExp(r'[0-9]').hasMatch(name)) {
      return 'Enter a valid name (at least 2 characters)';
    }
    return null;
  }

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
    if (value == null || value.isEmpty) return 'Please enter a password';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  String? validPasswordConfirmation(String? value) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != passwordController.text) return 'Passwords do not match';
    return null;
  }

  void reset() {
    isChecked.value = false;
    nameController.clear();
    emailController.clear();
    mobileController.clear();
    passwordController.clear();
    confirmPasswordController.clear();
  }

  @override
  void onClose() {
    _authListener?.call();
    nameController.dispose();
    emailController.dispose();
    mobileController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.onClose();
  }

  Future<void> onSubmit(GlobalKey<FormState> formKey) async {
    if (!authSettingsReady.value) {
      HelperFunctions().showSnackBarError(
          'Authentication settings are still loading. Please try again.');
      return;
    }
    if (!customerAuthAvailable.value) {
      HelperFunctions().showSnackBarError(
          'Customer registration is unavailable for this store. Please contact the store admin.');
      return;
    }
    if (!(formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (!isChecked.value) {
      HelperFunctions()
          .showSnackBarError('Please accept the Terms & Privacy Policy');
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    isLoading(true);

    try {
      final email = emailController.text.trim();
      final name = nameController.text.trim();
      final payload = <String, dynamic>{'name': name};
      final phone = isMobileOtpMode.value
          ? AuthPhoneHelper.parseNationalNumber(
              number: mobileController.text,
              countryCode: countryCode.value,
              countryIsoCode: countryIsoCode.value,
            )
          : null;
      if (isMobileOtpMode.value) {
        if (phone == null) {
          HelperFunctions()
              .showSnackBarError('Please enter a valid phone number');
          return;
        }
        payload.addAll({
          'mobile': phone.number,
          'country_code': phone.countryCode.replaceAll(RegExp(r'[^0-9]'), ''),
        });
      } else {
        payload['email'] = email;
      }
      if (isPasswordMode.value) payload['password'] = passwordController.text;
      final result = await registerProvider.registerCustomer(payload);

      if (result != null) {
        if (isPasswordMode.value) {
          HelperFunctions()
              .showSnackBarSuccess('Account created. Please sign in.');
          Get.offNamed(Routes.LOGIN, arguments: Get.arguments);
          return;
        }
        if (isMobileOtpMode.value) {
          final loginResult = await registerProvider.requestLoginOtp({
            'mobile': phone!.number,
            'country_code': phone.countryCode.replaceAll(RegExp(r'[^0-9]'), ''),
          });
          if (loginResult == null) return;
        }
        final incomingArgs = Get.arguments is Map ? Get.arguments as Map : null;
        HelperFunctions().showSnackBarSuccess(
            'OTP sent to ${isMobileOtpMode.value ? phone!.number : email}');
        Get.toNamed(
          Routes.OTP,
          arguments: {
            'email': isMobileOtpMode.value ? '' : email,
            'mobile': isMobileOtpMode.value ? phone!.number : '',
            'country_code': isMobileOtpMode.value
                ? phone!.countryCode.replaceAll(RegExp(r'[^0-9]'), '')
                : '',
            'name': name,
            'context': isMobileOtpMode.value ? 'login' : 'register',
            if (incomingArgs?['redirectRoute'] != null)
              'redirectRoute': incomingArgs!['redirectRoute'],
            if (incomingArgs?['redirectArgs'] != null)
              'redirectArgs': incomingArgs!['redirectArgs'],
          },
        );
      }
    } catch (e) {
      debugPrint('Registration error: $e');
    } finally {
      isLoading(false);
    }
  }
}
