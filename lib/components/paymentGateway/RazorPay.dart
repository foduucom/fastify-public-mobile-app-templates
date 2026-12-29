import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:get_storage/get_storage.dart';

class RazorPayPayment {
  final String keyId;
  late Razorpay _razorpay;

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
    } catch (e) {
      throw 'Could not open Razorpay';
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    HelperFunctions()
        .showSnackBarSuccess('Payment result received; checking order status.');
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    HelperFunctions().showSnackBarError(
        'Payment failed. Please check order status before retrying.');
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    HelperFunctions().showSnackBarError(
        'The selected external wallet did not complete payment.');
  }

  void dispose() {
    _razorpay.clear();
  }
}
