import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '/app/data/basic_provider.dart';
import '/app/modules/auth/auth_details.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';

class CartService extends GetxService with BaseController {
  /// Convenience accessor: CartService.to
  static CartService get to => Get.find<CartService>();

  static const String _localCartKey = 'local_cart';
  static const String _localCartSyncPlanKey = 'local_cart_sync_plan';
  final _box = GetStorage();
  bool _isSyncingLocalCart = false;

  // ══════════════════════════════════════════════════════════
  //  REACTIVE STATE
  // ══════════════════════════════════════════════════════════
  var cartItems = <Map<String, dynamic>>[].obs;
  var subTotal = 0.0.obs;
  var total = 0.0.obs;

  /// True when the last fetch failed (e.g. backend unreachable). Items are
  /// kept as-is so a failure never looks like an empty cart.
  final loadError = false.obs;
  final pendingGuestCartRevision = 0.obs;

  /// Guest lines that remain on-device after account sync. These are separate
  /// from the authenticated cart until the customer reviews or removes them.
  List<Map<String, dynamic>> get pendingGuestCartItems => _readLocalCart();

  int get pendingGuestCartCount => pendingGuestCartItems.length;

  void discardPendingGuestCartItems() {
    _box.remove(_localCartKey);
    _box.remove(_localCartSyncPlanKey);
    pendingGuestCartRevision.value++;
  }

  /// Restores on-device shopping state after auth storage has been cleared.
  /// This keeps an expired session from turning a saved cart into an empty one.
  void restoreGuestCartAfterSessionEnd() {
    _loadLocalCart();
    loadError.value = false;
    pendingGuestCartRevision.value++;
  }

  /// Number of distinct line-items in the cart
  int get cartItemCount => cartItems.length;

  bool get _isGuest => !AuthDetails.isUserLogin();

  // ══════════════════════════════════════════════════════════
  //  FETCH CART
  // ══════════════════════════════════════════════════════════
  Future<void> fetchCart({bool useCache = true}) async {
    if (_isGuest) {
      _loadLocalCart();
      loadError.value = false;
      return;
    }

    try {
      var response = await BasicProvider("cart").getRequest(
        queryParams: {'populate': '*'},
        useCache: useCache,
      ).catchError(handleError);

      if (response == null) {
        // Keep what we have: a failed fetch must not look like an empty cart.
        loadError.value = true;
        return;
      }

      loadError.value = false;
      parseCartResponse(response);
    } catch (e) {
      loadError.value = true;
      debugPrint('CartService.fetchCart error: $e');
    }
  }

  // ══════════════════════════════════════════════════════════
  //  ADD / INCREMENT / DECREMENT
  // ══════════════════════════════════════════════════════════
  Future<Map<String, dynamic>?> manageCart({
    required String productId,
    required String variantId,
    required int quantity,
    Map<String, dynamic>? product,
  }) async {
    if (_isGuest) {
      _manageLocalCart(
        productId: productId,
        variantId: variantId,
        quantity: quantity,
        product: product,
      );
      return null;
    }

    var form = {
      'product_id': productId,
      'variant_id': variantId,
      'quantity': quantity,
    };

    var response = await BasicProvider("cart/manage?populate=*")
        .postRequest(form)
        .catchError(handleError);
    if (response != null) {
      parseCartResponse(response);
      // Re-fetch to get fully populated featured_image objects; the manage
      // endpoint returns featured_image as a bare string ID which breaks
      // image URL construction.
      await fetchCart();
    }
    return response;
  }

  // ══════════════════════════════════════════════════════════
  //  REMOVE ITEM
  // ══════════════════════════════════════════════════════════
  Future<Map<String, dynamic>?> removeFromCart({
    required String productId,
    required String variantSlug,
  }) async {
    if (_isGuest) {
      _removeLocalCartItem(productId: productId, variantSlug: variantSlug);
      return {'local': true};
    }

    var form = {
      'product_id': productId,
      'variant_id': variantSlug,
    };
    var response = await BasicProvider("cart/remove?populate=*")
        .postRequest(form)
        .catchError(handleError);
    if (response != null) {
      parseCartResponse(response);
    }
    return response;
  }

