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

  /// Marks onboarding as completed so returning users skip straight to login.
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

  static void saveLoginResponse(dynamic response) {
    if (response is! Map) return;
    box.write('userData', response);
    box.write('isLogin', true);

    final data = response['data'];
    dynamic token =
        data is Map ? (data['token'] ?? data['access_token']) : null;
    token ??= response['token'] ?? response['access_token'];
    if (token is Map) {
      final value = token['value'] ?? token['access_token'] ?? token['token'];
      if (value != null && value.toString().isNotEmpty) {
        box.write('token', value.toString());
      }
      if (token['expiry'] != null) box.write('tokenExpiry', token['expiry']);
    } else if (token != null && token.toString().isNotEmpty) {
      box.write('token', token.toString());
    }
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
