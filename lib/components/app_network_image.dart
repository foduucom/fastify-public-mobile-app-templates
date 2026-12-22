import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'app_image_placeholder.dart';

/// Cached network image with a stable, theme-aware loading and error surface.
class AppNetworkImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  final Widget? errorWidget;
  final BorderRadius? borderRadius;

  const AppNetworkImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder,
    this.errorWidget,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return _buildError();

    final image = CachedNetworkImage(
      imageUrl: url,
      width: width,
      height: height,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 180),
      fadeOutDuration: const Duration(milliseconds: 100),
      placeholder: (_, __) => placeholder ?? _buildLoading(context),
      errorWidget: (_, __, ___) => errorWidget ?? _buildError(),
      httpHeaders: const {'Accept': 'image/*'},
    );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }

  Widget _buildLoading(BuildContext context) => Container(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.55),
        alignment: Alignment.center,
        child: const AppImagePlaceholder(
          fit: BoxFit.contain,
          opacity: 0.55,
        ),
      );

  Widget _buildError() => const AppImagePlaceholder(
        fit: BoxFit.contain,
        opacity: 0.55,
      );
}
