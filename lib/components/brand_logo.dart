import 'package:flutter/material.dart';

/// The store's full logo, switching to the light wordmark on dark surfaces.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.height = 36,
    this.forceLight = false,
  });

  final double height;
  final bool forceLight;

  @override
  Widget build(BuildContext context) {
    final useLightWordmark =
        forceLight || Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      useLightWordmark
          ? 'assets/images/brand/logo_full_dark.png'
          : 'assets/images/brand/logo_full.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'JewelCraft',
    );
  }
}
