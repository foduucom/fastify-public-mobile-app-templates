import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:get/get.dart';

/// Opens an account-only route while retaining its destination through login.
class AuthNavigation {
  AuthNavigation._();

  static Future<T?>? toProtected<T>(
    String route, {
    dynamic arguments,
    Map<String, String>? parameters,
  }) {
    if (AuthDetails.hasLocalCustomerSession()) {
      return Get.toNamed<T>(route,
          arguments: arguments, parameters: parameters);
    }

    return Get.toNamed<T>(
      Routes.LOGIN,
      arguments: {
        'redirectRoute': route,
        if (arguments != null) 'redirectArgs': arguments,
        if (parameters != null) 'redirectParameters': parameters,
      },
    );
  }

  static Future<T?>? offAllToProtected<T>(
    String route, {
    dynamic arguments,
    Map<String, String>? parameters,
  }) {
    if (AuthDetails.hasLocalCustomerSession()) {
      return Get.offAllNamed<T>(route,
          arguments: arguments, parameters: parameters);
    }

    return Get.offAllNamed<T>(
      Routes.LOGIN,
      arguments: {
        'redirectRoute': route,
        if (arguments != null) 'redirectArgs': arguments,
        if (parameters != null) 'redirectParameters': parameters,
      },
    );
  }
}
