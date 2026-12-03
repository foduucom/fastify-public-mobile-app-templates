import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:foduu_ecommerce/app/data/cookie_client_manager.dart';
import 'package:foduu_ecommerce/constants/app_exceptions.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:get/get_connect/connect.dart';

class OtpProvider extends GetConnect {
  String fetchUrl(String path) {
    return apiURL + path;
  }

  Future<Map<String, dynamic>> verifyOtp(
      {String? email,
      String? mobile,
      String? countryCode,
      required String otp}) async {
    final Map<String, dynamic> form = {"otp": otp};
    if (email != null && email.isNotEmpty) {
      form["email"] = email;
    } else if (mobile != null && mobile.isNotEmpty) {
      form["mobile"] = mobile;
      if (countryCode != null) form["country_code"] = countryCode;
    }
    final client = CookieClientManager.getClient();
    final response = await client.post(
      Uri.parse(fetchUrl("auth/verify-otp")),
      body: jsonEncode(form),
      headers: {
        "accept": "application/json",
        "access-key": ACCESS_KEY,
        "Content-Type": "application/json",
      },
    );

    // Guard against empty or non-JSON response body
    dynamic responseBody;
    if (response.body.isEmpty) {
      responseBody = {'message': 'Empty response from server'};
    } else {
      try {
        responseBody = jsonDecode(response.body);
      } catch (_) {
        responseBody = {
          'message': 'Invalid response from server: ${response.body}'
        };
      }
    }

    final succeeded = _isSuccessfulResponse(response.statusCode, responseBody);
    debugPrint(
      'POST auth/verify-otp returned ${response.statusCode} '
      '(success: $succeeded).',
    );
    if (succeeded) {
      // Return both response body and headers (for cookies)
      return {
        'body': responseBody,
        'headers': response.headers,
        'statusCode': response.statusCode,
      };
    } else if (response.statusCode == 422) {
      final errorMessage = _responseMessage(responseBody, 'Invalid OTP');
      throw FormatException(errorMessage);
    } else if (response.statusCode == 401) {
      final errorMessage =
          _responseMessage(responseBody, 'Invalid credentials');
      throw UnAuthorizedException(errorMessage);
    } else {
      final errorMessage =
          _responseMessage(responseBody, 'OTP verification failed');
      throw Exception(errorMessage);
    }
  }

  Future<Map<String, dynamic>> resendOtp(
      {String? email, String? mobile, String? countryCode}) async {
    final Map<String, dynamic> form = {};
    if (email != null && email.isNotEmpty) {
      form["email"] = email;
    } else if (mobile != null && mobile.isNotEmpty) {
      form["mobile"] = mobile;
      if (countryCode != null) form["country_code"] = countryCode;
    }
    final client = CookieClientManager.getClient();
    final response = await client.post(
      Uri.parse(fetchUrl("auth/resend-otp")),
      body: jsonEncode(form),
      headers: {
        "accept": "application/json",
        "access-key": ACCESS_KEY,
        "Content-Type": "application/json",
      },
    );

    // Guard against empty or non-JSON response body
    dynamic responseBody;
    if (response.body.isEmpty) {
      responseBody = {'message': 'Empty response from server'};
    } else {
      try {
        responseBody = jsonDecode(response.body);
      } catch (_) {
        responseBody = {
          'message': 'Invalid response from server: ${response.body}'
        };
      }
    }

    final succeeded = _isSuccessfulResponse(response.statusCode, responseBody);
    debugPrint(
      'POST auth/resend-otp returned ${response.statusCode} '
      '(success: $succeeded).',
    );
    if (succeeded) {
      return {
        'body': responseBody,
        'headers': response.headers,
        'statusCode': response.statusCode,
      };
    } else {
      final errorMessage =
          _responseMessage(responseBody, 'Failed to resend OTP');
      throw Exception(errorMessage);
    }
  }

  bool _isSuccessfulResponse(int statusCode, dynamic body) {
    if (statusCode != 200) return false;
    if (body is! Map) return false;

    final success = body['success']?.toString().trim().toLowerCase();
    if (success == 'false' || success == '0') return false;
    final status = body['status']?.toString().trim().toLowerCase();
    return status == null ||
        !{'error', 'failed', 'failure', 'false'}.contains(status);
  }

  String _responseMessage(dynamic body, String fallback) {
    if (body is Map) {
      final message = body['message'] ?? body['error'];
      if (message != null && message.toString().trim().isNotEmpty) {
        return message.toString();
      }
    }
    return fallback;
  }
}
