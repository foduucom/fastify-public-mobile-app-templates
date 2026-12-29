import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:get/get.dart';

class AboutusController extends GetxController with BaseController {
  var aboutUsDetials = "".obs;
  final isLoading = false.obs;
  final hasError = false.obs;
  @override
  void onInit() async {
    super.onInit();
    await aboutUsContetn();
  }

  Future<void> aboutUsContetn() async {
    isLoading.value = true;
    hasError.value = false;
    try {
      final response = await BasicProvider("page/about")
          .getRequest()
          .catchError(handleError);
      if (response == null || response is! Map) {
        hasError.value = true;
        return;
      }
      final content = response["content"];
      aboutUsDetials.value = content?.toString() ?? '';
      hasError.value = aboutUsDetials.value.trim().isEmpty;
    } catch (_) {
      hasError.value = true;
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onReady() {
    super.onReady();
  }

  @override
  void onClose() {
    super.onClose();
  }
}
