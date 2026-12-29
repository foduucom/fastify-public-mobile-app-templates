import 'package:flutter/foundation.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/firebase_notification.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

enum OtpContext { login, register, forgotPassword }

class OtpController extends GetxController with BaseController {
  var isLoading = false.obs;
  var isResendVisible = false.obs;
  final box = GetStorage();
  var otpCode = "".obs;
  var otpLength = 6.obs;

  // Context-specific variables
  var email = "".obs;
  var mobile = ''.obs;
  var countryCode = ''.obs;
  var otpContext = OtpContext.login.obs;
  String? _redirectRoute;
  dynamic _redirectArgs;
  Map<String, String>? _redirectParameters;

  @override
  Future<void> onInit() async {
    super.onInit();

    // Get arguments passed from login/register screen
    final args = Get.arguments;
    if (args is Map) {
      email.value = args['email'] ?? '';
      mobile.value = args['mobile']?.toString() ?? '';
      countryCode.value = args['country_code']?.toString() ?? '';
      final parsedLength = int.tryParse(args['codeLength']?.toString() ?? '');
      if (parsedLength != null && parsedLength > 0)
        otpLength.value = parsedLength;

      // Determine context
      final contextStr = args['context']?.toString() ?? 'login';
      otpContext.value = switch (contextStr) {
        'register' => OtpContext.register,
        'forgotPassword' => OtpContext.forgotPassword,
        _ => OtpContext.login,
      };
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
  }

  @override
  void onReady() {
    super.onReady();
  }

  @override
  void onClose() {}

  /// Verify OTP based on context
  Future<void> verifyOtp({required String otp}) async {
    if (isLoading.value) return;
    otpCode.value = otp;
    if (otpCode.value.isEmpty || otpCode.value.length < otpLength.value) {
      HelperFunctions().showSnackBarError("Please enter OTP");
      return;
    }

    isLoading(true);

    try {
      final body = <String, dynamic>{'otp': otp};
      if (mobile.value.isNotEmpty) {
        body['mobile'] = mobile.value;
        if (countryCode.value.isNotEmpty) {
          body['country_code'] = countryCode.value;
        }
      } else {
        body['email'] = email.value;
      }

      var response = await BasicProvider('auth/verify-otp')
          .postRequest(body)
          .catchError(handleError);

      if (response != null) {
        if (otpContext.value == OtpContext.forgotPassword) {
          HelperFunctions().showSnackBarError(
            'Password reset is not available for this account flow yet.',
          );
          isLoading(false);
          return;
        }
        if (!AuthDetails.saveLoginResponse(response, markLoggedIn: false)) {
          HelperFunctions().showSnackBarError(
            'The verification response did not contain a valid sign-in token.',
          );
          return;
        }

        final profile = await BasicProvider('auth/customer/profile')
            .getRequest(useCache: false, retry: false)
            .catchError(handleError);
        if (profile == null || !AuthDetails.completeLogin()) {
          await AuthDetails.discardPendingLogin();
          HelperFunctions().showSnackBarError(
            'Could not confirm the sign-in session. Please try again.',
          );
          return;
        }
        box.write('userData', profile);

        // Sync any local (guest) cart items to the server
        final guestCartSynced = await CartService.to.syncLocalCartToServer();

        if (!kIsWeb) {
          await FirebaseHelpers.getFCMToken();
          await FirebaseHelpers.afterLoginSubscribe();
        }

        if (!guestCartSynced) {
          HelperFunctions().showSnackBarError(
            'Some cart items need review. Open your cart to retry the sync.',
          );
        }

        if (_redirectRoute != null) {
          Get.offAllNamed(
            _redirectRoute!,
            arguments: _redirectArgs,
            parameters: _redirectParameters,
          );
        } else {
          Get.offAllNamed(Routes.BOTTOMBAR);
        }
      }
    } catch (error) {
      HelperFunctions()
          .showSnackBarError('Code verification failed. Please try again.');
    } finally {
      isLoading(false);
    }
  }

  /// Resend OTP
  Future<void> resendOtp() async {
    if (isLoading.value) return;
    isResendVisible(false);
    isLoading(true);

    try {
      var body = {};
      if (otpContext.value == OtpContext.login) {
        body = _identityBody();
        body['device_details'] = await HelperFunctions.getDeviceDetails();
      } else {
        body = _identityBody();
        body['device_details'] = await HelperFunctions.getDeviceDetails();
      }

      await BasicProvider('auth/resend-otp')
          .postRequest(body)
          .catchError(handleError);

      isLoading(false);
    } catch (error) {
      isLoading(false);
      HelperFunctions()
          .showSnackBarError('Could not resend the code. Please try again.');
    }
  }

  Map<String, dynamic> _identityBody() => mobile.value.isNotEmpty
      ? {
          'mobile': mobile.value,
          if (countryCode.value.isNotEmpty) 'country_code': countryCode.value,
        }
      : {'email': email.value};
}
