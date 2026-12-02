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

    if (response.statusCode == 200 || response.statusCode == 201) {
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
      if (response.statusCode == 200 || response.statusCode == 201) {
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

  Future<Map<String, dynamic>?> sendOtp(String email, String name) async {
    try {
      final result = await _postRegister({"email": email, "name": name});
      if (result['success'] != true) {
        return null;
      }
      return result;
    } catch (e) {
      HelperFunctions().showSnackBarError('Failed to send OTP: $e');
      rethrow;
    }
  }

  /// Complete OTP-based registration with email, name, and 6-digit OTP.
  Future<Map<String, dynamic>> otpRegister(
    String email,
    String otp, {
    String? name,
  }) async {
    try {
      return await _postRegister({
        "email": email,
        "otp": otp,
        if (name != null && name.isNotEmpty) "name": name,
      });
    } catch (e) {
      HelperFunctions().showSnackBarError('Failed to verify OTP: $e');
      rethrow;
    }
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
