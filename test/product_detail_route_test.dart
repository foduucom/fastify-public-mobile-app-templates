import 'package:foddu/app/routes/app_pages.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('product detail route accepts a product ID in the URL', () {
    expect(
      AppPages.routes.any(
        (route) => route.name == '${Routes.PRODUCTDETAILS}/:productId',
      ),
      isTrue,
    );
  });
}
