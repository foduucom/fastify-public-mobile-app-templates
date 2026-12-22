import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/components/app_image_placeholder.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';

/// The category media selection configured for a Studio category section.
enum CategoryMediaMode { both, featuredImage, icon }

extension CategoryMediaModeParsing on CategoryMediaMode {
  static CategoryMediaMode fromValue(Object? value,
      {CategoryMediaMode fallback = CategoryMediaMode.both}) {
    switch (value?.toString().trim().toLowerCase()) {
      case 'both':
        return CategoryMediaMode.both;
      case 'featured_image':
        return CategoryMediaMode.featuredImage;
      case 'icon':
        return CategoryMediaMode.icon;
      default:
        return fallback;
    }
  }
}

/// Renders a category's selected media consistently across category cards.
/// Missing media gets a placeholder; it never falls back to the unselected
/// media type.
class CategoryMedia extends StatelessWidget {
  final dynamic category;
  final CategoryMediaMode mode;
  final BoxFit fit;
  final bool circular;
  final double iconBadgeSize;
  final bool iconBadgeAtTop;

  const CategoryMedia({
    super.key,
    required this.category,
    required this.mode,
    this.fit = BoxFit.cover,
    this.circular = false,
    this.iconBadgeSize = 28,
    this.iconBadgeAtTop = false,
  });

  String _url(dynamic value) {
    final url = HelperFunctions().getImage(value);
    return url == HelperFunctions.getNoImage() ? '' : url;
  }

  @override
  Widget build(BuildContext context) {
    final featuredUrl =
        _url(category is Map ? category['featured_image'] : null);
    final iconUrl =
        _url(category is Map ? category['featured_image_icon'] : null);
    final colorScheme = Theme.of(context).colorScheme;

    Widget image(String url, BoxFit imageFit) => CachedNetworkImage(
          imageUrl: url,
          width: double.infinity,
          height: double.infinity,
          fit: imageFit,
          fadeInDuration: const Duration(milliseconds: 140),
          placeholder: (_, __) => _placeholder(colorScheme),
          errorWidget: (_, __, ___) => _placeholder(colorScheme),
        );

    Widget content;
    if (mode == CategoryMediaMode.featuredImage) {
      content = featuredUrl.isNotEmpty
          ? image(featuredUrl, fit)
          : _placeholder(colorScheme);
    } else if (mode == CategoryMediaMode.icon) {
      content = iconUrl.isNotEmpty
          ? image(iconUrl, BoxFit.contain)
          : _placeholder(colorScheme);
    } else if (featuredUrl.isNotEmpty) {
      content = Stack(
        fit: StackFit.expand,
        children: [
          image(featuredUrl, fit),
          if (iconUrl.isNotEmpty)
            Positioned(
              right: 5,
              top: iconBadgeAtTop ? 5 : null,
              bottom: iconBadgeAtTop ? null : 5,
              child: Container(
                width: iconBadgeSize,
                height: iconBadgeSize,
                padding: EdgeInsets.all(iconBadgeSize * 0.16),
                decoration: BoxDecoration(
                  color: colorScheme.surface.withValues(alpha: 0.96),
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.outlineVariant),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipOval(child: image(iconUrl, BoxFit.contain)),
              ),
            ),
        ],
      );
    } else {
      // In `both` mode retain the available icon when a featured image is not
      // configured. This is degradation within the requested media selection.
      content = iconUrl.isNotEmpty
          ? image(iconUrl, BoxFit.contain)
          : _placeholder(colorScheme);
    }

    return ClipPath(
      clipper: circular ? _CircleClipper() : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          shape: circular ? BoxShape.circle : BoxShape.rectangle,
        ),
        child: content,
      ),
    );
  }

  Widget _placeholder(ColorScheme colorScheme) => AppImagePlaceholder(
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        radius: circular ? 0 : 8,
        backgroundColor: colorScheme.surfaceContainerHighest,
        fit: BoxFit.contain,
      );
}

class _CircleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()..addOval(Offset.zero & size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
