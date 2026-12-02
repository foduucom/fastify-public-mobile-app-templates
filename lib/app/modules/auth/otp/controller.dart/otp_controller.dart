import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/auth/otp/provider/otp_provider.dart';
import 'package:foduu_ecommerce/app/modules/auth/register/provider/register_provider.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/app_exceptions.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';

//enum OtpContext { login, register }
enum OtpContext {
  login,
  register,
  forgotPassword, // Add this
}

class OtpController extends GetxController with BaseController {
  var isLoading = false.obs;
  var isResendVisible = false.obs;
  final box = GetStorage();
  var otpCode = "".obs;
  var activeIndex = 0.obs;
  var countdown = 30.obs; // Countdown in seconds
  Timer? _countdownTimer;

  // Context-specific variables
  var email = "".obs;
  var name = "".obs;
  var mobile = "".obs;
  var countryCode = "".obs;
  var otpContext = OtpContext.login.obs;
  String? redirectRoute;
  dynamic redirectArgs;

  final OtpProvider otpProvider = OtpProvider();

  @override
  Future<void> onInit() async {
    super.onInit();

    final args = Get.arguments;
    if (args != null) {
      email.value = args['email'] ?? '';
      name.value = args['name'] ?? '';
      mobile.value = args['mobile'] ?? '';
      countryCode.value = args['country_code'] ?? '';
      redirectRoute = args['redirectRoute']?.toString();
      redirectArgs = args['redirectArgs'];

      String contextStr =
          args['context'] ?? 'forgot_password'; // Default to forgot_password
      otpContext.value = _getOtpContext(contextStr);
    } else {
      // Fallback - try to get from storage or previous screen
      email.value = box.read('userEmail') ?? '';
    }

    startCountdown();
  }

// Helper method to convert string to OtpContext enum
  OtpContext _getOtpContext(String contextStr) {
    switch (contextStr) {
      case 'register':
        return OtpContext.register;
      case 'login':
        return OtpContext.login;
      case 'forgot_password':
      default:
        return OtpContext.forgotPassword; // Add this to your enum
    }
  }

  @override
  void onClose() {
    _countdownTimer?.cancel();
    super.onClose();
  }

  void setActive(int index) {
    activeIndex.value = index;
  }

  void clearOtp() {
    otpCode.value = "";
    activeIndex.value = 0;
  }

  void updateOtp(String otp) {
    otpCode.value = otp;
    if (otp.length < 6) {
      activeIndex.value = otp.length;
    } else {
      activeIndex.value = 5;
    }
  }

  Future<void> verifyOtp({required String otp}) async {
    if (otp.isEmpty || otp.length < 6) {
      HelperFunctions().showSnackBarError("Please enter the 6-digit OTP");
      return;
    }

    if (email.value.isEmpty && mobile.value.isEmpty) {
      HelperFunctions().showSnackBarError("Email or Mobile is required");
      return;
    }

    isLoading(true);

    try {
      // Different endpoints based on context
      if (otpContext.value == OtpContext.forgotPassword) {
        await _verifyForgotPasswordOtp(otp);
      } else if (otpContext.value == OtpContext.register) {
        await _verifyRegisterOtp(otp);
      } else {
        await _verifyAuthOtp(otp);
      }
    } catch (error) {
      isLoading(false);
      print('OTP verification error: $error');
      HelperFunctions().showSnackBarError(
        error is StateError
            ? error.message.toString()
            : 'OTP verification failed. Please try again.',
      );
    }
  }

