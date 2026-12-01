import 'package:flutter/material.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import '/app/data/basic_provider.dart';
import 'package:get/get.dart';

class OrdersController extends GetxController with BaseController {
  var isLoading = false.obs;
  final loadFailed = false.obs;
  var orderList = List<dynamic>.empty().obs;
  var currentPage = 1.obs;
  var maxPage = 1.obs;
  late ScrollController scrollController;

  @override
  Future<void> onInit() async {
    super.onInit();
    scrollController = ScrollController();
    // fetchMoreCategoriesOnScroll();
    await Orders();
  }

  Future<void> Orders() async {
    if (isLoading.value) return;
    try {
      isLoading.value = true;
      loadFailed.value = false;
      var response =
          await BasicProvider("order").getRequest().catchError(handleError);

      List<dynamic>? loadedOrders;
      if (response is List) {
        loadedOrders = List<dynamic>.from(response);
      } else if (response is Map) {
        if (response["docs"] is Iterable) {
          loadedOrders = List<dynamic>.from(response["docs"]);
        } else if (response["data"] is Iterable) {
          loadedOrders = List<dynamic>.from(response["data"]);
        } else if (response["data"] is Map &&
            response["data"]["docs"] is Iterable) {
          loadedOrders = List<dynamic>.from(response["data"]["docs"]);
        }
      }

      if (loadedOrders == null) {
        loadFailed.value = true;
      } else {
        orderList.assignAll(loadedOrders);
      }
    } catch (e) {
      debugPrint('Orders error: $e');
      loadFailed.value = true;
    } finally {
      isLoading.value = false;
    }
  }

  // Future<void> fetchMoreCategoriesOnScroll() async {
  //   scrollController.addListener(() async {
  //     if (scrollController.position.pixels >=
  //         scrollController.position.maxScrollExtent - 50.0) {
  //       if (!isLoading.value && currentPage.value < maxPage.value) {
  //         currentPage(currentPage.value + 1);
  //         await Orders();
  //       }
  //     }
  //   });
  // }

  Future<void> onRefresh() async {
    currentPage.value = 1;
    maxPage.value = 1;
    await Orders();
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
