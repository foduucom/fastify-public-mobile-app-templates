import 'dart:async';
import 'dart:convert';

import 'package:foduu_ecommerce/components/dialogs/out_of_stock_sheet.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/constants/app_exceptions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:foduu_ecommerce/helpers/dialog_helper.dart';
import '../widgets/paypal_view.dart';
import '/app/routes/app_pages.dart';
import '/app/routes/auth_navigation.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import '/app/data/basic_provider.dart';
import '/constants/helper_functions.dart';
import '/app/modules/cart/controllers/cart_controller.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '/components/paymentGateway/Stripe.dart';
import '/components/paymentGateway/PhonePe.dart';
import '/components/paymentGateway/COD.dart';
import '/components/paymentGateway/RazorPay.dart';
import '/app/modules/address/controllers/address_list_controller.dart';
import '/app/modules/auth/auth_details.dart';
import '/app/modules/auth/auth_phone_helper.dart';
import '/app/modules/auth/auth_settings_helper.dart';
import '/app/modules/auth/login/provider/login_provider.dart';
import '/app/modules/auth/register/provider/register_provider.dart';
import '/app/data/models/region_model.dart';
import '/app/data/services/region_service.dart';
import '/app/modules/address/widgets/region_picker_sheet.dart';
import '/core/config/app_config.dart';

/// 'SANDBOX' for testing, 'PRODUCTION' for a real release build.
const String kPhonePeEnvironment = 'SANDBOX';

/// Custom URL scheme PhonePe uses to redirect back into this app.
/// Placeholder — must be unique per deployed app and match the scheme
/// registered in AndroidManifest.xml / Info.plist.
const String kPhonePeAppScheme = 'foduuecommerceapp2';

class CheckOutController extends GetxController with BaseController {
  final guestCheckoutFormKey = GlobalKey<FormState>();
  final guestDeliveryFormKey = GlobalKey<FormState>();
  final guestNameController = TextEditingController();
  final guestEmailController = TextEditingController();
  final guestMobileController = TextEditingController();
  final guestStreetController = TextEditingController();
  final guestLandmarkController = TextEditingController();
  final guestCityController = TextEditingController();
  final guestPostalCodeController = TextEditingController();
  final guestPasswordController = TextEditingController();
  final guestConfirmPasswordController = TextEditingController();
  final isGuestPasswordVisible = false.obs;
  final isGuestConfirmPasswordVisible = false.obs;
  final guestPhoneCountryCode = '91'.obs;
  final guestPhoneCountryIso = 'IN'.obs;
  final guestSelectedCountry = <String, dynamic>{}.obs;
  final guestSelectedState = <String, dynamic>{}.obs;
  final guestTermsAccepted = false.obs;
  final hasTriedGuestCheckout = false.obs;
  final hasTriedGuestDelivery = false.obs;
  final guestAuthType = ''.obs;
  final guestAuthReady = false.obs;
  final guestAuthAvailable = false.obs;
  final isGuestCountryLoading = true.obs;
  final isGuestRegistrationInProgress = false.obs;
  final isSavingGuestAddress = false.obs;
  final bool isGuestCheckoutFlow = !AuthDetails.isUserLogin();
  bool get isGuestCheckoutAllowed => AppConfig.instance.isGuestCheckoutEnabled;
  bool get isGuestCheckoutActive =>
      isGuestCheckoutFlow && isGuestCheckoutAllowed;
  String? _guestAddressId;
  static const String _pendingOrderStorageKey = 'checkout_pending_order';
  Map<String, dynamic>? _pendingOrderResponse;
  String _pendingOrderId = '';
  String _pendingOrderNo = '';
  String _pendingPaymentMethod = '';
  double _pendingPaymentAmount = 0;
  double _pendingCodAmount = 0;
  bool _pendingCodPrepayment = false;
  bool get hasPendingOrder => _pendingOrderId.isNotEmpty;
  bool get canRetryPendingPayment => _pendingOrderResponse != null;

  // ── Observable state ──────────────────────────────────────────────────
  var deliveryOption = {}.obs;
  RxInt selectedIndex = 0.obs;
  var paymentOptions = [].obs;
  //var selectedAddress = "".obs;
  var savedCards = <String>[].obs;
  var selectedCardIndex = 0.obs;

  /// Holds the name of the secondary gateway chosen for COD prepayment
  /// (e.g. "stripe", "razorpay"). Empty when not applicable.
  var secondaryPaymentGateway = ''.obs;
  var isPaymentLoading = true.obs;
  final isCreatingOrder = false.obs;
  final isCheckoutProcessing = false.obs;
  final isRefreshingAccountState = false.obs;
  final isCheckoutReady = false.obs;
  final isPreparingCheckout = false.obs;

  // Add these to CheckOutController
  var selectedAddressString = "".obs; // For displaying in UI
  var selectedAddressData = {}.obs; // For storing the full address object

  var isEditingAddress = false.obs;
  var tempAddress = "".obs;

  // Method to load selected address from AddressListController
  // In CheckOutController, make sure loadSelectedAddress is properly setting selectedAddressData
  void loadSelectedAddress() {
    print('Loading selected address...'); // Debug print

    if (Get.isRegistered<AddressListController>()) {
      final addressController = Get.find<AddressListController>();
      final int selectedAddrIndex = addressController.selectAddress.value;

      print('Selected index: $selectedAddrIndex');
      print('Address list length: ${addressController.userAddressList.length}');

      if (addressController.userAddressList.isNotEmpty &&
          selectedAddrIndex < addressController.userAddressList.length) {
        // Store the full address data
        final addressData =
            addressController.userAddressList[selectedAddrIndex];
        print('Address data type: ${addressData.runtimeType}');
        print('Address data: $addressData');

        // Make sure we're storing it as a Map
        if (addressData is Map) {
          selectedAddressData.value = Map.from(addressData);
        } else if (addressData is Map<String, dynamic>) {
          selectedAddressData.value = addressData;
        } else {
          print('Error: addressData is not a Map');
          selectedAddressData.value = {};
        }

        final userAddress = selectedAddressData.value;

        // Build the full address string
        String fullAddress = "";

        // Add name if exists
        if (userAddress['name'] != null &&
            userAddress['name'].toString().isNotEmpty) {
          fullAddress = userAddress['name'].toString().capitalizeFirst ?? '';
        }

        // Add street and landmark
        List<String> addressParts = [];
        if (userAddress['street'] != null &&
            userAddress['street'].toString().isNotEmpty) {
          addressParts.add(userAddress['street']);
        }
        if (userAddress['landmark'] != null &&
            userAddress['landmark'].toString().isNotEmpty) {
          addressParts.add(userAddress['landmark']);
        }

        if (addressParts.isNotEmpty) {
          if (fullAddress.isNotEmpty) fullAddress += ", ";
          fullAddress += addressParts.join(', ');
        }

        // Add state and country
        List<String> locationParts = [];
        if (userAddress['state'] != null &&
            userAddress['state'] is Map &&
            userAddress['state']['name'] != null) {
          locationParts.add(userAddress['state']['name']);
        }
        if (userAddress['country'] != null &&
            userAddress['country'] is Map &&
            userAddress['country']['name'] != null) {
          locationParts.add(userAddress['country']['name']);
        }

        if (locationParts.isNotEmpty) {
          if (fullAddress.isNotEmpty) fullAddress += ", ";
          fullAddress += locationParts.join(', ');
        }

        // Add postal code/pincode
        if (userAddress['postal_code'] != null &&
            userAddress['postal_code'].toString().isNotEmpty) {
          if (fullAddress.isNotEmpty) fullAddress += " - ";
          fullAddress += userAddress['postal_code'];
        } else if (userAddress['pincode'] != null &&
            userAddress['pincode'].toString().isNotEmpty) {
          if (fullAddress.isNotEmpty) fullAddress += " - ";
          fullAddress += userAddress['pincode'];
        }

        selectedAddressString.value = fullAddress;
        print('Full address string: $fullAddress');
      } else {
        print('No address found');
        selectedAddressData.value = {};
        selectedAddressString.value = "";
      }
    } else {
      print('AddressListController not registered');
    }
  }

