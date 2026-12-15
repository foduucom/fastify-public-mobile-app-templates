import 'package:flutter/material.dart';
import 'package:foddu/app/routes/app_pages.dart';
import 'package:foddu/app/routes/auth_navigation.dart';
import 'package:foddu/constants/helper_functions.dart';
import 'package:get/get.dart';

import '../provider/register_provider.dart';

class RegisterController extends GetxController {
  late TextEditingController emailController, nameController;
  var isLoading = false.obs;

  final RegisterProvider registerProvider = RegisterProvider();

  @override
  void onInit() {
    nameController = TextEditingController();
    emailController = TextEditingController();
    super.onInit();
  }

  @override
  void onClose() {
    nameController.dispose();
    emailController.dispose();
    super.onClose();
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
    nameController.clear();
    emailController.clear();
  }

  Future<void> onSubmit() async {
    if (isLoading.value) return;
    debugPrint('RegisterController.onSubmit invoked');
    FocusManager.instance.primaryFocus?.unfocus();
    isLoading(true);
    try {
      final result = await registerProvider.sendOtp(
        emailController.text.trim(),
        nameController.text.trim(),
      );
      if (result == null) {
        throw StateError('The verification code could not be sent.');
      }
      Get.toNamed(Routes.OTP, arguments: {
        'email': emailController.text.trim(),
        'name': nameController.text.trim(),
        'context': 'register',
        ...AuthNavigation.carryRedirectArguments(Get.arguments),
      });
    } catch (e) {
      debugPrint('Registration request failed (${e.runtimeType}).');
      HelperFunctions().showSnackBarError(
        'Registration could not be started. Please try again.',
      );
    } finally {
      isLoading(false);
    }
  }
}
