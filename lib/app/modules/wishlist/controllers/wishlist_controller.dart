import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/core/foduuStudio/foduu_studio_layout_mixin.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/constants/product_helper.dart';
import 'package:get/get.dart';

class WishlistController extends GetxController
    with BaseController, FoduuStudioLayoutMixin {
  RxList<Map<String, dynamic>> get wishlistItems =>
      WishListService.to.wishListItems;
  var isLoading = false.obs;
  var isCartLoading = false.obs;
  var scrollController = ScrollController();
  var itemQuantities = <String, int>{}.obs;
  var viewMode = 'list'.obs; // or 'grid' as default
  final removingItemKeys = <String>{}.obs;

  void setViewMode(String mode) {
    viewMode.value = mode;
  }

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
    await WishListService.to.fetchWishList();
    isLoading.value = false;
  }

  Future<void> onRefresh() async {
    await fetchWishlist();
  }

  Future<void> removeWishlistItem(int index) async {
    if (index < 0 || index >= wishlistItems.length) return;

    final productId = getProductId(index);
    final variantSlug = getVariantSlug(index);
    final variantId = getVariantId(index);
    final key = '${productId}_${variantId ?? variantSlug}';
    if (productId.isEmpty || removingItemKeys.contains(key)) return;

    final removedItem = Map<String, dynamic>.from(wishlistItems[index]);
    removingItemKeys.add(key);
    wishlistItems.removeAt(index);

    try {
      final response = await WishListService.to.removeFromWishlist(
        productId: productId,
        variantSlug: variantSlug,
        variantId: variantId,
      );
      if (response == null) {
        _restoreWishlistItem(removedItem, index, productId, variantId);
      }
    } catch (e) {
      _restoreWishlistItem(removedItem, index, productId, variantId);
      Get.snackbar(
        'Could not remove item',
        'Please try again. Your saved item has been restored.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      removingItemKeys.remove(key);
    }
  }

  void _restoreWishlistItem(Map<String, dynamic> item, int index,
      String productId, String? variantId) {
    final exists = wishlistItems.any((existing) {
      final product = existing['product_id'] ?? existing['product'];
      final existingProductId = product is Map
          ? (product['_id'] ?? product['id']).toString()
          : product?.toString();
      final variant = existing['variant_id'] ?? existing['variant'];
      final existingVariantId = variant is Map
          ? (variant['_id'] ?? variant['id']).toString()
          : variant?.toString();
      return existingProductId == productId &&
          (variantId == null || existingVariantId == variantId);
    });
    if (!exists) {
      wishlistItems.insert(index.clamp(0, wishlistItems.length).toInt(), item);
    }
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
    final variant = item['variant_id'] ?? item['variant'];
    if (variant is Map) {
      return Map<String, dynamic>.from(variant);
    }
    // Fallback: Use the product itself as the variant (for simple products)
    return getProduct(index);
  }

  Map<String, dynamic> getPriceInfo(int index) {
    final variant = getVariant(index);
    return ProductHelper.calculatePriceInfo(variant);
  }

  String getStoreName(int index) {
    if (index < 0 || index >= wishlistItems.length) return '';
    final product = getProduct(index);
    final brand = product['brand'];
    if (brand is Map && brand['name'] != null) {
      return brand['name'].toString().trim();
    }
    return (product['store_name'] ?? '').toString().trim();
  }

  int getQuantity(int index) {
    return wishlistItems[index]['quantity'] ?? 1;
  }

  String getVariantSlug(int index) {
    final item = wishlistItems[index];
    return (item['variant_slug'] ??
            item['variant_id']?['slug'] ??
            item['product_id']?['slug'] ??
            item['slug'] ??
            '')
        .toString();
  }

  String getProductId(int index) {
    if (index < 0 || index >= wishlistItems.length) return '';
    final item = wishlistItems[index];
    final product = item['product_id'] ?? item['product'];

    if (product is Map) {
      return (product['_id'] ?? product['id'] ?? '').toString();
    }
    if (product != null) {
      return product.toString();
    }

    return '';
  }

  String? getVariantId(int index) {
    if (index >= wishlistItems.length) return null;
    final item = wishlistItems[index];
    final variant = item['variant_id'];

    if (variant is Map) {
      return (variant['_id'] ?? variant['id'] ?? '').toString();
    }

    return (item['variant_id'] ?? '').toString().isNotEmpty
        ? item['variant_id'].toString()
        : null;
  }

  String _getItemKey(int index) {
    return "${getProductId(index)}_${getVariantId(index) ?? 'no_variant'}";
  }

  int getItemQuantity(int index) {
    return itemQuantities[_getItemKey(index)] ?? 1;
  }

  void incrementItemQuantity(int index) {
    String key = _getItemKey(index);
    int current = itemQuantities[key] ?? 1;
    if (current < 10) {
      itemQuantities[key] = current + 1;
    }
  }

  void decrementItemQuantity(int index) {
    String key = _getItemKey(index);
    int current = itemQuantities[key] ?? 1;
    if (current > 1) {
      itemQuantities[key] = current - 1;
    }
  }

  Future<void> addToCart(int index) async {
    isCartLoading.value = true;
    try {
      final product = getProduct(index);
      final productId = getProductId(index);
      final quantity = getItemQuantity(index);

      if (productId.isEmpty) return;

      String? variantId = getVariantId(index);

      // If no variant stored in wishlist, try product's first variant
      if (variantId == null || variantId.isEmpty) {
        final variants = product['variants'] as List?;
        if (variants != null && variants.isNotEmpty) {
          variantId =
              (variants.first['_id'] ?? variants.first['id'])?.toString();
        }
      }

      if (variantId == null || variantId.isEmpty) {
        Get.snackbar(
          "Select Variant",
          "Please open the product to select a variant before adding to cart",
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.orange.withOpacity(0.7),
          colorText: Colors.white,
        );
        return;
      }

      await Get.find<CartService>().manageCart(
        productId: productId,
        variantId: variantId,
        quantity: quantity,
        product: product,
      );

      Get.snackbar(
        "Success",
        "Added to cart successfully",
        backgroundColor: Colors.green.withOpacity(0.7),
        colorText: Colors.white,
      );
    } catch (e) {
      print("Error adding to cart from wishlist: $e");
      Get.snackbar(
        "Error",
        "Failed to add to cart",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red.withOpacity(0.7),
        colorText: Colors.white,
      );
    } finally {
      isCartLoading.value = false;
    }
  }
}
