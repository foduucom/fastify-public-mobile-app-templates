import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';

/// Helper class for product-related calculations and utilities
class ProductHelper {
  static const _priceKeys = [
    'price',
    'regular_price',
    'regularPrice',
    'base_price',
    'mrp',
    'selling_price',
    'product_price',
    'productPrice',
    'current_price',
    'currentPrice',
    'min_price',
    'lowest_price',
    'lowestPrice',
    'amount',
    'value',
  ];

  static const _salePriceKeys = [
    'sale_price',
    'salePrice',
    'special_price',
    'discounted_price',
    'discount_price',
    'discountPrice',
  ];

  static dynamic _firstValue(Iterable<dynamic> values) {
    for (final value in values) {
      if (value != null && value.toString().trim().isNotEmpty) return value;
    }
    return null;
  }

  static dynamic _valueFrom(dynamic source, List<String> keys) {
    if (source is! Map) return null;
    for (final key in keys) {
      final value = source[key];
      if (value is Map) {
        final nested = _firstPositiveValue([
          value['amount'],
          value['value'],
          value['price'],
        ]);
        if (nested != null) return nested;
      }
      if (value != null && HelperFunctions.parseAmount(value) > 0) {
        return value;
      }
    }
    return null;
  }

  /// Normalizes common product summary fields used by cards and recommendations.
  static Map<String, dynamic> normalizeProductSummary(
      Map<String, dynamic> product) {
    final normalized = Map<String, dynamic>.from(product);
    final nestedProduct = product['product'] is Map
        ? Map<String, dynamic>.from(product['product'] as Map)
        : <String, dynamic>{};
    final pricing = product['pricing'] is Map
        ? product['pricing']
        : nestedProduct['pricing'];
    final sources = [product, nestedProduct, pricing];

    // Search summaries may carry a placeholder `price: 0` alongside the
    // actual price in `pricing`, or inside a nested product object. Prefer a
    // positive price across those sources so a placeholder cannot mask it.
    final currentPrice = _firstPositiveValue(
      sources.map((source) => _valueFrom(source, _priceKeys)),
    );
    if (currentPrice != null) {
      normalized['price'] = currentPrice;
    }
    final salePrice = _firstPositiveValue(
      sources.map((source) => _valueFrom(source, _salePriceKeys)),
    );
    if (salePrice != null) {
      normalized['sale_price'] = salePrice;
    }

    final reviews = product['reviews'] ?? nestedProduct['reviews'];
    final ratingInfo = product['rating'] is Map
        ? product['rating']
        : (product['reviews'] is Map
            ? product['reviews']
            : (nestedProduct['rating'] is Map
                ? nestedProduct['rating']
                : (reviews is Map ? reviews : null)));
    final averageCandidates = [
      product['average_rating'],
      product['averageRating'],
      product['avg_rating'],
      product['rating_average'],
      nestedProduct['average_rating'],
      nestedProduct['averageRating'],
      nestedProduct['avg_rating'],
      nestedProduct['rating_average'],
      product['rating'] is! Map ? product['rating'] : null,
      ratingInfo is Map ? ratingInfo['average'] : null,
      ratingInfo is Map ? ratingInfo['average_rating'] : null,
      ratingInfo is Map ? ratingInfo['value'] : null,
    ];
    final reviewRatings = reviews is List
        ? reviews
            .whereType<Map>()
            .map((review) =>
                HelperFunctions.parseAmount(review['rating'] ?? review['rate']))
            .where((rating) => rating > 0)
            .toList()
        : <double>[];
    final reviewAverage = reviewRatings.isEmpty
        ? null
        : reviewRatings.reduce((a, b) => a + b) / reviewRatings.length;
    final average = _firstPositiveValue(averageCandidates) ??
        (reviewAverage ?? _firstValue(averageCandidates));
    final countCandidates = [
      product['rating_count'],
      product['review_count'],
      product['reviews_count'],
      product['total_reviews'],
      product['totalReviews'],
      nestedProduct['rating_count'],
      nestedProduct['review_count'],
      nestedProduct['reviews_count'],
      nestedProduct['total_reviews'],
      nestedProduct['totalReviews'],
      ratingInfo is Map ? ratingInfo['count'] : null,
      ratingInfo is Map ? ratingInfo['total'] : null,
    ];
    final reviewListCount = reviews is List ? reviews.length : null;
    final count = _firstPositiveValue(countCandidates) ??
        (reviewListCount != null && reviewListCount > 0
            ? reviewListCount
            : (_firstValue(countCandidates) ?? reviewListCount));

    if (normalized['average_rating'] == null && average != null) {
      normalized['average_rating'] = average;
    }
    if (normalized['rating_count'] == null && count != null) {
      normalized['rating_count'] = count;
    }
    return normalized;
  }

