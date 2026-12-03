import '/app/controllers/api_exception_handle_controller.dart';
import '/app/data/basic_provider.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class AuthDetails with BaseController {
  static final AuthDetails _instance = AuthDetails._internal();

  factory AuthDetails() {
    return _instance;
  }

  AuthDetails._internal();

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

  /// Marks onboarding as completed for returning-user routing decisions.
  static void markIntroViewed() {
    box.write('isIntroViewed', true);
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

  /// True only when the persisted login flag is backed by an access token.
  static bool hasLocalCustomerSession() {
    final token = getToken()?.trim();
    return isUserLogin() && token != null && token.isNotEmpty;
  }

  static String? getToken() {
    var token = box.read('token');
    //print("Get Token: $token");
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

  static bool saveLoginResponse(
    dynamic response, {
    bool markLoggedIn = true,
  }) {
    if (response is! Map) return false;
    final data = response['data'];
    final dynamic tokenData =
        data is Map ? (data['token'] ?? data['access_token']) : null;
    final resolvedTokenData =
        tokenData ?? response['token'] ?? response['access_token'];
    dynamic token = resolvedTokenData;
    if (token is Map) {
      final value = token['value'] ?? token['access_token'] ?? token['token'];
      token = value;
    }
    if (token == null || token.toString().trim().isEmpty) {
      return false;
    }
    box.write('token', token.toString());
    if (resolvedTokenData is Map && resolvedTokenData['expiry'] != null) {
      box.write('tokenExpiry', resolvedTokenData['expiry']);
    } else {
      box.remove('tokenExpiry');
    }
    box.write('userData', response);
    // OTP sign-in can store a provisional bearer token, validate it against a
    // protected endpoint, and only then publish the signed-in state.
    box.write('isLogin', markLoggedIn);
    return true;
  }

  static bool completeLogin() {
    final token = getToken();
    if (token == null || token.trim().isEmpty) return false;
    box.write('isLogin', true);
    return true;
  }

  static Future<void> discardPendingLogin() async {
    await box.remove('isLogin');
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

  Future<dynamic> updateUserDetailsFromServer() async {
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
