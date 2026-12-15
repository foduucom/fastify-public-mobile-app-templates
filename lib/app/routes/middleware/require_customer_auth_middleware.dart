import 'package:flutter/widgets.dart';
import 'package:foddu/app/modules/auth/auth_details.dart';
import 'package:foddu/app/routes/app_pages.dart';
import 'package:get/get.dart';

/// Prevents private pages from constructing their bindings without a valid
/// local customer session. The API remains authoritative and can still expire
/// a session after this check.
class RequireCustomerAuthMiddleware extends GetMiddleware {
  RequireCustomerAuthMiddleware();

  @override
  RouteSettings? redirect(String? route) {
    if (AuthDetails.hasValidLocalSession()) return null;
    final requestedArguments = Get.arguments;
    final requestedParameters = Get.parameters;

    return RouteSettings(
      name: Routes.LOGIN,
      arguments: {
        if (route != null) 'redirectRoute': route,
        if (requestedArguments != null) 'redirectArgs': requestedArguments,
        if (requestedParameters.isNotEmpty)
          'redirectParameters': Map<String, String>.from(requestedParameters),
      },
    );
  }
}