  static dynamic _firstPositiveValue(Iterable<dynamic> values) {
    for (final value in values) {
      if (value != null && HelperFunctions.parseAmount(value) > 0) {
        return value;
      }
    }
    return null;
  }

  static bool hasUsablePrice(Map<String, dynamic> product) {
    final normalized = normalizeProductSummary(product);
    final priceInfo = calculatePriceInfo(normalized);
    return HelperFunctions.parseAmount(priceInfo['productPrice']) > 0;
  }

  static bool hasUsableRatingSummary(Map<String, dynamic> product) {
    final normalized = normalizeProductSummary(product);
    final average = HelperFunctions.parseAmount(normalized['average_rating']);
    final count = HelperFunctions.parseAmount(normalized['rating_count']);
    final reviews = normalized['reviews'];
    return average > 0 || count > 0 || (reviews is List && reviews.isNotEmpty);
  }

  /// Format a price value with currency symbol
  static String formatPrice(dynamic val) {
    if (val == null) return '';
    final s = val.toString().trim();
    if (s.isEmpty) return '';
    final cleaned = s.replaceAll(RegExp(r'[^0-9.]'), '');
    final numVal = num.tryParse(cleaned);
    if (numVal != null) {
      final formatted = numVal == numVal.roundToDouble()
          ? numVal.toInt().toString()
          : numVal.toStringAsFixed(2);
      if (s.startsWith('\$')) return '\$$formatted';
      if (s.startsWith('₹')) return '\$$formatted';
      return '\$$formatted';
    }
    return s;
  }

  /// Calculate price information for a product
  /// Returns a map with productPrice, discountPrice, discountRate, lowestPrice, highestPrice
  static Map<String, dynamic> calculatePriceInfo(Map<String, dynamic> product,
      {int? variantIndex}) {
    final productType = product['type'] ?? 'simple';

    if (productType == 'variable') {
      if (variantIndex != null) {
        return _calculateVariantPrice(product, variantIndex);
      }
      return _calculateVariableProductPrice(product);
    } else {
      return _calculateSimpleProductPrice(product);
    }
  }

  /// Calculate prices for a specific variant
  static Map<String, dynamic> _calculateVariantPrice(
      Map<String, dynamic> product, int variantIndex) {
    final variants = product['variants'] ?? [];
    if (variants.isEmpty || variantIndex >= variants.length) {
      return _calculateSimpleProductPrice(product);
    }

    final variant = variants[variantIndex];
    final salePrice = HelperFunctions.parseAmount(
      _valueFrom(variant, _salePriceKeys) ?? _valueFrom(variant, _priceKeys),
    );
    final regularPrice =
        HelperFunctions.parseAmount(_valueFrom(variant, _priceKeys));

    String productPrice = salePrice.toString();
    String discountPrice = regularPrice.toString();
    String discountRate = '';

    if (regularPrice > salePrice && salePrice > 0) {
      final discount = (100 - (salePrice * 100 / regularPrice)).round();
      discountRate = " $discount% off";
    }

    return {
      'productType': 'variable',
      'productPrice': productPrice,
      'salePrice': discountPrice,
      'discountRate': discountRate,
      'lowestPrice': '0',
      'highestPrice': '0',
      'hasValidVariants': true,
    };
  }

