import 'dart:async';
import 'package:get_storage/get_storage.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

class RazorPayPayment {
  final String keyId;
  late Razorpay _razorpay;
  Completer<void>? _paymentResult;

  RazorPayPayment({required this.keyId}) {
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  Future<void> processPayment({
    required double amount,
    Map<String, dynamic>? metadata,
  }) async {
    if (_paymentResult != null && !_paymentResult!.isCompleted) {
      throw StateError('A Razorpay payment is already in progress.');
    }
    final completer = Completer<void>();
    _paymentResult = completer;

    var options = {
      'key': keyId,
      'amount': (amount * 100).toInt(), // Amount in paise
      'name': GetStorage().read('store_name') ?? 'My Watch',
      'description': 'Order Payment',
      'prefill': {
        'contact': metadata?['user_phone'] ?? '',
        'email': metadata?['user_email'] ?? '',
      },
      'external': {
        'wallets': ['paytm']
      },
      'notes': {
        'order_id': metadata?['_id'] ?? '',
      }
    };

    try {
      _razorpay.open(options);
      await completer.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () => throw TimeoutException(
          'Payment confirmation timed out. Check your orders before retrying.',
        ),
      );
    } catch (e) {
      print('Error opening Razorpay: $e');
      rethrow;
    } finally {
      _paymentResult = null;
      dispose();
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    print('Razorpay Success: ${response.paymentId}');
    final result = _paymentResult;
    if (result != null && !result.isCompleted) result.complete();
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    print('Razorpay Error: ${response.code} - ${response.message}');
    final message = response.code == Razorpay.PAYMENT_CANCELLED
        ? 'Payment was cancelled'
        : 'Payment failed: ${response.message ?? 'Please try again'}';
    final result = _paymentResult;
    if (result != null && !result.isCompleted) {
      result.completeError(Exception(message));
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    print('Razorpay External Wallet: ${response.walletName}');
  }

  void dispose() {
    _razorpay.clear();
  }
}
