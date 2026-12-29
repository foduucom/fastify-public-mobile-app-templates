import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Keeps a small, device-local list of products the customer has opened.
class RecentlyViewedProductsService {
  RecentlyViewedProductsService._() {
    _load();
  }

  static final RecentlyViewedProductsService instance =
      RecentlyViewedProductsService._();

  static const _storageKey = 'recentlyViewedProducts';
  static const maxItems = 12;

  final GetStorage _storage = GetStorage();
  final RxList<Map<String, dynamic>> products = <Map<String, dynamic>>[].obs;

  void _load() {
    final stored = _storage.read(_storageKey);
    if (stored is! List) return;

    final loaded = <Map<String, dynamic>>[];
    for (final entry in stored) {
      if (entry is! Map) continue;
      final id = (entry['id'] ?? '').toString().trim();
      final name = (entry['name'] ?? '').toString().trim();
      if (id.isEmpty ||
          name.isEmpty ||
          loaded.any((item) => item['id'] == id)) {
        continue;
      }
      loaded.add({
        'id': id,
        'name': name,
        'imageUrl': (entry['imageUrl'] ?? '').toString(),
      });
      if (loaded.length == maxItems) break;
    }
    products.assignAll(loaded);
  }

  void record(Map<String, dynamic> product) {
    final id = (product['_id'] ?? product['id'] ?? '').toString().trim();
    final name = (product['name'] ?? '').toString().trim();
    if (id.isEmpty || name.isEmpty) return;

    final image = product['imageUrl']?.toString() ?? '';
    products.removeWhere((item) => item['id'] == id);
    products.insert(0, {'id': id, 'name': name, 'imageUrl': image});
    if (products.length > maxItems) {
      products.removeRange(maxItems, products.length);
    }
    _storage.write(_storageKey, products.toList(growable: false));
  }
}