  /// Complete OTP-based registration using POST auth/register with email + name + otp
  Future<void> _verifyRegisterOtp(String otp) async {
    final response = await RegisterProvider().otpRegister(
      email.value.trim(),
      otp,
      name: name.value.trim(),
    );
    final statusCode = int.tryParse(response['statusCode']?.toString() ?? '');
    if (statusCode == 200 || statusCode == 201) {
      await _handleSuccessResponse(response);
    } else {
      isLoading(false);
      // Error snackbar already shown by RegisterProvider
    }
  }

// For forgot password verification
  Future<void> _verifyForgotPasswordOtp(String otp) async {
    try {
      final response = await otpProvider.verifyOtp(
        email: email.value.isNotEmpty ? email.value : null,
        mobile: mobile.value.isNotEmpty ? mobile.value : null,
        countryCode: countryCode.value.isNotEmpty ? countryCode.value : null,
        otp: otp,
      );

      if (response != null && response['statusCode'] == 200) {
        await _handleSuccessResponse(response);
      } else {
        // FIX: Handle null or invalid response
        final errorMessage = response?['body']?['message']?.toString() ??
            'Invalid response from server';
        throw Exception("Invalid response from server");
      }
    } catch (error) {
      print('OTP verification error type: ${error.runtimeType}');
      print('OTP verification error: $error');

      // FIX: Handle different error types
      String errorMessage = "OTP verification failed. Please try again.";

      if (error is FormatException) {
        errorMessage = error.message ?? 'Invalid OTP format';
      } else if (error is UnAuthorizedException) {
        errorMessage = error.toString();
      } else if (error is Exception) {
        errorMessage = error.toString();
      } else if (error is String) {
        errorMessage = error;
      }

      HelperFunctions().showSnackBarError(errorMessage);
    }
  }

// For login/register verification
  Future<void> _verifyAuthOtp(String otp) async {
    try {
      final response = await otpProvider.verifyOtp(
        email: email.value.isNotEmpty ? email.value : null,
        mobile: mobile.value.isNotEmpty ? mobile.value : null,
        countryCode: countryCode.value.isNotEmpty ? countryCode.value : null,
        otp: otp,
      );

      if (response != null && response['statusCode'] == 200) {
        await _handleSuccessResponse(response);
      } else {
        throw Exception("Invalid response from server");
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Handle successful OTP verification with cookie-based auth
  Future<void> _handleSuccessResponse(Map<String, dynamic> response) async {
    try {
      final responseBody = response['body'];
      if (responseBody is! Map || responseBody['data'] is! Map) {
        throw StateError('The OTP response did not contain customer details.');
      }
      if (!AuthDetails.saveLoginResponse(responseBody, markLoggedIn: false) ||
          AuthDetails.getToken() == null) {
        await _returnToLoginAfterSessionFailure(
          'The server verified the OTP but did not return a usable sign-in token.',
        );
        return;
      }

      final safeUserData = Map<String, dynamic>.from(responseBody['data']);
      final userId =
          (safeUserData['_id'] ?? safeUserData['id'])?.toString() ?? '';
      final userEmail = safeUserData['email']?.toString() ?? email.value;
      final userName = safeUserData['name']?.toString() ?? 'User';

      dynamic profile;
      try {
        profile = await BasicProvider('auth/customer/profile')
            .getRequest(useCache: false, retry: false);
      } on UnAuthorizedException {
        await _returnToLoginAfterSessionFailure(
          'The OTP was accepted, but the backend rejected the sign-in session. Please sign in again.',
        );
        return;
      } catch (_) {
        await _returnToLoginAfterSessionFailure(
          'Could not confirm the sign-in session. Please sign in again.',
        );
        return;
      }
      if (profile == null || !AuthDetails.completeLogin()) {
        await _returnToLoginAfterSessionFailure(
          'Could not confirm the sign-in session. Please sign in again.',
        );
        return;
      }
      box.write('userData', profile);

      box.write('userEmail', userEmail);
      box.write('userName', userName);
      if (userId.isNotEmpty) box.write('userId', userId);

      // Sync any guest cart items added during Guest Mode to server
      try {
        await CartService.to.syncLocalCartToServer();
        await CartService.to.fetchCart();
        if (Get.isRegistered<WishListService>()) {
          await WishListService.to.fetchWishList();
        }
      } catch (e) {
        print('Cart sync error on login: $e');
      }
      if (!AuthDetails.isUserLogin()) {
        isLoading(false);
        return;
      }

      // Navigate back to caller intent (e.g. Checkout) or Home
      isLoading(false);
      HelperFunctions().showSnackBarSuccess('Welcome to Foduu Cart!');
      _navigateAfterLogin();
    } catch (e, stackTrace) {
      print('Error in _handleSuccessResponse: $e');
      print('Stack trace: $stackTrace');
      isLoading(false);
      rethrow;
    }
  }

  Future<void> _returnToLoginAfterSessionFailure(String message) async {
    await AuthDetails.discardPendingLogin();
    isLoading(false);
    if (otpContext.value == OtpContext.forgotPassword) {
      HelperFunctions().showSnackBarError(message);
      return;
    }
    Get.offNamed(Routes.LOGIN, arguments: {
      'redirectRoute': redirectRoute ?? Routes.BOTTOMBAR,
      if (email.value.isNotEmpty) 'email': email.value,
      if (mobile.value.isNotEmpty) 'mobile': mobile.value,
      if (countryCode.value.isNotEmpty) 'country_code': countryCode.value,
    });
    HelperFunctions().showSnackBarError(message);
  }

  // Future<void> verifyOtp({required String otp}) async {
  //   if (otp.isEmpty || otp.length < 4) {
  //     HelperFunctions().showSnackBarError("Please enter 4-digit OTP");
  //     return;
  //   }

  //   isLoading(true);

  //   try {
  //     if (otpContext.value == OtpContext.login) {
  //       await _loginWithOtp(otp);
  //     } else {
  //       await _registerWithOtp(otp);
  //     }
  //   } catch (error) {
  //     isLoading(false);
  //     print('OTP verification error: $error');
  //     HelperFunctions()
  //         .showSnackBarError("OTP verification failed. Please try again.");
  //   }
  // }

  /// Login with OTP - uses same API as password login but with otp key instead
  // Future<void> _loginWithOtp(String otp) async {
  //   try {
  //     // Build form with otp key only (no password key)
  //     var form = {
  //       'email': email.value,
  //       'otp': otp,
  //       'device_details': await _getDeviceDetails(),
  //     };

  //     var response = await authProvider.sendLoginRequest(form);

  //     if (response != null && response['access_token'] != null) {
  //       isLoading(false);

  //       TokenManager.setAccessToken(response['access_token']);
  //       TokenManager.setRefreshToken(response['refresh_token']);

  //       await AuthDetails().updateUserDetailsFromServer();

  //       box.write('isLogin', true);
  //       box.write('userDetails', {
  //         'token': response['access_token'],
  //         'userData': response['data'],
  //       });

  //       HelperFunctions().showSnackBarSuccess('Welcome to Foduu Cart');
  //       Get.offAllNamed(Routes.BOTTOMBAR);
  //     }
  //   } catch (error) {
  //     isLoading(false);
  //     print('Login OTP error: $error');
  //   }
  // }

  // /// Register with OTP - uses same API as password registration but with otp key instead
  // Future<void> _registerWithOtp(String otp) async {
  //   try {
  //     var response = await registerProvider.otpRegister(email.value, otp);

  //     if (response != null && response['access_token'] != null) {
  //       isLoading(false);

  //       TokenManager.setAccessToken(response['access_token']);
  //       TokenManager.setRefreshToken(response['refresh_token']);

  //       await AuthDetails().updateUserDetailsFromServer();

  //       box.write('isLogin', true);
  //       box.write('userDetails', {
  //         'token': response['access_token'],
  //         'userData': response['data'],
  //       });

  //       HelperFunctions().showSnackBarSuccess(
  //           'Registration successful! Welcome to Foduu Cart');
  //       Get.offAllNamed(Routes.BOTTOMBAR);
  //     }
  //   } catch (error) {
  //     isLoading(false);
  //     print('Register OTP error: $error');
  //   }
  // }

  /// Resend OTP
  // Future<void> resendOtp() async {
  //   if (isResendVisible.value) {
  //     isResendVisible(false);
  //     countdown.value = 30;
  //     startCountdown();

  //     isLoading(true);

  //     try {
  //       if (otpContext.value == OtpContext.login) {
  //         await authProvider.resendOtp(email.value);
  //         HelperFunctions().showSnackBarSuccess('OTP resent successfully');
  //       } else {
  //         await registerProvider.sendOtp(email.value);
  //         HelperFunctions().showSnackBarSuccess('OTP resent successfully');
  //       }
  //       isLoading(false);
  //     } catch (error) {
  //       isLoading(false);
  //       HelperFunctions().showSnackBarError('Failed to resend OTP');
  //       print('Error resending OTP: $error');
  //     }
  //   }
  // }

  /// Resend OTP
  Future<void> resendOtp() async {
    if (isResendVisible.value) {
      isResendVisible(false);
      countdown.value = 30;
      startCountdown();

      isLoading(true);

      try {
        if (otpContext.value == OtpContext.register) {
          final result = await RegisterProvider()
              .sendOtp(email.value.trim(), name.value.trim());
          if (result != null) {
            HelperFunctions().showSnackBarSuccess('OTP resent successfully');
          }
        } else {
          await otpProvider.resendOtp(
            email: email.value.isNotEmpty ? email.value : null,
            mobile: mobile.value.isNotEmpty ? mobile.value : null,
            countryCode:
                countryCode.value.isNotEmpty ? countryCode.value : null,
          );
          HelperFunctions().showSnackBarSuccess('OTP resent successfully');
        }
        isLoading(false);
      } catch (error) {
        isLoading(false);
        HelperFunctions().showSnackBarError('Failed to resend OTP');
        print('Error resending OTP: $error');
      }
    }
  }

  /// Start countdown timer for resend
  void startCountdown() {
    _countdownTimer?.cancel();
    countdown.value = 30;
    isResendVisible.value = false;

    _countdownTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (countdown.value > 0) {
        countdown.value--;
      } else {
        timer.cancel();
        isResendVisible.value = true;
      }
    });
  }

  /// Returns to the route that requested authentication (e.g. Checkout) or
  /// falls back to the main BottomBar when none was specified.
  void _navigateAfterLogin() {
    final target = redirectRoute;
    if (target != null && target.isNotEmpty) {
      Get.until((route) {
        final name = route.settings.name;
        return name != Routes.OTP &&
            name != Routes.LOGIN &&
            name != Routes.MOBILELOGIN &&
            name != Routes.REGISTER;
      });
      if (Get.currentRoute != target) {
        Get.toNamed(target, arguments: redirectArgs);
      }
      return;
    }
    Get.offAllNamed(Routes.BOTTOMBAR);
  }

  /// Get device details for API request
  Future<Map<String, dynamic>> _getDeviceDetails() async {
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();

    if (Platform.isAndroid) {
      var androidInfo = await deviceInfo.androidInfo;
      return {
        'type': Platform.operatingSystem,
        'mobile_name': androidInfo.model,
        'brand': androidInfo.manufacturer,
        'version': androidInfo.version.release,
        'device_identifier': androidInfo.id.toString(),
      };
    } else {
      var iosInfo = await deviceInfo.iosInfo;
      return {
        'type': Platform.operatingSystem,
        'mobile_name': iosInfo.utsname.machine,
        'brand': iosInfo.model,
        'version': iosInfo.systemVersion,
        'device_identifier': iosInfo.identifierForVendor,
      };
    }
  }
}
