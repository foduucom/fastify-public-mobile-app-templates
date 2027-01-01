import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/components/app_image_placeholder.dart';
import 'package:foduu_ecommerce/components/safe_network_svg.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';

class FoduuCachedNetworkImage extends StatelessWidget {
  const FoduuCachedNetworkImage({
    Key? key,
    required this.image,
    this.height = 100,
    this.width = 100,
    this.radius = 20,
    this.onTap,
    this.fit = BoxFit.fill,
  }) : super(key: key);

  final String? image;
  final double height;
  final double width;
  final double radius;
  final VoidCallback? onTap;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (image != null && image != "" && image!.toLowerCase().contains(".svg")) {
      return SafeNetworkSvg(
        url: image!,
        height: height,
        width: width,
        fit: fit,
        fallback: GestureDetector(
          onTap: onTap,
          child: AppImagePlaceholder(
            radius: radius,
            height: height,
            width: width,
            fit: fit,
          ),
        ),
      );
    } else if (image == null ||
        image == "" ||
        !image!.contains("http") ||
        image == HelperFunctions.getNoImage()) {
      return GestureDetector(
        onTap: onTap,
        child: AppImagePlaceholder(
          radius: radius,
          height: height,
          width: width,
          fit: fit,
        ),
      );
    } else {
      return GestureDetector(
        onTap: onTap,
        child: CachedNetworkImage(
          alignment: Alignment.center,
          imageUrl: image!,
          fit: fit,
          height: height,
          width: width,
          progressIndicatorBuilder: (context, url, downloadProgress) =>
              Container(
                  height: height,
                  width: width,
                  decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(radius)),
                  child: Center(
                      child: SizedBox(
                          height: height,
                          width: width,
                          child: HelperFunctions().loadingIndicator()))),
          errorWidget: (context, url, error) => AppImagePlaceholder(
            radius: radius,
            height: height,
            width: width,
            fit: fit,
          ),
        ),
      );
    }
  }
}
