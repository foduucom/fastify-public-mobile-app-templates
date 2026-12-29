import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/middleware/require_customer_auth_middleware.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await GetStorage.init();
  });

  setUp(() async {
    final box = GetStorage();
    await box.erase();
  });

  test('protected route redirects when no customer session exists', () {
    final middleware = RequireCustomerAuthMiddleware('/login');

    final redirect = middleware.redirect('/orders');

    expect(redirect?.name, '/login');
    expect((redirect?.arguments as Map)['redirectRoute'], '/orders');
  });

  test('expired or malformed expiry fails closed', () async {
    final box = GetStorage();
    await box.write('isLogin', true);
    await box.write('tokenExpiry', 'not-a-date');

    expect(AuthDetails.hasLocalCustomerSession(), isFalse);
  });

  test('valid local session allows protected route', () async {
    final box = GetStorage();
    await box.write('isLogin', true);
    await box.write('tokenExpiry',
        DateTime.now().add(const Duration(hours: 1)).toIso8601String());

    final middleware = RequireCustomerAuthMiddleware('/login');

    expect(AuthDetails.hasLocalCustomerSession(), isTrue);
    expect(middleware.redirect('/orders'), isNull);
  });
}
