import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foduu_ecommerce/core/foduuStudio/widget_registry.dart';

void main() {
  test('normalizes CMS map content with dynamic keys', () {
    Map<String, dynamic>? captured;
    WidgetRegistry().register('test-normalized-content', (content) {
      captured = content;
      return const SizedBox.shrink();
    });

    final widget = WidgetRegistry().build({
      'type': 'test-normalized-content',
      'content_json': <dynamic, dynamic>{
        'title': 'CMS title',
        17: 'unsupported key',
      },
    });

    expect(widget, isA<SizedBox>());
    expect(captured, {'title': 'CMS title'});
  });

  test('malformed section metadata does not throw or build a widget', () {
    expect(
      () => WidgetRegistry().build({
        'type': 17,
        'visible': 'yes',
        'content_json': 'invalid',
      }),
      returnsNormally,
    );
  });

  test('malformed section content degrades to an empty config', () {
    Map<String, dynamic>? captured;
    WidgetRegistry().register('test-empty-content', (content) {
      captured = content;
      return const SizedBox.shrink();
    });

    expect(
      WidgetRegistry().build({
        'type': 'test-empty-content',
        'content_json': <String>['not', 'a', 'map'],
      }),
      isA<SizedBox>(),
    );
    expect(captured, isEmpty);
  });
}
