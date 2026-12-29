import 'package:flutter_test/flutter_test.dart';
import 'package:foddu/app/modules/product/controllers/product_controller.dart';

void main() {
  group('ProductController purchase availability', () {
    late ProductController controller;

    setUp(() {
      controller = ProductController();
      controller.productDetials.addAll({
        'type': 'variable',
        'variants': [
          {'_id': 'variant-in-stock', 'quantity': 3},
          {'_id': 'variant-empty', 'quantity': 0},
        ],
      });
      controller.selectedVariantIndex.value = 0;
    });

    test('caps the picker at selected variant stock and storefront limit', () {
      expect(controller.maxSelectableQuantity, 3);
      expect(controller.canAddSelectedVariant, isTrue);

      controller.increment();
      controller.increment();
      controller.increment();

      expect(controller.count.value, 3);
      expect(controller.canAddSelectedVariant, isTrue);
    });

    test('does not allow add or quantity increase for an empty variant', () {
      controller.selectedVariantIndex.value = 1;

      expect(controller.isSelectedVariantInStock, isFalse);
      expect(controller.maxSelectableQuantity, 0);
      expect(controller.canAddSelectedVariant, isFalse);

      controller.increment();
      expect(controller.count.value, 1);
    });

    test('requires a currently matched variant after variant selection changes',
        () {
      controller.joinedVariants.value = 'variant-no-longer-present';
      controller.updateVariantIndex();

      expect(controller.selectedVariantIndex.value, -1);
      expect(controller.canAddSelectedVariant, isFalse);
    });

    test('caps products with high or unspecified inventory at ten', () {
      controller.productDetials['variants'] = [
        {'_id': 'high-stock', 'quantity': 45},
      ];
      controller.selectedVariantIndex.value = 0;
      expect(controller.maxSelectableQuantity, 10);

      controller.productDetials['variants'] = [
        {'_id': 'inventory-not-provided'},
      ];
      expect(controller.maxSelectableQuantity, 10);
      expect(controller.canAddSelectedVariant, isTrue);
    });

    test('recognizes target stock status and quantity fields', () {
      controller.productDetials['variants'] = [
        {'_id': 'unavailable', 'stock_status': 'outofstock'},
      ];
      expect(controller.isSelectedVariantInStock, isFalse);

      controller.productDetials['variants'] = [
        {'_id': 'sold-out', 'stock_status': 'out_of_stock', 'quantity': 5},
      ];
      expect(controller.isSelectedVariantInStock, isFalse);

      controller.productDetials['variants'] = [
        {'_id': 'zero-quantity', 'quantity': 0},
      ];
      expect(controller.isSelectedVariantInStock, isFalse);
    });
  });
}