  void refreshAddress() {
    loadSelectedAddress();
  }

  void updateAddressFromForm(Map<String, dynamic> updatedAddress) {
    selectedAddressData.value = updatedAddress;
    loadSelectedAddress(); // This will rebuild the display string
  }

  final box = GetStorage();
  final CartController cartController = Get.find<CartController>();

  // ── Payment configuration ─────────────────────────────────────────────
  /// Static defaults; updated at runtime from the `payment-methods` API.
  Map paymentConfig = {};

  /// Registry mapping gateway key → display info.
  static const List<Map<String, String>> _gatewayRegistry = [
    {"name": "stripe", "method": "Stripe", "image": "assets/icon/wallet.svg"},
    {
      "name": "phonepe",
      "method": "PhonePe",
      "image": "assets/icon/banking.svg"
    },
    {
      "name": "razorpay",
      "method": "Razorpay",
      "image": "assets/icon/wallet.svg"
    },
    {"name": "paypal", "method": "PayPal", "image": "assets/icon/wallet.svg"},
    {
      "name": "cod",
      "method": "Cash On Delivery",
      "image": "assets/icon/cashone.svg"
    },
  ];

  // ── Lifecycle ─────────────────────────────────────────────────────────

  Worker? _authWorker;
  Timer? _addressListenerTimer;
  AddressListController? _addressListenerController;
  final List<Worker> _addressWorkers = [];

  @override
  void onInit() async {
    super.onInit();
    final savedPendingOrder = box.read(_pendingOrderStorageKey);
    if (savedPendingOrder is Map) {
      _pendingOrderId = (savedPendingOrder['id'] ?? '').toString();
      _pendingOrderNo = (savedPendingOrder['order_no'] ?? '').toString();
    }
    // Install this before the first awaits so a fast guest sign-in cannot
    // complete before Checkout starts listening for the account transition.
    _authWorker = ever<bool>(AuthDetails.loggedIn, (loggedIn) {
      if (loggedIn && !isClosed) unawaited(_refreshCheckoutAccountState());
    });
    if (isGuestCheckoutActive) {
      unawaited(_refreshGuestAuthSettings());
      unawaited(_selectDefaultGuestCountry());
    }
    await getPaymentOption();
    if (isClosed) return;
    // Synchronize latest cart status (server for logged-in, local for guest)
    await CartService.to.fetchCart(useCache: false);
    if (isClosed) return;
    // Use a short delay to ensure AddressListController has loaded data
    _addressListenerTimer = Timer(const Duration(milliseconds: 100), () {
      _attachAddressListeners();
      loadSelectedAddress();
    });
    isCheckoutReady.value = true;

    // Cover a login that completed while the controller was loading.
    if (AuthDetails.isUserLogin()) await _refreshCheckoutAccountState();
  }

  Future<void> _refreshCheckoutAccountState() async {
    if (isClosed || isRefreshingAccountState.value) return;
    isRefreshingAccountState.value = true;
    try {
      final addressController = Get.isRegistered<AddressListController>()
          ? Get.find<AddressListController>()
          : Get.put(AddressListController());
      _attachAddressListeners();
      await addressController.refreshAddresses();
      if (isClosed || !AuthDetails.isUserLogin()) return;
      loadSelectedAddress();
      await CartService.to.fetchCart(useCache: false);
      if (isClosed || !AuthDetails.isUserLogin()) return;
      await getPaymentOption();
    } catch (error) {
      debugPrint('Checkout account refresh failed: $error');
    } finally {
      if (!isClosed) isRefreshingAccountState.value = false;
    }
  }

  void _attachAddressListeners() {
    if (Get.isRegistered<AddressListController>()) {
      final addressController = Get.find<AddressListController>();
      if (identical(_addressListenerController, addressController)) return;

      _disposeAddressListeners();
      _addressListenerController = addressController;
      _addressWorkers
        ..add(
            ever(addressController.selectAddress, (_) => loadSelectedAddress()))
        ..add(ever(
            addressController.userAddressList, (_) => loadSelectedAddress()));
    }
  }

  void _disposeAddressListeners() {
    for (final worker in _addressWorkers) {
      worker.dispose();
    }
    _addressWorkers.clear();
    _addressListenerController = null;
  }

