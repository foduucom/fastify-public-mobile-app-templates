// ignore_for_file: avoid_print

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/constants/app_exceptions.dart';
import 'package:foduu_ecommerce/constants/resilience_strings.dart';
import 'package:foduu_ecommerce/services/api_health_service.dart';
import 'package:foduu_ecommerce/helpers/socket_helper.dart';
import 'package:get/get.dart';

import 'widget_registry.dart';

/// Mixin that gives any GetxController dynamic-layout capabilities.
///
/// Usage:
/// ```dart
/// class MyPageController extends GetxController
///     with BaseController, DynamicLayoutMixin {
///   @override
///   void onInit() {
///     super.onInit();
///     fetchLayout('my-page-slug');
///   }
/// }
/// ```
///
/// Provides:
/// - [widgetList] — observable list of built widgets for the view.
/// - [isLayoutLoading] — observable loading flag.
/// - [fetchLayout] — fetches sections JSON from API and builds widgets.
/// - [buildLayout] — converts a raw `List<Map>` of sections into widgets.
/// - [enableSocketUpdates] / [disableSocketUpdates] — live layout updates.
mixin FoduuStudioLayoutMixin on GetxController {
  // ─── Observable state ────────────────────────────────────────
  final widgetList = <Widget>[].obs;
  final isLayoutLoading = true.obs;
  final hasError = false.obs;
  final errorMessage = "".obs;

  /// True while the sections on screen came from the local cache because the
  /// backend could not be reached.
  final isStale = false.obs;

  /// Section `type`s to skip when building the layout, e.g. `['search']`
  /// when the page already renders its own dedicated search field.
  List<String> excludeSectionTypes = const [];

  /// `type`s seen in the most recently built section list, before
  /// [excludeSectionTypes] filtering — lets a page know whether the CMS
  /// actually authored a given section (e.g. `search`) even if it's
  /// excluded from [widgetList].
  final sectionTypes = <String>{}.obs;

  // ─── Internal state ──────────────────────────────────────────
  List _initialComponents = [];
  List _lastSocketSections = [];

  final SocketHelper _layoutSocketHelper = SocketHelper();
  final WidgetRegistry _registry = WidgetRegistry();

  String? _lastFetchSlug;
  dynamic _lastFetchBody;
  Worker? _recoveryWorker;

  String? _currentDomain;
  String? _currentSlug;

  // ─── Static registry: slug → mixin instance ─────────────────
  // Keeps one socket listener per event name.  When the event fires
  // it broadcasts to ALL registered controllers instead of only the
  // last one that called enableSocketUpdates().
  static final Map<String, FoduuStudioLayoutMixin> _slugHandlers = {};
  static String? _registeredEventName;

  // ─── Static block types that can be updated without API call ─
  static const _localUpdateOnlyTypes = [
    'spacer',
    'divider',
    'text_block',
    'rich_text',
  ];

  // ═══════════════════════════════════════════════════════════════
  //  PUBLIC API
  // ═══════════════════════════════════════════════════════════════

  /// Build the [widgetList] from a raw list of section maps.
  void buildLayout(List sections) {
    widgetList.clear();
    final normalizedSections = sections
        .whereType<Map>()
        .map(_normalizeSection)
        .whereType<Map<String, dynamic>>()
        .toList();
    sectionTypes.assignAll(normalizedSections
        .map((section) => section['type'])
        .whereType<String>());
    for (var i = 0; i < normalizedSections.length; i++) {
      final section = normalizedSections[i];
      if (excludeSectionTypes.contains(section['type'])) continue;
      try {
        final widget = _registry.build(section);
        if (widget != null) {
          final id = section['id'] ?? section['_id'] ?? section['type'];
          final type = section['type'];
          widgetList.add(KeyedSubtree(
            key: ValueKey('${id}_${type}_$i'),
            child: widget,
          ));
        }
      } catch (e) {
        print('DynamicLayoutMixin buildLayout: failed to build section '
            '"${section['type']}": $e');
      }
    }
  }

  Map<String, dynamic>? _normalizeSection(Map raw) {
    final normalized = <String, dynamic>{};
    for (final entry in raw.entries) {
      if (entry.key is String) normalized[entry.key as String] = entry.value;
    }
    return normalized.isEmpty ? null : normalized;
  }

  /// Build widgets for whatever CMS sections exist, skipping [excludeTypes].
  ///
  /// Unlike [widgetList], this isn't stored/reactive — it's recomputed from
  /// the last-fetched sections on every call. Useful for pages that render
  /// a fixed/special-cased section (e.g. a controller-driven search bar or
  /// results grid) but still want to give the CMS free rein over any other
  /// section type (banner, rich_text, etc.) around it.
  List<Widget> buildWidgetsExcluding(List<String> excludeTypes) {
    final result = <Widget>[];
    for (var section in _initialComponents) {
      if (section is! Map) continue;
      final normalized = _normalizeSection(section);
      if (normalized == null || excludeTypes.contains(normalized['type'])) {
        continue;
      }
      try {
        final widget = _registry.build(normalized);
        if (widget != null) result.add(widget);
      } catch (e) {
        print('DynamicLayoutMixin buildWidgetsExcluding: failed to build '
            'section "${normalized['type']}": $e');
      }
    }
    return result;
  }

  /// Look up a section's content_json by its `type`, even if that section
  /// was excluded from [widgetList] via [excludeSectionTypes].
  Map<String, dynamic>? contentJsonFor(String type) {
    for (final section in _initialComponents) {
      if (section is Map && section['type'] == type) {
        final raw = section['content_json'];
        if (raw is! Map) return null;
        return _normalizeSection(raw);
      }
    }
    return null;
  }

  /// Fetch layout JSON from the API and build widgets.
  ///
  /// - [slug] — the page slug, e.g. `'home'`, `'category'`, etc.
  /// - [requestBody] — if provided, uses POST `mobile-app/by-json` instead of GET.
  ///
  /// With [silent] the current content stays on screen (no loading state);
  /// used to refresh quietly once the backend recovers.
  Future<dynamic> fetchLayout(String slug,
      {dynamic requestBody, bool silent = false}) async {
    _lastFetchSlug = slug;
    _lastFetchBody = requestBody;
    _watchBackendRecovery();
    try {
      if (!silent) {
        isLayoutLoading.value = true;
        hasError.value = false;
        errorMessage.value = "";
      }
      dynamic response;

      // Ensure socket is connected and listener is enabled on web
      if (kIsWeb) {
        if (!_layoutSocketHelper.isConnected) {
          _layoutSocketHelper.connect();
        }
        enableSocketUpdates(domain: websiteDomain, slug: slug);
      }

      if (requestBody != null) {
        response = await BasicProvider("mobile-app/by-json")
            .postRequest(requestBody)
            .catchError((e, stackTrace) => _handleApiError(e, stackTrace));
        isStale.value = false;
      } else {
        final provider = BasicProvider("mobile-app/$slug");
        response = await provider
            .getRequest()
            .catchError((e, stackTrace) => _handleApiError(e, stackTrace));
        isStale.value = provider.servedFromCache;
      }

      if (response != null) {
        hasError.value = false;
        errorMessage.value = "";
        final list = response is List
            ? response
            : response is Map
                ? response['sections']
                : null;
        if (list is List) {
          _initialComponents = list;
          buildLayout(list);
        } else {
          // Keep malformed CMS responses from being treated as an empty
          // successful page. A later explicit refresh/recovery can retry.
          hasError.value = true;
          errorMessage.value = 'Page content could not be displayed.';
        }
      }

      return response;
    } catch (e) {
      print('DynamicLayoutMixin fetchLayout error: $e');
      hasError.value = true;
      errorMessage.value = _friendlyMessage(e);
    } finally {
      isLayoutLoading.value = false;
    }
  }

  /// Once the backend is reachable again, quietly reload a layout that is
  /// either stale (cache) or failed, without flashing a loading state.
  void _watchBackendRecovery() {
    if (_recoveryWorker != null) return;
    final health = ApiHealthService.maybe;
    if (health == null) return;
    _recoveryWorker = ever(health.recoveryTick, (_) {
      final slug = _lastFetchSlug;
      if (slug != null && (isStale.value || hasError.value)) {
        fetchLayout(slug, requestBody: _lastFetchBody, silent: true);
      }
    });
  }

  @override
  void onClose() {
    _recoveryWorker?.dispose();
    super.onClose();
  }

  String _friendlyMessage(dynamic e) => e is ServiceUnavailableException
      ? ResilienceStrings.unavailableMessage
      : 'Something went wrong. Please try again.';

  /// Enable real-time socket-driven layout updates.
  ///
  /// Registers this controller for socket events. Multiple controllers
  /// can coexist — the socket listener is registered ONCE. When a socket
  /// event fires, the `slug` in the data payload determines which
  /// controller handles it.
  void enableSocketUpdates({
    required String domain,
    required String slug,
  }) {
    try {
      if (_currentDomain == domain && _currentSlug == slug) return;

      _currentDomain = domain;
      _currentSlug = slug;

      // Register this controller for the given slug
      _slugHandlers[slug] = this;

      final eventName = '${domain}:mobileapp';

      // Only set up the socket listener ONCE across all controllers
      if (_registeredEventName != eventName) {
        if (_registeredEventName != null) {
          _layoutSocketHelper.off(_registeredEventName!);
        }

        print(
            '🟢 DynamicLayout: Setting up SHARED socket listener for: $eventName');
        _layoutSocketHelper.on(eventName, (data) {
          _dispatchSocketEvent(data);
        });

        _registeredEventName = eventName;
      } else {
        print(
            '🟢 DynamicLayout: Registered slug "$slug" on existing listener ($eventName)');
      }
    } catch (e) {
      print('❌ DynamicLayout: enableSocketUpdates error: $e');
    }
  }

  /// Stop listening for socket updates for this controller's slug.
  void disableSocketUpdates(String domain, String slug) {
    _slugHandlers.remove(slug);
    print(
        '🔴 DynamicLayout: Unregistered slug "$slug" (${_slugHandlers.length} remaining)');

    // If no more handlers, remove the socket listener entirely
    if (_slugHandlers.isEmpty && _registeredEventName != null) {
      _layoutSocketHelper.off(_registeredEventName!);
      _registeredEventName = null;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  SOCKET INTERNALS
  // ═══════════════════════════════════════════════════════════════

  /// Central dispatch — parses the slug from the socket data and routes
  /// the event ONLY to the controller registered for that slug.
  static void _dispatchSocketEvent(dynamic data) {
    if (data == null) {
      print('⚠️ DynamicLayout: Socket data is null');
      return;
    }

    dynamic decodedData;
    if (data is String) {
      decodedData = json.decode(data);
    } else {
      decodedData = data;
    }

    // ── Resolve the content payload ──
    // Format 1 (new): slug, theme_color, sections at root level
    // Format 2 (legacy): nested inside decodedData['content_json']
    dynamic contentPayload;
    if (decodedData.containsKey('content_json')) {
      contentPayload = decodedData['content_json'];
      if (contentPayload is String) {
        contentPayload = json.decode(contentPayload);
      }
    } else {
      contentPayload = decodedData;
    }

    // ── Extract slug from data ──
    // slug can be at root level or inside content_json
    final String? dataSlug =
        decodedData['slug']?.toString() ?? contentPayload['slug']?.toString();

    print('📩 DynamicLayout: Socket event received for slug: "$dataSlug"');
    print('   Registered slugs: ${_slugHandlers.keys.toList()}');

    // ── Handle Theme Update (applies globally) ──
    var themeData = contentPayload['theme_color'];
    if (themeData != null) {
      print('🎨 DynamicLayout: Theme update detected');
      DynamicThemeManager().updateFromApi(themeData);

      if (Get.isRegistered<ThemeController>()) {
        Get.find<ThemeController>().refreshTheme();
      }
    }

    // ── Handle Section Update (slug-specific) ──
    var newSections = contentPayload['sections'];
    if (newSections != null && newSections is List && dataSlug != null) {
      final handler = _slugHandlers[dataSlug];
      if (handler != null) {
        print('   ✅ Dispatching sections to slug: "$dataSlug"');
        handler._handleSectionUpdate(newSections, dataSlug);
      } else {
        print(
            '   ⚠️ No controller registered for slug: "$dataSlug" — ignoring sections');
      }
    }
  }

  void _handleSectionUpdate(List newSections, String slug) {
    print('🧩 DynamicLayout: Sections received: ${newSections.length}');

    // First socket event → store and fetch from API
    if (_lastSocketSections.isEmpty) {
      print('🔄 First socket event. Fetching from API...');
      _lastSocketSections =
          List.from(newSections.map((e) => json.decode(json.encode(e))));
      fetchLayout(slug, requestBody: newSections);
      return;
    }

    // Structural change: blocks added or removed
    if (_lastSocketSections.length != newSections.length) {
      print(
          '⚠️ Section count changed: ${_lastSocketSections.length} → ${newSections.length}');
      _lastSocketSections =
          List.from(newSections.map((e) => json.decode(json.encode(e))));
      fetchLayout(slug, requestBody: newSections);
      return;
    }

    // Check for block type changes
    bool hasTypeChange = false;
    for (int i = 0; i < _lastSocketSections.length; i++) {
      if (_lastSocketSections[i]['type'] != newSections[i]['type']) {
        print(
            '⚠️ Block type changed at $i: ${_lastSocketSections[i]['type']} → ${newSections[i]['type']}');
        hasTypeChange = true;
        break;
      }
    }
    if (hasTypeChange) {
      _lastSocketSections =
          List.from(newSections.map((e) => json.decode(json.encode(e))));
      fetchLayout(slug, requestBody: newSections);
      return;
    }

    // Compare against last socket config
    bool hasDynamicChange = false;
    bool hasStaticChange = false;
    List<int> staticChangedIndices = [];

    for (int i = 0; i < _lastSocketSections.length; i++) {
      var oldItem = _lastSocketSections[i];
      var newItem = newSections[i];

      if (json.encode(oldItem) == json.encode(newItem)) continue;

      if (_localUpdateOnlyTypes.contains(newItem['type'])) {
        print(
            '✏️ Static block updated at $i (${newItem['type']}), updating locally');
        staticChangedIndices.add(i);
        hasStaticChange = true;
      } else {
        print(
            '⚠️ Dynamic block changed at $i (${newItem['type']}), API call needed');
        hasDynamicChange = true;
      }
    }

    _lastSocketSections =
        List.from(newSections.map((e) => json.decode(json.encode(e))));

    if (hasDynamicChange) {
      print('🚀 Dynamic changes detected. Fetching from API...');
      fetchLayout(slug, requestBody: newSections);
    } else if (hasStaticChange) {
      print('✅ Only static changes. Updating UI directly...');
      for (int idx in staticChangedIndices) {
        _initialComponents[idx] = newSections[idx];
      }
      buildLayout(_initialComponents);
    } else {
      print('ℹ️ No changes detected.');
    }
  }

  // ─── Error handling (delegates to BaseController if available) ─
  dynamic _handleApiError(dynamic error, StackTrace stackTrace) {
    print('DynamicLayoutMixin API error: $error');
    // Surface the failure to the view instead of leaving a blank screen.
    hasError.value = true;
    errorMessage.value = _friendlyMessage(error);
    return null;
  }
}
