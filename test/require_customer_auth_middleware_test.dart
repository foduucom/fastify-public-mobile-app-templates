import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/modules/address/views/address_form_view.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/app/routes/auth_navigation.dart';
import 'package:foduu_ecommerce/app/routes/middleware/require_customer_auth_middleware.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final directory = Directory.systemTemp.createTempSync('auth_middleware');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => directory.path,
    );
    await GetStorage.init();
  });

  setUp(() async {
    await AuthDetails.box.write('isLogin', false);
    await AuthDetails.box.remove('token');
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets('redirects guests to login and retains the requested route',
      (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/home',
        getPages: [
          GetPage(name: '/home', page: () => const Text('home')),
          GetPage(
            name: '/account',
            page: () => const Text('account'),
            middlewares: [RequireCustomerAuthMiddleware('/login')],
          ),
          GetPage(name: '/login', page: () => const Text('login')),
        ],
      ),
    );

    Get.toNamed('/account');
    await tester.pumpAndSettle();

    expect(find.text('login'), findsOneWidget);
    expect(find.text('account'), findsNothing);
    expect(Get.arguments, {
      'redirectRoute': '/account',
    });
  });

  testWidgets('keeps route arguments for sign-in return', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/home',
        getPages: [
          GetPage(name: '/home', page: () => const Text('home')),
          GetPage(
            name: '/account',
            page: () => const Text('account'),
            middlewares: [RequireCustomerAuthMiddleware('/login')],
          ),
          GetPage(name: '/login', page: () => const Text('login')),
        ],
      ),
    );

    AuthNavigation.toProtected(
      '/account',
      arguments: {'id': 'order-123'},
      parameters: {'tab': 'details'},
    );
    await tester.pumpAndSettle();

    expect(Get.arguments, {
      'redirectRoute': '/account',
      'redirectArgs': {'id': 'order-123'},
      'redirectParameters': {'tab': 'details'},
    });
  });

  testWidgets('allows customers with a stored token through the route guard',
      (tester) async {
    await AuthDetails.box.write('isLogin', true);
    await AuthDetails.box.write('token', 'test-token');
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/home',
        getPages: [
          GetPage(name: '/home', page: () => const Text('home')),
          GetPage(
            name: '/account',
            page: () => const Text('account'),
            middlewares: [RequireCustomerAuthMiddleware('/login')],
          ),
          GetPage(name: '/login', page: () => const Text('login')),
        ],
      ),
    );

    Get.toNamed('/account');
    await tester.pumpAndSettle();

    expect(find.text('account'), findsOneWidget);
    expect(find.text('login'), findsNothing);
  });

  test('protects account routes while keeping checkout public', () {
    GetPage<dynamic> route(String name) =>
        AppPages.routes.firstWhere((page) => page.name == name);

    expect(route(Routes.ADDRESS_LIST).middlewares, isNotEmpty);
    expect(route(Routes.ORDERS).middlewares, isNotEmpty);
    expect(route(Routes.SUPPORT_TICKET).middlewares, isNotEmpty);
    expect(route(Routes.CHECKOUT).middlewares ?? const [], isEmpty);
    expect(route(Routes.WISHLIST).middlewares ?? const [], isEmpty);
  });

  test('address form has one correct route registration', () {
    final addressFormRoutes = AppPages.routes
        .where((page) => page.name == Routes.ADDRESS_FORM)
        .toList();

    expect(addressFormRoutes, hasLength(1));
    expect(addressFormRoutes.single.page(), isA<AddressFormView>());
  });
}