  /// Calculate prices for variable products (range)
  static Map<String, dynamic> _calculateVariableProductPrice(
      Map<String, dynamic> product) {
    final List variants = product['variants'] ?? [];

    if (variants.isEmpty) {
      return _calculateSimpleProductPrice(product);
    }

    double minPrice = double.infinity;
    double maxPrice = 0;
    double minOriginalPrice = double.infinity;

    for (var variant in variants) {
      if (variant is! Map) continue;
      double price =
          HelperFunctions.parseAmount(_valueFrom(variant, _priceKeys));
      double salePrice =
          HelperFunctions.parseAmount(_valueFrom(variant, _salePriceKeys));

      // Use sale price only if > 0
      double effectivePrice =
          (salePrice > 0 && salePrice < price) ? salePrice : price;

      if (effectivePrice > 0 && effectivePrice < minPrice) {
        minPrice = effectivePrice;
      }

      if (effectivePrice > maxPrice) {
        maxPrice = effectivePrice;
      }

      if (price > 0 && price < minOriginalPrice) {
        minOriginalPrice = price;
      }
    }

    if (minPrice == double.infinity) {
      return _calculateSimpleProductPrice(product);
    }

    if (minOriginalPrice == double.infinity) minOriginalPrice = minPrice;

    // Calculate discount if applicable
    String discountRate = '';
    if (minOriginalPrice > minPrice) {
      double discount =
          ((minOriginalPrice - minPrice) / minOriginalPrice) * 100;
      discountRate = "${discount.toStringAsFixed(0)}% off";
    }

    return {
      'productType': 'variable',
      'lowestPrice': minPrice.toStringAsFixed(0),
      'highestPrice': maxPrice.toStringAsFixed(0),
      'productPrice': minPrice.toStringAsFixed(0),
      'salePrice': minPrice < minOriginalPrice
          ? minOriginalPrice.toStringAsFixed(0)
          : '0',
      'discountRate': discountRate,
      'hasValidVariants': true,
    };
  }

  /// Calculate prices for simple products
  static Map<String, dynamic> _calculateSimpleProductPrice(
      Map<String, dynamic> product) {
    var source = product;

    // Use the first variant that actually contains a price. Some related
    // product payloads include unpriced option records before the priced one.
    final variants = product['variants'];
    if (variants is List) {
      for (final variant in variants) {
        if (variant is! Map) continue;
        final variantPrice =
            HelperFunctions.parseAmount(_valueFrom(variant, _priceKeys));
        final variantSalePrice = HelperFunctions.parseAmount(
          _valueFrom(variant, _salePriceKeys),
        );
        if (variantPrice > 0 || variantSalePrice > 0) {
          source = Map<String, dynamic>.from(variant);
          break;
        }
      }
    }

    final salePrice =
        HelperFunctions.parseAmount(_valueFrom(source, _salePriceKeys));
    final regularPrice =
        HelperFunctions.parseAmount(_valueFrom(source, _priceKeys));

    final effectivePrice =
        salePrice > 0 && (regularPrice <= 0 || salePrice < regularPrice)
            ? salePrice
            : regularPrice;
    String productPrice = effectivePrice.toString();
    String discountPrice = (salePrice > 0 && salePrice < regularPrice)
        ? regularPrice.toString()
        : "";
    String discountRate = '';

    if (salePrice > 0 && regularPrice > salePrice) {
      final discount = (100 - (salePrice * 100 / regularPrice)).round();
      discountRate = " $discount% off";
    }

    return {
      'productType': 'simple',
      'productPrice': productPrice,
      'salePrice': discountPrice,
      'discountRate': discountRate,
      'lowestPrice': '0',
      'highestPrice': '0',
      'hasValidVariants': true,
    };
  }

  /// Get product images based on variant
  static List<dynamic> getProductGallery(Map<String, dynamic> product,
      {int? variantIndex}) {
    if (product['type'] == 'variable' && variantIndex != null) {
      final variants = product['variants'];
      if (variants is List &&
          variantIndex >= 0 &&
          variantIndex < variants.length) {
        final variantImages = variants[variantIndex]['gallery'];
        if (variantImages is List && variantImages.isNotEmpty) {
          return variantImages;
        }
      }
    }
    // return product['gallery'] ?? [];
    final gallery = product['gallery'];

    if (gallery is List && gallery.isNotEmpty) {
      return gallery;
    }

    // Fallback to featured_image
    final featuredImage = product['featured_image'];
    if (featuredImage != null && featuredImage.toString().isNotEmpty) {
      return [featuredImage]; // return as list
    }

    return [];
  }

