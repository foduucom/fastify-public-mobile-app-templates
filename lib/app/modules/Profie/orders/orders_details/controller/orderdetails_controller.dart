import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import '/app/data/basic_provider.dart';
import '/constants/helper_functions.dart';
import 'package:get/get.dart';

class OrderdetailController extends GetxController with BaseController {
  var item = {}.obs;
  final id = '0'.obs;
  var isLoading = false.obs;
  final fetchFailed = false.obs;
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
      final order = args['order'];
      if (order is Map) {
        item.value = Map<String, dynamic>.from(order);
      }
      final rawId =
          args['id'] ?? (order is Map ? (order['_id'] ?? order['id']) : null);
      if (rawId != null && rawId.toString().isNotEmpty) {
        id.value = rawId.toString();
      }
    }

    if (id.value != '0') await fetchOrderDetail();
  }

  Future<void> fetchOrderDetail() async {
    if (isLoading.value) return;
    try {
      isLoading.value = true;
      fetchFailed.value = false;
      var response = await BasicProvider("order/$id")
          .getRequest(useCache: false)
          .catchError(handleError);

      if (response is! Map || response.isEmpty) {
        fetchFailed.value = true;
        return;
      }

      item.value = response;
    } catch (e) {
      print('Error in OrderDetail: $e');
      fetchFailed.value = true;
    } finally {
      isLoading.value = false;
    }
  }

  /// Returns the current fulfillment stage (1-based), or 0 when unknown.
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
    if (status.contains('processing')) return 2;
    if (status.contains('placed') ||
        status.contains('created') ||
        status.contains('received') ||
        status.contains('confirmed')) return 1;
    return 0;
  }

  Future<void> downloadAndSavePDF(String id) async {
    if (downloading.value) return;
    final orderData =
        item.containsKey('data') && item['data'] is Map ? item['data'] : item;
    final paymentMethod =
        (orderData['payment_method'] ?? '').toString().trim().toLowerCase();
    final paymentStatus =
        (orderData['payment_status'] ?? '').toString().trim().toLowerCase();
    if (['cod', 'cash'].contains(paymentMethod) &&
        !['paid', 'success', 'completed'].contains(paymentStatus)) {
      HelperFunctions().showSnackBarError(
          'Invoice will be available after payment is completed on delivery.');
      return;
    }
    if (id.trim().isEmpty) {
      HelperFunctions().showSnackBarError('Order reference is unavailable.');
      return;
    }

    final provider = BasicProvider(
      'order/${Uri.encodeComponent(id.trim())}/invoice',
    );
    try {
      downloading.value = true;
      final response = await Dio().get<List<int>>(
        provider.fetchUrl(),
        options: Options(
          responseType: ResponseType.bytes,
          headers: provider.headerType(),
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 45),
        ),
      );
      final responseBytes = response.data;
      if (responseBytes == null || responseBytes.isEmpty) {
        throw StateError('The invoice response was empty.');
      }
      final isPdf = responseBytes.length >= 5 &&
          responseBytes[0] == 0x25 && // %
          responseBytes[1] == 0x50 && // P
          responseBytes[2] == 0x44 && // D
          responseBytes[3] == 0x46 && // F
          responseBytes[4] == 0x2d; // -
      if (!isPdf) {
        throw const FormatException('The invoice response is not a PDF.');
      }

      final directory = await getApplicationDocumentsDirectory();
      final safeId = id.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final file = File('${directory.path}/invoice_$safeId.pdf');
      await file.writeAsBytes(Uint8List.fromList(responseBytes), flush: true);

      final openResult = await OpenFilex.open(file.path);
      if (openResult.type == ResultType.done) {
        HelperFunctions().showSnackBarSuccess('Invoice downloaded and opened.');
      } else {
        HelperFunctions().showSnackBarSuccess(
          'Invoice saved in app storage. ${openResult.message}',
        );
      }
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final contentType =
          error.response?.headers.value('content-type') ?? 'unknown';
      final endpoint = Uri.tryParse(provider.fetchUrl())?.pathSegments;
      final safeEndpoint = endpoint == null || endpoint.isEmpty
          ? 'invoice endpoint'
          : endpoint.take(endpoint.length - 1).join('/');
      debugPrint(
        'Invoice download failed: status=$status endpoint=/$safeEndpoint contentType=$contentType type=${error.type}',
      );

      final message = switch (status) {
        401 || 403 => 'Please sign in again to download this invoice.',
        404 =>
          'We couldn’t retrieve the invoice. Please try again later or contact support if this continues.',
        _ => 'Invoice download failed. Check your connection and try again.',
      };
      HelperFunctions().showSnackBarError(message);
    } on FormatException catch (error) {
      debugPrint('Invoice download rejected: ${error.message}');
      HelperFunctions().showSnackBarError(
          'The server response was not a valid PDF. Please try again later.');
    } catch (error) {
      debugPrint('Invoice download failed: ${error.runtimeType}');
      HelperFunctions().showSnackBarError(
          'Invoice could not be saved. Check device storage and try again.');
    } finally {
      downloading.value = false;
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
    if (response == null) return;
    HelperFunctions().showSnackBarSuccess('Review Send Successfully');
  }
}
