import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/components/app_image_placeholder.dart';
import 'package:foduu_ecommerce/components/safe_network_svg.dart';
import 'package:foduu_ecommerce/components/studio_widget/studio_slider.dart';
import 'package:foduu_ecommerce/components/studio_widget/studio_trust_badges.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SafeNetworkSvg.clearCache();
  });

  group('SafeNetworkSvg', () {
    test('isLikelySvgBytes rejects empty and HTML bodies, accepts SVG', () {
      expect(SafeNetworkSvg.isLikelySvgBytes(Uint8List(0)), isFalse);
      expect(
        SafeNetworkSvg.isLikelySvgBytes(
          Uint8List.fromList(utf8.encode('<!DOCTYPE html><html>404</html>')),
        ),
        isFalse,
      );
      expect(
        SafeNetworkSvg.isLikelySvgBytes(
          Uint8List.fromList(utf8.encode('<html><body>Error</body></html>')),
        ),
        isFalse,
      );
      expect(
        SafeNetworkSvg.isLikelySvgBytes(
          Uint8List.fromList(utf8.encode(
              '\uFEFF<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg"></svg>')),
        ),
        isTrue,
      );
    });

    testWidgets('falls back cleanly on HTTP 404 without unhandled exception',
        (tester) async {
      var calls = 0;
      final client = MockClient((_) async {
        calls++;
        return http.Response('Not Found', 404);
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SafeNetworkSvg(
                url: 'https://example.com/missing.svg',
                width: 24,
                height: 24,
                fallback: Icon(Icons.broken_image, key: Key('fallback-404')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }, () => client);

      expect(find.byKey(const Key('fallback-404')), findsOneWidget);
      expect(calls, 1);
      expect(tester.takeException(), isNull);

      // Re-mounting the same broken URL reuses the failure cache.
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SafeNetworkSvg(
                url: 'https://example.com/missing.svg',
                width: 24,
                height: 24,
                fallback: Icon(Icons.broken_image, key: Key('fallback-404-b')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }, () => client);

      expect(find.byKey(const Key('fallback-404-b')), findsOneWidget);
      expect(calls, 1);
    });

    testWidgets('falls back cleanly when server returns HTML with HTTP 200',
        (tester) async {
      final client = MockClient(
        (_) async => http.Response(
          '<!doctype html><html><body>Not an SVG</body></html>',
          200,
          headers: {'content-type': 'text/html'},
        ),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SafeNetworkSvg(
                url: 'https://example.com/fake.svg',
                width: 24,
                height: 24,
                fallback: Icon(Icons.verified_outlined, key: Key('fallback-html')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }, () => client);

      expect(find.byKey(const Key('fallback-html')), findsOneWidget);
      expect(find.byType(SvgPicture), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders SvgPicture when server returns valid SVG',
        (tester) async {
      final client = MockClient(
        (_) async => http.Response(
          '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">'
          '<rect width="24" height="24"/></svg>',
          200,
          headers: {'content-type': 'image/svg+xml'},
        ),
      );

      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SafeNetworkSvg(
                url: 'https://example.com/ok.svg',
                width: 24,
                height: 24,
                fallback: Icon(Icons.error, key: Key('fallback-ok')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }, () => client);

      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.byKey(const Key('fallback-ok')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('TrustBadges ticker under iOS BouncingScrollPhysics', () {
    testWidgets('mounts and ticks without minScrollExtent null-check error',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: const Scaffold(
            body: TrustBadgesComponent(
              contentJson: {
                'cards': [
                  {'heading': 'BIS Hallmarked', 'text': '', 'footer': ''},
                  {'heading': 'Lifetime Exchange', 'text': '', 'footer': ''},
                  {'heading': 'Insured Shipping', 'text': '', 'footer': ''},
                ],
              },
            ),
          ),
        ),
      );

      // Pump initial mount frame and several ticker frames.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 32));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('HelperFunctions.getImage normalization', () {
    test('strips leading slashes and duplicate images/ prefix', () {
      final helper = HelperFunctions();
      expect(
        helper.getImage({'filePath': '/2027/01/01/banner.webp'}),
        '${url}images/2027/01/01/banner.webp',
      );
      expect(
        helper.getImage({'filePath': 'images/2027/01/01/banner.webp'}),
        '${url}images/2027/01/01/banner.webp',
      );
      expect(
        helper.getImage({'filePath': '/images/2027/01/01/banner.webp'}),
        '${url}images/2027/01/01/banner.webp',
      );
    });

    test('rewrites 24-hex website subdomain in download_url', () {
      final helper = HelperFunctions();
      expect(
        helper.getImage({
          'download_url':
              'https://6a68733352283ed5b25265a9.foduu.store/images/2026/08/05/test.webp',
        }),
        'https://$websiteDomain/images/2026/08/05/test.webp',
      );
    });

    test('returns placeholder URL for bare 24-hex ObjectId', () {
      final helper = HelperFunctions();
      expect(
        helper.getImage('6a68733352283ed5b25265a9'),
        HelperFunctions.getNoImage(),
      );
    });
  });

  group('FoduuSlider missing image fallback', () {
    testWidgets('shows AppImagePlaceholder cleanly without throwing',
        (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          home: Scaffold(
            body: FoduuSlider(
              sliderData: const {
                'height': 200,
                'full_screen': false,
                'slider': {
                  'content': [
                    {
                      'heading': 'SINCE 1987',
                      'sub_heading': 'Heritage diamond.',
                      'description': 'Hand-selected stones.',
                      'link': '',
                    }
                  ],
                },
              },
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(AppImagePlaceholder), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });
}
