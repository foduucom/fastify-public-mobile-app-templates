import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '/app/data/basic_provider.dart';
import '/app/modules/auth/auth_details.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import '/constants/app_exceptions.dart';

class CartService extends GetxService with BaseController {
  /// Convenience accessor: CartService.to
  static CartService get to => Get.find<CartService>();

  static const String _localCartKey = 'local_cart';
  static const String _localCartSyncPlanKey = 'local_cart_sync_plan';
  final _box = GetStorage();
  bool _isSyncingLocalCart = false;

  // ── Reactive state ───────────────────────────────────────
  var cartItems = <Map<String, dynamic>>[].obs;
  var subTotal = 0.0.obs;
  var total = 0.0.obs;
  final loadError = false.obs;
  final pendingGuestCartRevision = 0.obs;

  /// Device-only lines that still need confirmation after an account merge.
  List<Map<String, dynamic>> get pendingGuestCartItems => _readLocalCart();
  int get pendingGuestCartCount => pendingGuestCartItems.length;

  void discardPendingGuestCartItems() {
    _box.remove(_localCartKey);
    _box.remove(_localCartSyncPlanKey);
    pendingGuestCartRevision.value++;
  }

  /// Restore the saved device cart when a session ends or expires.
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
    loadError.value = false;
    if (_isGuest) {
      _loadLocalCart();
      return;
    }

