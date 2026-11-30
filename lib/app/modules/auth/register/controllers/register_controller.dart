import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_settings_helper.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../provider/register_provider.dart';

class RegisterController extends GetxController {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final box = GetStorage();

  late TextEditingController emailController;
  late TextEditingController nameController;

  final isLoading = false.obs;
  final isChecked = false.obs;
  final isOtpMode = true.obs;

  final RegisterProvider registerProvider = RegisterProvider();
  Function()? _authListener;

  @override
  void onInit() {
    nameController = TextEditingController();
    emailController = TextEditingController();
    isChecked.value = false;
    loadAuthSettings();
    _authListener = box.listenKey('auth_preference', (_) => loadAuthSettings());
    super.onInit();
  }

  void loadAuthSettings() {
    isOtpMode.value = AuthSettingsHelper.isEmailOtpEnabled();
  }

  void toggleCheckbox() {
    isChecked.value = !isChecked.value;
  }

  String? validName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your full name';
    }
    if (value.trim().length < 2) {
      return 'Name is too short';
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

  void reset() {
    isChecked.value = false;
    nameController.clear();
    emailController.clear();
  }

  @override
  void onClose() {
    _authListener?.call();
    nameController.dispose();
    emailController.dispose();
    super.onClose();
  }

  Future<void> onSubmit() async {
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
      final result = await registerProvider.sendOtp(email, name);

      if (result != null) {
        HelperFunctions().showSnackBarSuccess('OTP sent to $email');
        Get.toNamed(
          Routes.OTP,
          arguments: {
            'email': email,
            'name': name,
            'context': 'register',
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