  /// Get product image URL
  /// Handles both featured_image and variant images
  static String getProductImage(Map<String, dynamic> product,
      {int? variantIndex}) {
    if (variantIndex != null) {
      final gallery = getProductGallery(product, variantIndex: variantIndex);
      if (gallery.isNotEmpty) {
        final firstImage = gallery.first;
        if (firstImage is Map) {
          return HelperFunctions().getImage(
            firstImage,
            isLog: false,
            moduleName: 'ProductHelper',
          );
        }
      }
    }

    final featuredImage = product['featured_image'];
    if (featuredImage != null) {
      return HelperFunctions().getImage(
        featuredImage,
        isLog: false,
        moduleName: 'ProductHelper',
      );
    }

    return HelperFunctions.getNoImage();
  }

  /// Check if product is in stock
  static bool isInStock(Map<String, dynamic> product, {int? variantIndex}) {
    bool qtyInStock(dynamic qty) {
      if (qty == null) return true;
      return HelperFunctions.parseAmount(qty) > 0;
    }

    final productType = product['type'] ?? 'simple';
    final variants = product['variants'];
    final hasVariants = variants is List && variants.isNotEmpty;

    if (productType == 'variable' || hasVariants) {
      final List variantList = hasVariants ? variants : [];
      if (variantIndex != null && variantIndex < variantList.length) {
        return qtyInStock(variantList[variantIndex]['quantity']);
      }
      for (var variant in variantList) {
        if (qtyInStock(variant['quantity'])) return true;
      }
      return false;
    }

    return qtyInStock(product['quantity']);
  }

  /// Get product name
  static String getProductName(Map<String, dynamic> product) {
    return product['name'] ?? '';
  }

  /// Get product ID
  static String getProductId(Map<String, dynamic> product) {
    return product['_id'] ?? product['id'] ?? '';
  }

  static Widget buildPriceWidget(
      {required var product, required BuildContext context}) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    var priceInfo = calculatePriceInfo(product);

    if (product['type'] == 'variable') {
      _buildVariablePrice(priceInfo, textTheme, colorScheme);
    } else {
      _buildSimplePrice(priceInfo, textTheme, colorScheme);
    }

    return SizedBox();
  }

  static Widget _buildVariablePrice(
    Map<String, dynamic> priceInfo,
    TextTheme textTheme,
    ColorScheme colorScheme,
  ) {
    return Text(
      '\$${priceInfo['lowestPrice']} - \$${priceInfo['highestPrice']}',
      style: textTheme.bodyMedium!.copyWith(
        fontWeight: FontWeight.w600,
        color: colorScheme.primary,
      ),
    );
  }

  static Widget _buildSimplePrice(
    Map<String, dynamic> priceInfo,
    TextTheme textTheme,
    ColorScheme colorScheme,
  ) {
    return RichText(
      text: TextSpan(
        text: '\$${priceInfo['productPrice']}',
        style: textTheme.bodyMedium!.copyWith(
          fontWeight: FontWeight.w600,
          color: colorScheme.primary,
        ),
        children: [
          if (priceInfo['discountRate'].isNotEmpty) ...[
            const TextSpan(text: '  '),
            TextSpan(
              text: '\$${priceInfo['discountPrice']}',
              style: textTheme.bodySmall!.copyWith(
                decoration: TextDecoration.lineThrough,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const TextSpan(text: ' '),
            TextSpan(
              text: priceInfo['discountRate'],
              style: textTheme.bodySmall!.copyWith(
                color: colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Build rating stars and review count widget
  static Widget buildRatingWidget(Map<String, dynamic> product,
      TextTheme textTheme, ColorScheme colorScheme,
      {double starSize = 12.0}) {
    final rawRating = product['average_rating'];
    final rawCount = product['rating_count'];
    final double rating = double.tryParse(rawRating?.toString() ?? '0') ?? 0.0;
    final int count = int.tryParse(rawCount?.toString() ?? '0') ?? 0;

    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: List.generate(5, (index) {
              IconData icon;
              if (index < rating.floor()) {
                icon = Icons.star;
              } else if (index < rating && rating - index >= 0.5) {
                icon = Icons.star_half;
              } else {
                icon = Icons.star_border;
              }
              return Icon(
                icon,
                color: colorScheme.secondary,
                size: starSize,
              );
            }),
          ),
          const SizedBox(width: 4),
          Text(
            '($count)',
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant.withOpacity(0.7),
              fontSize: starSize - 2 > 8 ? starSize - 2 : 9,
            ),
          ),
        ],
      ),
    );
  }
}
