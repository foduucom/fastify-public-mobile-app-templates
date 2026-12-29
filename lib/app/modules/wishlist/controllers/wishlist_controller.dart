import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/core/foduuStudio/foduu_studio_layout_mixin.dart';

import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/constants/product_helper.dart';
import 'package:get/get.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';

class WishlistController extends GetxController
    with BaseController, FoduuStudioLayoutMixin {
  RxList<Map<String, dynamic>> get wishlistItems =>
      WishListService.to.wishListItems;
  var isLoading = false.obs;
  var scrollController = ScrollController();
  final removingItemKeys = <String>{}.obs;

  @override
  Future<void> onInit() async {
    super.onInit();
    fetchLayout('wishlist');
    if (AuthDetails.isUserLogin()) {
      await fetchWishlist();
    }
  }

  Future<void> fetchWishlist() async {
    isLoading.value = true;
    try {
      await WishListService.to.fetchWishList();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> onRefresh() async {
    await fetchWishlist();
  }

  /// Removes one saved product/variant optimistically and restores it when the
  /// existing wishlist endpoint reports a failed request.
  Future<void> removeWishlistItem(int index) async {
    if (index < 0 || index >= wishlistItems.length) return;

    final item = Map<String, dynamic>.from(wishlistItems[index]);
    final productId = getProductId(index);
    final variantId = getVariantId(index);
    final variantSlug = getVariantSlug(index);
    if (productId.isEmpty || (variantId == null && variantSlug.isEmpty)) return;

    final key = '$productId:${variantId ?? variantSlug}';
    if (!removingItemKeys.add(key)) return;
    wishlistItems.removeAt(index);

    try {
      final response = await WishListService.to.removeFromWishlist(
        productId: productId,
        variantSlug: variantSlug,
        variantId: variantId,
      );
      if (response == null) _restoreWishlistItem(item, index, key);
    } catch (error) {
      _restoreWishlistItem(item, index, key);
      HelperFunctions().showSnackBarError(
          'Could not remove the saved item. Please try again.');
    } finally {
      removingItemKeys.remove(key);
    }
  }

  void _restoreWishlistItem(Map<String, dynamic> item, int index, String key) {
    final productId = _idOf(item['product_id'] ?? item['product']);
    final variant = item['variant_id'] ?? item['variant'];
    final variantId = _idOf(variant);
    final variantSlug = (item['variant_slug'] ??
            (variant is Map
                ? (variant['slug'] ?? variant['variant_slug'])
                : null) ??
            item['slug'] ??
            '')
        .toString();
    final itemKey = '$productId:${variantId ?? variantSlug}';
    if (wishlistItems
            .any((existing) => _wishlistItemKey(existing) == itemKey) ||
        key != itemKey) {
      return;
    }
    wishlistItems.insert(index.clamp(0, wishlistItems.length).toInt(), item);
  }

  String _wishlistItemKey(Map item) {
    final productId = _idOf(item['product_id'] ?? item['product']);
    final variant = item['variant_id'] ?? item['variant'];
    final variantId = _idOf(variant);
    final variantSlug = (item['variant_slug'] ??
            (variant is Map
                ? (variant['slug'] ?? variant['variant_slug'])
                : null) ??
            item['slug'] ??
            '')
        .toString();
    return '$productId:${variantId ?? variantSlug}';
  }

  String? _idOf(dynamic value) {
    if (value is Map) {
      final id = value['_id'] ?? value['id'];
      return id == null || id.toString().isEmpty ? null : id.toString();
    }
    if (value == null || value.toString().isEmpty) return null;
    return value.toString();
  }

  Map<String, dynamic> getProduct(int index) {
    if (index < 0 || index >= wishlistItems.length) return {};
    final item = wishlistItems[index];
    final product = item['product_id'] ?? item['product'];
    if (product is Map) {
      return Map<String, dynamic>.from(product);
    }
    return {};
  }

  Map<String, dynamic> getVariant(int index) {
    if (index < 0 || index >= wishlistItems.length) return {};
    final item = wishlistItems[index];
    final v = item['variant_id'] ?? item['variant'];
    if (v is Map) return Map<String, dynamic>.from(v);
    // Simple products may carry purchasable fields on the product itself.
    return getProduct(index);
  }

  int getQuantity(int index) {
    if (index < 0 || index >= wishlistItems.length) return 1;
    final quantity = wishlistItems[index]['quantity'];
    return quantity is int ? quantity : int.tryParse('$quantity') ?? 1;
  }

  String getVariantSlug(int index) {
    final variant = getVariant(index);
    if (variant.isNotEmpty) {
      final slug = variant['slug'] ?? variant['variant_slug'];
      if (slug != null && slug.toString().isNotEmpty) {
        return slug.toString();
      }
    }
    final itemSlug =
        wishlistItems[index]['variant_slug'] ?? wishlistItems[index]['slug'];
    if (itemSlug != null && itemSlug.toString().isNotEmpty) {
      return itemSlug.toString();
    }
    final product = getProduct(index);
    if (product.isNotEmpty) {
      final productSlug = product['slug'] ?? product['variant_slug'];
      if (productSlug != null && productSlug.toString().isNotEmpty) {
        return productSlug.toString();
      }
    }
    return '';
  }

  String getProductId(int index) {
    if (index < 0 || index >= wishlistItems.length) return '';
    return _idOf(wishlistItems[index]['product_id'] ??
            wishlistItems[index]['product']) ??
        '';
  }

  String? getVariantId(int index) {
    if (index < 0 || index >= wishlistItems.length) return null;
    final item = wishlistItems[index];
    return _idOf(item['variant_id'] ?? item['variant']);
  }

  // ── Derived display helpers ───────────────────────────────

  /// Returns the price to show and whether a sale is active.
  /// Priority: variant.sale_price > variant.price > product fallback
  ({String finalPrice, String originalPrice, bool hasSale}) getPriceInfo(
      int index) {
    final variant = getVariant(index);
    final product = getProduct(index);

    double parse(dynamic v) =>
        v == null ? 0.0 : double.tryParse(v.toString()) ?? 0.0;

    final variantSale = parse(variant['sale_price']);
    final variantPrice = parse(variant['price']);
    final productSale = parse(product['sale_price']);
    final productPrice = parse(product['price']);

    double original;
    double final_;
    if (variant.isNotEmpty) {
      original = variantPrice > 0 ? variantPrice : productPrice;
      if (variantSale > 0) {
        final_ = variantSale;
      } else {
        final_ = original;
      }
    } else {
      original = productPrice > 0 ? productPrice : productSale;
      if (productSale > 0 && productSale < productPrice) {
        final_ = productSale;
      } else {
        final_ = original;
      }
    }

    final hasSale = final_ > 0 && final_ < original;
    return (
      finalPrice: final_.toStringAsFixed(2),
      originalPrice: original.toStringAsFixed(2),
      hasSale: hasSale,
    );
  }

  /// Returns list of active badge labels: "featured", "hot", "trending", "recommended"
  List<String> getBadges(int index) {
    final product = getProduct(index);
    return ['featured', 'hot', 'trending', 'recommended']
        .where((key) => product[key] == true)
        .toList();
  }

  /// Returns brand map {id, name, slug} or null
  Map<String, String>? getBrand(int index) {
    final brand = getProduct(index)['brand'];
    if (brand is! Map) return null;
    final name = brand['name']?.toString();
    if (name == null || name.isEmpty) return null;
    return {
      'id': brand['_id']?.toString() ?? '',
      'name': name,
      'slug': brand['slug']?.toString() ?? '',
    };
  }

  /// Returns list of tag maps {id, name, slug}
  List<Map<String, String>> getTags(int index) {
    final tags = getProduct(index)['tags'];
    if (tags is! List) return [];
    return tags
        .whereType<Map>()
        .map((t) => {
              'id': t['_id']?.toString() ?? '',
              'name': t['name']?.toString() ?? '',
              'slug': t['slug']?.toString() ?? '',
            })
        .where((t) => t['name']!.isNotEmpty)
        .toList();
  }

  /// Returns best available image URL: variant gallery → product featured_image
  String getImageUrl(int index) {
    final variant = getVariant(index);
    final product = getProduct(index);

    // 1. Variant gallery (uses same HelperFunctions path logic as the rest of the app)
    final gallery = variant['gallery'];
    if (gallery is List && gallery.isNotEmpty) {
      final url = HelperFunctions()
          .getImage(gallery.first, moduleName: 'WishlistController');
      if (url != HelperFunctions.getNoImage()) return url;
    }

    // 2. Delegate to ProductHelper which handles all featured_image formats correctly
    return ProductHelper.getProductImage(product);
  }
}