  // ══════════════════════════════════════════════════════════
  //  SYNC LOCAL CART → SERVER  (called after login)
  // ══════════════════════════════════════════════════════════
  Future<bool> syncLocalCartToServer() async {
    if (_isGuest) return false;
    if (_isSyncingLocalCart) return false;
    _isSyncingLocalCart = true;
    try {
      await fetchCart(useCache: false);
      if (loadError.value) return false;

      final localItems = _readLocalCart();
      if (localItems.isEmpty) return cartItems.isNotEmpty;

      final rawPlan = _box.read<List>(_localCartSyncPlanKey) ?? <dynamic>[];
      final plan = <String, Map<String, dynamic>>{};
      final currentLineKeys = <String>{};
      for (final rawEntry in rawPlan) {
        if (rawEntry is Map && rawEntry['key'] != null) {
          plan[rawEntry['key'].toString()] =
              Map<String, dynamic>.from(rawEntry);
        }
      }

      for (final item in localItems) {
        final product = item['product_id'] ?? item['product'];
        final pid = _cartId(product);
        final vid = _cartId(item['variant_id']);
        final qty = int.tryParse(item['quantity']?.toString() ?? '1') ?? 1;

        if (pid.isEmpty || qty <= 0) {
          debugPrint('Skipped invalid local cart item during account sync');
          return false;
        }

        final key = _syncLineKey(pid, vid);
        currentLineKeys.add(key);
        final existingPlan = plan[key];
        if (existingPlan != null) {
          final plannedQuantity =
              int.tryParse(existingPlan['local_quantity']?.toString() ?? '') ??
                  0;
          if (plannedQuantity != qty) {
            // Don't guess after the cart changed during an interrupted sync;
            // doing so could add the same quantity twice on the server.
            debugPrint('Guest cart changed during an incomplete cart sync.');
            return false;
          }
          continue;
        }

        final baselineQuantity = _serverQuantityFor(pid, vid);
        plan[key] = {
          'key': key,
          'product_id': pid,
          'variant_id': vid,
          'local_quantity': qty,
          'baseline_quantity': baselineQuantity,
          'target_quantity': baselineQuantity + qty,
        };
      }

      for (final entry in plan.values.toList()) {
        final key = entry['key'].toString();
        if (currentLineKeys.contains(key)) continue;
        final currentQuantity = _serverQuantityFor(
          entry['product_id'].toString(),
          entry['variant_id'].toString(),
        );
        final targetQuantity =
            int.tryParse(entry['target_quantity'].toString()) ?? 0;
        if (currentQuantity >= targetQuantity) {
          plan.remove(key);
        } else {
          // The local line was removed before its server sync was confirmed.
          // Leave the plan intact for recovery instead of adding an unwanted item.
          _writeSyncPlan(plan);
          return false;
        }
      }
      _writeSyncPlan(plan);

      var allSynced = true;
      for (final entry in plan.values.toList()) {
        final pid = entry['product_id'].toString();
        final vid = entry['variant_id'].toString();
        final qty = int.tryParse(entry['local_quantity'].toString()) ?? 0;
        final targetQuantity =
            int.tryParse(entry['target_quantity'].toString()) ?? 0;
        final currentQuantity = _serverQuantityFor(pid, vid);
        if (currentQuantity >= targetQuantity) {
          _removeSyncedLocalCartLine(
            productId: pid,
            variantId: vid,
            quantity: qty,
          );
          plan.remove(entry['key'].toString());
          _writeSyncPlan(plan);
          continue;
        }

        final form = {
          'product_id': pid,
          'variant_id': vid,
          // /cart/manage increments quantities. Send only the amount needed
          // to reach the persisted target after an ambiguous prior response.
          'quantity': targetQuantity - currentQuantity,
        };
        try {
          final response =
              await BasicProvider("cart/manage?populate=*").postRequest(form);
          // BasicProvider unwraps the backend's {status, data} envelope. Only
          // treat a cart-shaped response as an acknowledgement; a non-null
          // error/status map must not cause local data to be cleared.
          if (response is Map && response['items'] is List) {
            parseCartResponse(Map<String, dynamic>.from(response));
            if (_serverQuantityFor(pid, vid) >= targetQuantity) {
              _removeSyncedLocalCartLine(
                productId: pid,
                variantId: vid,
                quantity: qty,
              );
              plan.remove(entry['key'].toString());
              _writeSyncPlan(plan);
            } else {
              allSynced = false;
            }
          } else {
            allSynced = false;
            debugPrint('Cart sync returned no cart acknowledgement for $pid');
          }
        } catch (itemError) {
          allSynced = false;
          debugPrint('Failed to sync item $pid to server: $itemError');
        }
      }

      await fetchCart(useCache: false);
      return allSynced &&
          plan.isEmpty &&
          _readLocalCart().isEmpty &&
          !loadError.value &&
          cartItems.isNotEmpty;
    } catch (e) {
      debugPrint('CartService.syncLocalCartToServer error: $e');
      return false;
    } finally {
      _isSyncingLocalCart = false;
    }
  }