  Future<void> startGuestCheckoutRegistration() async {
    if (isGuestRegistrationInProgress.value) return;
    if (!isGuestCheckoutAllowed) {
      openLoginForCheckout();
      return;
    }
    if (!isGuestCheckoutActive || AuthDetails.isUserLogin()) {
      await processOrder();
      return;
    }
    if (!guestAuthReady.value) {
      HelperFunctions().showSnackBarError(
        'Authentication settings are still loading. Please try again.',
      );
      return;
    }
    if (!guestAuthAvailable.value) {
      HelperFunctions().showSnackBarError(
        'Customer registration is unavailable for this store right now.',
      );
      return;
    }
    hasTriedGuestCheckout.value = true;
    if (!(guestCheckoutFormKey.currentState?.validate() ?? false)) return;
    if (!guestTermsAccepted.value) {
      HelperFunctions().showSnackBarError(
        'Please accept the Terms and Privacy Policy to create your account.',
      );
      return;
    }
    if (CartService.to.pendingGuestCartCount == 0) {
      HelperFunctions().showSnackBarError(
        'Your cart is empty. Add products before checkout.',
      );
      return;
    }

    isGuestRegistrationInProgress.value = true;
    try {
      final name = guestNameController.text.trim();
      final email = guestEmailController.text.trim();
      final authType = guestAuthType.value;

      if (authType == 'mobile_otp') {
        final phone = AuthPhoneHelper.parseNationalNumber(
          number: guestMobileController.text,
          countryCode: guestPhoneCountryCode.value,
          countryIsoCode: guestPhoneCountryIso.value,
        );
        if (phone == null) {
          HelperFunctions().showSnackBarError(
            'Enter a valid mobile number with its country code.',
          );
          return;
        }
        final registrationResult =
            await RegisterProvider().registerCustomerResult({
          'name': name,
          'mobile': phone.number,
          'country_code': phone.countryCode.replaceAll(RegExp(r'[^0-9]'), ''),
        });
        final existingAccount =
            _isExistingAccountRegistration(registrationResult);
        debugPrint(
          'Guest checkout registration result: mode=$authType, '
          'status=${registrationResult['statusCode']}, '
          'success=${registrationResult['success'] == true}, '
          'existingAccount=$existingAccount.',
        );
        if (registrationResult['success'] != true && !existingAccount) {
          _showRegistrationFailure(registrationResult);
          return;
        }
        final otpResult = await RegisterProvider().requestLoginOtp({
          'mobile': phone.number,
          'country_code': phone.countryCode.replaceAll(RegExp(r'[^0-9]'), ''),
        });
        if (otpResult == null) return;

        Get.toNamed(Routes.OTP, arguments: {
          'email': '',
          'mobile': phone.number,
          'country_code': phone.countryCode.replaceAll(RegExp(r'[^0-9]'), ''),
          'name': name,
          'context': 'login',
          'redirectRoute': Routes.CHECKOUT,
        });
        HelperFunctions().showSnackBarSuccess(
          existingAccount
              ? 'Account found. Sign-in code sent to your phone.'
              : 'Verification code sent to your phone.',
        );
        return;
      }

      final registrationPayload = <String, dynamic>{
        'name': name,
        'email': email,
      };
      if (authType == 'password') {
        registrationPayload['password'] = guestPasswordController.text;
      }
      final registerResult =
          await RegisterProvider().registerCustomerResult(registrationPayload);
      final existingAccount = _isExistingAccountRegistration(registerResult);
      debugPrint(
        'Guest checkout registration result: mode=$authType, '
        'status=${registerResult['statusCode']}, '
        'success=${registerResult['success'] == true}, '
        'existingAccount=$existingAccount.',
      );

      if (authType == 'password') {
        if (registerResult['success'] != true) {
          if (_isExistingAccountRegistration(registerResult)) {
            openLoginForCheckout(email: email);
            HelperFunctions().showSnackBarSuccess(
              'This email already has an account. Sign in to continue.',
            );
          } else {
            _showRegistrationFailure(registerResult);
          }
          return;
        }
        await _signInNewGuestAccount(email, guestPasswordController.text);
        return;
      }

      if (registerResult['success'] != true) {
        if (!existingAccount) {
          _showRegistrationFailure(registerResult);
          return;
        }
        final otpResult =
            await RegisterProvider().requestLoginOtp({'email': email});
        if (otpResult == null) return;
        Get.toNamed(Routes.OTP, arguments: {
          'email': email,
          'mobile': '',
          'name': name,
          'context': 'login',
          'redirectRoute': Routes.CHECKOUT,
        });
        HelperFunctions().showSnackBarSuccess(
          'Account found. Sign-in code sent to your email.',
        );
        return;
      }

      Get.toNamed(Routes.OTP, arguments: {
        'email': email,
        'mobile': '',
        'name': name,
        'context': 'register',
        'redirectRoute': Routes.CHECKOUT,
      });
      HelperFunctions().showSnackBarSuccess(
        'Verification code sent to your email.',
      );
    } catch (error) {
      debugPrint('Guest checkout registration failed: $error');
      HelperFunctions().showSnackBarError(
        'Could not continue checkout. Please review your details and try again.',
      );
    } finally {
      isGuestRegistrationInProgress.value = false;
    }
  }

  bool _isExistingAccountRegistration(Map<String, dynamic> result) {
    final status = int.tryParse(result['statusCode']?.toString() ?? '');
    final rawMessage = result['message'] ??
        (result['body'] is Map
            ? ((result['body'] as Map)['message'] ??
                (result['body'] as Map)['error'] ??
                (result['body'] as Map)['data'])
            : result['body']);
    final message = rawMessage?.toString().toLowerCase() ?? '';
    return status == 409 ||
        message.contains('already registered') ||
        message.contains('already exists') ||
        message.contains('already in use');
  }

  void _showRegistrationFailure(Map<String, dynamic> result) {
    final rawMessage = result['message'] ??
        (result['body'] is Map
            ? ((result['body'] as Map)['message'] ??
                (result['body'] as Map)['error'] ??
                (result['body'] as Map)['data'])
            : result['body']);
    final message = rawMessage?.toString().trim() ?? '';
    HelperFunctions().showSnackBarError(message.isNotEmpty
        ? message
        : 'Could not create your account. Please try again.');
  }

  Future<void> _signInNewGuestAccount(String email, String password) async {
    final deviceDetails = await HelperFunctions.getDeviceDetails().catchError(
      (_) => <String, dynamic>{
        'device_type': 'unknown',
        'device_model': 'unknown',
        'os_version': 'unknown',
      },
    );
    final response = await LoginProvider().sendLoginRequest({
      'email': email,
      'password': password,
      'device_details': deviceDetails,
    });
    final statusCode = response['statusCode'];
    dynamic responseBody = response['body'];
    if (responseBody is String) {
      try {
        responseBody = jsonDecode(responseBody);
      } catch (_) {
        responseBody = null;
      }
    }
    if ((statusCode != 200 && statusCode != 201) || responseBody is! Map) {
      final message = responseBody is Map
          ? (responseBody['message'] ?? responseBody['data'])?.toString()
          : null;
      HelperFunctions().showSnackBarError(
        message?.isNotEmpty == true
            ? message!
            : 'Account created, but sign-in did not complete. Please try again.',
      );
      return;
    }

    AuthDetails.saveLoginResponse(responseBody);
    if (!AuthDetails.isUserLogin() || AuthDetails.getToken() == null) {
      AuthDetails.box.write('isLogin', false);
      AuthDetails.box.remove('token');
      AuthDetails.box.remove('tokenExpiry');
      AuthDetails.box.remove('userData');
      HelperFunctions().showSnackBarError(
        'The server did not return a sign-in session. Please try again.',
      );
      return;
    }

    guestPasswordController.clear();
    await AuthDetails().updateUserDetailsFromServer();
    if (!AuthDetails.isUserLogin()) return;
    await _refreshCheckoutAccountState();
    if (!AuthDetails.isUserLogin()) return;
    await _ensureServerCartReady();
  }

  Future<bool> _ensureServerCartReady() async {
    if (!AuthDetails.isUserLogin()) return false;
    if (CartService.to.pendingGuestCartCount > 0) {
      final synced = await CartService.to.syncLocalCartToServer();
      if (!synced) {
        HelperFunctions().showSnackBarError(
          'Some cart items could not be synced. Your saved cart is intact; retry checkout.',
        );
        return false;
      }
    } else {
      await CartService.to.fetchCart(useCache: false);
    }
    if (CartService.to.loadError.value) {
      HelperFunctions().showSnackBarError(
        'Could not verify your server cart. Please try again.',
      );
      return false;
    }
    if (CartService.to.cartItems.isEmpty) {
      HelperFunctions().showSnackBarError(
        'The server cart is empty. Your saved guest cart has not been removed.',
      );
      return false;
    }
    return true;
  }

