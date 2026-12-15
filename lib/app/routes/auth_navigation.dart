import 'package:foddu/app/modules/auth/auth_details.dart';
import 'package:foddu/app/routes/app_pages.dart';
import 'package:get/get.dart';

/// Opens account-only routes and carries their destination through OTP login.
class AuthNavigation {
  AuthNavigation._();

  static const _protectedRoutes = <String>{
    Routes.ADDRESS_LIST,
    Routes.ADDRESS_FORM,
    Routes.ORDERS,
    Routes.ORDER_DETAILS,
    Routes.ORDER_PRODUCTS,
    Routes.SUPPORT_TICKET,
    Routes.SUPPORT_TICKET_DETAILS,
    Routes.MY_REVIEWS,
  };
  static const _postLoginDestinations = <String>{
    ..._protectedRoutes,
    Routes.CHECKOUT,
    Routes.CART,
    Routes.WISHLIST,
    Routes.COUPONS,
    Routes.BOTTOMBAR,
  };

  static Future<T?>? toAfterLogin<T>(
    String route, {
    dynamic arguments,
    Map<String, String>? parameters,
  }) {
    if (!_postLoginDestinations.contains(route)) {
      throw ArgumentError.value(route, 'route', 'Not an approved return route');
    }
    if (AuthDetails.hasValidLocalSession()) {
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

  static Future<T?>? toProtected<T>(
    String route, {
    dynamic arguments,
    Map<String, String>? parameters,
  }) {
    if (!_protectedRoutes.contains(route)) {
      throw ArgumentError.value(
          route, 'route', 'Not an approved private route');
    }
    if (AuthDetails.hasValidLocalSession()) {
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
    if (!_protectedRoutes.contains(route)) {
      throw ArgumentError.value(
          route, 'route', 'Not an approved private route');
    }
    if (AuthDetails.hasValidLocalSession()) {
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

  static String? validatedRedirect(dynamic value) {
    if (value is String && _postLoginDestinations.contains(value)) return value;
    return null;
  }

  static Map<String, dynamic> carryRedirectArguments(dynamic value) {
    if (value is! Map) return const {};
    final route = validatedRedirect(value['redirectRoute']);
    if (route == null) return const {};
    final parameters = value['redirectParameters'];
    return {
      'redirectRoute': route,
      if (value['redirectArgs'] != null) 'redirectArgs': value['redirectArgs'],
      if (parameters is Map)
        'redirectParameters': Map<String, String>.from(parameters),
    };
  }
}
