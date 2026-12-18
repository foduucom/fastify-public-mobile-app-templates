import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:foduu_ecommerce/app/modules/product/views/widgets/product_reviews_section.dart';
import 'package:foduu_ecommerce/services/api_cache.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final directory = Directory.systemTemp.createTempSync('reviews_widget_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => directory.path,
    );
    await GetStorage.init();
    await ApiCache.init();
  });

  Widget buildHarness({
    required ProductController controller,
    Brightness brightness = Brightness.dark,
    bool isLoggedIn = false,
    VoidCallback? onRequireAuth,
    double width = 390,
  }) {
    return MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.orange,
          brightness: brightness,
        ),
      ),
      home: Scaffold(
        body: SizedBox(
          width: width,
          child: SingleChildScrollView(
            child: ProductReviewsSection(
              controller: controller,
              isLoggedInOverride: () => isLoggedIn,
              onRequireAuth: onRequireAuth,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('renders empty state and routes guests to sign in',
      (tester) async {
    final controller = ProductController();
    var authTriggered = false;

    await tester.pumpWidget(
      buildHarness(
        controller: controller,
        isLoggedIn: false,
        onRequireAuth: () => authTriggered = true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Customer Reviews'), findsOneWidget);
    expect(find.text('No reviews yet'), findsOneWidget);
    expect(find.text('Write a review'), findsOneWidget);
    expect(find.text('Please log in to write a review.'), findsNothing);

    await tester.tap(find.text('Write a review'));
    await tester.pump();
    expect(authTriggered, isTrue);
  });

  testWidgets('renders populated summary, breakdown filter, and review rows',
      (tester) async {
    final controller = ProductController();
    controller.productReviewCount.value = 2;
    controller.productDetials['average_rating'] = 3.5;
    controller.productRatingBreakdown.assignAll({1: 0, 2: 1, 3: 0, 4: 0, 5: 1});
    controller.productReview.assignAll([
      {
        'id': 'r1',
        'name': 'aniket',
        'rating': 5,
        'comment': 'hy',
        'created_at': '2026-12-18T12:10:00.000Z',
        'is_mine': true,
      },
      {
        'id': 'r2',
        'name': 'vijay',
        'rating': 2,
        'comment': 'nice',
        'created_at': '2026-11-14T12:10:00.000Z',
      },
    ]);

    await tester.pumpWidget(
      buildHarness(
        controller: controller,
        brightness: Brightness.dark,
        width: 320,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3.5'), findsOneWidget);
    expect(find.text('Based on 2 reviews'), findsOneWidget);
    expect(find.text('Ratings & Reviews (2)'), findsOneWidget);
    expect(find.text('aniket'), findsOneWidget);
    expect(find.text('vijay'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Dec 18, 2026'), findsOneWidget);
    expect(find.text('Nov 14, 2026'), findsOneWidget);

    // Tap the 5-star breakdown row to filter down to 5-star reviews.
    await tester.tap(find.text('5').first);
    await tester.pumpAndSettle();

    expect(find.text('5★ only'), findsOneWidget);
    expect(find.text('aniket'), findsOneWidget);
    expect(find.text('vijay'), findsNothing);

    // Clear the star filter.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.text('vijay'), findsOneWidget);
  });

  testWidgets('filtered reviews can expand and load the next page',
      (tester) async {
    final controller = ProductController();
    controller.productReviewCount.value = 20;
    controller.productDetials['average_rating'] = 4.6;
    controller.productRatingBreakdown
        .assignAll({1: 0, 2: 0, 3: 1, 4: 4, 5: 15});
    controller.productReview.assignAll([
      {'id': 'r1', 'name': 'sam', 'rating': 5, 'comment': 'Good fit'},
    ]);
    controller.selectedStarFilter.value = 5;
    controller.hasMoreProductReviews.value = true;

    await tester.pumpWidget(buildHarness(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('View all matching reviews'), findsOneWidget);
    await tester.tap(find.text('View all matching reviews'));
    await tester.pumpAndSettle();

    expect(find.text('Load more reviews'), findsOneWidget);
  });

  testWidgets('validates explicit star rating and comment when signed in',
      (tester) async {
    final controller = ProductController();

    await tester.pumpWidget(
      buildHarness(
        controller: controller,
        brightness: Brightness.light,
        isLoggedIn: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Write a review'));
    await tester.pumpAndSettle();

    final submitFinder = find.text('Submit Review');
    await tester.ensureVisible(submitFinder);
    await tester.tap(submitFinder);
    await tester.pump();

    expect(
      find.text('Please select a star rating before submitting your review.'),
      findsOneWidget,
    );

    // Select 5 stars.
    final fifthStar = find.byIcon(Icons.star_outline_rounded).last;
    await tester.ensureVisible(fifthStar);
    await tester.tap(fifthStar);
    await tester.pump();

    expect(find.text('Excellent'), findsOneWidget);

    await tester.tap(submitFinder);
    await tester.pump();

    expect(
      find.text('Please enter your review before submitting.'),
      findsOneWidget,
    );
  });
}
