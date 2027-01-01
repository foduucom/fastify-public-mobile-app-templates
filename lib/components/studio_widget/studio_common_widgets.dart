import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import '../../app/modules/bottomar/controllers/bottombar_controller.dart';

class SpacerComponent extends StatelessWidget {
  final Map<String, dynamic> contentJson;

  const SpacerComponent({Key? key, required this.contentJson})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    double height = double.tryParse(contentJson['height'].toString()) ?? 10.0;
    return SizedBox(height: height);
  }
}

class DividerComponent extends StatelessWidget {
  final Map<String, dynamic> contentJson;

  const DividerComponent({Key? key, required this.contentJson})
      : super(key: key);

  Color _parseColor(String hexColor) {
    hexColor = hexColor.replaceAll('#', '');
    if (hexColor.length == 6) {
      hexColor = 'FF' + hexColor;
    }
    return Color(int.parse('0x$hexColor'));
  }

  @override
  Widget build(BuildContext context) {
    String hexColor = contentJson['color'] ?? '#000000';
    double thickness =
        double.tryParse(contentJson['thickness'].toString()) ?? 1.0;
    double indent = double.tryParse(contentJson['indent'].toString()) ?? 0.0;

    return Divider(
      color: _parseColor(hexColor),
      thickness: thickness,
      indent: indent,
      endIndent: indent,
    );
  }
}


class TextBlockComponent extends StatelessWidget {
  final Map<String, dynamic> contentJson;

  const TextBlockComponent({Key? key, required this.contentJson})
      : super(key: key);

  Color _parseColor(String hexColor) {
    hexColor = hexColor.replaceAll('#', '');
    if (hexColor.length == 6) {
      hexColor = 'FF' + hexColor;
    }
    return Color(int.parse('0x$hexColor'));
  }

  @override
  Widget build(BuildContext context) {
    String text = contentJson['text'] ?? '';
    double size = double.tryParse(contentJson['size'].toString()) ?? 14.0;
    String weightStr = contentJson['weight'] ?? 'normal';
    String alignStr = contentJson['alignment'] ?? 'left';
    String colorStr = contentJson['color'] ?? '#000000';

    FontWeight weight =
        weightStr == 'bold' ? FontWeight.bold : FontWeight.normal;
    TextAlign align = TextAlign.left;
    if (alignStr == 'center') align = TextAlign.center;
    if (alignStr == 'right') align = TextAlign.right;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: _parseColor(colorStr),
        ),
      ),
    );
  }
}

/// Admins type "_" to blank out a field, so treat it as empty.
String studioText(dynamic value) {
  final text = (value ?? '').toString().trim();
  return text == '_' ? '' : text;
}

/// Small uppercase, letter-spaced label between two fading side rules.
class StudioEyebrow extends StatelessWidget {
  final String text;

  const StudioEyebrow({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = colorScheme.primary;

    Widget rule(List<Color> colors) => Container(
          width: 28,
          height: 1,
          decoration:
              BoxDecoration(gradient: LinearGradient(colors: colors)),
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        rule([color.withValues(alpha: 0), color]),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              text.toUpperCase(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    letterSpacing: 2.8,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
            ),
          ),
        ),
        rule([color, color.withValues(alpha: 0)]),
      ],
    );
  }
}

class StudioSectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onSeeAll;

  const StudioSectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    // Condition: Only show if title exists and is non-empty
    final titleText = studioText(title);
    if (titleText.isEmpty) {
      return const SizedBox.shrink();
    }
    final subtitleText = studioText(subtitle);

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            titleText,
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium?.copyWith(
              fontSize: 28,
              height: 1.15,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitleText.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitleText,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
          if (onSeeAll != null)
            InkWell(
              onTap: onSeeAll,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View all',
                      style: textTheme.labelLarge?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward,
                        size: 16, color: colorScheme.primary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
