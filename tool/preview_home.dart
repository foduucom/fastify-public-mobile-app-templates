// Offline preview of the Home screen, built from the saved API response in
// test/fixtures/home_sections.json. Never calls the mobile-app API.
//
//   flutter run -t tool/preview_home.dart --dart-define=ROOT=$PWD
//     --dart-define=DARK=true     force dark mode
//     --dart-define=SCROLL=900    start at this scroll offset (pixels)
//
// ROOT is the project folder: the fixture is read from the host disk, which
// works on the iOS simulator (not on a physical device or Android).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/bottomar/controllers/bottombar_controller.dart';
import 'package:foduu_ecommerce/app/modules/bottomar/views/bottombar_view.dart';
import 'package:foduu_ecommerce/app/modules/homepage/controllers/homepage_controller.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';
import 'package:foduu_ecommerce/core/foduuStudio/register_default_widgets.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:foduu_ecommerce/services/api_cache.dart';
import 'package:foduu_ecommerce/services/local_storage_notification_service.dart';
import 'package:foduu_ecommerce/services/notification_sync_service.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

const _dark = bool.fromEnvironment('DARK');
const _scroll = int.fromEnvironment('SCROLL');

const _root = String.fromEnvironment('ROOT', defaultValue: '.');
const _fixturePath = 'test/fixtures/home_sections.json';

/// Admin theme settings proposed for the store.
const proposedThemeColors = <String, dynamic>{
  'light': {
    'primary': '#4f3267',
    'onPrimary': '#ffffff',
    'secondary': '#2a1735',
    'onSecondary': '#ffffff',
    'background': '#ffffff',
    'onBackground': '#2a1735',
    'surface': '#ffffff',
    'onSurface': '#2a1735',
  },
  'dark': {
    'primary': '#c9b3d9',
    'onPrimary': '#2a1735',
    'secondary': '#2a1735',
    'onSecondary': '#f8f5fb',
    'background': '#150c1b',
    'onBackground': '#f8f5fb',
    'surface': '#150c1b',
    'onSurface': '#f8f5fb',
  },
};

/// Applies the proposed admin section settings to the fixture, in place.
List<Map<String, dynamic>> applyProposedSettings(List sections) {
  final result = sections.cast<Map<String, dynamic>>();
  for (final section in result) {
    final content = section['content_json'] as Map<String, dynamic>;
    switch (section['type']) {
      case 'slider':
        content['height'] = 400;
      case 'categories':
        content['layout'] = 'overlay';
        if (const ['Crafted for Every Chapter', 'Shop by Occasion']
            .contains(content['heading'])) {
          content['list_view_type'] = 'vertical';
        }
      case 'products':
        content['view'] = 'grid';
        content['columns'] = 2;
        content['count'] = 8;
    }
  }
  return result;
}

/// Puts the proposed colours into [DynamicThemeManager] for this run only.
/// `updateFromApi` also saves them, and the storage is shared with the real
/// app, so whatever was saved before is written back.
void applyProposedTheme() {
  const keys = ['app_theme_colors_light', 'app_theme_colors_dark'];
  final box = GetStorage();
  final saved = {for (final key in keys) key: box.read(key)};
  DynamicThemeManager().updateFromApi(proposedThemeColors);
  saved.forEach(
      (key, value) => value == null ? box.remove(key) : box.write(key, value));
}

/// The real Home controller, fed from the fixture instead of the API.
class _PreviewHomeController extends HomepageController {
  _PreviewHomeController(this.sections);

  final List sections;

  @override
  Future<dynamic> getDashboardDesign(String slug,
      {dynamic requestBody}) async {
    buildLayout(sections);
    isLoading.value = false;
    isLayoutLoading.value = false;
  }

  @override
  Future<dynamic> getDrawerNavigation() async {}
}

/// The real bottom bar controller, without its server calls on start (a
/// rejected call must not touch the signed-in session on the device).
class _PreviewBottombarController extends BottombarController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// Scrolls the Home list to [_scroll] once it is on screen.
void _scrollHome() {
  void visit(Element element) {
    final widget = element.widget;
    if (element is StatefulElement &&
        element.state is ScrollableState &&
        widget is Scrollable &&
        widget.axisDirection == AxisDirection.down) {
      (element.state as ScrollableState).position.jumpTo(_scroll.toDouble());
      return;
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GetStorage.init();
  await AppConfig.init();
  await ApiCache.init();
  Get.put(LocalStorageNotificationService());
  Get.put(NotificationSyncService());
  Get.put(CartService());
  Get.put(WishListService());
  applyProposedTheme();
  registerDefaultWidgets();

  final data = jsonDecode(File('$_root/$_fixturePath').readAsStringSync())
      as Map<String, dynamic>;
  Get.put<HomepageController>(_PreviewHomeController(
      applyProposedSettings(data['sections'] as List)));
  Get.put<BottombarController>(_PreviewBottombarController());

  runApp(GetMaterialApp(
    debugShowCheckedModeBanner: false,
    theme: DynamicThemeManager().buildLightTheme(),
    darkTheme: DynamicThemeManager().buildDarkTheme(),
    themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
    getPages: AppPages.routes,
    home: BottombarView(),
  ));

  if (_scroll > 0) Future.delayed(const Duration(seconds: 3), _scrollHome);
}
