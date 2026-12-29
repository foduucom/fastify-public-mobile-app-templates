import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class AuthDetails with BaseController {
  static final box = GetStorage();

  static bool checkAuthentication() {
    try {
      var userDetails = box.read("userData");
      if (userDetails != null) {
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  static bool isIntroViewd() {
    try {
      var isIntroViews = box.read('isIntroViewed');
      if (isIntroViews != null && isIntroViews == true) {
        return true;
      } else {
        return false;
      }
    } catch (e) {
      print('Authentication details error $e');
      return false;
    }
  }

  /// Reactive mirror of the persisted `isLogin` flag so UI (Profile, etc.)
  /// flips to the signed-out state the moment a session is torn down.
  static final RxBool loggedIn = _createLoggedIn();

  static RxBool _createLoggedIn() {
    bool isTrue(dynamic v) => v == true || v == 'true';
    final rx = RxBool(isTrue(box.read('isLogin')));
    box.listenKey('isLogin', (value) => rx.value = isTrue(value));
    return rx;
  }

  static bool isUserLogin() {
    var isLogin = box.read('isLogin');
    if (isLogin == true || isLogin == 'true') {
      return true;
    } else {
      return false;
    }
  }

  /// Returns whether a locally stored customer session is still usable.
  ///
  /// Some older backend responses only provide a token and no expiry. Those
  /// sessions remain usable until logout; a supplied but malformed expiry is
  /// treated as invalid so protected routes fail closed.
  static bool hasLocalCustomerSession() {
    if (!isUserLogin()) return false;

    final token = getToken()?.toString().trim();
    if (token == null || token.isEmpty) return false;

    final rawExpiry = box.read('tokenExpiry');
    if (rawExpiry == null || rawExpiry.toString().trim().isEmpty) return true;

    DateTime? expiry;
    if (rawExpiry is DateTime) {
      expiry = rawExpiry;
    } else {
      final value = rawExpiry.toString().trim();
      final numeric = num.tryParse(value);
      if (numeric != null) {
        final milliseconds = numeric.abs() < 100000000000
            ? numeric.toInt() * 1000
            : numeric.toInt();
        expiry = DateTime.fromMillisecondsSinceEpoch(milliseconds);
      } else {
        expiry = DateTime.tryParse(value);
      }
    }

    return expiry != null && expiry.isAfter(DateTime.now());
  }

  static String? getToken() {
    var token = box.read('token');
    if (token != null) {
      return token;
    } else {
      return null;
    }
  }

  // static String userType() {
  //   var userDetails = box.read("token");
  //   if (userDetails["type"] != null) {
  //     return userDetails["type"];
  //   } else {
  //     return "";
  //   }
  // }

  // static bool isVerified() {
  //   // var userDetails = box.read("token");

  //   if (userDetails != null) {
  //     return userDetails["user"]["is_register"] == 1 ? true : false;
  //   } else {
  //     return false;
  //   }
  // }

  static String? _tokenFromResponse(dynamic response) {
    if (response is! Map) return null;
    final data = response['data'] is Map ? response['data'] as Map : response;
    dynamic token = data['token'] ??
        data['access_token'] ??
        response['token'] ??
        response['access_token'];
    if (token is Map) {
      token = token['value'] ?? token['access_token'] ?? token['token'];
    }
    final normalized = token?.toString().trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  static bool hasUsableLoginToken(dynamic response) =>
      _tokenFromResponse(response) != null;

  static bool saveLoginResponse(dynamic response, {bool markLoggedIn = true}) {
    if (response is! Map) return false;
    final data = response['data'] is Map ? response['data'] as Map : response;
    final rawToken = data['token'] ??
        data['access_token'] ??
        response['token'] ??
        response['access_token'];
    dynamic expiry;
    if (rawToken is Map) {
      expiry =
          rawToken['expiry'] ?? rawToken['expires_at'] ?? rawToken['expiresAt'];
    } else {
      expiry = data['token_expiry'] ??
          data['expires_at'] ??
          response['token_expiry'] ??
          response['expires_at'];
    }
    final token = _tokenFromResponse(response);
    if (token == null || token.isEmpty) {
      box.write('isLogin', false);
      box.remove('token');
      box.remove('tokenExpiry');
      box.remove('userData');
      return false;
    }

    box.write('token', token);
    if (expiry != null && expiry.toString().trim().isNotEmpty) {
      box.write('tokenExpiry', expiry);
    } else {
      box.remove('tokenExpiry');
    }
    box.write('userData', response);
    if (markLoggedIn) box.write('isLogin', true);
    return true;
  }

  static bool completeLogin() {
    final token = getToken()?.toString().trim();
    if (token == null || token.isEmpty) {
      box.write('isLogin', false);
      return false;
    }
    box.write('isLogin', true);
    return true;
  }

  static Future<void> discardPendingLogin() async {
    box.write('isLogin', false);
    await box.remove('token');
    await box.remove('tokenExpiry');
    await box.remove('userData');
  }

  static dynamic getUserDetails() {
    var userDetails = box.read("userData");
    if (userDetails != null) {
      return userDetails;
    }
  }

  dynamic updateUserDetailsFromServer() async {
    if (isUserLogin()) {
      var response = await BasicProvider("auth/customer/profile")
          .getRequest()
          .catchError(handleError);
      if (response != null) {
        var userDetails = response;

        box.write('userData', userDetails);

        return userDetails;
      }
    }
  }
}
