import 'package:flutter/material.dart';

/// Builder function signature: takes content_json map and returns a Widget.
typedef SectionWidgetBuilder = Widget Function(
    Map<String, dynamic>? contentJson);

/// Singleton registry that maps section `type` strings to widget builders.
///
/// Usage:
/// ```dart
/// WidgetRegistry().register('slider', (json) => FoduuSlider(sliderData: json ?? {}));
/// ```
///
/// To add a new widget type, just call `register(...)` — no controller or view
/// changes needed.
class WidgetRegistry {
  static final WidgetRegistry _instance = WidgetRegistry._();
  factory WidgetRegistry() => _instance;
  WidgetRegistry._();

  final Map<String, SectionWidgetBuilder> _builders = {};

  /// Register a widget builder for [type].
  /// Call this once at app startup (e.g. in `main.dart`).
  void register(String type, SectionWidgetBuilder builder) {
    _builders[type] = builder;
  }

  /// Build a widget from a raw section map `{ "type": "...", "content_json": {...} }`.
  /// Returns `null` if the type is unknown.
  Widget? build(Map<String, dynamic> section) {
    final type = section['type']?.toString().trim();
    final visibleValue = section['visible'];
    final visible = visibleValue is bool ? visibleValue : true;
    if (type == null ||
        type.isEmpty ||
        !_builders.containsKey(type) ||
        !visible) {
      return null;
    }

    // CMS adapters may return Map<dynamic, dynamic> even though JSON decoding
    // normally produces Map<String, dynamic>. Normalize only string keys and
    // degrade malformed content to an empty config so one bad section doesn't
    // prevent the rest of the page from rendering.
    final rawContent = section['content_json'];
    final content = <String, dynamic>{};
    if (rawContent is Map) {
      for (final entry in rawContent.entries) {
        if (entry.key is String) {
          content[entry.key as String] = entry.value;
        }
      }
    }
    return _builders[type]!(content);
  }

  /// Check whether a builder exists for [type].
  bool hasType(String type) => _builders.containsKey(type);

  /// List all registered type names (useful for debugging).
  List<String> get registeredTypes => _builders.keys.toList();
}
