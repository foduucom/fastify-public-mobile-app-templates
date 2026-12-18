import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:foduu_ecommerce/services/api_cache.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final directory = Directory.systemTemp.createTempSync('product_reviews_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => directory.path,
    );
    await GetStorage.init();
    await ApiCache.init();
  });

  setUp(() => ApiCache.clear());

  test('loads public review entries, summary, and paging contract', () async {
    const productId = '64a1b2c3d4e5f607182930ab';
    final controller = ProductController();
    var requestSeen = false;

    await http.runWithClient(
      () => controller.getProductReviews(productId),
      () => MockClient((request) async {
        requestSeen = true;
        expect(request.method, 'GET');
        expect(
          request.url.path,
          '/api/customer/reviews/product/$productId',
        );
        expect(request.url.queryParameters, {
          'page': '1',
          'limit': '10',
        });
        expect(request.headers['authorization'], isNull);
        expect(request.headers['access-key'], isNotEmpty);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'summary': {
                'average_rating': 3.5,
                'total_reviews': 2,
                'breakdown': {'1': 0, '2': 1, '3': 0, '4': 0, '5': 1},
              },
              'reviews': [
                {
                  'id': 'review-1',
                  'product_id': productId,
                  'name': 'aniket',
                  'rating': 5,
                  'comment': 'hy',
                  'created_at': '2026-12-18T12:10:00.000Z',
                },
                {
                  'id': 'review-2',
                  'product_id': productId,
                  'name': 'vijay',
                  'rating': 2,
                  'comment': 'nice',
                  'created_at': '2026-11-14T12:10:00.000Z',
                },
              ],
              'pagination': {
                'page': 1,
                'limit': 10,
                'total': 2,
                'total_pages': 1,
                'has_next': false,
                'has_prev': false,
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    expect(requestSeen, isTrue);
    expect(controller.productReviewCount.value, 2);
    expect(controller.productDetials['rating_count'], 2);
    expect(controller.productDetials['average_rating'], 3.5);
    expect(controller.productRatingBreakdown, {1: 0, 2: 1, 3: 0, 4: 0, 5: 1});
    expect(controller.productReview, hasLength(2));
    expect(controller.productReview.first['name'], 'aniket');
    expect(controller.productReview.last['comment'], 'nice');
    expect(controller.reviewLoadError.value, isEmpty);
    expect(controller.isReviewLoading.value, isFalse);
  });

  test('computes fallback breakdown and resets state on empty review response',
      () async {
    const productId = '64a1b2c3d4e5f607182930ac';
    final controller = ProductController();

    await http.runWithClient(
      () => controller.getProductReviews(productId),
      () => MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'summary': {
                'average_rating': 4.0,
                'total_reviews': 2,
              },
              'reviews': [
                {'id': 'r1', 'name': 'A', 'rating': 5, 'comment': 'Great'},
                {'id': 'r2', 'name': 'B', 'rating': 3, 'comment': 'Okay'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    expect(controller.productRatingBreakdown, {1: 0, 2: 0, 3: 1, 4: 0, 5: 1});

    controller.toggleStarFilter(5);
    expect(controller.selectedStarFilter.value, 5);
    controller.toggleStarFilter(5);
    expect(controller.selectedStarFilter.value, isNull);
    controller.toggleStarFilter(3);

    await http.runWithClient(
      () => controller.getProductReviews(productId),
      () => MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'summary': {'average_rating': 0, 'total_reviews': 0},
              'reviews': [],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    expect(controller.productReviewCount.value, 0);
    expect(controller.productRatingBreakdown, isEmpty);
    expect(controller.selectedStarFilter.value, isNull);
  });
}
