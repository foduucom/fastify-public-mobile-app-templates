import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_settings_helper.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'package:foduu_ecommerce/app/modules/auth/login/provider/login_provider.dart';

class LoginController extends GetxController with BaseController {
  var obsecuretext = true.obs;
  var isLoading = false.obs;

  late TextEditingController emailController;
  late TextEditingController passwordController;
  late TextEditingController mobileController;
  var email = "";
  var countryCode = "91".obs;

  final box = GetStorage();
  final LoginProvider loginProvider = LoginProvider();

  // Auth types from settings
  var isOtpMode = true.obs; // Default to OTP mode
  var isPasswordMode = false.obs;
  var isMobileOtpMode = false.obs;
  var authSettingsReady = false.obs;
  var customerAuthAvailable = true.obs;
  Function()? _authListener;
  String? redirectRoute;
  dynamic redirectArgs;

  // Toggle password visibility (kept for compatibility)
  void togglePasswordVisibility() {
    obsecuretext.value = !obsecuretext.value;
  }

  @override
  void onInit() {
    super.onInit();
    emailController = TextEditingController();
    passwordController = TextEditingController();
    mobileController = TextEditingController();

    final args = Get.arguments;
    if (args is Map) {
      redirectRoute = args['redirectRoute']?.toString();
      redirectArgs = args['redirectArgs'];
    }

    // Reactively listen to auth_preference changes in storage
    _authListener = box.listenKey('auth_preference', (value) {
      loadAuthSettings();
    });
    refreshAuthSettings();
  }

  Future<void> refreshAuthSettings() async {
    authSettingsReady.value = false;
    final refreshed = await AuthSettingsHelper.refreshFromBackend();
    customerAuthAvailable.value = refreshed.available;
    if (refreshed.authType != null) {
      _applyAuthType(refreshed.authType!);
    }
    debugPrint(
      'Login auth settings resolved from storefront/public-settings: '
      '${refreshed.authType ?? 'unavailable'}; available=${refreshed.available}',
    );
    authSettingsReady.value = true;
  }

  void loadAuthSettings() {
    _applyAuthType(AuthSettingsHelper.getAuthType());
  }

  void _applyAuthType(String authType) {
    if (authType == 'mobile_otp') {
      isMobileOtpMode.value = true;
      isOtpMode.value = true;
      isPasswordMode.value = false;
    } else if (authType == 'otp' || authType == 'email_otp') {
      isMobileOtpMode.value = false;
      isOtpMode.value = true;
      isPasswordMode.value = false;
    } else {
      isMobileOtpMode.value = false;
      isOtpMode.value = false;
      isPasswordMode.value = true;
    }

    print(
        'Login Auth Mode - OTP: ${isOtpMode.value}, Password: ${isPasswordMode.value}, Mobile OTP: ${isMobileOtpMode.value}');
  }

  // Validate email format
  String? validEmail(String? value) {
    final candidate = value?.trim() ?? '';
    if (candidate.isEmpty) {
      return "Please enter your email";
    }
    if (!GetUtils.isEmail(candidate)) {
      return "Please provide a valid email!";
    }
    return null;
  }

  /// Main submit handler - routes to OTP or password flow
  Future<void> onSubmit(GlobalKey<FormState> formKey) async {
    if (!authSettingsReady.value) {
      HelperFunctions().showSnackBarError(
          'Authentication settings are still loading. Please try again.');
      return;
    }
    if (!customerAuthAvailable.value) {
      HelperFunctions().showSnackBarError(
          'Customer login is unavailable for this store. Please contact the store admin.');
      return;
    }
    // Validate form
    if (!(formKey.currentState?.validate() ?? false)) return;

    // Show loading state
    isLoading(true);

    try {
      if (isPasswordMode.value) {
        // Password-based login
        await _loginWithPassword();
      } else if (isMobileOtpMode.value) {
        // Mobile OTP based login
        await _requestOtp(isMobile: true);
      } else {
        // OTP-based login (current flow)
        await _requestOtp(isMobile: false);
      }
    } catch (e) {
      print('Submit error: $e');
    } finally {
      isLoading(false);
    }
  }

