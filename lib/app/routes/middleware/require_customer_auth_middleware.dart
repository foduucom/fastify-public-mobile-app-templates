import 'package:flutter/widgets.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:get/get.dart';

/// Redirects account-only destinations to Login before their bindings run.
/// User actions that preserve route arguments must use AuthNavigation.
class RequireCustomerAuthMiddleware extends GetMiddleware {
  RequireCustomerAuthMiddleware(this.loginRoute);

  final String loginRoute;

  @override
  RouteSettings? redirect(String? route) {
    if (AuthDetails.hasLocalCustomerSession()) return null;

    return RouteSettings(
      name: loginRoute,
      arguments: {'redirectRoute': route},
    );
  }
}
