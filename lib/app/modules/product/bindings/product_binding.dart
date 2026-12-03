import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:get/get.dart';

class ProductBinding extends Bindings {
  @override
  void dependencies() {
    final routeProductId = Get.parameters['productId']?.toString();
    final arguments = Get.arguments;
    final argumentProductId =
        arguments is Map ? arguments['productId']?.toString() : null;
    final productTag = routeProductId?.trim().isNotEmpty == true
        ? routeProductId
        : argumentProductId;
    final tag = productTag?.trim();
    final normalizedTag = tag == null || tag.isEmpty ? null : tag;

    // A detail route can be opened above another detail route. Keep each
    // controller isolated by product ID, while making repeated bindings for
    // the same route safe during hot reload/re-entry.
    if (!Get.isRegistered<ProductController>(tag: normalizedTag)) {
      Get.lazyPut<ProductController>(
        () => ProductController(),
        fenix: true,
        tag: normalizedTag,
      );
    }
  }
}
