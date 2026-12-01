import 'dart:io';

import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';

class SupportTicketController extends GetxController with BaseController {
  var isLoading = false.obs;
  final loadFailed = false.obs;
  var supportTickets = [].obs;
  var pagination = {}.obs;
  final closingTicketIds = <String>{}.obs;
  bool _reloadQueued = false;

  @override
  void onInit() {
    super.onInit();
    getSupportTickets();
  }

  Future<void> getSupportTickets() async {
    if (isLoading.value) {
      _reloadQueued = true;
      return;
    }
    try {
      isLoading.value = true;
      loadFailed.value = false;
      var response = await BasicProvider("customer/support-tickets").getRequest(
          queryParams: {'page': 1, 'limit': 10}).catchError(handleError);

      List rawTickets = [];
      Map<String, dynamic> rawPagination = {};
      var recognizedResponse = false;

      if (response is List) {
        rawTickets = response;
        recognizedResponse = true;
      } else if (response is Map) {
        final ticketsData =
            response['tickets'] ?? response['data'] ?? response['docs'];
        if (ticketsData is List) {
          rawTickets = ticketsData;
          recognizedResponse = true;
        } else if (ticketsData is Map) {
          final nestedTickets = ticketsData['tickets'] ??
              ticketsData['docs'] ??
              ticketsData['data'];
          if (nestedTickets is List) {
            rawTickets = nestedTickets;
            recognizedResponse = true;
          }
          if (ticketsData['pagination'] is Map) {
            rawPagination =
                Map<String, dynamic>.from(ticketsData['pagination']);
          }
        }
        if (response['pagination'] is Map) {
          rawPagination = Map<String, dynamic>.from(response['pagination']);
        }
      }

      if (!recognizedResponse) {
        loadFailed.value = true;
      } else {
        supportTickets.assignAll(rawTickets);
        pagination.value = rawPagination;
      }
    } catch (e) {
      debugPrint('getSupportTickets error: $e');
      loadFailed.value = true;
      HelperFunctions().showSnackBarError('Failed to load support tickets');
    } finally {
      isLoading.value = false;
      if (_reloadQueued) {
        _reloadQueued = false;
        await getSupportTickets();
      }
    }
  }

  Future<bool> createSupportTicket({
    required String subject,
    required String message,
    required String priority,
    required String ticketType,
    List<File> files = const [],
  }) async {
    try {
      final Map<String, dynamic> formMap = {
        'subject': subject,
        'message': message,
        'ticket_type': ticketType.toLowerCase(),
        'priority': priority.toLowerCase(),
      };

      if (files.isNotEmpty) {
        final file = files.first;
        final name = file.path.split('/').last;
        final extension = name.split('.').last.toLowerCase();
        String mimeType = 'image/jpeg';
        if (extension == 'png') {
          mimeType = 'image/png';
        } else if (extension == 'webp') {
          mimeType = 'image/webp';
        } else if (extension == 'gif') {
          mimeType = 'image/gif';
        }

        formMap['image'] = MultipartFile(
          file,
          filename: name,
          contentType: mimeType,
        );
      }

      var form = FormData(formMap);
      var response = await BasicProvider("customer/support-tickets")
          .postRequest(form)
          .catchError(handleError);

      if (!_isSuccessfulResponse(response)) {
        HelperFunctions().showSnackBarError('Failed to create support ticket');
        return false;
      }

      HelperFunctions()
          .showSnackBarSuccess('Support ticket created successfully');
      await getSupportTickets();
      return true;
    } catch (e) {
      debugPrint('createSupportTicket error: $e');
      HelperFunctions().showSnackBarError('Failed to create support ticket');
      return false;
    }
  }

  Future<bool> closeSupportTicket(String id) async {
    final ticketId = id.trim();
    if (ticketId.isEmpty || closingTicketIds.contains(ticketId)) return false;
    closingTicketIds.add(ticketId);
    try {
      final response = await BasicProvider(
        'customer/support-tickets/${Uri.encodeComponent(ticketId)}/close',
      ).postRequest({}).catchError(handleError);
      if (!_isSuccessfulResponse(response)) {
        HelperFunctions().showSnackBarError('Failed to close support ticket');
        return false;
      }

      final index = supportTickets.indexWhere((item) =>
          item is Map &&
          (item['id'] ?? item['_id'] ?? '').toString() == ticketId);
      if (index >= 0) {
        final ticket = Map<String, dynamic>.from(supportTickets[index]);
        ticket['status'] = 'closed';
        ticket['can_reply'] = false;
        supportTickets[index] = ticket;
      }
      HelperFunctions()
          .showSnackBarSuccess('Support ticket closed successfully');
      return true;
    } catch (e) {
      debugPrint('closeSupportTicket error: $e');
      HelperFunctions().showSnackBarError('Failed to close support ticket');
      return false;
    } finally {
      closingTicketIds.remove(ticketId);
    }
  }

  bool _isSuccessfulResponse(dynamic response) {
    if (response == null) return false;
    if (response is Map) {
      if (response['success'] == false) return false;
      final status = response['status']?.toString().toLowerCase();
      if (status == 'error' || status == 'failed' || status == 'failure') {
        return false;
      }
    }
    return true;
  }
}
