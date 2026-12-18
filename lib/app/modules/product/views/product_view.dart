import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import '/components/app_image_placeholder.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_svg/svg.dart';
import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:foduu_ecommerce/app/modules/product/views/widgets/product_reviews_section.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/components/ImagePreviewMultipleView.dart';
import 'package:foduu_ecommerce/components/buttons/primary_action_button.dart';
import 'package:foduu_ecommerce/components/commonWidgets/secondary_app_header.dart';
import 'package:foduu_ecommerce/components/commonWidgets/simple_price_text.dart';
import 'package:foduu_ecommerce/components/commonWidgets/variable_price_text.dart';
import 'package:foduu_ecommerce/components/shimmer_effects.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/constants/product_helper.dart';
import 'package:foduu_ecommerce/constants/theme.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:foduu_ecommerce/components/parent_web_product_card.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

class ProductView extends GetView<ProductController> {
  @override
  final String? tag;

  ProductView({Key? key, this.tag}) : super(key: key);

  ColorScheme get colorScheme => Theme.of(Get.context!).colorScheme;
  TextTheme get textTheme => Theme.of(Get.context!).textTheme;

  @override
  ProductController get controller => Get.find<ProductController>(tag: tag);

  final GlobalKey _reviewsSectionKey = GlobalKey();

