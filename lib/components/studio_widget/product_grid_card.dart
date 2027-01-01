import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:foduu_ecommerce/components/app_image_placeholder.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:get/get.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/constants/product_helper.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';

/// Shared product card — image, wishlist toggle, Bestseller/Sale and
/// out-of-stock badges, serif name, rating, price. Used by the Home product
/// sections, the Shop tab and Search results. Sizes itself from its width.
class ProductGridCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final VoidCallback onTap;

  /// Optional control drawn over the bottom-right corner of the image (e.g.
  /// add to cart). Not shown when the product is out of stock.
  final Widget? imageOverlay;

  const ProductGridCard({
    super.key,
    required this.product,
    required this.onTap,
    this.imageOverlay,
  });

  Widget _buildWishlistButton(BuildContext context) {
    final productId = ProductHelper.getProductId(product);

    return GestureDetector(
      onTap: () => _handleWishlistTap(product),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // White in both modes so the dark heart icon stays visible.
          color: Colors.white.withValues(alpha: 0.94),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Obx(() {
          final isInWishlist = WishListService.to.isInWishlist(productId);
          return SvgPicture.asset(
            isInWishlist ? 'assets/icon/like.svg' : 'assets/icon/unlike.svg',
            width: 16,
            height: 16,
          );
        }),
      ),
    );
  }

  void _handleWishlistTap(Map<String, dynamic> product) async {
    final productId = ProductHelper.getProductId(product);
    String variantSlug = '';
    String? variantId;

    final variants = product['variants'];
    if (variants is List && variants.isNotEmpty) {
      final variant = variants[0];
      variantId = (variant['_id'] ?? variant['id'])?.toString();
      variantSlug = variant['slug'] ?? variant['variant_slug'] ?? '';
    }

    if (variantSlug.isEmpty) {
      variantSlug = product['variant_slug'] ?? product['slug'] ?? '';
    }

    await WishListService.to.toggleWishlist(
      productId: productId,
      variantSlug: variantSlug,
      variantId: variantId,
      productData: product,
    );
  }

  /// Drops the trailing ".0" that `double.toString()` leaves on whole amounts.
  String _amount(dynamic value) =>
      value.toString().replaceFirst(RegExp(r'\.0$'), '');

  Widget _buildPrice(BuildContext context, Map<String, dynamic> priceInfo) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isRange = priceInfo['productType'] == 'variable' &&
        priceInfo['lowestPrice'] != priceInfo['highestPrice'];
    final discounted =
        priceInfo['discountRate']?.toString().isNotEmpty ?? false;

    return Wrap(
      spacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          isRange
              ? '₹${priceInfo['lowestPrice']} - ₹${priceInfo['highestPrice']}'
              : '₹${_amount(priceInfo['productPrice'])}',
          style: textTheme.titleLarge?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        if (!isRange && discounted)
          Text(
            '₹${_amount(priceInfo['salePrice'])}',
            style: textTheme.bodySmall?.copyWith(
              decoration: TextDecoration.lineThrough,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }

  Widget _buildBadge(
      BuildContext context, String label, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 9,
              letterSpacing: 1.2,
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final productName = ProductHelper.getProductName(product);
    final imageUrl = ProductHelper.getProductImage(product);
    final priceInfo = ProductHelper.calculatePriceInfo(product);
    final inStock = ProductHelper.isInStock(product);
    final isBestSeller = product['best_seller'] == true;
    final isOnSale = product['on_sale'] == true ||
        (priceInfo['discountRate']?.toString().isNotEmpty ?? false);
    final hasRating =
        (double.tryParse('${product['average_rating']}') ?? 0) > 0 ||
            (int.tryParse('${product['rating_count']}') ?? 0) > 0;
    const radius = BorderRadius.all(Radius.circular(14));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: inStock ? onTap : null,
      child: Opacity(
        opacity: inStock ? 1.0 : 0.5,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image
            AspectRatio(
              aspectRatio: 1 / 1.12,
              child: Container(
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.primary.withValues(alpha: 0.10),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color: colorScheme.outline.withValues(alpha: 0.6),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      (imageUrl.isNotEmpty &&
                              imageUrl != HelperFunctions.getNoImage())
                          ? CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.cover,
                              progressIndicatorBuilder: (_, __, ___) =>
                                  HelperFunctions().loadingIndicator(),
                              errorWidget: (_, __, ___) =>
                                  const AppImagePlaceholder(radius: 14),
                            )
                          : const AppImagePlaceholder(radius: 14),
                      // Bestseller / Sale badge, kept clear of the heart
                      if (inStock && (isBestSeller || isOnSale))
                        Positioned(
                          left: 8,
                          right: 48,
                          top: 8,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: isBestSeller
                                  ? _buildBadge(
                                      context,
                                      'BESTSELLER',
                                      AppAccents.gold,
                                      Colors.black87,
                                    )
                                  : _buildBadge(
                                      context,
                                      'SALE',
                                      colorScheme.error,
                                      colorScheme.onError,
                                    ),
                            ),
                          ),
                        ),
                      // Wishlist Button
                      Positioned(
                        right: 8,
                        top: 8,
                        child: _buildWishlistButton(context),
                      ),
                      if (inStock && imageOverlay != null)
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: imageOverlay!,
                        ),
                      // Out of Stock Badge
                      if (!inStock)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            color: Colors.black.withValues(alpha: 0.6),
                            child: Text(
                              'Out of Stock',
                              textAlign: TextAlign.center,
                              style: textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Product Name
            Text(
              productName,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              style: textTheme.titleLarge?.copyWith(
                fontSize: 15.5,
                height: 1.25,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (hasRating)
              ProductHelper.buildRatingWidget(product, textTheme, colorScheme),
            const SizedBox(height: 4),
            _buildPrice(context, priceInfo),
          ],
        ),
      ),
    );
  }
}
