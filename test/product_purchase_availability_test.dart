import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final directory = Directory.systemTemp.createTempSync('product_stock_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => directory.path,
    );
    await GetStorage.init();
  });

  test('simple product without variants uses product stock', () {
    final controller = ProductController();
    controller.productDetials['id'] = 'simple-product';
    controller.productDetials['type'] = 'simple';
    controller.productDetials['quantity'] = 3;

    expect(controller.requiresVariantSelection, isFalse);
    expect(controller.selectedVariantStockLimit, 3);
    expect(controller.selectedVariantInStock, isTrue);
    expect(controller.canAddSelectedVariant, isTrue);
    expect(controller.canIncrementQuantity, isTrue);
  });

  test('simple product with zero stock cannot be purchased', () {
    final controller = ProductController();
    controller.productDetials['id'] = 'out-of-stock-product';
    controller.productDetials['type'] = 'simple';
    controller.productDetials['quantity'] = 0;

    expect(controller.requiresVariantSelection, isFalse);
    expect(controller.selectedVariantInStock, isFalse);
    expect(controller.canAddSelectedVariant, isFalse);
    expect(controller.canIncrementQuantity, isFalse);
  });

  test('variable product without a selected variant remains unavailable', () {
    final controller = ProductController();
    controller.productDetials['id'] = 'variable-product';
    controller.productDetials['type'] = 'variable';
    controller.productDetials['variants'] = <dynamic>[];

    expect(controller.requiresVariantSelection, isTrue);
    expect(controller.selectedVariantData, isNull);
    expect(controller.selectedVariantInStock, isFalse);
    expect(controller.canAddSelectedVariant, isFalse);
  });
}
