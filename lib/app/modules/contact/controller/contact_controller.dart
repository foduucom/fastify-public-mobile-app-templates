import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class ContactController extends GetxController with BaseController {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final messageController = TextEditingController();
  final isLoading = false.obs;

  final GetStorage box = GetStorage();
  final boxUserData = <String, dynamic>{}.obs;

  @override
  void onInit() {
    super.onInit();
    final stored = box.read('userDetails');
    if (stored is Map) {
      final rawUser = stored['userData'] ?? stored['userData '];
      final user = rawUser is Map ? rawUser : stored['user'];
      if (user is Map) {
        boxUserData.assignAll({
          'type': stored['type'],
          'user': Map<String, dynamic>.from(user),
        });
        nameController.text = user['name']?.toString() ?? '';
        emailController.text = user['email']?.toString() ?? '';
        phoneController.text =
            (user['mobile'] ?? user['phone'])?.toString() ?? '';
      }
    }
  }

  @override
  void onClose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    messageController.dispose();
    super.onClose();
  }

  Future<void> sendFormData(GlobalKey<FormState> formKey) async {
    if (isLoading.value || !(formKey.currentState?.validate() ?? false)) return;
    if (messageController.text.trim().isEmpty) return;

    isLoading.value = true;
    final user = boxUserData['user'];
    final isCustomer = boxUserData['type'] == 'customer';
    final isVendor = boxUserData['type'] == 'vendor';
    final form = FormData({
      'name': nameController.text.trim(),
      'email': emailController.text.trim(),
      'mobile': phoneController.text.trim(),
      'content': messageController.text.trim(),
      'type': Platform.isAndroid ? 'Android App' : 'iOS App',
      'customer_id': isCustomer && user is Map ? user['id'] : null,
      'vendor_id': isVendor && user is Map ? user['id'] : null,
    });

    try {
      final response = await BasicProvider('frontend/contact/create')
          .postRequest(form)
          .catchError(handleError);
      if (response == null) return;
      HelperFunctions().showSnackBarSuccess(
        response is Map
            ? (response['message']?.toString() ?? 'Message sent successfully')
            : response.toString(),
      );
      nameController.clear();
      emailController.clear();
      phoneController.clear();
      messageController.clear();
    } catch (_) {
      // BasicProvider and BaseController provide the user-facing error state.
    } finally {
      isLoading.value = false;
    }
  }
}