  void _scrollToReviewsSection() {
    final targetContext = _reviewsSectionKey.currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      alignment: 0.05,
    );
  }

  @override
  Widget build(BuildContext context) {
    var height = Get.height;
    // Removed redundant Get.create which was causing an infinite loop of API calls
    // ProductView is a GetView<ProductController>, so it already has access to 'controller'

    return SafeArea(
      child: Scaffold(
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: Obx(() {
            final isInWishlist =
                WishListService.to.isInWishlist(controller.productId);
            return SecondaryAppHeader(
              title: "Product Detail",
              extraActions: [
                IconButton(
                  icon: const Icon(Icons.share_outlined),
                  tooltip: 'Share',
                  onPressed: () => controller.shareContent(context),
                ),
              ],
              rightIcon: isInWishlist ? Icons.favorite : Icons.favorite_outline,
              onRightIconTap: () async {
                String? variantId;
                if (controller.requiresVariantSelection) {
                  final variant = controller.selectedVariantData;
                  variantId = (variant?['_id'] ?? variant?['id'])?.toString();
                }

                await WishListService.to.toggleWishlist(
                  productId: controller.productId,
                  variantSlug: controller.productDetials['variant_slug'] ?? '',
                  variantId: variantId,
                );
              },
            );
          }),
        ),
        body: Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              left: 0,
              bottom: 0,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // In your product details screen where you call ProductGallery
                    Obx(
                      () {
                        List gallery = [];

                        if (controller.requiresVariantSelection) {
                          var variants = controller.productDetials['variants'];
                          int selectedIdx =
                              controller.selectedVariantIndex.value;

                          if (variants != null &&
                              variants is List &&
                              selectedIdx < variants.length) {
                            var variant = variants[selectedIdx];

                            // 1. Add variant's featured image
                            if (variant['featured_image'] != null) {
                              gallery.add(variant['featured_image']);
                            }

                            // 2. Add variant's gallery/images
                            var variantGallery =
                                variant['gallery'] ?? variant['images'];
                            if (variantGallery != null &&
                                variantGallery is List) {
                              gallery.addAll(variantGallery);
                            }
                          }
                        }

                        // If gallery is still empty (simple product or variant has no images), use product-level gallery
                        if (gallery.isEmpty) {
                          if (controller.productDetials['featured_image'] !=
                              null) {
                            gallery.add(
                                controller.productDetials['featured_image']);
                          }
                          gallery.addAll(controller.productGallery);
                        }

                        return ProductGallery(
                          controller: controller,
                          productGallery: gallery,
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    Column(
                      children: [
                        Padding(
                          padding: pageSurroundingPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 6),
                              Obx(
                                () => controller.productDetials['name'] == null
                                    ? const ShimmerEffect(
                                        height: 22, width: 220)
                                    : Text(
                                        controller.productDetials['name']
                                            .toString(),
                                        style:
                                            txtTheme().displayMedium!.copyWith(
                                                  fontSize: (height * 0.022)
                                                      .clamp(17.0, 21.0)
                                                      .toDouble(),
                                                  fontWeight: FontWeight.w700,
                                                  height: 1.25,
                                                ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                              ),
                              const SizedBox(height: 5),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Obx(
                                  () {
                                    if (controller.productDetials.isEmpty) {
                                      return const ShimmerEffect(
                                          height: 20, width: 80);
                                    }

                                    if (controller.requiresVariantSelection) {
                                      final selectedVariant =
                                          controller.selectedVariantData;
                                      if (selectedVariant != null) {
                                        String discountRate = '';
                                        final priceStr =
                                            selectedVariant['price']
                                                    ?.toString() ??
                                                '0';
                                        final saleStr =
                                            selectedVariant['sale_price']
                                                    ?.toString() ??
                                                '0';
                                        final price =
                                            double.tryParse(priceStr) ?? 0;
                                        final discountedPrice =
                                            double.tryParse(saleStr) ?? 0;

                                        // Both price and sale_price are 0 → free product
                                        if (price == 0 &&
                                            discountedPrice == 0) {
                                          return Text(
                                            'Free',
                                            style: txtTheme()
                                                .displayMedium!
                                                .copyWith(
                                                  fontSize: (height * 0.024)
                                                      .clamp(18.0, 22.0)
                                                      .toDouble(),
                                                  fontWeight: FontWeight.w700,
                                                  color: context
                                                      .semanticColors.success,
                                                ),
                                          );
                                        }

                                        // sale_price "0" on a paid product = no discount
                                        final hasDiscount =
                                            discountedPrice > 0 &&
                                                price > discountedPrice;
                                        if (hasDiscount) {
                                          final discount =
                                              ((price - discountedPrice) /
                                                      price *
                                                      100)
                                                  .round();
                                          discountRate = '$discount% off';
                                        }

                                        return SimplePriceText(
                                          price: hasDiscount
                                              ? discountedPrice
                                              : price,
                                          originalPrice:
                                              hasDiscount ? price : null,
                                          discountLabel:
                                              hasDiscount ? discountRate : null,
                                          priceStyle: txtTheme()
                                              .displayMedium!
                                              .copyWith(
                                                fontSize: (height * 0.024)
                                                    .clamp(18.0, 22.0)
                                                    .toDouble(),
                                                fontWeight: FontWeight.w700,
                                                color: colorScheme.primary,
                                              ),
                                        );
                                      }
                                    }

                                    // Fallback
                                    final priceInfo =
                                        ProductHelper.calculatePriceInfo(
                                            Map<String, dynamic>.from(
                                                controller.productDetials));

                                    if (controller.requiresVariantSelection) {
                                      final low = double.tryParse(
                                              priceInfo['lowestPrice']
                                                      ?.toString() ??
                                                  '0') ??
                                          0;
                                      final high = double.tryParse(
                                              priceInfo['highestPrice']
                                                      ?.toString() ??
                                                  '0') ??
                                          0;
                                      return VariablePriceText(
                                        lowestPrice: low,
                                        highestPrice: high,
                                        style:
                                            txtTheme().displayMedium!.copyWith(
                                                  fontSize: (height * 0.024)
                                                      .clamp(18.0, 22.0)
                                                      .toDouble(),
                                                  fontWeight: FontWeight.w700,
                                                  color: colorScheme.primary,
                                                ),
                                      );
                                    } else {
                                      final prodPrice = double.tryParse(
                                              priceInfo['productPrice']
                                                      ?.toString() ??
                                                  '0') ??
                                          0;
                                      final origPrice = double.tryParse(
                                          priceInfo['discountPrice']
                                                  ?.toString() ??
                                              '');
                                      return SimplePriceText(
                                        price: prodPrice,
                                        originalPrice: origPrice,
                                        discountLabel:
                                            priceInfo['discountRate'],
                                        priceStyle:
                                            txtTheme().displayMedium!.copyWith(
                                                  fontSize: (height * 0.024)
                                                      .clamp(18.0, 22.0)
                                                      .toDouble(),
                                                  fontWeight: FontWeight.w700,
                                                  color: colorScheme.primary,
                                                ),
                                      );
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(height: 7),
                              _buildProductMetadata(context),
                              // HOT / TRENDING / FEATURED badges
                              Obx(() {
                                final badges = <String>[];
                                if (controller.productDetials['hot'] == true)
                                  badges.add('Hot');
                                if (controller.productDetials['trending'] ==
                                    true) badges.add('Trending');
                                if (controller.productDetials['featured'] ==
                                    true) badges.add('Featured');
                                if (badges.isEmpty) return SizedBox.shrink();
                                return Padding(
                                  padding: EdgeInsets.only(top: height * 0.008),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: badges.map((b) {
                                      final fg = b == 'Hot'
                                          ? colorScheme.error
                                          : b == 'Trending'
                                              ? colorScheme.primary
                                              : colorScheme.tertiary;
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: fg.withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(b,
                                            style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: fg)),
                                      );
                                    }).toList(),
                                  ),
                                );
                              }),

                              // STOCK STATUS badge
                              Obx(() {
                                final inStock =
                                    controller.selectedVariantInStock;
                                final statusColor = inStock
                                    ? context.semanticColors.success
                                    : colorScheme.error;
                                return Padding(
                                  padding: EdgeInsets.only(top: height * 0.008),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                              alpha: 0.10),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: statusColor.withValues(
                                                alpha: 0.35),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              inStock
                                                  ? Icons.check_circle_outline
                                                  : Icons.remove_circle_outline,
                                              size: 15,
                                              color: statusColor,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              inStock
                                                  ? 'In stock'
                                                  : 'Out of stock',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: statusColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),

                              _buildVariantSelectors(context),
                              _buildMoreLikeThisSection(context),
                              const SizedBox(height: 14),
                              Text(
                                'Description',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),

                              SizedBox(height: height * 0.004), // ≈ gap 10.46

                              // Remove the Expanded widget
                              SizedBox(
                                width: double.infinity,
                                child: Obx(() {
                                  String description = controller
                                          .productDetials['long_content'] ??
                                      controller.productDetials['content'] ??
                                      "";
                                  // Workaround for flutter_html parsing error with invalid font feature settings
                                  description = description.replaceAll(
                                      'font-feature-settings',
                                      'disabled-font-feature-settings');

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min, // Add this
                                    children: [
                                      Html(
                                        data: description,
                                        style: {
                                          "body": Style(
                                            fontSize: FontSize(14),
                                            fontWeight: FontWeight.w400,
                                            color: colorScheme.onSurfaceVariant,
                                            maxLines: controller
                                                    .isDescriptionExpanded.value
                                                ? 100
                                                : 2,
                                            textOverflow: TextOverflow.ellipsis,
                                          ),
                                          "span": Style(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                          "font": Style(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        },
                                      ),
                                      if (description.length > 150)
                                        TextButton(
                                          onPressed:
                                              controller.toggleDescription,
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                colorScheme.primary,
                                            minimumSize: const Size(0, 44),
                                            padding: EdgeInsets.zero,
                                            alignment: Alignment.centerLeft,
                                          ),
                                          child: Text(
                                            controller
                                                    .isDescriptionExpanded.value
                                                ? 'Read less'
                                                : 'Read more',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                    ],
                                  );
                                }),
                              ),
                              // TAGS section
                              Obx(() {
                                final tags =
                                    controller.productDetials['tags'] as List?;
                                if (tags == null || tags.isEmpty) {
                                  return SizedBox.shrink();
                                }
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 20),
                                    Text(
                                      'Tags',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            color: colorScheme.onSurface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: tags.map((tag) {
                                        final name = (tag is Map)
                                            ? tag['name']?.toString() ?? ''
                                            : tag.toString();
                                        if (name.isEmpty) {
                                          return SizedBox.shrink();
                                        }
                                        return Container(
                                          constraints: const BoxConstraints(
                                            minHeight: 36,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                colorScheme.surfaceContainerLow,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: colorScheme.outlineVariant,
                                            ),
                                          ),
                                          child: Text(
                                            name,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelMedium
                                                ?.copyWith(
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                );
                              }),

                              _buildProductSpecificationsSection(context),
                              _buildProductReviewsSection(context),
                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _addToCartFooter(context: context),
      ),
    );
  }

  Widget _addToCartFooter({required BuildContext context}) {
    final colorScheme = Theme.of(context).colorScheme;
    final semanticColors = Theme.of(context).extension<AppSemanticColors>() ??
        AppSemanticColors.fromColorScheme(colorScheme);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 360 ? 12.0 : 16.0;

    return Material(
      color: colorScheme.surface,
      elevation: 8,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.14),
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: 0.65),
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            10,
            horizontalPadding,
            8,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 138,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Obx(
                      () => _QuantityStepButton(
                        icon: Icons.remove_rounded,
                        label: 'Decrease quantity',
                        onPressed: controller.count.value > 1
                            ? controller.decrement
                            : null,
                      ),
                    ),
                    Obx(
                      () => SizedBox(
                        width: 30,
                        child: Text(
                          '${controller.count.value}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    Obx(
                      () => _QuantityStepButton(
                        icon: Icons.add_rounded,
                        label: 'Increase quantity',
                        onPressed: controller.canIncrementQuantity
                            ? controller.increment
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Obx(() {
                  final hasProduct = controller.productDetials.isNotEmpty;
                  final hasVariant = hasProduct &&
                      (!controller.requiresVariantSelection ||
                          controller.selectedVariantData != null);
                  final inStock = controller.selectedVariantInStock;
                  final wasAdded = controller.isSelectedVariantAddedToCart;
                  final label = !hasProduct
                      ? 'Loading product'
                      : !hasVariant
                          ? 'Unavailable'
                          : !inStock
                              ? 'Out of stock'
                              : wasAdded
                                  ? 'View cart'
                                  : 'Add to cart';

                  return SizedBox(
                    height: 48,
                    child: PrimaryActionButton(
                      text: label,
                      height: 48 / Get.height,
                      borderRadius: 16,
                      elevation: 0,
                      fontWeight: FontWeight.w700,
                      backgroundColor: wasAdded ? semanticColors.success : null,
                      textColor: wasAdded ? semanticColors.onSuccess : null,
                      isLoading: controller.isLoading.value,
                      onPressed: !hasProduct || !hasVariant || !inStock
                          ? null
                          : wasAdded
                              ? () => Get.toNamed(Routes.CART)
                              : () async {
                                  HelperFunctions().showOverlayLoader();
                                  try {
                                    final added = await controller.addToCart();
                                    HelperFunctions().hideOverlayLoader();
                                    if (added == true && Get.context != null) {
                                      _showAddedToCartBottomSheet(
                                        Get.context!,
                                        controller,
                                      );
                                    }
                                  } catch (e) {
                                    HelperFunctions().hideOverlayLoader();
                                    HelperFunctions().showSnackBarError(
                                      'Failed to add to cart. Please try again.',
                                    );
                                  }
                                },
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddedToCartBottomSheet(
      BuildContext context, ProductController controller) {
    final colorScheme = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag Handle
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: colorScheme.outline.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                // Header Row: "Added to Cart" on left, "Checkout" on right
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 20,
                          color: context.semanticColors.success,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "Added to Cart",
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: context.semanticColors.success,
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Get.back();
                        Get.toNamed(Routes.CART);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorScheme.primary,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            "Checkout",
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: colorScheme.onPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_forward_ios,
                              size: 12, color: colorScheme.onPrimary),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Added product summary tile
                Obx(() {
                  final productDetails = controller.productDetials;
                  if (productDetails.isEmpty) return const SizedBox.shrink();
                  final details = Map<String, dynamic>.from(productDetails);
                  final imgUrl = ProductHelper.getProductImage(
                    details,
                    variantIndex: controller.selectedVariantIndex.value,
                  );
                  final name = details['name']?.toString() ?? '';
                  final priceInfo = ProductHelper.calculatePriceInfo(
                    details,
                    variantIndex: controller.selectedVariantIndex.value,
                  );
                  final displayPrice = priceInfo['productPrice'] ?? '0';

                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: (imgUrl.isNotEmpty &&
                                  imgUrl != HelperFunctions.getNoImage())
                              ? CachedNetworkImage(
                                  imageUrl: imgUrl,
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  errorWidget: (context, url, error) =>
                                      const AppImagePlaceholder(
                                    width: 48,
                                    height: 48,
                                    radius: 8,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : const AppImagePlaceholder(
                                  width: 48,
                                  height: 48,
                                  radius: 8,
                                  fit: BoxFit.cover,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "₹$displayPrice",
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 16),

                // Footer Button: Continue Shopping
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () {
                      Get.back();
                    },
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: colorScheme.outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      "Continue Shopping",
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════
  Widget _buildVariantSelectors(BuildContext context) {
    return Obx(() {
      if (!controller.requiresVariantSelection) {
        return const SizedBox.shrink();
      }

      final colors = controller.colors.toList(growable: false);
      final sizes = controller.sizes.toList(growable: false);
      final showColor = colors.isNotEmpty;
      final showSize = sizes.isNotEmpty;
      if (!showColor && !showSize) return const SizedBox.shrink();

      final colorSelector = showColor
          ? _buildVariantOptionGroup(
              context: context,
              title: 'Color',
              options: colors,
              selectedIndex: controller.selectedColorIndex.value,
              onSelected: (index) {
                controller.selectedColorIndex.value = index;
                controller.updateSelectedVariant();
              },
            )
          : null;
      final sizeSelector = showSize
          ? _buildVariantOptionGroup(
              context: context,
              title: 'Size',
              options: sizes,
              selectedIndex: controller.selectedSizeIndex.value,
              onSelected: (index) {
                controller.selectedSizeIndex.value = index;
                controller.updateSelectedVariant();
              },
            )
          : null;

      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide =
                showColor && showSize && constraints.maxWidth >= 320;

            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: colorSelector!),
                  const SizedBox(width: 12),
                  Expanded(child: sizeSelector!),
                ],
              );
            }

            if (showColor && showSize) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  colorSelector!,
                  const SizedBox(height: 10),
                  sizeSelector!,
                ],
              );
            }

            return showColor ? colorSelector! : sizeSelector!;
          },
        ),
      );
    });
  }

  Widget _buildVariantOptionGroup({
    required BuildContext context,
    required String title,
    required List<String> options,
    required int selectedIndex,
    required ValueChanged<int> onSelected,
  }) {
    final safeSelectedIndex =
        selectedIndex.clamp(0, options.length - 1).toInt();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 44,
          child: options.length == 1
              ? _ProductOptionPill(
                  label: options.single,
                  isSelected: true,
                  onTap: () => onSelected(0),
                  expanded: true,
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: options.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) => _ProductOptionPill(
                    label: options[index],
                    isSelected: index == safeSelectedIndex,
                    onTap: () => onSelected(index),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildProductReviewsSection(BuildContext context) {
    return ProductReviewsSection(
      key: _reviewsSectionKey,
      controller: controller,
    );
  }

  Widget _buildProductMetadata(BuildContext context) {
    return Obx(() {
      final rawRating = controller.productDetials['average_rating'];
      var rating = num.tryParse(rawRating?.toString() ?? '');
      if (rating == null || rating <= 0) {
        final loadedRatings = controller.productReview
            .whereType<Map>()
            .map((review) =>
                num.tryParse((review['rating'] ?? '').toString())?.toDouble())
            .whereType<double>()
            .where((value) => value > 0 && value <= 5)
            .toList(growable: false);
        if (loadedRatings.isNotEmpty) {
          rating = loadedRatings.reduce((sum, value) => sum + value) /
              loadedRatings.length;
        }
      }
      final reviewCount =
          controller.productReviewCount.value > controller.productReview.length
              ? controller.productReviewCount.value
              : controller.productReview.length;
      final brand = controller.productDetials['brand'];
      final brandName =
          (brand is Map ? brand['name']?.toString() : brand?.toString())
              ?.trim();

      return Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _ProductMetadataPill(
            icon: Icons.star_rounded,
            iconColor: const Color(0xFFF9A11B),
            label: rating != null ? rating.toStringAsFixed(1) : 'No rating yet',
            onTap: _scrollToReviewsSection,
          ),
          if (brandName != null && brandName.isNotEmpty)
            _ProductMetadataPill(
              icon: Icons.storefront_outlined,
              label: brandName,
            ),
          _ProductMetadataPill(
            icon: Icons.chat_bubble_outline_rounded,
            label: reviewCount == 0
                ? 'Be the first to review'
                : '$reviewCount ${reviewCount == 1 ? 'review' : 'reviews'}',
            onTap: _scrollToReviewsSection,
          ),
        ],
      );
    });
  }

  Widget _buildProductSpecificationsSection(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Obx(() {
      final rawAttributes = controller.productDetials['attributes'];
      final specifications = <MapEntry<String, String>>[];
      if (rawAttributes is List) {
        for (final rawAttribute in rawAttributes) {
          if (rawAttribute is! Map) continue;
          final name = (rawAttribute['name'] ?? rawAttribute['label'] ?? '')
              .toString()
              .trim();
          if (name.isEmpty ||
              const {'color', 'colour', 'size'}.contains(name.toLowerCase())) {
            continue;
          }

          final rawValue = rawAttribute['value'] ??
              rawAttribute['values'] ??
              rawAttribute['options'];
          final value = rawValue is Iterable
              ? rawValue
                  .map((item) => item?.toString().trim() ?? '')
                  .where((item) => item.isNotEmpty)
                  .join(', ')
              : rawValue?.toString().trim() ?? '';
          if (value.isEmpty) continue;
          specifications.add(MapEntry(name, value));
        }
      }

      final variant = controller.selectedVariantData;
      final sku = (variant?['sku'] ?? controller.productDetials['sku'])
              ?.toString()
              .trim() ??
          '';
      final barcode =
          (variant?['barcode'] ?? controller.productDetials['barcode'])
                  ?.toString()
                  .trim() ??
              '';
      final existingNames =
          specifications.map((entry) => entry.key.toLowerCase()).toSet();
      if (sku.isNotEmpty && !existingNames.contains('sku')) {
        specifications.add(MapEntry('SKU', sku));
      }
      if (barcode.isNotEmpty && !existingNames.contains('barcode')) {
        specifications.add(MapEntry('Barcode', barcode));
      }

      if (specifications.isEmpty) return const SizedBox.shrink();

      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.7)),
      );

      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Card(
          margin: EdgeInsets.zero,
          color: colors.surfaceContainerLow,
          elevation: 0,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: shape,
            collapsedShape: shape,
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            title: Text(
              'Product specifications',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            subtitle: Text(
              '${specifications.length} product details',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
            children: [
              for (var index = 0; index < specifications.length; index++) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    color: colors.outlineVariant.withValues(alpha: 0.55),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          specifications[index].key,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Text(
                          specifications[index].value,
                          textAlign: TextAlign.end,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }

  // ═══════════════════════════════════════════════════════════
  // ── More Like This — Inline Section
  // ═══════════════════════════════════════════════════════════
  Widget _buildMoreLikeThisSection(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Obx(() {
      final products = controller.relatedProducts.isNotEmpty
          ? controller.relatedProducts
          : controller.similarProduct;

      // Show shimmer while loading
      if (controller.isRelatedLoading.value) {
        return _buildRecommendedShimmer(context);
      }

      if (products.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Divider(
              height: 1,
              thickness: 1,
              color: cs.outlineVariant.withValues(alpha: 0.3)),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.auto_awesome_outlined,
                    size: 20,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'More Like This',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurface,
                                ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Similar products you may like.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 292,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              scrollDirection: Axis.horizontal,
              itemCount: products.length > 10 ? 10 : products.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final product = products[index];
                if (product is! Map) return const SizedBox.shrink();
                return SizedBox(
                  width: 184,
                  child: ParentWebProductCard(
                    product: Map<String, dynamic>.from(product),
                    onTap: () => _openRecommendedProduct(product),
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }

  Widget _buildRecommendedShimmer(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Divider(
            height: 1,
            thickness: 1,
            color: cs.outlineVariant.withValues(alpha: 0.3)),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Shimmer.fromColors(
            baseColor: cs.surfaceContainerHighest,
            highlightColor: cs.surface,
            child: Container(
              height: 18,
              width: 140,
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 264,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 3,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, __) => Shimmer.fromColors(
              baseColor: cs.surfaceContainerHighest,
              highlightColor: cs.surface,
              child: Container(
                width: 184,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openRecommendedProduct(Map product) async {
    final productId = ProductHelper.getProductId(
      Map<String, dynamic>.from(product),
    );
    if (productId.trim().isEmpty || productId == 'null') return;

    await Get.toNamed(
      '${Routes.PRODUCTDETAILS}/${Uri.encodeComponent(productId)}',
      arguments: {'productId': productId},
      preventDuplicates: false,
    );
  }
}

class _ProductMetadataPill extends StatelessWidget {
  const _ProductMetadataPill({
    required this.icon,
    required this.label,
    this.iconColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color? iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      button: onTap != null,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: colors.surfaceContainerLow,
          shape: StadiumBorder(
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.65),
            ),
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: 44,
                maxWidth: MediaQuery.sizeOf(context).width - 56,
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: iconColor ?? colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: colors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductOptionPill extends StatelessWidget {
  const _ProductOptionPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.expanded = false,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
      side: BorderSide(
        color: isSelected ? colors.primary : colors.outlineVariant,
      ),
    );

    final pill = Semantics(
      button: true,
      selected: isSelected,
      label: '$label option',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: isSelected ? colors.primary : colors.surface,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: expanded ? 0 : 64,
                minHeight: 44,
                maxWidth: expanded ? double.infinity : 180,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color:
                              isSelected ? colors.onPrimary : colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return expanded ? SizedBox(width: double.infinity, child: pill) : pill;
  }
}

class _QuantityStepButton extends StatelessWidget {
  const _QuantityStepButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: 48,
      child: Material(
        color: colors.surface,
        shape: CircleBorder(
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: IconButton(
          onPressed: onPressed,
          tooltip: label,
          icon: Icon(icon, size: 20),
          color: colors.onSurface,
          disabledColor: colors.onSurface.withValues(alpha: 0.35),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
      ),
    );
  }
}

Future<void> reviewModal(ProductController controller) async {
  final context = Get.context;
  if (context == null) return;
  await showProductReviewSheet(context, controller);
}

class OrderButton extends StatefulWidget {
  const OrderButton({
    Key? key,
    required this.wishListTap,
    required this.addToCartTap,
    required this.controller,
    required this.btntext,
  }) : super(key: key);

  final VoidCallback wishListTap;
  final String btntext;
  final Function() addToCartTap;
  final ProductController controller;

  @override
  State<OrderButton> createState() => _OrderButtonState();
}

class _OrderButtonState extends State<OrderButton>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  @override
  void initState() {
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.5).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
                color: Theme.of(Get.context!)
                    .colorScheme
                    .outline
                    .withValues(alpha: 0.3),
                spreadRadius: 0,
                blurRadius: 2),
          ],
        ),
        width: Get.width,
        height: 50,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () {
                  widget.wishListTap();
                  _controller
                      .forward(
                        from: 0.0,
                      )
                      .then((value) => _controller.reverse());
                },
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Transform.scale(
                          scale: _scaleAnimation.value,
                          child: Obx(
                            () {
                              final wishlistService =
                                  Get.find<WishListService>();
                              final isInWishlist = wishlistService
                                  .isInWishlist(widget.controller.productId);
                              return isInWishlist
                                  ? SvgPicture.asset(
                                      'assets/icon/like.svg',
                                      width: 18,
                                    )
                                  : SvgPicture.asset(
                                      'assets/icon/unlike.svg',
                                      width: 18,
                                      colorFilter: ColorFilter.mode(
                                        Theme.of(Get.context!)
                                            .colorScheme
                                            .onSurface,
                                        BlendMode.srcIn,
                                      ),
                                    );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text("WISHLIST",
                            style: Theme.of(Get.context!)
                                .textTheme
                                .headlineSmall!
                                .copyWith(
                                  fontSize: 16,
                                  color: Theme.of(Get.context!)
                                      .colorScheme
                                      .onSurface,
                                ))
                      ],
                    );
                  },
                ),
              ),
            ),
            const VerticalDivider(
              width: 20,
              thickness: 1.5,
              indent: 10,
              endIndent: 10,
            ),
            Expanded(
              child: GestureDetector(
                onTap: widget.addToCartTap,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SvgPicture.asset(
                      'assets/icon/addtobag.svg',
                      width: 18,
                      colorFilter: ColorFilter.mode(
                        Theme.of(Get.context!).colorScheme.primary,
                        BlendMode.srcIn,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(widget.btntext,
                        style: Theme.of(Get.context!)
                            .textTheme
                            .headlineSmall!
                            .copyWith(
                              fontSize: 16,
                              color:
                                  Theme.of(Get.context!).colorScheme.onSurface,
                            )),
                  ],
                ),
              ),
            ),
          ],
        ));
  }
}

class ProductGallery extends StatefulWidget {
  final ProductController controller;
  final List productGallery;

  ColorScheme get colorScheme => Theme.of(Get.context!).colorScheme;

  const ProductGallery({
    super.key,
    required this.controller,
    required this.productGallery,
  });

  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  late final PageController _galleryPageController;

  ProductController get controller => widget.controller;
  List get productGallery => widget.productGallery;
  ColorScheme get colorScheme => Theme.of(context).colorScheme;

  @override
  void initState() {
    super.initState();
    _galleryPageController = PageController(
      initialPage: widget.controller.selectedImageIndex.value,
    );
  }

  @override
  void didUpdateWidget(covariant ProductGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.productGallery, widget.productGallery)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_galleryPageController.hasClients) return;
        _galleryPageController.jumpToPage(0);
        widget.controller.selectedImageIndex.value = 0;
        widget.controller.selectedPageIndex.value = 0;
      });
    }
  }

  @override
  void dispose() {
    _galleryPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final width = MediaQuery.of(context).size.width;
    final galleryHeight = (screenHeight * 0.40).clamp(220.0, 340.0).toDouble();

    return Obx(() {
      // Touch an observable to satisfy GetX requirement that at least one observable is used,
      // even if productGallery is initially empty.
      controller.selectedImageIndex.value;
      controller.selectedVariantIndex.value;

      print("Gallery rebuilding with ${productGallery.length} images");

      if (productGallery.isEmpty) {
        return _buildMissingImage(galleryHeight, width);
      }
      return _buildGalleryWithThumbnails(
        context,
        galleryHeight,
        screenHeight,
        width,
      );
    });
  }

  Widget _buildMissingImage(double galleryHeight, double width) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: SizedBox(
        width: width * 0.92,
        height: galleryHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(galleryHeight * 0.06),
          child: const AppImagePlaceholder(
            width: double.infinity,
            height: double.infinity,
            radius: 0,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  Widget _buildGalleryWithThumbnails(
    BuildContext context,
    double galleryHeight,
    double screenHeight,
    double width,
  ) {
    // Extract image paths safely with null checks
    List<String> imagePaths = [];

    try {
      imagePaths = productGallery.map<String>((item) {
        String imagePath = '';

        // Handle different image structures
        if (item is String) {
          // If it's directly a string URL
          imagePath = item;
        } else if (item is Map) {
          // If it's a map with filepath or filename
          imagePath = item['filepath'] ??
              item['filename'] ??
              item['image'] ??
              item['url'] ??
              '';
        }

        // Add base URL if needed and not already a full URL
        if (imagePath.isNotEmpty && !imagePath.startsWith('http')) {
          return assetURL + imagePath;
        }

        return imagePath;
      }).toList();
    } catch (e) {
      print("Error parsing gallery images: $e");
      return _buildMissingImage(galleryHeight, width);
    }

    // A backend gallery can contain placeholder records without a usable path.
    // Treat those the same as an absent image so the gallery keeps its shimmer.
    imagePaths = imagePaths
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty && path != assetURL)
        .toList();

    if (imagePaths.isEmpty) {
      return _buildMissingImage(galleryHeight, width);
    }

    // Ensure selectedImageIndex is valid
    if (controller.selectedImageIndex.value >= imagePaths.length) {
      controller.selectedImageIndex.value = 0;
      controller.selectedPageIndex.value = 0;
    }

    final borderRadius = BorderRadius.circular(galleryHeight * 0.06);
    final thumbnailSize = (screenHeight * 0.075).clamp(48.0, 60.0).toDouble();
    final galleryWidth = width * 0.92;
    final thumbnailRailWidth =
        (galleryWidth - 24 - 100).clamp(128.0, galleryWidth - 24).toDouble();
    final discountLabel = _galleryDiscountLabel();

    return Container(
      width: galleryWidth,
      height: galleryHeight,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        color: Colors.grey.shade200, // Fallback color
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: borderRadius,
            child: PageView.builder(
              controller: _galleryPageController,
              itemCount: imagePaths.length,
              onPageChanged: (index) {
                controller.selectedImageIndex.value = index;
                controller.selectedPageIndex.value = index;
              },
              itemBuilder: (context, index) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Get.to(
                    () => ImageSlider(),
                    arguments: {"images": productGallery},
                  );
                },
                child: CachedNetworkImage(
                  imageUrl: imagePaths[index],
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: double.infinity,
                  placeholder: (_, __) => const AppImagePlaceholder(
                    width: double.infinity,
                    height: double.infinity,
                    radius: 0,
                    fit: BoxFit.contain,
                  ),
                  errorWidget: (_, __, ___) => const AppImagePlaceholder(
                    width: double.infinity,
                    height: double.infinity,
                    radius: 0,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          if (imagePaths.length > 1)
            Positioned(
              left: 12,
              bottom: 12,
              child: Container(
                width: thumbnailRailWidth,
                height: thumbnailSize,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.30),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: imagePaths.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 7),
                  itemBuilder: (context, index) {
                    final isActive =
                        controller.selectedImageIndex.value == index;

                    return Semantics(
                      button: true,
                      selected: isActive,
                      label: 'Show product image ${index + 1}',
                      child: GestureDetector(
                        onTap: () {
                          controller.selectedImageIndex.value = index;
                          controller.selectedPageIndex.value = index;
                          if (_galleryPageController.hasClients) {
                            _galleryPageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          }
                        },
                        child: Container(
                          width: thumbnailSize - 6,
                          height: thumbnailSize - 6,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isActive
                                  ? colorScheme.primary
                                  : Colors.white.withValues(alpha: 0.75),
                              width: isActive ? 2 : 1,
                            ),
                            image: DecorationImage(
                              image: CachedNetworkImageProvider(
                                imagePaths[index],
                              ),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (discountLabel != null) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.16),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      discountLabel,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colorScheme.onPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (imagePaths.length > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${controller.selectedImageIndex.value + 1}/${imagePaths.length}',
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.black.withValues(alpha: 0.68),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'View product images',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        padding: EdgeInsets.zero,
                        color: Colors.white,
                        icon: const Icon(Icons.zoom_in_rounded, size: 21),
                        onPressed: () => Get.to(
                          () => ImageSlider(),
                          arguments: {"images": productGallery},
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _galleryDiscountLabel() {
    if (controller.productDetials.isEmpty) return null;
    if (controller.requiresVariantSelection &&
        controller.selectedVariantData == null) {
      return null;
    }

    final product = Map<String, dynamic>.from(controller.productDetials);
    final priceInfo = controller.requiresVariantSelection
        ? ProductHelper.calculatePriceInfo(
            {...product, 'type': 'variable'},
            variantIndex: controller.selectedVariantIndex.value,
          )
        : ProductHelper.calculatePriceInfo(product);
    final discountRate = priceInfo['discountRate']?.toString().trim() ?? '';
    final discount =
        RegExp(r'\d+(?:\.\d+)?').firstMatch(discountRate)?.group(0);
    return discount == null ? null : 'SAVE $discount%';
  }
}

class dileveryOption extends StatelessWidget {
  dileveryOption({Key? key, required this.icon, required this.services})
      : super(key: key);
  String icon;
  String services;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SvgPicture.asset(
          icon,
          colorFilter: ColorFilter.mode(
            Theme.of(context).colorScheme.primary,
            BlendMode.srcIn,
          ),
        ),
        const SizedBox(width: 10),
        Text(services,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(Get.context!).colorScheme.onSurface,
            ))
      ],
    );
  }
}
