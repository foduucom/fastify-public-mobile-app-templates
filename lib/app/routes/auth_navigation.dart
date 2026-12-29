import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:get/get.dart';

/// Navigation helpers for actions that require a customer session.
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
      arguments: _redirectArguments(route, arguments, parameters),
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
      arguments: _redirectArguments(route, arguments, parameters),
    );
  }

  static Map<String, dynamic> _redirectArguments(
    String route,
    dynamic arguments,
    Map<String, String>? parameters,
  ) =>
      {
        'redirectRoute': route,
        if (arguments != null) 'redirectArgs': arguments,
        if (parameters != null) 'redirectParameters': parameters,
      };
}
