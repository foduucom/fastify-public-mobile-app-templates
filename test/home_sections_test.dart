import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/core/foduuStudio/register_default_widgets.dart';
import 'package:foduu_ecommerce/core/foduuStudio/widget_registry.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../tool/preview_home.dart';

const _fontNames = [
  'Jost-Regular',
  'Jost-Medium',
  'Jost-SemiBold',
  'Jost-Bold',
  'Jost-Light',
  'Jost-Italic',
  'CormorantGaramond-Regular',
  'CormorantGaramond-SemiBold',
  'CormorantGaramond-Bold',
  'CormorantGaramond-Italic',
  'CormorantGaramond-SemiBoldItalic',
  'GreatVibes-Regular',
];

/// Serves Flutter's bundled Roboto as every Google Font, so nothing is fetched
/// and text keeps realistic widths. Other assets come from the project.
void _serveFontsOffline() {
  GoogleFonts.config.allowRuntimeFetching = false;
  final roboto = File('${Platform.environment['FLUTTER_ROOT']}'
          '/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf')
      .readAsBytesSync();
  final fonts = {for (final name in _fontNames) 'fonts/$name.ttf'};
  final manifest = const StandardMessageCodec().encodeMessage({
    for (final font in fonts)
      font: [
        {'asset': font}
      ],
  });

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (message) async {
    final key = Uri.decodeFull(utf8.decode(message!.buffer
        .asUint8List(message.offsetInBytes, message.lengthInBytes)));
    if (key == 'AssetManifest.bin') return manifest;
    if (fonts.contains(key)) return ByteData.sublistView(roboto);
    for (final path in [key, 'build/unit_test_assets/$key']) {
      final file = File(path);
      if (file.existsSync()) {
        return ByteData.sublistView(file.readAsBytesSync());
      }
    }
    return null;
  });
}

/// SVG icons are fetched over HTTP; the test binding answers 400 with no body,
/// which the SVG parser rejects.
final _svgClient = MockClient((_) async => http.Response(
    '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"/>', 200));

List _fixtureSections() =>
    (jsonDecode(File('test/fixtures/home_sections.json').readAsStringSync())
        as Map<String, dynamic>)['sections'] as List;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('home_sections_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path);
    await GetStorage.init();
    _serveFontsOffline();
    Get.put(CartService());
    Get.put(WishListService());
    registerDefaultWidgets();
    DynamicThemeManager().updateFromApi(proposedThemeColors);
  });

  Future<void> pumpSections(
      WidgetTester tester, List sections, Brightness brightness) async {
    // An iPhone-sized screen.
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final widgets = [
      for (final section in sections)
        WidgetRegistry().build(section as Map<String, dynamic>)!,
    ];
    await http.runWithClient(() async {
      await tester.pumpWidget(GetMaterialApp(
        theme: brightness == Brightness.dark
            ? DynamicThemeManager().buildDarkTheme()
            : DynamicThemeManager().buildLightTheme(),
        home: Scaffold(
          body: SingleChildScrollView(child: Column(children: widgets)),
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
    }, () => _svgClient);
    expect(tester.takeException(), isNull);
    // Let late font loads finish, then dispose the tree so carousel timers
    // are cancelled.
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  final variants = <String, List Function()>{
    'as sent by the API': _fixtureSections,
    'with proposed admin settings': () =>
        applyProposedSettings(_fixtureSections()),
  };

  variants.forEach((name, load) {
    group(name, () {
      final sections = load();
      for (var i = 0; i < sections.length; i++) {
        testWidgets('section $i (${sections[i]['type']}) builds',
            (tester) async {
          await pumpSections(tester, [sections[i]], Brightness.light);
        });
      }
      testWidgets('whole page builds in light and dark', (tester) async {
        await pumpSections(tester, sections, Brightness.light);
        await pumpSections(tester, sections, Brightness.dark);
      });
    });
  });
}
