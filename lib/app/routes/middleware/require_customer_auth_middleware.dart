import 'package:flutter/widgets.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:get/get.dart';

/// Prevents account-only destinations from building before login.
class RequireCustomerAuthMiddleware extends GetMiddleware {
  RequireCustomerAuthMiddleware(this.loginRoute);

  final String loginRoute;

  @override
  RouteSettings? redirect(String? route) {
    if (AuthDetails.hasLocalCustomerSession()) return null;
    final currentArguments = Get.arguments;
    final currentParameters = Map<String, String>.from(Get.parameters);
    return RouteSettings(
      name: loginRoute,
      arguments: {
        'redirectRoute': route,
        if (currentArguments != null) 'redirectArgs': currentArguments,
        if (currentParameters.isNotEmpty)
          'redirectParameters': currentParameters,
      },
    );
  }
}