  /// Request OTP (current flow)
  Future<void> _requestOtp({bool isMobile = false}) async {
    try {
      // Prepare login form data
      Map<String, dynamic> form = {};

      if (isMobile) {
        var mobile = mobileController.text.trim();
        // Remove non-digits
        mobile = mobile.replaceAll(RegExp(r'[^0-9]'), '');
        if (mobile.length > 10) mobile = mobile.substring(mobile.length - 10);

        if (mobile.length != 10) {
          HelperFunctions()
              .showSnackBarError('Please enter a valid 10-digit phone number');
          return;
        }

        form['mobile'] = mobile;
        form['country_code'] = countryCode.value.replaceAll('+', '');
      } else {
        form['email'] = emailController.text.trim();
        if (form['email'].isEmpty || !GetUtils.isEmail(form['email'])) {
          HelperFunctions().showSnackBarError('Please enter a valid email');
          return;
        }
      }

      // Add device details with error handling
      try {
        form['device_details'] = await HelperFunctions.getDeviceDetails();
      } catch (e) {
        print('Could not get device details: $e');
        form['device_details'] = {
          'device_type': 'unknown',
          'device_model': 'unknown',
          'os_version': 'unknown',
        };
      }

      // Make API call for OTP request
      var response = await BasicProvider('auth/login')
          .postRequest(form)
          .catchError(handleError);

      // Handle response safely
      if (response != null) {
        // Extract message safely
        String successMessage = '';
        if (response is Map<String, dynamic>) {
          successMessage = response['message'] ??
              response['msg'] ??
              'OTP sent successfully!';
        } else if (response is String) {
          successMessage = response;
        } else {
          successMessage = 'OTP sent successfully!';
        }

        HelperFunctions().showSnackBarSuccess(successMessage);

        // Navigate to OTP verification screen
        Get.toNamed(Routes.OTP, arguments: {
          'email': isMobile ? '' : emailController.text.trim(),
          'mobile': isMobile ? mobileController.text.trim() : '',
          'country_code': isMobile ? countryCode.value.replaceAll('+', '') : '',
          'from_login': true,
          'context': 'login', // Explicitly set context
          if (redirectRoute != null) 'redirectRoute': redirectRoute,
          if (redirectArgs != null) 'redirectArgs': redirectArgs,
        });
      }
    } catch (e, stackTrace) {
      String errorMessage = e.toString();
      // Clean up error message
      errorMessage = errorMessage.replaceAll('Exception:', '').trim();
      if (errorMessage.isEmpty) {
        errorMessage = 'Failed to send OTP. Please try again.';
      }

      HelperFunctions().showSnackBarError(errorMessage);
      print('OTP Login error: $e');
      print('OTP Login stackTrace: $stackTrace');
    } finally {
      isLoading(false);
    }
  }

  // Social login handlers
  void handleGoogleSignIn() {
    print('Google sign in initiated');
    //HelperFunctions().showSnackBarInfo('Google sign in coming soon');
  }

  void handleAppleSignIn() {
    print('Apple sign in initiated');
    //HelperFunctions().showSnackBarInfo('Apple sign in coming soon');
  }

  void handleFacebookSignIn() {
    print('Facebook sign in initiated');
    //HelperFunctions().showSnackBarInfo('Facebook sign in coming soon');
  }

  @override
  void onClose() {
    _authListener?.call();
    // emailController.dispose();
    // passwordController.dispose();
    super.onClose();
  }

  /// Login with email and password
  Future<void> _loginWithPassword() async {
    try {
      Map<String, dynamic> form = {
        'email': emailController.text.trim(),
        'password': passwordController.text.trim(),
      };

      // Add device details
      try {
        form['device_details'] = await HelperFunctions.getDeviceDetails();
      } catch (e) {
        form['device_details'] = {
          'device_type': 'unknown',
          'device_model': 'unknown',
          'os_version': 'unknown',
        };
      }

      // Make API call using LoginProvider
      final response = await loginProvider.sendLoginRequest(form);
      final responseBody = response['body'];
      final statusCode = response['statusCode'];

      if (statusCode == 200 || statusCode == 201) {
        // Use AuthDetails to save the response properly
        //AuthDetails.saveLoginResponse(responseBody);

        // Extract message for snackbar
        String successMessage = 'Login successful!';
        if (responseBody is Map && responseBody['data'] is String) {
          successMessage = responseBody['data'];
        } else if (responseBody is Map && responseBody['message'] is String) {
          successMessage = responseBody['message'];
        }

        HelperFunctions().showSnackBarSuccess(successMessage);

        // Fetch profile data from server since login body might be empty
        // Create an instance of AuthDetails first
        await AuthDetails().updateUserDetailsFromServer();

        // Clear password for security
        passwordController.clear();

        // Navigate to OTP verification screen
        Get.toNamed(Routes.OTP, arguments: {
          'email': emailController.text.trim(),
          'mobile': '',
          'country_code': '',
          'context': 'login',
          if (redirectRoute != null) 'redirectRoute': redirectRoute,
          if (redirectArgs != null) 'redirectArgs': redirectArgs,
        });
      } else {
        // Handle error responses
        String errorMsg = 'Login failed. Please check your credentials.';
        if (responseBody is Map) {
          errorMsg = responseBody['message'] ??
              responseBody['data'] ??
              responseBody['msg'] ??
              errorMsg;
        } else if (responseBody is String) {
          errorMsg = responseBody;
        }

        HelperFunctions().showSnackBarError(errorMsg);
      }
    } catch (e, stackTrace) {
      print('Password Login error: $e');
      print('Stack trace: $stackTrace');
      HelperFunctions().showSnackBarError('An error occurred during login: $e');
    }
  }
}
