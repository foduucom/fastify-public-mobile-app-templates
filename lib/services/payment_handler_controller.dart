import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart'; // Assuming this package is used
import 'package:foddu/services/payment_service.dart';
import 'package:foddu/constants/helper_functions.dart';
import 'package:foddu/app/routes/app_pages.dart'; // For navigation
import 'package:get_storage/get_storage.dart';
import 'package:foddu/app/modules/auth/auth_details.dart';

class PaymentHandlerController extends GetxController {
  // These would typically be passed to this controller when initiating the payment
  // For example, from your checkout screen or order creation process.
  String? _currentOrderId;
  String? _currentPaymentIntentId; // This is Razorpay's order_id

  late Razorpay _razorpay;

  @override
  void onInit() {
    super.onInit();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handleRazorpayPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handleRazorpayPaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleRazorpayExternalWallet);
  }

  // Call this method to set the order details before initiating Razorpay
  void setOrderDetails(String orderId, String paymentIntentId) {
    _currentOrderId = orderId;
    _currentPaymentIntentId = paymentIntentId;
  }

  // Method to open Razorpay checkout with dynamic keyId
  void openRazorpayCheckout(
      String keyId, double amountInPaisa, String description) {
    if (_currentOrderId == null || _currentPaymentIntentId == null) {
      HelperFunctions()
          .showSnackBarError('Order details not set. Cannot initiate payment.');
      return;
    }

    final box = GetStorage();
    final String storeName = box.read('store_name') ?? 'My Watch';

    final user = AuthDetails.getUserDetails();
    final String userMobile =
        (user != null ? (user['mobile'] ?? user['phone'] ?? '') : '')
            .toString();
    final String userEmail =
        (user != null ? (user['email'] ?? '') : '').toString();

    var options = {
      'key': keyId, // Use the dynamically provided keyId
      'amount': amountInPaisa, // in paisa
      'name': storeName,
      'description': description,
      'order_id':
          _currentPaymentIntentId, // This is the Razorpay Order ID from your backend
      'prefill': {
        'contact': userMobile,
        'email': userEmail,
      },
      'external': {
        'wallets': ['paytm']
      }
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      debugPrint('Razorpay could not open (${e.runtimeType}).');
      HelperFunctions()
          .showSnackBarError('Error initiating payment. Please try again.');
    }
  }

  void _handleRazorpayPaymentSuccess(PaymentSuccessResponse response) async {
    if (_currentOrderId == null || _currentPaymentIntentId == null) {
      HelperFunctions()
          .showSnackBarError('Payment context missing. Please try again.');
      return;
    }

    final String? paymentId = response.paymentId;
    final String? razorpaySignature = response.signature;

    if (paymentId != null && razorpaySignature != null) {
      HelperFunctions().showOverlayLoader();
      try {
        final confirmation = await PaymentService.to.confirmPayment(
          orderId: _currentOrderId!,
          paymentIntentId: _currentPaymentIntentId!,
          paymentId: paymentId,
          razorpaySignature: razorpaySignature,
        );

        HelperFunctions().hideOverlayLoader();
        if (confirmation == null) return;

        // The order screen is reached only after server confirmation.
        Get.offAllNamed(Routes.ORDERSUCCESS, arguments: _currentOrderId);
      } catch (e) {
        HelperFunctions().hideOverlayLoader();
        debugPrint('Razorpay confirmation failed (${e.runtimeType}).');
        HelperFunctions().showSnackBarError(
          'Payment status could not be confirmed. Check Orders before retrying.',
        );
      }
    } else {
      HelperFunctions()
          .showSnackBarError('Missing payment details from Razorpay.');
      Get.offAllNamed(Routes.ORDERSUCCESS, arguments: _currentOrderId);
    }
  }

  void _handleRazorpayPaymentError(PaymentFailureResponse response) {
    HelperFunctions().hideOverlayLoader();
    HelperFunctions().showSnackBarError(response.code == 2
        ? 'Payment was cancelled. Check the order status before retrying.'
        : 'Payment failed. Check Orders before retrying.');
    // Navigation to failure page removed. UI will remain on the checkout screen allowing the user to retry.
  }

  void _handleRazorpayExternalWallet(ExternalWalletResponse response) {
    HelperFunctions().hideOverlayLoader();
    HelperFunctions().showSnackBarError(
        'The external wallet did not complete payment. Check Orders before retrying.');
    // Handle external wallet specific logic if needed
  }

  @override
  void onClose() {
    _razorpay.clear(); // Important: clear listeners to prevent memory leaks
    super.onClose();
  }
}
