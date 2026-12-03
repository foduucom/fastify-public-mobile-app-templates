import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import '/components/app_image_placeholder.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_svg/svg.dart';
import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/modules/wishlist/controllers/wishlist_controller.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/components/ImagePreviewMultipleView.dart';
import 'package:foduu_ecommerce/components/buttons/primary_action_button.dart';
import 'package:foduu_ecommerce/components/commonWidgets/secondary_app_header.dart';
import 'package:foduu_ecommerce/components/cart_auth_bottom_sheet.dart';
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

  WishlistController wishListController = Get.find<WishlistController>();

  @override
  Widget build(BuildContext context) {
    var width = Get.width;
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
                if (controller.productDetials['type'] == 'variable') {
                  final variants = controller.productDetials['variants'];
                  if (variants != null &&
                      variants is List &&
                      controller.selectedVariantIndex.value < variants.length) {
                    variantId =
                        variants[controller.selectedVariantIndex.value]['_id'];
                  }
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

                        if (controller.productDetials['type'] == 'variable') {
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
                    const SizedBox(height: 8.0),
                    Obx(() {
                      int galleryLength = 0;
                      if (controller.productDetials['type'] == 'variable') {
                        var variants = controller.productDetials['variants'];
                        int selectedIdx = controller.selectedVariantIndex.value;

                        if (variants != null &&
                            variants is List &&
                            selectedIdx < variants.length) {
                          var variant = variants[selectedIdx];
                          var variantGallery =
                              variant['gallery'] ?? variant['images'];
                          if (variantGallery != null &&
                              variantGallery is List) {
                            galleryLength = variantGallery.length +
                                (variant['featured_image'] != null ? 1 : 0);
                          }
                        }
                      }

                      if (galleryLength == 0) {
                        galleryLength = controller.productGallery.length +
                            (controller.productDetials['featured_image'] != null
                                ? 1
                                : 0);
                      }

                      return galleryLength <= 1
                          ? Container()
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: List.generate(
                                galleryLength,
                                (index) => Obx(() {
                                  return Container(
                                    width: controller.selectedPageIndex.value ==
                                            index
                                        ? 30
                                        : 9,
                                    height: 9,
                                    margin: const EdgeInsets.all(4),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 220),
                                      curve: Curves.easeInOut,
                                      decoration: BoxDecoration(
                                        color: controller
                                                    .selectedPageIndex.value ==
                                                index
                                            ? colorScheme.primary
                                            : colorScheme.outline
                                                .withOpacity(0.5),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                    ),
                                  );
                                }),
                              ));
                    }),
                    Column(
                      children: [
                        Padding(
                          padding: pageSurroundingPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 10),
                              // In your ProductView build method, after the gallery and before color selector:
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Product Name (Left side)
                                  Expanded(
                                    child: Obx(
                                      () => controller.productDetials['name'] ==
                                              null
                                          ? const ShimmerEffect(
                                              height: 20, width: 150)
                                          : Text(
                                              controller.productDetials['name']
                                                  .toString(),
                                              style: txtTheme()
                                                  .displayMedium!
                                                  .copyWith(
                                                    fontSize: height * 0.020,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                    ),
                                  ),

                                  SizedBox(width: 10),

                                  // Price (Right side)
                                  Flexible(
                                    child: Obx(
                                      () {
                                        if (controller.productDetials.isEmpty) {
                                          return const ShimmerEffect(
                                              height: 20, width: 80);
                                        }

                                        final productType =
                                            controller.productDetials['type'] ??
                                                'simple';

                                        if (productType == 'variable') {
                                          final variants = controller
                                                  .productDetials['variants']
                                              as List?;
                                          if (variants != null &&
                                              variants.isNotEmpty) {
                                            final selectedVariant = variants[
                                                controller.selectedVariantIndex
                                                    .value];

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
                                                      fontSize: height * 0.020,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Colors.green,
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
                                              discountLabel: hasDiscount
                                                  ? discountRate
                                                  : null,
                                              priceStyle: txtTheme()
                                                  .displayMedium!
                                                  .copyWith(
                                                    fontSize: height * 0.020,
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

                                        if (productType == 'variable') {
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
                                            style: txtTheme()
                                                .displayMedium!
                                                .copyWith(
                                                  fontSize: height * 0.020,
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
                                            priceStyle: txtTheme()
                                                .displayMedium!
                                                .copyWith(
                                                  fontSize: height * 0.020,
                                                  fontWeight: FontWeight.w700,
                                                  color: colorScheme.primary,
                                                ),
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: height * 0.001),
                              Padding(
                                padding: EdgeInsets.zero,
                                //width: width * 0.80,
                                child: Row(
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.star,
                                          size: height * 0.018, // ≈ 16
                                          color: Colors.amber,
                                        ),
                                        Obx(() {
                                          final rating = controller
                                              .productDetials['average_rating'];
                                          final ratingStr = rating != null
                                              ? rating.toString()
                                              : '—';
                                          return Text(ratingStr,
                                              style: txtTheme()
                                                  .titleSmall!
                                                  .copyWith(
                                                    fontSize: height * 0.018,
                                                    height: 1.4,
                                                    fontFamily:
                                                        'Plus Jakarta Sans',
                                                  ));
                                        }),
                                      ],
                                    ),
                                    SizedBox(width: width * 0.012),
                                    Text(
                                      "•",
                                      style: TextStyle(
                                        fontSize: height * 0.02,
                                        color: colorScheme.outline,
                                      ),
                                    ),
                                    SizedBox(width: width * 0.012),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.storefront,
                                          size: height * 0.02, // ≈ 16
                                          color: colorScheme.onSurface,
                                        ),
                                        SizedBox(width: width * 0.015),
                                        Obx(() {
                                          final brand = controller
                                              .productDetials['brand'];
                                          final brandName = (brand is Map)
                                              ? (brand['name']?.toString() ??
                                                  '')
                                              : (brand?.toString() ?? '');
                                          return Text(
                                            brandName.isEmpty
                                                ? 'Unknown Brand'
                                                : brandName,
                                            style: txtTheme()
                                                .titleSmall!
                                                .copyWith(
                                                  fontFamily:
                                                      'Plus Jakarta Sans',
                                                  color: colorScheme.onSurface,
                                                  fontSize: height * 0.018,
                                                  height: 1.4,
                                                ),
                                          );
                                        }),
                                      ],
                                    ),
                                    SizedBox(width: width * 0.012),
                                    Text(
                                      "•",
                                      style: TextStyle(
                                        fontSize: height * 0.02,
                                        color: colorScheme.outline,
                                      ),
                                    ),
                                    SizedBox(width: width * 0.012),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.chat_bubble_outline,
                                          size: height * 0.02, // ≈ 16
                                          color: colorScheme.onSurface,
                                        ),
                                        SizedBox(width: width * 0.015),
                                        Obx(
                                          () {
                                            return Text(
                                              '${controller.productReview.length} Reviews',
                                              style: txtTheme()
                                                  .titleSmall!
                                                  .copyWith(
                                                    fontFamily:
                                                        'Plus Jakarta Sans',
                                                    fontSize: height * 0.018,
                                                    height: 1.4,
                                                  ),
                                            );
                                          },
                                        ),
                                      ],
                                    )
                                  ],
                                ),
                              ),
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
                                    children: badges.map((b) {
                                      final bg = b == 'Hot'
                                          ? Colors.orange.withOpacity(0.18)
                                          : b == 'Trending'
                                              ? Colors.blue.withOpacity(0.18)
                                              : Colors.purple.withOpacity(0.18);
                                      final fg = b == 'Hot'
                                          ? Colors.orange
                                          : b == 'Trending'
                                              ? Colors.blue
                                              : Colors.purple;
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: bg,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(b,
                                            style: TextStyle(
                                                fontSize: 11,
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
                                return Padding(
                                  padding: EdgeInsets.only(top: height * 0.008),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: inStock
                                              ? Colors.green.withOpacity(0.15)
                                              : Colors.red.withOpacity(0.15),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          border: Border.all(
                                              color: inStock
                                                  ? Colors.green
                                                      .withOpacity(0.5)
                                                  : Colors.red
                                                      .withOpacity(0.5)),
                                        ),
                                        child: Text(
                                          inStock ? 'In Stock' : 'Out of Stock',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: inStock
                                                ? Colors.green
                                                : Colors.redAccent,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),

                              // SKU + BARCODE row
                              Obx(() {
                                final variants = controller
                                    .productDetials['variants'] as List?;
                                final v =
                                    (variants != null && variants.isNotEmpty)
                                        ? variants[controller
                                            .selectedVariantIndex.value] as Map?
                                        : null;
                                final sku = v?['sku']?.toString() ?? '';
                                final barcode = v?['barcode']?.toString() ?? '';
                                if (sku.isEmpty && barcode.isEmpty)
                                  return SizedBox.shrink();
                                return Padding(
                                  padding: EdgeInsets.only(top: height * 0.006),
                                  child: Row(
                                    children: [
                                      if (sku.isNotEmpty)
                                        Text('SKU: $sku',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: colorScheme
                                                    .onSurfaceVariant)),
                                      if (sku.isNotEmpty && barcode.isNotEmpty)
                                        const SizedBox(width: 16),
                                      if (barcode.isNotEmpty)
                                        Text('Barcode: $barcode',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: colorScheme
                                                    .onSurfaceVariant)),
                                    ],
                                  ),
                                );
                              }),

                              // COLOR SELECTOR - Make it reactive
                              Obx(
                                () => (controller.colors.isEmpty ||
                                        controller.productDetials['type'] !=
                                            'variable')
                                    ? SizedBox
                                        .shrink() // Hide if no colors or not variable
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(height: height * 0.01),
                                          Text(
                                            'Color',
                                            style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: height * 0.018,
                                              fontWeight: FontWeight.w600,
                                              color: colorScheme.onSurface,
                                            ),
                                          ),
                                          SizedBox(height: height * 0.01),
                                          Container(
                                            width: width * 0.90,
                                            height: height * 0.045,
                                            child: Row(
                                              children: List.generate(
                                                  controller.colors.length,
                                                  (index) {
                                                final bool isActive = index ==
                                                    controller
                                                        .selectedColorIndex
                                                        .value;
                                                return Padding(
                                                  padding: EdgeInsets.only(
                                                    right: index !=
                                                            controller.colors
                                                                    .length -
                                                                1
                                                        ? width * 0.02
                                                        : 0,
                                                  ),
                                                  child: GestureDetector(
                                                    onTap: () {
                                                      controller
                                                          .selectedColorIndex
                                                          .value = index;
                                                      controller
                                                          .updateSelectedVariant();
                                                    },
                                                    child: Container(
                                                      width: width * 0.162,
                                                      height: height * 0.045,
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                        horizontal:
                                                            width * 0.032,
                                                        vertical:
                                                            height * 0.0075,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isActive
                                                            ? colorScheme
                                                                .primary
                                                            : colorScheme
                                                                .surface,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(
                                                                    height * 2),
                                                        border: Border.all(
                                                          color: isActive
                                                              ? colorScheme
                                                                  .primary
                                                              : colorScheme
                                                                  .outline,
                                                          width: 1,
                                                        ),
                                                      ),
                                                      child: Center(
                                                        child: Text(
                                                          controller
                                                              .colors[index],
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Plus Jakarta Sans',
                                                            fontSize:
                                                                height * 0.015,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: isActive
                                                                ? colorScheme
                                                                    .onPrimary
                                                                : colorScheme
                                                                    .onSurface,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),

                              // SIZE SELECTOR - Make it reactive
                              Obx(
                                () => (controller.sizes.isEmpty ||
                                        controller.productDetials['type'] !=
                                            'variable')
                                    ? SizedBox
                                        .shrink() // Hide if no sizes or not variable
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          SizedBox(height: height * 0.01),
                                          Text(
                                            'Size',
                                            style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontSize: height * 0.018,
                                              fontWeight: FontWeight.w600,
                                              color: colorScheme.onSurface,
                                            ),
                                          ),
                                          SizedBox(height: height * 0.01),
                                          Container(
                                            width: width * 0.90,
                                            height: height * 0.045,
                                            child: Row(
                                              children: List.generate(
                                                  controller.sizes.length,
                                                  (index) {
                                                final bool isActive = index ==
                                                    controller.selectedSizeIndex
                                                        .value;
                                                return Padding(
                                                  padding: EdgeInsets.only(
                                                    right: index !=
                                                            controller.sizes
                                                                    .length -
                                                                1
                                                        ? width * 0.02
                                                        : 0,
                                                  ),
                                                  child: GestureDetector(
                                                    onTap: () {
                                                      controller
                                                          .selectedSizeIndex
                                                          .value = index;
                                                      controller
                                                          .updateSelectedVariant();
                                                    },
                                                    child: Container(
                                                      width: width * 0.162,
                                                      height: height * 0.045,
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                        horizontal:
                                                            width * 0.032,
                                                        vertical:
                                                            height * 0.0075,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isActive
                                                            ? colorScheme
                                                                .primary
                                                            : colorScheme
                                                                .surface,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(
                                                                    height * 2),
                                                        border: Border.all(
                                                          color: isActive
                                                              ? colorScheme
                                                                  .primary
                                                              : colorScheme
                                                                  .outline,
                                                          width: 1,
                                                        ),
                                                      ),
                                                      child: Center(
                                                        child: Text(
                                                          controller
                                                              .sizes[index],
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Plus Jakarta Sans',
                                                            fontSize:
                                                                height * 0.015,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: isActive
                                                                ? colorScheme
                                                                    .onPrimary
                                                                : colorScheme
                                                                    .onSurface,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),

                              SizedBox(height: height * 0.01),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  SizedBox(
                                    width: width * 0.535, // ≈ 200.15
                                    child: Text(
                                      "Description",
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 14, // ≈ 16
                                        fontWeight: FontWeight.w700, // Bold
                                        height: 1.75, // ≈ 28
                                      ),
                                    ),
                                  ),
                                  ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        side: BorderSide(
                                            color: colorScheme.outlineVariant),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8)),
                                        elevation: 0,
                                        backgroundColor: Colors.transparent,
                                      ),
                                      onPressed: () {
                                        if (!AuthDetails.isUserLogin()) {
                                          showCartAuthBottomSheet(
                                            title: 'Sign in to write a review',
                                            message:
                                                'Sign in to share your experience with this product.',
                                            icon: Icons.rate_review_outlined,
                                          );
                                        } else {
                                          reviewModal(controller);
                                        }
                                      },
                                      child: Text('Add Review',
                                          style: textTheme.titleMedium!
                                              .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      colorScheme.onSurface))),
                                ],
                              ),

                              SizedBox(height: height * 0.004), // ≈ gap 10.46

                              // Remove the Expanded widget
                              Container(
                                width: width * 0.92,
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
                                            fontSize: FontSize(12),
                                            fontWeight: FontWeight.w700,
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
                                        GestureDetector(
                                          onTap: () =>
                                              controller.toggleDescription(),
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                                top: height * 0.01),
                                            child: Text(
                                              controller.isDescriptionExpanded
                                                      .value
                                                  ? 'Read less'
                                                  : 'Read more',
                                              style: TextStyle(
                                                fontSize: height * 0.016,
                                                fontWeight: FontWeight.w700,
                                                color: colorScheme.primary,
                                              ),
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
                                    SizedBox(height: height * 0.015),
                                    Text(
                                      'Tags',
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(height: height * 0.008),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: tags.map((tag) {
                                        final name = (tag is Map)
                                            ? tag['name']?.toString() ?? ''
                                            : tag.toString();
                                        if (name.isEmpty) {
                                          return SizedBox.shrink();
                                        }
                                        return Chip(
                                          label: Text(
                                            name,
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: colorScheme
                                                    .onSurfaceVariant),
                                          ),
                                          backgroundColor:
                                              colorScheme.surfaceVariant,
                                          side: BorderSide(
                                              color:
                                                  colorScheme.outlineVariant),
                                          padding: EdgeInsets.zero,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                );
                              }),

                              _buildProductReviewsSection(context),

                              // ── More Like This (Recommended Products) ──
                              //_buildMoreLikeThisSection(context),

                              const SizedBox(height: 50),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ── Floating "More Like This" pill ──
            Positioned(
              bottom: 12,
              right: 16,
              child: Obx(() {
                final products = controller.relatedProducts.isNotEmpty
                    ? controller.relatedProducts
                    : controller.similarProduct;
                if (products.isEmpty) return const SizedBox.shrink();
                return _buildMoreLikeThisPill(context);
              }),
            ),
          ],
        ),
        bottomNavigationBar: _addToCartFooter(width: width, height: height),
      ),
    );
  }

  Widget _addToCartFooter({
    required final width,
    required final height,
  }) {
    return Container(
      width: width, // ≈ 393
      height: height * 0.10, // ≈ 80
      padding: EdgeInsets.symmetric(
        horizontal: width * 0.06, // ≈ 24
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: width * 0.30, // ≈ 118
            height: height * 0.06, // ≈ 48
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: height * 0.05, // ≈ 40
                  height: height * 0.05, // ≈ 40
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(Get.context!).colorScheme.outline,
                      width: 1,
                    ),
                  ),
                  child: IconButton(
                    icon: Icon(
                      Icons.remove,
                      size: height * 0.025, // ≈ 20
                    ),
                    onPressed: () {
                      controller.decrement();
                    },
                  ),
                ),
                SizedBox(
                  width: width * 0.075, // ≈ 30
                  height: height * 0.06, // ≈ 48
                  child: Center(
                    child: Obx(() {
                      return Text(
                        controller.count.toString(),
                        style: txtTheme().displayMedium!.copyWith(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: height * 0.02, // ≈ 16
                              height: 1.75,
                            ),
                      );
                    }),
                  ),
                ),
                Container(
                  width: height * 0.05, // ≈ 40
                  height: height * 0.05, // ≈ 40
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(Get.context!).colorScheme.outline,
                      width: 1,
                    ),
                  ),
                  child: Obx(
                    () => IconButton(
                      onPressed: controller.canIncrementQuantity
                          ? controller.increment
                          : null,
                      icon: Icon(
                        Icons.add,
                        size: height * 0.025, // ≈ 20
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: height * 0.06, // ≈ 48
            width: width * 0.45,
            child: Obx(() {
              final hasVariant = controller.selectedVariantData != null;
              final inStock = controller.selectedVariantInStock;
              final wasAdded = controller.isSelectedVariantAddedToCart;
              return PrimaryActionButton(
                text: !hasVariant
                    ? 'Unavailable'
                    : !inStock
                        ? 'Out of Stock'
                        : wasAdded
                            ? 'View Cart'
                            : 'Add Cart',
                backgroundColor: wasAdded ? Colors.green.shade700 : null,
                isLoading: controller.isLoading.value,
                onPressed: !hasVariant || !inStock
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
                                    Get.context!, controller);
                              }
                            } catch (e) {
                              HelperFunctions().hideOverlayLoader();
                              HelperFunctions().showSnackBarError(
                                  'Failed to add to cart. Please try again.');
                            }
                          },
              );
            }),
          ),
        ],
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
                          color: Colors.green.shade600,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "Added to Cart",
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade600,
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
  Widget _buildProductReviewsSection(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Obx(() {
      final reviews = controller.productReview;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Customer reviews (${reviews.length})',
                    style: text.titleMedium?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (reviews.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      if (!AuthDetails.isUserLogin()) {
                        showCartAuthBottomSheet(
                          title: 'Sign in to write a review',
                          message:
                              'Sign in to share your experience with this product.',
                          icon: Icons.rate_review_outlined,
                        );
                      } else {
                        reviewModal(controller);
                      }
                    },
                    child: const Text('Write a review'),
                  ),
              ],
            ),
            if (reviews.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No customer reviews yet.',
                  style: text.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              )
            else
              ...reviews.take(5).map((raw) {
                final review = raw is Map ? raw : <dynamic, dynamic>{};
                final reviewer =
                    review['user'] ?? review['customer'] ?? review['user_id'];
                final reviewerName = reviewer is Map
                    ? (reviewer['name'] ??
                            reviewer['full_name'] ??
                            reviewer['username'])
                        ?.toString()
                    : null;
                final rating = num.tryParse(
                      (review['rating'] ?? 0).toString(),
                    )?.round().clamp(0, 5) ??
                    0;
                final content = (review['summary'] ??
                        review['comment'] ??
                        review['review'] ??
                        '')
                    .toString()
                    .trim();
                final date = (review['created_at'] ?? review['createdAt'] ?? '')
                    .toString();
                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ...List.generate(
                            5,
                            (index) => Icon(
                              index < rating ? Icons.star : Icons.star_border,
                              size: 16,
                              color: Colors.amber.shade800,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              reviewerName?.isNotEmpty == true
                                  ? reviewerName!
                                  : 'Customer',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelLarge?.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          if (date.isNotEmpty)
                            Text(
                              date.length > 10 ? date.substring(0, 10) : date,
                              style: text.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      if (content.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          content,
                          style: text.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),
          ],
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
          const SizedBox(height: 20),
          Divider(
              height: 1,
              thickness: 1,
              color: cs.outlineVariant.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline, size: 18, color: cs.primary),
                const SizedBox(width: 8),
                Text(
                  'More Like This',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Plus Jakarta Sans',
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 260,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: products.length > 10 ? 10 : products.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final product = products[index];
                if (product is! Map) return const SizedBox.shrink();
                return SizedBox(
                  width: 160,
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
        const SizedBox(height: 20),
        Divider(
            height: 1,
            thickness: 1,
            color: cs.outlineVariant.withValues(alpha: 0.3)),
        const SizedBox(height: 16),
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
        const SizedBox(height: 12),
        SizedBox(
          height: 220,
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
                width: 160,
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

  // ═══════════════════════════════════════════════════════════
  // ── More Like This — Floating Pill + Bottom Sheet
  // ═══════════════════════════════════════════════════════════
  Widget _buildMoreLikeThisPill(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => _showRecommendedBottomSheet(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: cs.primary,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: cs.primary.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lightbulb_outline, color: cs.onPrimary, size: 18),
            const SizedBox(width: 6),
            Text(
              'More Like This',
              style: TextStyle(
                color: cs.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 13,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRecommendedBottomSheet(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final products = controller.relatedProducts.isNotEmpty
        ? controller.relatedProducts
        : controller.similarProduct;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (context) {
        return FractionallySizedBox(
          heightFactor: 0.75,
          child: Container(
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag Handle
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: cs.outlineVariant,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Header
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Text(
                    'You May Also Like',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: cs.outlineVariant.withValues(alpha: 0.3),
                ),

                // Grid
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.65,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index];
                      if (product is! Map) return const SizedBox.shrink();
                      return ParentWebProductCard(
                        product: Map<String, dynamic>.from(product),
                        onTap: () => _openRecommendedProduct(product),
                      );
                    },
                  ),
                ),

                // Footer
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Get.back(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: cs.primary,
                        foregroundColor: cs.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Close',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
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

  Future<void> _openRecommendedProduct(Map product) async {
    final productId = ProductHelper.getProductId(
      Map<String, dynamic>.from(product),
    );
    if (productId.trim().isEmpty || productId == 'null') return;

    // Dismiss the sheet first. The product-specific route keeps its controller
    // isolated from the detail page already underneath it.
    if (Get.isBottomSheetOpen == true) Get.back();
    await Future<void>.delayed(Duration.zero);
    await Get.toNamed(
      '${Routes.PRODUCTDETAILS}/${Uri.encodeComponent(productId)}',
      arguments: {'productId': productId},
      preventDuplicates: false,
    );
  }
}

Future<void> reviewModal(ProductController controller) =>
    Get.dialog(_ReviewDialog(controller: controller));

class _ReviewDialog extends StatefulWidget {
  final ProductController controller;

  const _ReviewDialog({required this.controller});

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final _reviewController = TextEditingController();
  int _rating = 3;

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_reviewController.text.trim().isEmpty) {
      HelperFunctions().showSnackBarError('Enter review');
      return;
    }

    final submitted = await widget.controller.postReview(
      summary: _reviewController.text,
      rating: _rating,
    );
    if (!mounted) return;
    if (submitted) {
      Get.back();
      HelperFunctions().showSnackBarSuccess('Review submitted successfully');
    } else {
      HelperFunctions().showSnackBarError(
          'Review could not be submitted. Your draft is still here.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: colors.surface,
      scrollable: true,
      title: const Text('Write Review'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RatingBar.builder(
            initialRating: 3,
            minRating: 1,
            direction: Axis.horizontal,
            allowHalfRating: false,
            itemCount: 5,
            itemPadding: EdgeInsets.zero,
            itemBuilder: (context, _) =>
                const Icon(Icons.star, color: Colors.amber),
            onRatingUpdate: (value) => setState(() => _rating = value.toInt()),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _reviewController,
            maxLength: 300,
            minLines: 2,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Review',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: widget.controller.isReviewSubmitting.value
              ? null
              : () => Get.back(),
          child: const Text('Back'),
        ),
        Obx(() => FilledButton(
              onPressed:
                  widget.controller.isReviewSubmitting.value ? null : _submit,
              child: widget.controller.isReviewSubmitting.value
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Submit'),
            )),
      ],
    );
  }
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
                color:
                    Theme.of(Get.context!).colorScheme.outline.withOpacity(0.3),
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
    final height = MediaQuery.of(context).size.height;
    final width = MediaQuery.of(context).size.width;

    return Obx(() {
      // Touch an observable to satisfy GetX requirement that at least one observable is used,
      // even if productGallery is initially empty.
      controller.selectedImageIndex.value;

      print("Gallery rebuilding with ${productGallery.length} images");

      if (productGallery.isEmpty) {
        return _buildMissingImage(height, width);
      }
      return _buildGalleryWithThumbnails(context, height, width);
    });
  }

  Widget _buildMissingImage(double height, double width) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: SizedBox(
        width: width * 0.92,
        height: height * 0.47,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height * 0.028),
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
      BuildContext context, double height, double width) {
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
      return _buildMissingImage(height, width);
    }

    // A backend gallery can contain placeholder records without a usable path.
    // Treat those the same as an absent image so the gallery keeps its shimmer.
    imagePaths = imagePaths
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty && path != assetURL)
        .toList();

    if (imagePaths.isEmpty) {
      return _buildMissingImage(height, width);
    }

    // Ensure selectedImageIndex is valid
    if (controller.selectedImageIndex.value >= imagePaths.length) {
      controller.selectedImageIndex.value = 0;
      controller.selectedPageIndex.value = 0;
    }

    return Container(
      width: width * 0.92,
      height: height * 0.47,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height * 0.028),
        color: Colors.grey.shade200, // Fallback color
      ),
      child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(height * 0.028),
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
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        placeholder: (_, __) => const AppImagePlaceholder(
                          width: double.infinity,
                          height: double.infinity,
                          radius: 0,
                        ),
                        errorWidget: (_, __, ___) => const AppImagePlaceholder(
                          width: double.infinity,
                          height: double.infinity,
                          radius: 0,
                        ),
                      ),
                    ),
                  ),
                ),

                // Thumbnails
                Positioned(
                  left: width * 0.037,
                  bottom: height * 0.02,
                  child: Container(
                    width: width * 0.845,
                    height: height * 0.085,
                    padding: EdgeInsets.symmetric(
                      horizontal: width * 0.02,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(height * 0.02),
                    ),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: imagePaths.length,
                      separatorBuilder: (_, __) =>
                          SizedBox(width: width * 0.02),
                      itemBuilder: (context, index) {
                        final isActive =
                            controller.selectedImageIndex.value == index;

                        return GestureDetector(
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
                            width: height * 0.085,
                            height: height * 0.085,
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(height * 0.02),
                              border: isActive
                                  ? Border.all(
                                      color: colorScheme.primary,
                                      width: 2,
                                    )
                                  : null,
                              image: DecorationImage(
                                image: CachedNetworkImageProvider(
                                  imagePaths[index],
                                ),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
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
