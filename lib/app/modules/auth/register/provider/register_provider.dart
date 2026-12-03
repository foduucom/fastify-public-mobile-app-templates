import 'dart:convert';

import 'package:foduu_ecommerce/app/data/cookie_client_manager.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';

class RegisterProvider extends GetConnect {
  String fetchUrl(String path) {
    return apiURL + path;
  }

  Future<Map<String, dynamic>> _postRegister(
    Map<String, dynamic> payload, {
    bool showError = true,
  }) async {
    final client = CookieClientManager.getClient();
    final response = await client.post(
      Uri.parse(fetchUrl("auth/register")),
      body: jsonEncode(payload),
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "access-key": ACCESS_KEY,
      },
    );
    dynamic responseBody;
    if (response.body.isNotEmpty) {
      try {
        responseBody = jsonDecode(response.body);
      } catch (_) {
        responseBody = {'message': response.body};
      }
    } else {
      responseBody = {'message': 'Empty response from server'};
    }

    final success = _isSuccessfulResponse(response.statusCode, responseBody);
    print(
      'POST auth/register returned ${response.statusCode} '
      '(success: $success, error toast enabled: $showError).',
    );
    if (success) {
      return {
        'body': responseBody,
        'headers': response.headers,
        'statusCode': response.statusCode,
        'success': true,
      };
    }

    String errorMessage = 'Registration failed';
    if (responseBody is Map) {
      errorMessage = (responseBody['message'] ??
              responseBody['data'] ??
              responseBody['error'] ??
              'Registration failed with status ${response.statusCode}')
          .toString();
    } else if (responseBody is String && responseBody.isNotEmpty) {
      errorMessage = responseBody;
    }

    if (showError) HelperFunctions().showSnackBarError(errorMessage);
    return {
      'body': responseBody,
      'headers': response.headers,
      'statusCode': response.statusCode,
      'success': false,
      'message': errorMessage,
    };
  }

  /// Send OTP to the user's email for OTP-based registration.
  Future<Map<String, dynamic>?> registerCustomer(
      Map<String, dynamic> payload) async {
    try {
      final result = await _postRegister(payload);
      return result['success'] == true ? result : null;
    } catch (e) {
      HelperFunctions().showSnackBarError('Registration failed: $e');
      rethrow;
    }
  }

  /// Returns the backend result without showing an error toast. Checkout uses
  /// this to distinguish an existing account from a failed registration and
  /// route into the configured sign-in method without a misleading error.
  Future<Map<String, dynamic>> registerCustomerResult(
    Map<String, dynamic> payload,
  ) {
    return _postRegister(payload, showError: false);
  }

  /// Phone registration is followed by the regular login OTP endpoint.
  Future<Map<String, dynamic>?> requestLoginOtp(
      Map<String, dynamic> payload) async {
    try {
      final client = CookieClientManager.getClient();
      final response = await client.post(
        Uri.parse(fetchUrl('auth/login')),
        body: jsonEncode(payload),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'access-key': ACCESS_KEY,
        },
      );
      dynamic body;
      try {
        body = jsonDecode(response.body);
      } catch (_) {
        body = {'message': response.body};
      }
      final success = _isSuccessfulResponse(response.statusCode, body);
      print(
        'POST auth/login OTP request returned ${response.statusCode} '
        '(success: $success).',
      );
      if (success) {
        return {'body': body, 'statusCode': response.statusCode};
      }
      final message = body is Map
          ? (body['message'] ?? body['error'] ?? 'Could not send OTP')
              .toString()
          : 'Could not send OTP';
      HelperFunctions().showSnackBarError(message);
      return null;
    } catch (e) {
      HelperFunctions().showSnackBarError('Could not send OTP: $e');
      return null;
    }
  }

  bool _isSuccessfulResponse(int statusCode, dynamic body) {
    if (statusCode != 200 && statusCode != 201) return false;
    if (body is! Map) return true;

    final success = body['success'];
    final normalizedSuccess = success?.toString().trim().toLowerCase();
    if (normalizedSuccess == 'false' || normalizedSuccess == '0') return false;

    final status = body['status']?.toString().trim().toLowerCase();
    if (status != null &&
        {'error', 'failed', 'failure', 'false'}.contains(status)) {
      return false;
    }

    final message =
        (body['message'] ?? body['error'])?.toString().toLowerCase();
    if (message != null &&
        (message.contains('already registered') ||
            message.contains('already exists') ||
            message.contains('already in use'))) {
      return false;
    }
    return true;
  }

  /// Register the user via password-based method (legacy/optional fallback).
  Future<Map<String, dynamic>> passwordRegister(String name, String countryCode,
      String mobile, String email, String password) async {
    try {
      return await _postRegister({
        'name': name,
        'country_code': countryCode,
        'mobile': mobile,
        'email': email,
        'password': password,
      });
    } catch (e) {
      HelperFunctions().showSnackBarError('Registration failed: $e');
      rethrow;
    }
  }
}
