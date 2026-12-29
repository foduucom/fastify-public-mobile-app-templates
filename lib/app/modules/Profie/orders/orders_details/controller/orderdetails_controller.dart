import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class OrderdetailController extends GetxController with BaseController {
  var item = {}.obs;
  final id = '0'.obs;
  var isLoading = false.obs;
  var loadFailed = false.obs;
  var downloading = false.obs;

  final List<String> stages = [
    'Order Placed',
    'Processing',
    'Shipped',
    'Out for Delivery',
    'Delivered',
  ];

  @override
  Future<void> onInit() async {
    super.onInit();
    final args = Get.arguments;
    if (args is Map) {
      final initialOrder = args['order'];
      if (initialOrder is Map) {
        item.value = Map<String, dynamic>.from(initialOrder);
      }
      final rawId = args['id'] ??
          (initialOrder is Map
              ? (initialOrder['_id'] ?? initialOrder['id'])
              : null);
      if (rawId != null && rawId.toString().trim().isNotEmpty) {
        id.value = rawId.toString().trim();
      }
    }

    if (id.value != '0') {
      await OrderDetail();
    } else {
      loadFailed.value = item.isEmpty;
    }
  }

  Future<void> OrderDetail() async {
    if (isLoading.value || id.value == '0' || id.value.trim().isEmpty) return;
    try {
      isLoading.value = true;
      loadFailed.value = false;
      var response = await BasicProvider("order/${id.value}")
          .getRequest(useCache: false)
          .catchError(handleError);

      if (response == null || response is! Map || response.isEmpty) {
        loadFailed.value = item.isEmpty;
        return;
      }

      item.value = response;
    } catch (e) {
      debugPrint('Order detail fetch failed: ${e.runtimeType}');
      loadFailed.value = item.isEmpty;
    } finally {
      isLoading.value = false;
    }
  }

  /// Returns the current stage index (1-based) based on order status.
  int getCurrentStage() {
    final orderData =
        item.containsKey('data') && item['data'] is Map ? item['data'] : item;
    final status = (orderData['status'] is Map
                ? orderData['status']['name']
                : orderData['status'])
            ?.toString()
            .toLowerCase() ??
        '';
    if (status.contains('cancel') ||
        status.contains('refund') ||
        status.contains('return')) return 0;
    if (status.contains('delivered') ||
        status == 'complete' ||
        status == 'completed') return 5;
    if (status.contains('out for delivery') ||
        status.contains('out_for_delivery')) return 4;
    if (status.contains('shipped')) return 3;
    if (status.contains('processing') || status.contains('packed')) return 2;
    if (status.contains('placed') ||
        status.contains('created') ||
        status.contains('received') ||
        status.contains('confirmed') ||
        status.contains('pending')) return 1;
    return 0;
  }

  Future<void> downloadAndSavePDF(String id) async {
    if (await Permission.storage.request().isGranted) {
      try {
        downloading.value = true;

        final PermissionStatus permissionStatus =
            await Permission.storage.request();
        if (permissionStatus != PermissionStatus.granted) {
          // Handle permission denied
          return;
        }
        final url =
            'http://mern.foduu.com:3016/api/public/orders/exporttopdf/$id';
        final response = await Dio().get<List<int>>(
          url,
          options: Options(responseType: ResponseType.bytes),
        );

        final Uint8List bytes = Uint8List.fromList(response.data!);
        final appDocDir = await getExternalStorageDirectory();
        final String filePath = '/storage/emulated/0/Download/invoice_$id.pdf';
        if (appDocDir == null) {
          throw StateError('Unable to access app storage.');
        }

        // await File(filePath).writeAsBytes(bytes);

        // print(response.data);

        // Use this for iOS
        // File(filePath).writeAsBytesSync(response.data);
        var file = File(filePath).openSync(mode: FileMode.write);
        file.writeFromSync(bytes);
        // final file = File(fielPath);
        // await file.writeAsBytes(response.data ,
        //     flush: false, mode: FileMode.writeOnly);
        // await file.close();
        downloading.value = false;
        HelperFunctions()
            .showSnackBarSuccess('Invoice downloaded and saved successfully');
      } catch (e) {
        print('error inn pdf downoad ${e}');
        downloading.value = false;
        HelperFunctions().showSnackBarError('Failed to download Invoice');
      }
    } else {
      print('permission denied');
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

  Future<void> postReview(
      {required String summary, required int rating}) async {
    var form = {
      'product': id,
      'rating': rating,
      'summary': summary,
    };
    var response = await BasicProvider("public/reviews/product")
        .postRequest(form)
        .catchError(handleError);
    print('$response     $id');
    if (response == null) return;
    HelperFunctions().showSnackBarSuccess('Review Send Successfully');
  }
}
