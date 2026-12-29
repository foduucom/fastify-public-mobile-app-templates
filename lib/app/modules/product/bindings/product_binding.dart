import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class ProductBinding extends Bindings {
  ProductBinding({this.productId});

  final String? productId;

  static String? resolveProductId() {
    final routeId = Get.parameters['productId']?.trim();
    if (routeId != null && routeId.isNotEmpty) return routeId;

    final arguments = Get.arguments;
    if (arguments is Map) {
      final argumentId = arguments['productId']?.toString().trim();
      if (argumentId != null && argumentId.isNotEmpty) return argumentId;
    }

    final storedId = GetStorage().read('tempProductId')?.toString().trim();
    return storedId == null || storedId.isEmpty ? null : storedId;
  }

  @override
  void dependencies() {
    final resolvedId = productId?.trim().isNotEmpty == true
        ? productId!.trim()
        : resolveProductId();
    final tag = resolvedId?.isNotEmpty == true ? resolvedId : null;

    Get.lazyPut<ProductController>(
      () => ProductController(initialProductId: resolvedId),
      tag: tag,
      fenix: true,
    );
  }
}
