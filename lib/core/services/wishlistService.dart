import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/resilience_strings.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/constants/constants.dart' as app_constants;
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';

class WishListService extends GetxService with BaseController {
  /// Convenience accessor: CartService.to
  static WishListService get to => Get.find<WishListService>();

  // ── Reactive state ───────────────────────────────────────
  var wishListItems = <Map<String, dynamic>>[].obs;
  var subTotal = 0.0.obs;
  var total = 0.0.obs;

  /// True when the last fetch failed (e.g. backend unreachable). The list is
  /// kept as-is so a failure never looks like an empty wishlist.
  final loadError = false.obs;

  /// Number of distinct line-items in the cart
  int get wishListItemCount => wishListItems.length;

  // ── Fetch full cart ──────────────────────────────────────
  Future<void> fetchWishList() async {
    if (!AuthDetails.isUserLogin()) {
      wishListItems.clear();
      return;
    }
    try {
      var response = await BasicProvider("wishlist/list")
          .getRequest()
          .catchError(handleError);

      if (response == null) {
        loadError.value = true;
        return;
      }

      loadError.value = false;
      parseWishListResponse(response);
    } catch (e) {
      debugPrint('WishlistService.fetchWishList error: $e');
    }
  }

  // ── Add  ──────────────────────────
  Future<dynamic> addWishlist({
    required String productId,
    required String variantSlug,
    String? variantId,
  }) async {
    if (!AuthDetails.isUserLogin()) {
      return null;
    }
    var form = {
      'product_id': productId,
      'variant_slug': variantSlug,
      if (variantId != null) 'variant_id': variantId,
    };
    var response = await BasicProvider("wishlist/add")
        .postRequest(form)
        .catchError(handleError);
    if (response != null && response is! String) {
      parseWishListResponse(response);
    }
    return response;
  }

  // ── Remove item ──────────────────────────────────────────
  Future<dynamic> removeFromWishlist({
    required String productId,
    required String variantSlug,
    String? variantId,
  }) async {
    if (!AuthDetails.isUserLogin()) {
      return null;
    }
    var form = {
      'product_id': productId,
      'variant_slug': variantSlug,
      if (variantId != null) 'variant_id': variantId,
    };
    var response = await BasicProvider("wishlist/remove")
        .postRequest(form)
        .catchError(handleError);
    if (response != null && response is! String) {
      parseWishListResponse(response);
    }
    return response;
  }

  bool isInWishlist(String productId) {
    return wishListItems.any((item) {
      final product = item['product_id'];
      if (product is Map) {
        return (product['_id'] ?? product['id']).toString() ==
            productId.toString();
      }
      return product?.toString() == productId.toString();
    });
  }

  Future<void> toggleWishlist({
    required String productId,
    required String variantSlug,
    String? variantId,
    Map<String, dynamic>? productData,
  }) async {
    if (!AuthDetails.isUserLogin()) {
      HelperFunctions()
          .showSnackBarError('Please login to manage your wishlist');
      final isOtp = app_constants.isOtpLogin;
      Get.toNamed(isOtp ? Routes.MOBILELOGIN : Routes.LOGIN);
      return;
    }

    final bool currentlyInWishlist = isInWishlist(productId);

    // --- Optimistic Update: Update UI instantly ---
    final snapshot = List<Map<String, dynamic>>.from(wishListItems);
    if (currentlyInWishlist) {
      wishListItems.removeWhere((item) {
        final id = item['product_id'];
        if (id is Map) {
          return (id['_id'] ?? id['id']).toString() == productId.toString();
        }
        return id?.toString() == productId.toString();
      });
    } else {
      // Add a placeholder item to reflect in UI immediately
      wishListItems.add({
        'product_id': productData ?? productId,
        'variant_slug': variantSlug,
        if (variantId != null) 'variant_id': variantId,
      });
    }

    try {
      final response = currentlyInWishlist
          ? await removeFromWishlist(
              productId: productId,
              variantSlug: variantSlug,
              variantId: variantId)
          : await addWishlist(
              productId: productId,
              variantSlug: variantSlug,
              variantId: variantId);
      if (response == null) _rollback(snapshot);
    } catch (e) {
      // Revert if API fails by re-fetching the true state
      debugPrint('Wishlist toggle failed, reverting... $e');
      _rollback(snapshot);
    }
  }

  /// The write failed (handleError turns failures into null): restore the
  /// pre-tap state and tell the user calmly.
  void _rollback(List<Map<String, dynamic>> snapshot) {
    wishListItems.value = snapshot;
    HelperFunctions().showSnackBarError(ResilienceStrings.writeFailed);
  }

  /// Applies only responses that contain a recognizable full item list.
  /// Message-only or unknown success envelopes leave the optimistic list intact.
  bool parseWishListResponse(dynamic data) {
    final items = _findWishlistItems(data);
    if (items == null) return false;

    wishListItems.assignAll(
        items.whereType<Map>().map((item) => Map<String, dynamic>.from(item)));
    return true;
  }

  List<dynamic>? _findWishlistItems(dynamic data, [int depth = 0]) {
    if (depth > 4) return null;
    if (data is List) return data;
    if (data is! Map) return null;

    // Accept the list envelopes used by the service/API, including the common
    // nested `data` wrapper. Do not interpret an unrelated object as empty.
    for (final key in const ['data', 'wishlist', 'items', 'docs', 'results']) {
      if (!data.containsKey(key)) continue;
      final nested = data[key];
      if (nested is List) return nested;
      if (nested is Map) {
        final result = _findWishlistItems(nested, depth + 1);
        if (result != null) return result;
      }
    }
    return null;
  }
}
