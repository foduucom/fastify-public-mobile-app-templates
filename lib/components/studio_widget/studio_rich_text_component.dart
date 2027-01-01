import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'studio_common_widgets.dart';

class RichTextComponent extends StatelessWidget {
  final Map<String, dynamic> contentJson;

  const RichTextComponent({Key? key, required this.contentJson})
      : super(key: key);

  /// Longest plain string still treated as a section eyebrow.
  static const int _eyebrowMaxLength = 40;

  static final RegExp _tag = RegExp(r'<[a-zA-Z/!][^>]*>');

  @override
  Widget build(BuildContext context) {
    final String htmlContent = (contentJson['html_content'] ?? '').toString();
    final plain = studioText(
        htmlContent.replaceAll('&nbsp;', ' ').replaceAll('&amp;', '&'));

    if (plain.isEmpty) return const SizedBox.shrink();

    if (!_tag.hasMatch(htmlContent) && plain.length <= _eyebrowMaxLength) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: StudioEyebrow(text: plain),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Html(
        data: htmlContent,
      ),
    );
  }
}
