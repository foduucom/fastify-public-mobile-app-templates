import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<T> _withServer<T>(
  Future<http.Response> Function(http.Request request) respond,
  Future<T> Function() body,
) {
  final client = MockClient(respond);
  return http.runWithClient(body, () => client);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CartService service;

  setUpAll(() async {
    final directory = Directory.systemTemp.createTempSync('cart_sync_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => directory.path,
    );
    await GetStorage.init();
  });

  setUp(() async {
    await GetStorage().erase();
    Get.reset();
    AuthDetails.box.write('isLogin', false);
    service = Get.put(CartService());
  });

  tearDown(() async {
    Get.reset();
    await GetStorage().erase();
  });

  test('empty guest cart synchronizes successfully when server cart is empty',
      () async {
    AuthDetails.box.write('isLogin', true);

    final success = await _withServer((request) async {
      expect(request.method, 'GET');
      return http.Response(
        '{"data":{"items":[],"sub_total":0,"total":0}}',
        200,
      );
    }, () => service.syncLocalCartToServer());

    expect(success, isTrue);
    expect(service.pendingGuestCartCount, 0);
    expect(service.cartItems, isEmpty);
  });

  test('removes guest line only after cart response confirms target quantity',
      () async {
    await service.manageCart(
      productId: 'product-1',
      variantId: 'variant-1',
      quantity: 2,
      product: {
        '_id': 'product-1',
        'name': 'Test product',
        'variants': [
          {'_id': 'variant-1', 'price': 10}
        ],
      },
    );
    AuthDetails.box.write('isLogin', true);

    var postCalls = 0;
    final success = await _withServer((request) async {
      if (request.method == 'GET') {
        return http.Response(
          '{"data":{"items":[],"sub_total":0,"total":0}}',
          200,
        );
      }
      postCalls++;
      return http.Response(
        '{"data":{"items":[{"product_id":{"_id":"product-1"},'
        '"variant_id":"variant-1","quantity":2}],'
        '"sub_total":20,"total":20}}',
        200,
      );
    }, () => service.syncLocalCartToServer());

    expect(success, isTrue);
    expect(postCalls, 1);
    expect(service.pendingGuestCartCount, 0);
    expect(service.cartItems.single['quantity'], 2);
  });

  test('retains uncertain line, then retry reconciles without duplicate write',
      () async {
    await service.manageCart(
      productId: 'product-2',
      variantId: 'variant-2',
      quantity: 1,
      product: {
        '_id': 'product-2',
        'name': 'Second product',
        'variants': [
          {'_id': 'variant-2', 'price': 5}
        ],
      },
    );
    AuthDetails.box.write('isLogin', true);

    var serverQuantity = 0;
    var postCalls = 0;
    final outcomes = await _withServer((request) async {
      if (request.method == 'GET') {
        return http.Response(
          '{"data":{"items":${serverQuantity == 0 ? '[]' : '[{"product_id":{"_id":"product-2"},"variant_id":"variant-2","quantity":$serverQuantity}]'},"sub_total":0,"total":0}}',
          200,
        );
      }
      postCalls++;
      // Simulate a successful server write whose response did not contain a
      // cart acknowledgement. The client must keep the line and recover by
      // observing the server quantity on the next attempt.
      serverQuantity += 1;
      return http.Response('{"data":{"ok":true}}', 200);
    }, () async {
      final first = await service.syncLocalCartToServer();
      final pendingAfterFirst = service.pendingGuestCartCount;
      final second = await service.syncLocalCartToServer();
      return (first, pendingAfterFirst, second);
    });

    expect(outcomes.$1, isFalse);
    expect(outcomes.$2, 1);
    expect(outcomes.$3, isTrue);
    expect(postCalls, 1);
    expect(service.pendingGuestCartCount, 0);
  });

  test('logout snapshot retains the merged server and pending quantities',
      () async {
    await service.manageCart(
      productId: 'product-3',
      variantId: 'variant-3',
      quantity: 2,
      product: {
        '_id': 'product-3',
        'name': 'Third product',
        'variants': [
          {'_id': 'variant-3', 'price': 8}
        ],
      },
    );
    service.cartItems.assignAll([
      {
        'product_id': {'_id': 'product-3', 'name': 'Third product'},
        'variant_id': 'variant-3',
        'quantity': 4,
      }
    ]);

    service.prepareGuestCartForSessionEnd();
    service.restoreGuestCartAfterSessionEnd();

    expect(service.cartItems.single['quantity'], 6);
    expect(service.pendingGuestCartCount, 1);
  });
}