  Future<String?> _extractAddressId(dynamic value) async {
    if (value is Map) {
      for (final key in const ['_id', 'id', 'address_id']) {
        final candidate = value[key]?.toString() ?? '';
        if (candidate.isNotEmpty && candidate != 'null') return candidate;
      }
      for (final key in const ['data', 'address']) {
        final result = await _extractAddressId(value[key]);
        if (result != null) return result;
      }
      final addresses = value['addresses'];
      if (addresses is List && addresses.isNotEmpty) {
        return _extractAddressId(addresses.first);
      }
    } else if (value is List && value.isNotEmpty) {
      return _extractAddressId(value.first);
    }
    return null;
  }

  Future<List<dynamic>> _fetchCustomerAddresses() async {
    final response = await BasicProvider('customer/addresses')
        .getRequest(useCache: false)
        .catchError(handleError);
    if (response is List) return response;
    if (response is Map && response['data'] is List) {
      return List<dynamic>.from(response['data'] as List);
    }
    if (response is Map &&
        response['data'] is Map &&
        response['data']['data'] is List) {
      return List<dynamic>.from(response['data']['data'] as List);
    }
    return <dynamic>[];
  }

  dynamic _matchingGuestAddress(List<dynamic> addresses) {
    final addressMobile = _guestAddressMobile;
    String regionId(dynamic value) => value is Map
        ? (value['_id'] ?? value['id'] ?? '').toString()
        : (value ?? '').toString();
    String regionName(dynamic value) => value is Map
        ? (value['name'] ?? '').toString().trim().toLowerCase()
        : (value ?? '').toString().trim().toLowerCase();

    return addresses.firstWhereOrNull(
      (raw) =>
          raw is Map &&
          raw['street']?.toString().trim() ==
              guestStreetController.text.trim() &&
          raw['postal_code']?.toString().trim() ==
              guestPostalCodeController.text.trim() &&
          (addressMobile.isEmpty ||
              raw['mobile']?.toString().trim() == addressMobile) &&
          raw['email']?.toString().trim().toLowerCase() ==
              guestEmailController.text.trim().toLowerCase() &&
          regionName(raw['city']) ==
              guestCityController.text.trim().toLowerCase() &&
          regionId(raw['country']) == guestSelectedCountry['_id']?.toString() &&
          regionId(raw['state']) == guestSelectedState['_id']?.toString(),
    );
  }

  Future<bool> _saveGuestAddress() async {
    if (isSavingGuestAddress.value) return false;
    // The customer may have edited delivery details after an earlier attempt.
    // Always resolve an address ID from the current form values.
    _guestAddressId = null;
    isSavingGuestAddress.value = true;
    try {
      final addressController = Get.isRegistered<AddressListController>()
          ? Get.find<AddressListController>()
          : Get.put(AddressListController());
      var addresses = await _fetchCustomerAddresses();
      var savedAddress = _matchingGuestAddress(addresses);
      if (savedAddress is Map) {
        _guestAddressId =
            (savedAddress['_id'] ?? savedAddress['id'])?.toString();
        if (_guestAddressId?.isNotEmpty == true) {
          selectedAddressData.value = Map<String, dynamic>.from(savedAddress);
          return true;
        }
      }

      final addressMobile = _guestAddressMobile;
      if (addressMobile.isEmpty) {
        HelperFunctions().showSnackBarError(
          'Add a valid delivery phone number to continue.',
        );
        return false;
      }

      final payload = <String, dynamic>{
        'name': guestNameController.text.trim(),
        'email': guestEmailController.text.trim(),
        'mobile': addressMobile,
        'street': guestStreetController.text.trim(),
        'landmark': guestLandmarkController.text.trim(),
        'country': guestSelectedCountry['_id'],
        'state': guestSelectedState['_id'],
        'city': guestCityController.text.trim(),
        'postal_code': guestPostalCodeController.text.trim(),
        'address_type': 'Home',
        'is_default': 1,
      };
      final response = await BasicProvider('customer/addresses/add')
          .postRequest(payload)
          .catchError(handleError);
      if (response == null) return false;

      _guestAddressId = await _extractAddressId(response);
      addresses = await _fetchCustomerAddresses();
      await addressController.resolveAddressesNames(addresses);
      addressController.userAddressList.assignAll(addresses);

      savedAddress = _matchingGuestAddress(addresses);
      if (savedAddress is Map) {
        _guestAddressId ??=
            (savedAddress['_id'] ?? savedAddress['id'])?.toString();
        selectedAddressData.value = Map<String, dynamic>.from(savedAddress);
      }
      if (_guestAddressId == null || _guestAddressId!.isEmpty) {
        HelperFunctions().showSnackBarError(
          'Address was saved, but its reference could not be retrieved. Please select it from your addresses and retry.',
        );
        return false;
      }
      selectedAddressData['_id'] = _guestAddressId;
      return true;
    } catch (error) {
      debugPrint('Saving checkout address failed: $error');
      HelperFunctions().showSnackBarError(
        'Could not save your delivery address. Please review it and try again.',
      );
      return false;
    } finally {
      isSavingGuestAddress.value = false;
    }
  }

  /// Opens the appropriate login screen and returns the user back to Checkout.
  void openLoginForCheckout({String? email}) {
    // LoginView resolves mobile OTP, email OTP, or password from live settings.
    // The generated MOBILELOGIN route is not registered in this app.
    Get.toNamed(Routes.LOGIN, arguments: {
      'redirectRoute': Routes.CHECKOUT,
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
    });
  }

  @override
  void onClose() {
    _addressListenerTimer?.cancel();
    _disposeAddressListeners();
    _authWorker?.dispose();
    secondaryPaymentGateway.value = '';
    guestNameController.dispose();
    guestEmailController.dispose();
    guestMobileController.dispose();
    guestStreetController.dispose();
    guestLandmarkController.dispose();
    guestCityController.dispose();
    guestPostalCodeController.dispose();
    guestPasswordController.dispose();
    guestConfirmPasswordController.dispose();
    super.onClose();
  }

  Future<void> _refreshGuestAuthSettings() async {
    guestAuthReady.value = false;
    final result = await AuthSettingsHelper.refreshFromBackend();
    if (isClosed) return;
    guestAuthType.value = result.authType ?? AuthSettingsHelper.getAuthType();
    guestAuthAvailable.value = result.available;
    guestAuthReady.value = true;
  }

  Future<void> _selectDefaultGuestCountry() async {
    if (guestSelectedCountry.isNotEmpty) {
      isGuestCountryLoading.value = false;
      return;
    }
    try {
      final countries = await RegionService.fetchCountries(search: 'india');
      final india = countries.items.firstWhereOrNull((country) =>
          country.slug.toLowerCase() == 'india' ||
          country.name.toLowerCase() == 'india');
      if (!isClosed && india != null && guestSelectedCountry.isEmpty) {
        selectGuestCountry(india);
      }
    } catch (error) {
      debugPrint('Could not load default checkout country: $error');
    } finally {
      if (!isClosed) isGuestCountryLoading.value = false;
    }
  }

