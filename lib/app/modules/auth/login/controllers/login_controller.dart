import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_settings_helper.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class LoginController extends GetxController with BaseController {
  var obsecuretext = true.obs;
  var isLoading = false.obs;
  late TextEditingController emailController,
      passwordController,
      mobileController;
  late TextEditingController countryCodeController;
  var email = "";
  var password = "";

  final box = GetStorage();
  // Auth type from settings
  final authMode = 'email_otp'.obs;
  bool get isOtpMode => authMode.value != 'password';
  bool get isMobileOtpMode => authMode.value == 'mobile_otp';
  bool get authModeUnavailable => authMode.value == 'unavailable';
  final countryCode = '91'.obs;
  final authSettingsReady = false.obs;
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
    super.onInit();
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
    emailController = TextEditingController();
    passwordController = TextEditingController();
    mobileController = TextEditingController();
    countryCodeController = TextEditingController(text: '+91');
    refreshAuthSettings();
  }

  Future<void> refreshAuthSettings() async {
    authSettingsReady.value = false;
    authMode.value =
        await AuthSettingsHelper.refreshFromBackend() ?? 'unavailable';
    authSettingsReady.value = true;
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
  Future<void> onSubmit(GlobalKey<FormState> formKey) async {
    if (isLoading.value) return;
    if (!authSettingsReady.value) {
      HelperFunctions().showSnackBarError(
          'Authentication settings are loading. Please try again.');
      return;
    }
    if (authModeUnavailable) {
      HelperFunctions().showSnackBarError(
        'Store authentication settings could not be loaded. Try again when connected.',
      );
      return;
    }
    if (!formKey.currentState!.validate()) return;

    isLoading(true);

    try {
      final form = <String, dynamic>{
        'device_details': await HelperFunctions.getDeviceDetails(),
      };
      var otpEmail = '';
      var otpMobile = '';
      if (isMobileOtpMode) {
        final national = mobileController.text.replaceAll(RegExp(r'\D'), '');
        final code = countryCodeController.text.replaceAll(RegExp(r'\D'), '');
        if (national.length < 7 ||
            national.length > 15 ||
            code.isEmpty ||
            code.length > 4 ||
            national.length + code.length > 15) {
          HelperFunctions().showSnackBarError(
              'Enter a valid mobile number and country code.');
          return;
        }
        otpMobile = national;
        form['mobile'] = national;
        form['country_code'] = code;
      } else {
        otpEmail = emailController.text.trim();
        form['email'] = otpEmail;
      }
      if (authMode.value == 'password') {
        form['password'] = passwordController.text;
      }

      var response = await BasicProvider('auth/login')
          .postRequest(form)
          .catchError(handleError);

      if (response != null) {
        if (authMode.value == 'password' &&
            AuthDetails.hasUsableLoginToken(response)) {
          await _completePasswordLogin(response);
          return;
        }

        final otpArguments = <String, dynamic>{
          'email': otpEmail,
          'mobile': otpMobile,
          'country_code':
              countryCodeController.text.replaceAll(RegExp(r'\D'), ''),
          'context': 'login',
          'auth_mode': authMode.value,
          if (_redirectRoute != null) 'redirectRoute': _redirectRoute,
          if (_redirectArgs != null) 'redirectArgs': _redirectArgs,
          if (_redirectParameters != null)
            'redirectParameters': _redirectParameters,
        };
        HelperFunctions().showSnackBarSuccess(response is Map
            ? (response['message'] ?? 'Verification code sent').toString()
            : response.toString());
        Get.toNamed(Routes.OTP, arguments: otpArguments);
      }

      // if (response != null) {
      //   box.write('isLogin', true);
      //   Get.offAllNamed(Routes.BOTTOMBAR);
      // }
    } catch (e, stackTrace) {
      print('Login error: $e');
      print('Login stackTrace: $stackTrace');
    } finally {
      isLoading(false);
    }
  }

  Future<void> _completePasswordLogin(dynamic response) async {
    if (!AuthDetails.saveLoginResponse(response, markLoggedIn: false)) {
      HelperFunctions().showSnackBarError(
        'The server did not return a usable sign-in session.',
      );
      return;
    }

    try {
      final profile = await BasicProvider('auth/customer/profile')
          .getRequest(useCache: false, retry: false);
      if (profile == null || !AuthDetails.completeLogin()) {
        await AuthDetails.discardPendingLogin();
        HelperFunctions().showSnackBarError(
          'Could not confirm the sign-in session. Please try again.',
        );
        return;
      }
      box.write('userData', profile);

      try {
        await CartService.to.syncLocalCartToServer();
        await CartService.to.fetchCart(useCache: false);
        if (Get.isRegistered<WishListService>()) {
          await WishListService.to.fetchWishList();
        }
      } catch (error) {
        print('Account data refresh after password sign-in failed: $error');
      }

      HelperFunctions().showSnackBarSuccess('Login successful!');
      if (_redirectRoute != null) {
        Get.offAllNamed(
          _redirectRoute!,
          arguments: _redirectArgs,
          parameters: _redirectParameters,
        );
      } else {
        Get.offAllNamed(Routes.BOTTOMBAR);
      }
    } catch (error) {
      await AuthDetails.discardPendingLogin();
      HelperFunctions().showSnackBarError(
        'Could not confirm the sign-in session. Please try again.',
      );
    }
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    mobileController.dispose();
    countryCodeController.dispose();
    super.onClose();
  }
}