    try {
      final response =
          await BasicProvider("cart").getRequest(useCache: useCache);

      if (response == null) {
        // A missing response is not proof that the server cart is empty.
        // Preserve the last known cart and let callers decide whether to retry.
        loadError.value = true;
        return;
      }

      if (response is! Map || !_hasCartItems(response)) {
        loadError.value = true;
        debugPrint('CartService.fetchCart received an invalid cart response');
        return;
      }

      parseCartResponse(Map<String, dynamic>.from(response));
    } catch (e) {
      loadError.value = true;
      debugPrint('CartService.fetchCart failed (${e.runtimeType}).');
      if (e is UnAuthorizedException) await handleError(e);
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
    var response = await BasicProvider("cart/manage")
        .postRequest(form)
        .catchError(handleError);
    if (response is Map && _hasCartItems(response)) {
      parseCartResponse(Map<String, dynamic>.from(response));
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
    var response = await BasicProvider("cart/remove")
        .postRequest(form)
        .catchError(handleError);
    if (response is Map && _hasCartItems(response)) {
      parseCartResponse(Map<String, dynamic>.from(response));
    }
    return response;
  }

  // ══════════════════════════════════════════════════════════
  //  SYNC LOCAL CART → SERVER  (called after login)
  // ══════════════════════════════════════════════════════════
  Future<bool> syncLocalCartToServer() async {
    if (_isGuest || _isSyncingLocalCart) return false;
    _isSyncingLocalCart = true;
    try {
      await fetchCart(useCache: false);
      if (loadError.value) return false;

      final localItems = _readLocalCart();
      if (localItems.isEmpty) {
        _box.remove(_localCartSyncPlanKey);
        return cartItems.isNotEmpty;
      }

      final rawPlan = _box.read<List>(_localCartSyncPlanKey) ?? <dynamic>[];
      final plan = <String, Map<String, dynamic>>{};
      final ownerId = _currentCartOwnerId();
      for (final rawEntry in rawPlan) {
        if (rawEntry is Map && rawEntry['key'] != null) {
          final savedPlan = Map<String, dynamic>.from(rawEntry);
          final savedOwnerId = savedPlan['owner_id']?.toString() ?? '';
          if (ownerId.isNotEmpty && savedOwnerId == ownerId) {
            plan[rawEntry['key'].toString()] = savedPlan;
          }
        }
      }

      final currentLineKeys = <String>{};
      for (final item in localItems) {
        final pid = _cartId(item['product_id'] ?? item['product']);
        final vid = _cartId(item['variant_id'] ?? item['variant']);
        final quantity = int.tryParse(item['quantity']?.toString() ?? '1') ?? 1;
        if (pid.isEmpty || quantity <= 0) return false;

        final key = _syncLineKey(pid, vid);
        currentLineKeys.add(key);
        final existing = plan[key];
        if (existing != null) {
          final plannedQuantity = int.tryParse(
                existing['local_quantity']?.toString() ?? '',
              ) ??
              0;
          // An interrupted merge is ambiguous if the local line changed.
          if (plannedQuantity != quantity) return false;
          continue;
        }

        final baseline = _serverQuantityFor(pid, vid);
        plan[key] = {
          'key': key,
          'product_id': pid,
          'variant_id': vid,
          'local_quantity': quantity,
          'target_quantity': baseline + quantity,
          'owner_id': ownerId,
        };
      }

      for (final entry in plan.values.toList()) {
        final key = entry['key'].toString();
        if (currentLineKeys.contains(key)) continue;
        // The guest removed this line before reconciliation completed. Do not
        // add it later, and do not retain a plan that can block future syncs.
        plan.remove(key);
      }
      _writeSyncPlan(plan);

      var allSynced = true;
      for (final entry in plan.values.toList()) {
        final pid = entry['product_id'].toString();
        final vid = entry['variant_id'].toString();
        final quantity = int.tryParse(entry['local_quantity'].toString()) ?? 0;
        final target = int.tryParse(entry['target_quantity'].toString()) ?? 0;
        final current = _serverQuantityFor(pid, vid);
        if (current == target) {
          _removeSyncedLocalCartLine(
            productId: pid,
            variantId: vid,
            quantity: quantity,
          );
          plan.remove(entry['key'].toString());
          _writeSyncPlan(plan);
          continue;
        }
        if (current > target) {
          // Another same-line change may have happened on the server. A larger
          // quantity does not prove this guest line was merged; keep it for
          // review rather than silently dropping it or adding a duplicate.
          allSynced = false;
          continue;
        }

        try {
          final response =
              await BasicProvider('cart/manage?populate=*').postRequest({
            'product_id': pid,
            'variant_id': vid,
            // This endpoint increments the line quantity. Reconcile any
            // ambiguous earlier response before sending the remaining delta.
            'quantity': target - current,
          });
          if (response is Map && _hasCartItems(response)) {
            parseCartResponse(Map<String, dynamic>.from(response));
            if (_serverQuantityFor(pid, vid) == target) {
              _removeSyncedLocalCartLine(
                productId: pid,
                variantId: vid,
                quantity: quantity,
              );
              plan.remove(entry['key'].toString());
              _writeSyncPlan(plan);
            } else {
              allSynced = false;
            }
          } else {
            allSynced = false;
          }
        } catch (error) {
          allSynced = false;
          debugPrint('Guest cart line sync failed (${error.runtimeType}).');
        }
      }

      await fetchCart(useCache: false);
      return allSynced &&
          plan.isEmpty &&
          _readLocalCart().isEmpty &&
          !loadError.value &&
          cartItems.isNotEmpty;
    } catch (e) {
      debugPrint(
          'CartService.syncLocalCartToServer failed (${e.runtimeType}).');
      return false;
    } finally {
      _isSyncingLocalCart = false;
    }
  }

  bool _hasCartItems(Map<dynamic, dynamic> response) {
    final payload =
        response['data'] is Map ? response['data'] as Map : response;
    return payload['items'] is List || payload['cart_items'] is List;
  }

  String _cartId(dynamic value) {
    if (value is Map) return (value['_id'] ?? value['id'] ?? '').toString();
    return value?.toString() ?? '';
  }

  String _syncLineKey(String productId, String variantId) =>
      '$productId::$variantId';

  String _currentCartOwnerId() {
    final stored = GetStorage().read<dynamic>('userData');
    if (stored is! Map) return '';
    final nestedUser = stored['user'] ?? stored['customer'];
    final user = nestedUser is Map ? nestedUser : stored;
    final id = user['_id'] ?? user['id'] ?? user['user_id'];
    if (id != null && id.toString().isNotEmpty) return id.toString();
    final email = (user['email'] ?? user['user_email'] ?? '').toString();
    if (email.isNotEmpty) return email.trim().toLowerCase();
    return (user['mobile'] ?? user['phone'] ?? '').toString().trim();
  }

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
    } else {
      _box.write(_localCartSyncPlanKey, plan.values.toList());
    }
  }

  void _removeSyncedLocalCartLine({
    required String productId,
    required String variantId,
    required int quantity,
  }) {
    final localItems = _readLocalCart();
    final index = localItems.indexWhere((item) =>
        _cartId(item['product_id'] ?? item['product']) == productId &&
        _cartId(item['variant_id'] ?? item['variant']) == variantId);
    if (index < 0) return;

    final current =
        int.tryParse(localItems[index]['quantity']?.toString() ?? '1') ?? 1;
    final remaining = current - quantity;
    if (remaining <= 0) {
      localItems.removeAt(index);
    } else {
      localItems[index]['quantity'] = remaining;
    }
    if (localItems.isEmpty) {
      _box.remove(_localCartKey);
    } else {
      _box.write(_localCartKey, localItems);
    }
    pendingGuestCartRevision.value++;
  }

  // ══════════════════════════════════════════════════════════
  //  PARSE API RESPONSE
  // ══════════════════════════════════════════════════════════
  void parseCartResponse(Map<String, dynamic> data) {
    // Some API responses wrap the cart in `data`, while others return it at
    // the top level. Accept both formats before reading the line items/totals.
    final payload = data['data'] is Map
        ? Map<String, dynamic>.from(data['data'] as Map)
        : data;
    final rawItems = payload['items'] ?? payload['cart_items'];
    cartItems.value = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : <Map<String, dynamic>>[];

    final calculated = _calculateTotals(cartItems);
    final apiSubtotal = _parsePrice(
      payload['sub_total'] ?? payload['subtotal'] ?? payload['subTotal'],
    );
    final apiTotal = _parsePrice(payload['total'] ?? payload['grand_total']);

    // A zero/missing total is common in incomplete cart responses. Derive it
    // from the same variant prices used to render each cart line instead.
    subTotal.value = apiSubtotal > 0 ? apiSubtotal : calculated.$1;
    total.value = apiTotal > 0 ? apiTotal : calculated.$2;
  }

  double _parsePrice(dynamic value) {
    if (value is num) return value.toDouble();
    if (value == null) return 0;
    // Handles formatted API values such as "₹1,200.00" as well as numbers
    // serialized as strings.
    final normalized =
        value.toString().replaceAll(',', '').replaceAll('₹', '').trim();
    return double.tryParse(normalized) ?? 0;
  }

  (double, double) _calculateTotals(Iterable<Map<String, dynamic>> items) {
    var subtotal = 0.0;
    var total = 0.0;

    for (final item in items) {
      final quantity = _parsePrice(item['quantity']);
      final qty = quantity > 0 ? quantity : 1;
      final variantValue = item['variant'] ?? item['variant_id'];
      final variant =
          variantValue is Map ? variantValue : const <String, dynamic>{};
      final regularPrice = _parsePrice(
        variant['price'] ??
            item['regular_price'] ??
            item['unit_price'] ??
            item['price'],
      );
      final salePrice = _parsePrice(
        variant['sale_price'] ?? item['sale_price'] ?? item['unit_price'],
      );
      final effectivePrice = salePrice > 0 ? salePrice : regularPrice;

      subtotal += (regularPrice > 0 ? regularPrice : effectivePrice) * qty;
      total += effectivePrice * qty;
    }
    return (subtotal, total);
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
    final (subtotal, calculatedTotal) = _calculateTotals(cartItems);
    subTotal.value = subtotal;
    total.value = calculatedTotal;
  }

  /// Add / increment / decrement in local cart
  void _manageLocalCart({
    required String productId,
    required String variantId,
    required int quantity,
    Map<String, dynamic>? product,
  }) {
    final existingIndex = cartItems.indexWhere((item) {
      final p = item['product_id'];
      final pid = p is Map ? (p['_id'] ?? p['id'] ?? '') : p.toString();
      return pid == productId && item['variant_id'] == variantId;
    });

    if (existingIndex != -1) {
      // Update existing item quantity
      final current = Map<String, dynamic>.from(cartItems[existingIndex]);
      final newQty = ((current['quantity'] ?? 1) as int) + quantity;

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
        if (v['_id'] == variantId) {
          variantData = Map<String, dynamic>.from(v);
          break;
        }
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
    cartItems.refresh();
    pendingGuestCartRevision.value++;
  }

  /// Remove an item from local cart
  void _removeLocalCartItem({
    required String productId,
    required String variantSlug,
  }) {
    cartItems.removeWhere((item) {
      final p = item['product_id'];
      final pid = p is Map ? (p['_id'] ?? p['id'] ?? '') : p.toString();
      return pid == productId && item['variant_id'] == variantSlug;
    });

    _recalculateLocalTotals();
    _saveLocalCart();
    cartItems.refresh();
    pendingGuestCartRevision.value++;
  }
}