  String? validGuestPasswordConfirmation(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != guestPasswordController.text) {
      return 'Passwords do not match';
    }
    return null;
  }

  Future<RegionPage> loadGuestCountries(int page, String search) =>
      RegionService.fetchCountries(page: page, search: search);

  Future<RegionPage> loadGuestStates(int page, String search) async {
    var slug = guestSelectedCountry['slug']?.toString() ?? '';
    if (slug.isEmpty) {
      final selectedName = guestSelectedCountry['name']?.toString() ?? '';
      final countryPage = await RegionService.fetchCountries(
        page: 1,
        search: selectedName,
      );
      final selectedId = guestSelectedCountry['_id']?.toString();
      final match = countryPage.items.firstWhereOrNull(
            (country) => country.id == selectedId,
          ) ??
          countryPage.items.firstWhereOrNull(
            (country) =>
                country.name.toLowerCase() == selectedName.toLowerCase(),
          );
      slug = match?.slug ?? '';
      if (slug.isNotEmpty) guestSelectedCountry['slug'] = slug;
    }
    if (slug.isEmpty) {
      throw StateError('Select a valid country before loading states.');
    }
    return RegionService.fetchStates(
      countrySlug: slug,
      page: page,
      search: search,
    );
  }

  void selectGuestCountry(Region country) {
    guestSelectedCountry.value = {
      '_id': country.id,
      'name': country.name,
      'slug': country.slug,
    };
    guestSelectedState.clear();
  }

  void selectGuestState(Region state) {
    guestSelectedState.value = {
      '_id': state.id,
      'name': state.name,
    };
  }

  String get _guestNationalMobile =>
      AuthPhoneHelper.parseNationalNumber(
        number: guestMobileController.text,
        countryCode: guestPhoneCountryCode.value,
        countryIsoCode: guestPhoneCountryIso.value,
      )?.number ??
      guestMobileController.text.replaceAll(RegExp(r'[^0-9]'), '');

  String get _guestAddressMobile {
    if (guestMobileController.text.trim().isNotEmpty) {
      return _guestNationalMobile;
    }
    String findMobile(dynamic value) {
      if (value is! Map) return '';
      final direct =
          (value['mobile'] ?? value['phone'] ?? '').toString().trim();
      if (direct.isNotEmpty && direct != 'null') return direct;
      for (final key in const ['data', 'user', 'customer', 'profile']) {
        final nested = findMobile(value[key]);
        if (nested.isNotEmpty) return nested;
      }
      return '';
    }

    return findMobile(AuthDetails.getUserDetails());
  }

  // ── Payment options ───────────────────────────────────────────────────

  /// Populates [paymentOptions] from the current [paymentConfig].
  void _buildPaymentOptionsFromConfig() {
    paymentOptions.clear();
    for (final entry in _gatewayRegistry) {
      final key = entry['name']!;
      dynamic cfg = paymentConfig[key];
      // Support COD aliases (backend can return 'cash', 'cod', or 'cash_on_delivery')
      if (cfg == null && (key == 'cod' || key == 'cash')) {
        cfg = paymentConfig['cod'] ??
            paymentConfig['cash'] ??
            paymentConfig['cash_on_delivery'];
      }
      final bool isEnabled = cfg != null &&
          (cfg['enabled'] == true ||
              cfg['enabled']?.toString().toLowerCase() == 'true' ||
              cfg['enabled']?.toString() == '1');
      if (isEnabled) {
        paymentOptions.add({
          "name": key,
          "method": entry['method'],
          "image": entry['image'],
        });
      }
    }
  }

  /// Fetches payment methods from the API and rebuilds the option list.
  Future<void> getPaymentOption() async {
    isPaymentLoading.value = true;
    try {
      // Build from static defaults first so the UI isn't empty.
      _buildPaymentOptionsFromConfig();

      var response = await BasicProvider("payment-methods")
          .getRequest()
          .catchError(handleError);

      printInfo(info: 'payment-methods response: $response');

      if (response != null && response is Map) {
        final Map actualData =
            response.containsKey('data') && response['data'] is Map
                ? response['data']
                : response;

        // Merge API data into local config.
        actualData.forEach((key, value) {
          paymentConfig[key] = value;
        });

        // Ensure COD aliases are synchronized
        if (paymentConfig.containsKey('cash')) {
          paymentConfig['cod'] = paymentConfig['cash'];
        }
        if (paymentConfig.containsKey('cod')) {
          paymentConfig['cash'] = paymentConfig['cod'];
        }

        // Rebuild options with the updated config.
        _buildPaymentOptionsFromConfig();
      } else if (response != null && response is List) {
        for (var opt in response) {
          if (opt is Map && opt['name'] != null) {
            paymentConfig[opt['name']] = opt;
          }
          if (!paymentOptions.any((e) => e['name'] == opt['name'])) {
            paymentOptions.add(opt);
          }
        }
      }

      // Select the first option by default.
      if (paymentOptions.isNotEmpty) {
        deliveryOption.value = paymentOptions[0];
        selectedIndex.value = 0;
      }
    } catch (e) {
      printInfo(info: 'getPaymentOption error: $e');
    } finally {
      isPaymentLoading.value = false;
    }
  }

  // ── COD prepayment dialog ─────────────────────────────────────────────

  /// Shows a dialog letting the user pick an online gateway for the
  /// required COD prepayment of [amount].
  void showCodPrepaymentDialog({
    required double amount,
    required Function(String) onMethodSelected,
  }) {
    Get.dialog(
      AlertDialog(
        title: const Text(
          'COD Prepayment Required',
          style: TextStyle(fontFamily: 'lato', fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'To place an order with COD, you need to pay a required amount of \u{20B9}$amount in advance.',
              style: const TextStyle(fontFamily: 'lato'),
            ),
            const SizedBox(height: 20),
            const Text(
              'Select Payment Method for Prepayment:',
              style: TextStyle(
                fontFamily: 'lato',
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: paymentOptions
                    .where((o) => o['name'] != 'cod' && o['name'] != 'cash')
                    .map((option) => ListTile(
                          leading: SvgPicture.asset(
                            option['image'] ?? 'assets/icon/wallet.svg',
                            width: 24,
                          ),
                          title: Text(
                            option['method'],
                            style: const TextStyle(fontFamily: 'lato'),
                          ),
                          onTap: () {
                            Get.back();
                            onMethodSelected(option['name']);
                          },
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    );
  }

  /// Shows confirmation dialog matching design when COD option is clicked
  void showCodConfirmationDialog({required VoidCallback onConfirm}) {
    final BuildContext? context = Get.context;
    if (context == null) {
      onConfirm();
      return;
    }

    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final double totalVal = cartController.total.value;
    final String formattedTotal = totalVal.toStringAsFixed(2);

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: colorScheme.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Confirm Your Order',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => Get.back(),
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close,
                        color: colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    Icons.local_shipping_outlined,
                    size: 32,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                  children: [
                    const TextSpan(text: 'You have selected '),
                    TextSpan(
                      text: 'Cash On Delivery',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const TextSpan(text: '. Your order of '),
                    TextSpan(
                      text: '₹$formattedTotal',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                    ),
                    const TextSpan(
                      text:
                          ' will be placed right away and payable when it is delivered. Do you really want to place this order?',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Get.back(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                        side: BorderSide(
                            color: colorScheme.outline.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        'Cancel',
                        style: textTheme.labelLarge?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Get.back();
                        onConfirm();
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                        elevation: 0,
                      ),
                      child: Text(
                        'Place Order',
                        style: textTheme.labelLarge?.copyWith(
                          color: colorScheme.onPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<Map<String, dynamic>?> createOrder({String currency = 'INR'}) async {
    if (isCreatingOrder.value) return null;
    isCreatingOrder.value = true;
    final String methodName = (deliveryOption['name'] ?? 'cod').toString();
    String addressId = "";

    try {
      // Checkout must use the server's current cart. Cached or stale local
      // items can make /order/create fail with "Cart is empty".
      await CartService.to.fetchCart(useCache: false);
      if (CartService.to.loadError.value) {
        HelperFunctions().showSnackBarError(
          'Could not refresh your cart. Please try again.',
        );
        return null;
      }
      if (CartService.to.cartItems.isEmpty) {
        HelperFunctions().showSnackBarError(
          'Your cart is empty. Please add items before placing the order.',
        );
        Get.offAllNamed(Routes.CART);
        return null;
      }

      // Prioritize retrieving addressId from selectedAddressData which is already in this controller
      if (selectedAddressData.isNotEmpty) {
        addressId =
            (selectedAddressData['_id'] ?? selectedAddressData['id'] ?? "")
                .toString();
      }

      // Fallback/Validation with AddressListController if addressId is still empty
      if (addressId.isEmpty && Get.isRegistered<AddressListController>()) {
        final addressController = Get.find<AddressListController>();
        final int selectedAddrIndex = addressController.selectAddress.value;
        if (addressController.userAddressList.isNotEmpty &&
            selectedAddrIndex < addressController.userAddressList.length) {
          final addr = addressController.userAddressList[selectedAddrIndex];
          addressId = (addr['_id'] ?? addr['id'] ?? "").toString();
        }
      }

      if (addressId.isEmpty) {
        Get.snackbar("Error", "Selected address not found");
        return null;
      }

      final bool isCod = methodName == 'cod' || methodName == 'cash';

      // Build the order form.
      var form = <String, String>{
        "address_id": addressId,
        "primary_method": isCod ? 'cod' : methodName,
        "payment_method": isCod ? 'cod' : methodName,
        "currency":
            currency, // ✅ tells backend which currency to use for payment gateway
      };

      if (isCod) {
        form['cod'] = 'true';
        form['cash'] = 'true';

        // Include the secondary gateway when COD prepayment applies.
        if (secondaryPaymentGateway.value.isNotEmpty) {
          form['secondary_method'] = secondaryPaymentGateway.value;
        }
      }

      print("Order Create :$form");

      var response = await BasicProvider("order/create")
          .postRequest(form)
          .catchError((error) {
        if (_isOutOfStockError(error)) {
          _handleOutOfStockError(error);
          return null;
        }
        final msg = error.toString().toLowerCase();
        if (msg.contains('cart is empty')) {
          HelperFunctions().showSnackBarError(
              'Your cart is empty. Please add items to proceed.');
          Get.offAllNamed(Routes.CART);
          return null;
        }
        handleError(error);
        return null; // Ensure null is returned so orderResponse reflects failure
      });

      printInfo(info: 'createOrder response: $response');

      if (response != null) {
        return Map<String, dynamic>.from(response);
      }
    } catch (e) {
      printInfo(info: 'Error creating order: $e');
      Get.snackbar("Error", "Failed to create order");
    } finally {
      isCreatingOrder.value = false;
    }
    return null;
  }

  Future<void> addNewCard() async {}

  Future<void> confirmPayment(String orderId, String paymentIntentId) async {
    try {
      var form = {
        "order_id": orderId,
        "payment_intent_id": paymentIntentId,
      };

      var response = await BasicProvider("order/confirm-payment")
          .postRequest(form)
          .catchError(handleError);

      if (response != null) {
        printInfo(info: 'Payment confirmed: $response');
      } else {
        printInfo(info: 'Payment confirmation failed');
      }
    } catch (e) {
      printInfo(info: 'Error confirming payment: $e');
    }
  }

  Future<void> _executeOrderPlacement({
    required String methodName,
    required double amount,
  }) async {
    if (isCheckoutProcessing.value) return;
    isCheckoutProcessing.value = true;
    try {
      await _runOrderPlacement(methodName: methodName, amount: amount);
    } finally {
      isCheckoutProcessing.value = false;
    }
  }

  Future<void> _runOrderPlacement({
    required String methodName,
    required double amount,
  }) async {
    if (cartController.cartItems.isEmpty) {
      HelperFunctions().showSnackBarError(
          'Your cart is empty. Please add items to proceed.');
      Get.offAllNamed(Routes.BOTTOMBAR);
      return;
    }

    HelperFunctions().showOverlayLoader();

    Map<String, dynamic>? orderResponse;
    try {
      orderResponse = await createOrder(
        currency: methodName == 'paypal' ? 'USD' : 'INR',
      );
      printInfo(info: 'orderResponse: $orderResponse');
    } finally {
      HelperFunctions().hideOverlayLoader();
    }

    if (orderResponse == null) return;

    final String rawOrderId =
        (orderResponse['_id'] ?? orderResponse['id'] ?? "").toString();
    final String orderNo = (orderResponse['order_no'] ?? rawOrderId).toString();
    _rememberPendingOrder(
      response: orderResponse,
      id: rawOrderId,
      orderNo: orderNo,
      method: methodName,
      paymentAmount: amount,
    );

    try {
      await _resumePendingOrder();
    } catch (e) {
      if (e.toString().contains('cancelled') ||
          e.toString().contains('Cancelled') ||
          e.toString().contains('cancel')) {
        HelperFunctions().showSnackBarError(
          'Payment was cancelled. Your order is saved; you can retry payment.',
        );
      } else {
        HelperFunctions().showSnackBarError(
          'Payment did not complete. Your order is saved; please retry payment.',
        );
      }
    }
  }

  Future<void> processOrder() async {
    if (hasPendingOrder) {
      if (canRetryPendingPayment) {
        await _executePendingPayment();
      } else {
        _openPendingOrderDetails();
      }
      return;
    }
    // Prevent rapid taps from opening duplicate confirmation dialogs or
    // starting parallel cart refreshes while an order is being prepared.
    if (isPreparingCheckout.value ||
        isCheckoutProcessing.value ||
        (Get.isDialogOpen ?? false)) {
      return;
    }
    isPreparingCheckout.value = true;
    try {
      await _prepareAndProcessOrder();
    } finally {
      isPreparingCheckout.value = false;
    }
  }

  Future<void> _prepareAndProcessOrder() async {
    if (!isCheckoutReady.value) {
      HelperFunctions().showSnackBarError(
        'Checkout is still loading. Please try again in a moment.',
      );
      return;
    }
    if (isRefreshingAccountState.value) {
      HelperFunctions().showSnackBarError(
        'Refreshing your account details. Please try again in a moment.',
      );
      return;
    }
    if (!AuthDetails.isUserLogin()) {
      if (isGuestCheckoutFlow && isGuestCheckoutAllowed) {
        await startGuestCheckoutRegistration();
      } else {
        openLoginForCheckout();
      }
      return;
    }

    if (isGuestCheckoutActive) {
      hasTriedGuestDelivery.value = true;
      if (!(guestDeliveryFormKey.currentState?.validate() ?? false)) return;
      if (guestSelectedCountry.isEmpty || guestSelectedState.isEmpty) {
        HelperFunctions().showSnackBarError(
          'Select your delivery country and state to continue.',
        );
        return;
      }
      if (!await _ensureServerCartReady()) return;
      if (!await _saveGuestAddress()) return;
    } else if (CartService.to.pendingGuestCartCount > 0) {
      HelperFunctions().showSnackBarError(
        'Review or remove your saved guest cart items before placing the order.',
      );
      Get.offNamed(Routes.CART);
      return;
    }

    await CartService.to.fetchCart(useCache: false);
    if (CartService.to.loadError.value) {
      HelperFunctions().showSnackBarError(
        'Could not refresh your cart. Please try again.',
      );
      return;
    }

    if (CartService.to.cartItems.isEmpty) {
      HelperFunctions().showSnackBarError(
          'Your cart is empty. Please add items to proceed.');
      Get.offAllNamed(Routes.CART);
      return;
    }

    if (deliveryOption.isEmpty) {
      HelperFunctions().showSnackBarError('Please select a payment method');
      return;
    }

    if (selectedAddressData.isEmpty) {
      HelperFunctions()
          .showSnackBarError('Please select a delivery address first');
      return;
    }

    final String methodName = deliveryOption['name'] ?? 'cod';
    final double amount = cartController.total.value;

    final bool isCod = methodName == 'cod' || methodName == 'cash';

    // ── COD flow ──
    if (isCod) {
      final codConfig = paymentConfig['cod'] ?? paymentConfig['cash'];
      final bool needsPrepayment = codConfig != null &&
          codConfig['cod_prepayment_type'] != null &&
          codConfig['cod_prepayment_ammount'] != null &&
          codConfig['cod_prepayment_ammount'].toString().isNotEmpty;

      if (needsPrepayment) {
        final double prepaymentAmount =
            double.tryParse(codConfig['cod_prepayment_ammount'].toString()) ??
                0.0;

        showCodPrepaymentDialog(
          amount: prepaymentAmount,
          onMethodSelected: (selectedOnlineMethod) async {
            if (isCheckoutProcessing.value) return;
            isCheckoutProcessing.value = true;
            try {
              secondaryPaymentGateway.value = selectedOnlineMethod;

              HelperFunctions().showOverlayLoader();

              Map<String, dynamic>? orderResponse;
              try {
                orderResponse = await createOrder(
                  currency: selectedOnlineMethod == 'paypal' ? 'USD' : 'INR',
                );
              } finally {
                HelperFunctions().hideOverlayLoader();
              }

              if (orderResponse == null) {
                secondaryPaymentGateway.value = '';
                return;
              }

              final String rawOrderId =
                  (orderResponse['_id'] ?? orderResponse['id'] ?? "")
                      .toString();
              final String orderNo =
                  (orderResponse['order_no'] ?? rawOrderId).toString();
              _rememberPendingOrder(
                response: orderResponse,
                id: rawOrderId,
                orderNo: orderNo,
                method: selectedOnlineMethod,
                paymentAmount: prepaymentAmount,
                codAmount: amount,
                codPrepayment: true,
              );

              try {
                await _resumePendingOrder();
              } catch (e) {
                if (e.toString().contains('cancelled') ||
                    e.toString().contains('Cancelled') ||
                    e.toString().contains('cancel')) {
                  HelperFunctions().showSnackBarError(
                    'Prepayment was cancelled. Your order is saved; you can retry payment.',
                  );
                } else {
                  HelperFunctions().showSnackBarError(
                    'Prepayment did not complete. Your order is saved; please retry payment.',
                  );
                }
              } finally {
                secondaryPaymentGateway.value = '';
              }
            } finally {
              secondaryPaymentGateway.value = '';
              isCheckoutProcessing.value = false;
            }
          },
        );
        return;
      }

      // Show COD confirmation dialog when user clicks Place Order
      showCodConfirmationDialog(
        onConfirm: () async {
          await _executeOrderPlacement(methodName: methodName, amount: amount);
        },
      );
      return;
    }

    // ── Standard flow for online payment methods ──
    await _executeOrderPlacement(methodName: methodName, amount: amount);
  }

  void _rememberPendingOrder({
    required Map<String, dynamic> response,
    required String id,
    required String orderNo,
    required String method,
    required double paymentAmount,
    double codAmount = 0,
    bool codPrepayment = false,
  }) {
    _pendingOrderResponse = response;
    _pendingOrderId = id;
    _pendingOrderNo = orderNo;
    _pendingPaymentMethod = method;
    _pendingPaymentAmount = paymentAmount;
    _pendingCodAmount = codAmount;
    _pendingCodPrepayment = codPrepayment;
    // Store only an order reference. Gateway secrets stay in memory.
    unawaited(
        box.write(_pendingOrderStorageKey, {'id': id, 'order_no': orderNo}));
  }

  Future<void> _executePendingPayment() async {
    if (isCheckoutProcessing.value || _pendingOrderResponse == null) return;
    isCheckoutProcessing.value = true;
    try {
      await _resumePendingOrder();
    } catch (e) {
      final message = e.toString().toLowerCase().contains('cancel')
          ? 'Payment was cancelled. Your order is saved; you can retry payment.'
          : 'Payment did not complete. Your order is saved; please retry.';
      HelperFunctions().showSnackBarError(message);
    } finally {
      isCheckoutProcessing.value = false;
    }
  }

  Future<void> _resumePendingOrder() async {
    final response = _pendingOrderResponse;
    if (response == null || _pendingOrderId.isEmpty) return;
    await _processGatewayPayment(
      methodName: _pendingPaymentMethod,
      amount: _pendingPaymentAmount,
      orderResponse: response,
      rawOrderId: _pendingOrderId,
    );
    if (_pendingCodPrepayment) {
      await CODPayment().processPayment(amount: _pendingCodAmount);
    }
    final id = _pendingOrderId;
    final orderNo = _pendingOrderNo;
    _clearPendingOrder();
    AuthNavigation.offAllToProtected(
      Routes.ORDERSUCCESS,
      arguments: {'id': id, 'order_no': orderNo},
    );
  }

  void _clearPendingOrder() {
    _pendingOrderResponse = null;
    _pendingOrderId = '';
    _pendingOrderNo = '';
    _pendingPaymentMethod = '';
    _pendingPaymentAmount = 0;
    _pendingCodAmount = 0;
    _pendingCodPrepayment = false;
    unawaited(box.remove(_pendingOrderStorageKey));
  }

  void _openPendingOrderDetails() {
    if (_pendingOrderId.isEmpty) return;
    AuthNavigation.toProtected(
      Routes.ORDER_DETAILS,
      arguments: {'id': _pendingOrderId},
    );
  }

  Future<void> _processGatewayPayment({
    required String methodName,
    required double amount,
    required Map<String, dynamic> orderResponse,
    required String rawOrderId,
  }) async {
    try {
      switch (methodName) {
        case 'stripe':
          final publicKey = paymentConfig['stripe']['publicKey'];
          final clientSecret = orderResponse['payment_client_secret'] ?? "";
          final paymentIntentId = orderResponse['payment_intent_id'] ?? "";

          try {
            await StripePayment(publicKey: publicKey).processPayment(
              amount: amount,
              currency: 'INR',
              clientSecret: clientSecret,
            );

            await confirmPayment(rawOrderId, paymentIntentId);
          } catch (e) {
            // Check if this is a cancellation (Stripe often throws PlatformException with code 'cancelled')
            if (e.toString().toLowerCase().contains('cancel') ||
                (e is PlatformException && e.code == 'cancelled')) {
              throw Exception('Payment was cancelled by user');
            }
            rethrow;
          }
          break;

        case 'razorpay':
          final keyId = paymentConfig['razorpay']['key_id'];
          await RazorPayPayment(keyId: keyId).processPayment(
            amount: amount,
            metadata: orderResponse,
          );
          break;

        case 'phonepe':
          final phonepeConfig = paymentConfig['phonepe'];
          final result = await PhonePePayment(
            clientId: phonepeConfig['client_id'],
            clientSecret: phonepeConfig['client_secret'],
            clientVersion: phonepeConfig['client_version']?.toString() ?? '1',
            environment: kPhonePeEnvironment,
            appScheme: kPhonePeAppScheme,
          ).processPayment(
            amount: amount,
            metadata: orderResponse,
          );
          await confirmPayment(
            rawOrderId,
            (result['phonePeOrderId'] ?? result['transactionId'] ?? '')
                .toString(),
          );
          break;

        case 'paypal':
          final clientId = paymentConfig['paypal']['client_id'];
          final secretKey = paymentConfig['paypal']['client_secret'];
          await PayPalPayment(
            clientId: clientId,
            secretKey: secretKey,
          ).processPayment(
            amount: amount,
            metadata: orderResponse,
            currency: 'USD',
          );
          break;

        case 'cod':
        case 'cash':
          await CODPayment().processPayment(amount: amount);
          break;

        default:
          printInfo(info: 'Unknown payment method: $methodName');
          await Future.delayed(const Duration(seconds: 1));
      }
    } catch (e) {
      // Log the error for debugging
      printInfo(info: 'Payment error in $methodName: $e');
      rethrow;
    }
  }

  // Add this method to CheckOutController
  void showPaymentSuccessDialog(String orderId) {
    DialogHelper.showSuccessDialog(
      title: "Payment Successfully Processed",
      description:
          "Thank you for your purchase! Your payment has been successfully processed. Sit back, relax, and enjoy your new items.",
      imagePath: "assets/images/success.png",
      buttonText: "Continue",
      onPressed: () {
        Get.back();
        // Navigate to order success page
        AuthNavigation.offAllToProtected(
          Routes.ORDERSUCCESS,
          arguments: orderId,
        );
      },
    );
  }

  bool _isOutOfStockError(dynamic err) {
    final msg = (err is AppException ? (err.message ?? '') : err.toString())
        .toLowerCase();
    return msg.contains('out of stock') ||
        msg.contains('sold out') ||
        msg.contains('insufficient stock');
  }

  Future<void> _handleOutOfStockError(dynamic err) async {
    if (Get.isDialogOpen ?? false) Get.back();

    final rawMessage =
        err is AppException ? (err.message ?? '') : err.toString();
    String detectedName = '';

    final match = RegExp(r'"([^"]+)"').firstMatch(rawMessage);
    if (match != null) {
      detectedName = match.group(1)?.trim() ?? '';
    }

    final cartCtrl =
        Get.isRegistered<CartController>() ? Get.find<CartController>() : null;
    final found = cartCtrl?.findCartItem(productName: detectedName);
    final cartItem = found?['item'] as Map<String, dynamic>?;

    final productObj = cartItem?['product_id'] is Map
        ? cartItem!['product_id'] as Map
        : (cartItem?['product'] is Map ? cartItem!['product'] as Map : null);
    final productId =
        (productObj?['_id'] ?? productObj?['id'] ?? cartItem?['product_id'])
                ?.toString() ??
            '';
    final variantObj = cartItem?['variant_id'] is Map
        ? cartItem!['variant_id'] as Map
        : (cartItem?['variant'] is Map ? cartItem!['variant'] as Map : null);
    final variantSlug = (variantObj?['slug'] ??
                variantObj?['name'] ??
                cartItem?['variant_slug'] ??
                cartItem?['variant_name'] ??
                '')
            ?.toString() ??
        '';
    final variantId =
        (variantObj?['_id'] ?? variantObj?['id'] ?? cartItem?['variant_id'])
            ?.toString();
    final displayName = productObj?['name']?.toString() ??
        (detectedName.isNotEmpty ? detectedName : 'This product');

    await showOutOfStockBottomSheet(
      productName: displayName,
      cartItem: cartItem,
      onRemoveAndContinue: () async {
        await _resolveOutOfStockAction(
          productId: productId,
          variantSlug: variantSlug,
          variantId: variantId,
          displayName: displayName,
          saveToWishlist: false,
        );
      },
      onSaveToWishlist: () async {
        await _resolveOutOfStockAction(
          productId: productId,
          variantSlug: variantSlug,
          variantId: variantId,
          displayName: displayName,
          saveToWishlist: true,
        );
      },
      onReturnToCart: () {
        Get.until(
            (route) => route.settings.name == Routes.CART || route.isFirst);
      },
    );
  }

  Future<void> _resolveOutOfStockAction({
    required String productId,
    required String variantSlug,
    String? variantId,
    required String displayName,
    required bool saveToWishlist,
  }) async {
    HelperFunctions().showOverlayLoader();
    try {
      if (saveToWishlist && productId.isNotEmpty) {
        await WishListService.to.addWishlist(
          productId: productId,
          variantSlug: variantSlug,
          variantId: variantId,
        );
      }

      if (productId.isNotEmpty) {
        await CartService.to.removeFromCart(
          productId: productId,
          variantSlug: variantSlug,
        );
      } else {
        await CartService.to.fetchCart();
      }
    } catch (e) {
      debugPrint('Error resolving out of stock: $e');
    } finally {
      if (Get.isDialogOpen ?? false) Get.back();
    }

    if (CartService.to.cartItems.isEmpty) {
      HelperFunctions().showSnackBarError(
        'Your cart is now empty. Please add items to proceed.',
      );
      Get.offAllNamed(Routes.HOME);
    } else {
      final actionText = saveToWishlist
          ? 'saved to your Wishlist and removed from order.'
          : 'removed from your order.';
      HelperFunctions().showSnackBarSuccess(
        '"$displayName" was $actionText Total updated.',
      );
    }
  }
}
