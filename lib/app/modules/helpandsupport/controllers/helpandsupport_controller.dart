import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:get/get.dart';

class HelpandsupportController extends GetxController with BaseController {
  var isLoading = false.obs;
  var faqs = [].obs;
  var hasError = false.obs;
  RxInt expandedIndex = RxInt(-1);

  @override
  void onInit() {
    super.onInit();
    getFaqs();
  }

  void toggleExpansion(int index) {
    if (expandedIndex.value == index) {
      expandedIndex.value = -1;
    } else {
      expandedIndex.value = index;
    }
  }

  Future<void> getFaqs() async {
    if (isLoading.value) return;
    isLoading.value = true;
    hasError.value = false;
    try {
      var response = await BasicProvider("frontend/faq")
          .getRequest()
          .catchError(handleError);
      final List? items;
      if (response is List) {
        items = response;
      } else if (response is Map) {
        final data = response['faqs'] ?? response['docs'] ?? response['data'];
        if (data is List) {
          items = data;
        } else if (data is Map && data['docs'] is List) {
          items = data['docs'] as List;
        } else {
          items = null;
        }
      } else {
        items = null;
      }
      if (items == null) {
        hasError.value = true;
        return;
      }
      faqs.assignAll(items.whereType<Map>().map((item) =>
          Map<String, dynamic>.fromEntries(item.entries
              .where((entry) => entry.key is String)
              .map((entry) => MapEntry(entry.key as String, entry.value)))));
    } catch (e) {
      hasError.value = true;
    } finally {
      isLoading.value = false;
    }
  }
}
