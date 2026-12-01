import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Device-local product history, independent of optional backend filters.
class RecentlyViewedService extends GetxService {
  static RecentlyViewedService get to => Get.find<RecentlyViewedService>();

  static const _storageKey = 'recently_viewed_products_v1';
  final _box = GetStorage();
  final products = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    final stored = _box.read(_storageKey);
    if (stored is List) {
      products.assignAll(stored.whereType<Map>().map(
            (item) => Map<String, dynamic>.from(item),
          ));
    }
  }

  Future<void> record(Map<String, dynamic> product) async {
    final id = (product['_id'] ?? product['id'] ?? '').toString().trim();
    if (id.isEmpty) return;

    // Persist only the fields needed to recognize and reopen the viewed item.
    final entry = <String, dynamic>{
      '_id': id,
      'name': (product['name'] ?? product['title'] ?? '').toString(),
      'featured_image': product['featured_image'],
      'slug': (product['slug'] ?? '').toString(),
      'viewed_at': DateTime.now().toIso8601String(),
    };
    products
        .removeWhere((item) => (item['_id'] ?? item['id']).toString() == id);
    products.insert(0, entry);
    if (products.length > 20) products.removeRange(20, products.length);
    try {
      await _box.write(_storageKey, products.toList());
    } catch (error) {
      Get.log('Could not persist recently viewed products: $error');
    }
  }

  Future<void> clear() async {
    products.clear();
    try {
      await _box.remove(_storageKey);
    } catch (error) {
      Get.log('Could not clear recently viewed products: $error');
    }
  }
}