  // ══════════════════════════════════════════════════════════
  //  PARSE API RESPONSE
  // ══════════════════════════════════════════════════════════
  void parseCartResponse(Map<String, dynamic> data) {
    final items = data['items'] as List? ?? [];
    cartItems.value = items.map((e) => Map<String, dynamic>.from(e)).toList();
    subTotal.value = (data['sub_total'] ?? 0).toDouble();
    total.value = (data['total'] ?? 0).toDouble();
    cartItems.refresh();
  }

  // ══════════════════════════════════════════════════════════
  //  LOCAL CART — private helpers
  // ══════════════════════════════════════════════════════════

  /// Read raw list from GetStorage
  List<Map<String, dynamic>> _readLocalCart() {
    final raw = _box.read<List>(_localCartKey);
    if (raw == null) return [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  String _cartId(dynamic value) {
    if (value is Map) {
      return (value['_id'] ?? value['id'] ?? '').toString();
    }
    return value?.toString() ?? '';
  }

  String _syncLineKey(String productId, String variantId) =>
      '$productId::$variantId';

  int _serverQuantityFor(String productId, String variantId) {
    var quantity = 0;
    for (final item in cartItems) {
      final product = item['product_id'] ?? item['product'];
      final variant = item['variant_id'] ?? item['variant'];
      if (_cartId(product) == productId && _cartId(variant) == variantId) {
        quantity += int.tryParse(item['quantity']?.toString() ?? '0') ?? 0;
      }
    }
    return quantity;
  }

  void _writeSyncPlan(Map<String, Map<String, dynamic>> plan) {
    if (plan.isEmpty) {
      _box.remove(_localCartSyncPlanKey);
      return;
    }
    _box.write(_localCartSyncPlanKey, plan.values.toList());
  }

  /// Remove only the line quantity the server explicitly acknowledged. Other
  /// invalid or failed lines remain available for recovery after a partial sync.
  void _removeSyncedLocalCartLine({
    required String productId,
    required String variantId,
    required int quantity,
  }) {
    final localItems = _readLocalCart();
    final index = localItems.indexWhere((item) {
      final product = item['product_id'] ?? item['product'];
      return _cartId(product) == productId &&
          _cartId(item['variant_id']) == variantId;
    });
    if (index < 0) return;

    final currentQuantity = int.tryParse(
          localItems[index]['quantity']?.toString() ?? '1',
        ) ??
        1;
    final remainingQuantity = currentQuantity - quantity;
    if (remainingQuantity <= 0) {
      localItems.removeAt(index);
    } else {
      localItems[index]['quantity'] = remainingQuantity;
    }

    if (localItems.isEmpty) {
      _box.remove(_localCartKey);
    } else {
      _box.write(_localCartKey, localItems);
    }
    pendingGuestCartRevision.value++;
  }

  /// Load local cart into reactive state
  void _loadLocalCart() {
    cartItems.value = _readLocalCart();
    _recalculateLocalTotals();
  }

  /// Persist current cartItems to GetStorage
  void _saveLocalCart() {
    _box.write(_localCartKey, cartItems.toList());
  }

  /// Recalculate subtotal / total from local items
  void _recalculateLocalTotals() {
    double sub = 0;
    double tot = 0;

    for (var item in cartItems) {
      final qty = int.tryParse(item['quantity']?.toString() ?? '1') ?? 1;

      // 1. Resolve variant
      Map<String, dynamic>? variant;
      if (item['variant'] is Map && (item['variant'] as Map).isNotEmpty) {
        variant = Map<String, dynamic>.from(item['variant']);
      } else if (item['variant_id'] is Map &&
          (item['variant_id'] as Map).isNotEmpty) {
        variant = Map<String, dynamic>.from(item['variant_id']);
      }

      // If variant was not resolved directly, look in product_id
      final product = item['product_id'] ?? item['product'];
      if (variant == null && product is Map) {
        final variants = product['variants'] as List? ?? [];
        final targetVid = item['variant_id']?.toString() ?? '';
        for (var v in variants) {
          if (v is Map && v['_id']?.toString() == targetVid) {
            variant = Map<String, dynamic>.from(v);
            break;
          }
        }
        if (variant == null && variants.isNotEmpty && variants.first is Map) {
          variant = Map<String, dynamic>.from(variants.first);
        }
      }

      // 2. Resolve prices safely
      double regularPrice = 0.0;
      double salePrice = 0.0;

      if (variant != null) {
        regularPrice = HelperFunctions.parseAmount(variant['price']);
        salePrice = HelperFunctions.parseAmount(variant['sale_price']);
      }

      // Fallback to product level price if variant price is 0
      if (regularPrice <= 0 && product is Map) {
        regularPrice = HelperFunctions.parseAmount(product['price']);
        if (salePrice <= 0) {
          salePrice = HelperFunctions.parseAmount(product['sale_price']);
        }
      }

      // If regular price is 0 but sale price is > 0, set regularPrice to salePrice
      if (regularPrice <= 0 && salePrice > 0) {
        regularPrice = salePrice;
      }

      final effectivePrice = (salePrice > 0 && salePrice <= regularPrice)
          ? salePrice
          : regularPrice;

      sub += regularPrice * qty;
      tot += effectivePrice * qty;
    }

    subTotal.value = sub;
    total.value = tot;
  }

  /// Add / increment / decrement in local cart
  void _manageLocalCart({
    required String productId,
    required String variantId,
    required int quantity,
    Map<String, dynamic>? product,
  }) {
    final existingIndex = cartItems.indexWhere((item) {
      final p = item['product_id'] ?? item['product'];
      final pid = p is Map ? (p['_id'] ?? p['id'] ?? '') : p.toString();
      final vid = (item['variant_id'] is Map)
          ? (item['variant_id']['_id'] ?? item['variant_id']['id'])
          : item['variant_id'];
      return pid.toString() == productId &&
          (variantId.isEmpty || vid.toString() == variantId);
    });

    if (existingIndex != -1) {
      // Update existing item quantity
      final current = Map<String, dynamic>.from(cartItems[existingIndex]);
      final currentQty =
          int.tryParse(current['quantity']?.toString() ?? '1') ?? 1;
      final newQty = currentQty + quantity;

      if (newQty <= 0) {
        // Remove item if quantity drops to 0 or below
        cartItems.removeAt(existingIndex);
      } else {
        current['quantity'] = newQty;
        cartItems[existingIndex] = current;
      }
    } else if (quantity > 0 && product != null) {
      // Add new item — find the matching variant from the product
      Map<String, dynamic> variantData = {};
      final variants = product['variants'] as List? ?? [];
      for (var v in variants) {
        if (v is Map && v['_id']?.toString() == variantId.toString()) {
          variantData = Map<String, dynamic>.from(v);
          break;
        }
      }
      if (variantData.isEmpty && variants.isNotEmpty && variants.first is Map) {
        variantData = Map<String, dynamic>.from(variants.first);
      }

      cartItems.add({
        'product_id': Map<String, dynamic>.from(product),
        'variant_id': variantId,
        'variant': variantData,
        'quantity': quantity,
      });
    }

    _recalculateLocalTotals();
    _saveLocalCart();
    pendingGuestCartRevision.value++;
    cartItems.refresh();
  }

  /// Remove an item from local cart
  void _removeLocalCartItem({
    required String productId,
    required String variantSlug,
  }) {
    cartItems.removeWhere((item) {
      final p = item['product_id'] ?? item['product'];
      final pid = p is Map ? (p['_id'] ?? p['id'] ?? '') : p.toString();
      final vid = (item['variant_id'] is Map)
          ? (item['variant_id']['_id'] ?? item['variant_id']['id'])
          : item['variant_id'];
      return pid.toString() == productId &&
          (variantSlug.isEmpty || vid.toString() == variantSlug);
    });

    _recalculateLocalTotals();
    _saveLocalCart();
    pendingGuestCartRevision.value++;
    cartItems.refresh();
  }
}
