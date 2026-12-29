import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foddu/app/modules/auth/auth_details.dart';
import 'package:foddu/app/modules/product/controllers/product_reviews_controller.dart';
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
  });

  test('loads target endpoint and filters/paginates reviews locally', () async {
    final controller = ProductReviewsController(productId: 'product-7');
    final reviews = [
      for (var index = 0; index < 12; index++)
        {
          'name': 'Customer $index',
          'rating': index.isEven ? 5 : 3,
          'summary': 'Review $index',
        },
    ];

    await http.runWithClient(
      controller.loadReviews,
      () => MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/public/reviews/product-wise/product-7');
        expect(request.url.queryParameters, isEmpty);
        return http.Response(
          jsonEncode({'success': true, 'data': reviews}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    expect(controller.reviews, hasLength(12));
    expect(controller.averageRating, 4);
    expect(controller.ratingBreakdown[5], 6);
    expect(controller.visibleReviews, hasLength(5));
    expect(controller.canLoadMore, isTrue);

    controller.showMore();
    expect(controller.visibleReviews, hasLength(10));
    controller.selectRating(3);
    expect(controller.visibleReviews, hasLength(5));
    expect(controller.visibleReviews.every((review) => review['rating'] == 3),
        isTrue);
  });

  test('submits through the existing public endpoint then refreshes reviews',
      () async {
    final controller = ProductReviewsController(productId: 'product-8');
    var postSeen = false;
    var getSeen = false;

    await http.runWithClient(
      () => controller.submitReview(summary: '  Useful item  ', rating: 4),
      () => MockClient((request) async {
        if (request.method == 'POST') {
          postSeen = true;
          expect(request.url.path, '/api/public/reviews/product');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, {
            'product': 'product-8',
            'rating': 4,
            'summary': 'Useful item',
          });
          return http.Response(jsonEncode({'success': true}), 201,
              headers: {'content-type': 'application/json'});
        }
        getSeen = true;
        expect(request.url.path, '/api/public/reviews/product-wise/product-8');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': [
              {'name': 'Customer', 'rating': 4, 'summary': 'Useful item'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    expect(postSeen, isTrue);
    expect(getSeen, isTrue);
    expect(controller.reviews, hasLength(1));
    expect(controller.isSubmitting.value, isFalse);
  });
  test('ignores an older review response that completes after a newer one',
      () async {
    final controller = ProductReviewsController(productId: 'product-race');
    final firstResponse = Completer<http.Response>();
    final secondResponse = Completer<http.Response>();
    var requestIndex = 0;

    await http.runWithClient(() async {
      AuthDetails.box.remove('token');
      final olderLoad = controller.loadReviews();
      await Future<void>.delayed(Duration.zero);
      // A session-token change yields a distinct in-flight GET key, allowing
      // both responses to be pending at once.
      AuthDetails.saveToken('test-session');
      final newerLoad = controller.loadReviews();
      await Future<void>.delayed(Duration.zero);
      secondResponse.complete(http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'name': 'Newer', 'rating': 5, 'summary': 'Current response'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      ));
      await newerLoad;
      firstResponse.complete(http.Response(
        jsonEncode({
          'success': true,
          'data': [
            {'name': 'Older', 'rating': 1, 'summary': 'Stale response'},
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      ));
      await olderLoad;
    },
        () => MockClient((request) async {
              requestIndex++;
              return requestIndex == 1
                  ? firstResponse.future
                  : secondResponse.future;
            }));

    expect(controller.reviews.single['name'], 'Newer');
    expect(controller.isLoading.value, isFalse);
    AuthDetails.box.remove('token');
  });

  test('ignores a second review submission while the first is pending',
      () async {
    final controller = ProductReviewsController(productId: 'product-single');
    final postResponse = Completer<http.Response>();
    var postCount = 0;

    await http.runWithClient(() async {
      final firstSubmission = controller.submitReview(
        summary: 'A careful review',
        rating: 5,
      );
      await Future<void>.delayed(Duration.zero);
      final duplicateSubmission = await controller.submitReview(
        summary: 'A careful review',
        rating: 5,
      );
      expect(duplicateSubmission, isFalse);
      postResponse.complete(http.Response(
        jsonEncode({'success': true}),
        201,
        headers: {'content-type': 'application/json'},
      ));
      expect(await firstSubmission, isTrue);
    },
        () => MockClient((request) async {
              if (request.method == 'POST') {
                postCount++;
                return postResponse.future;
              }
              return http.Response(
                jsonEncode({'success': true, 'data': []}),
                200,
                headers: {'content-type': 'application/json'},
              );
            }));

    expect(postCount, 1);
  });
}
