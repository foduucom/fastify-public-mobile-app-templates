import 'package:flutter/foundation.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import '/app/data/basic_provider.dart';
import '/app/data/models/region_model.dart';
import '/app/data/services/region_service.dart';
import '/app/modules/auth/auth_details.dart';
import '/constants/helper_functions.dart';
import '/core/services/cartServcie.dart';
import 'package:get/get.dart';

class AddressListController extends GetxController with BaseController {
  var userAddressList = [].obs;
  var isLoading = false.obs;
  var addressLoading = false.obs;
  var selectAddress = 0.obs;
  var shippingDetails = {}.obs;
  var firstloading = 0.obs;

  dynamic get selectedAddress {
    if (userAddressList.isEmpty) return null;
    if (selectAddress.value >= 0 &&
        selectAddress.value < userAddressList.length) {
      return userAddressList[selectAddress.value];
    }
    return null;
  }

  final _cartService = CartService.to;

  RxList<Map<String, dynamic>> get cartItems => _cartService.cartItems;
  RxDouble get subTotal => _cartService.subTotal;
  RxDouble get total => _cartService.total;

  // Cache for city names mapped by cityId
  var cityNamesCache = <String, String>{}.obs;
  final Set<String> _prefetchedStates = {};
  List<Region>? _countriesCache;
  final Map<String, List<Region>> _statesByCountrySlug = {};

  void cacheCity(String id, String name) {
    if (id.isNotEmpty && name.isNotEmpty) {
      cityNamesCache[id] = name;
    }
  }

  String? getCityName(String id) {
    return cityNamesCache[id];
  }

  @override
  void onInit() {
    refreshAddresses();
    super.onInit();
  }

  Future<void> refreshAddresses() async {
    try {
      final selectedId = selectedAddress is Map
          ? (selectedAddress as Map)['_id']?.toString()
          : null;
      isLoading.value = true;
      addressLoading.value = true;

      if (AuthDetails.isUserLogin()) {
        var response = await BasicProvider('customer/addresses')
            .getRequest()
            .catchError(handleError);
        addressLoading.value = false;
        isLoading.value = false;

        if (response == null) return;

        List? addresses;
        if (response is List) {
          addresses = response;
        } else if (response is Map) {
          final status = int.tryParse(
            (response['status'] ?? response['statusCode'] ?? '').toString(),
          );
          if (response['success'] == false ||
              (status != null && status >= 400)) {
            throw StateError('Address response was not successful.');
          }
          final payload =
              response['data'] is Map ? response['data'] as Map : response;
          final rawAddresses =
              payload['addresses'] ?? payload['data'] ?? payload['docs'];
          if (rawAddresses is List) addresses = rawAddresses;
        }
        if (addresses == null) {
          throw const FormatException('Unexpected address-list response.');
        }
        if (addresses.any((address) => address is! Map)) {
          throw const FormatException('Address list contains invalid records.');
        }
        userAddressList.assignAll(addresses.cast<Map>());

        await _resolveRegionNames(userAddressList);

        _selectDefaultOrFirst(preserveId: selectedId);

        // Prefetch any missing city names for unpopulated city ObjectIds
        _prefetchMissingCityNames();
      } else {
        // Never leave a private address book visible after a session expires.
        userAddressList.clear();
        selectAddress.value = -1;
        isLoading.value = false;
        addressLoading.value = false;
      }
    } catch (e) {
      isLoading.value = false;
      addressLoading.value = false;
      debugPrint('Address fetch failed (${e.runtimeType}).');
    }
  }

  Future<void> _resolveRegionNames(List<dynamic> addresses) async {
    for (final address in addresses) {
      if (address is! Map) continue;

      var country = address['country'];
      if (country is String && country.isNotEmpty) {
        try {
          _countriesCache ??= await RegionService.fetchAll(
              (page) => RegionService.fetchCountries(page: page));
          final match =
              _countriesCache!.firstWhereOrNull((r) => r.id == country);
          if (match != null) {
            country = {'_id': match.id, 'name': match.name, 'slug': match.slug};
            address['country'] = country;
          }
        } catch (e) {
          debugPrint('Address country lookup failed (${e.runtimeType}).');
        }
      }

      var state = address['state'];
      if (state is String && state.isNotEmpty && country is Map) {
        final countrySlug = country['slug']?.toString() ?? '';
        if (countrySlug.isNotEmpty) {
          try {
            final states = _statesByCountrySlug[countrySlug] ??=
                await RegionService.fetchAll((page) =>
                    RegionService.fetchStates(
                        countrySlug: countrySlug, page: page));
            final match = states.firstWhereOrNull((r) => r.id == state);
            if (match != null) {
              address['state'] = {'_id': match.id, 'name': match.name};
            }
          } catch (e) {
            debugPrint('Address state lookup failed (${e.runtimeType}).');
          }
        }
      }
    }
  }

  void _selectDefaultOrFirst({String? preserveId}) {
    if (userAddressList.isEmpty) {
      selectAddress.value = -1;
      return;
    }
    if (preserveId != null) {
      final preservedIndex = userAddressList.indexWhere(
        (address) => address is Map && address['_id']?.toString() == preserveId,
      );
      if (preservedIndex >= 0) {
        selectAddress.value = preservedIndex;
        return;
      }
    }
    final defaultIndex = userAddressList.indexWhere((address) {
      if (address is! Map) return false;
      final isDefault = address['is_default'];
      return isDefault == true || isDefault == 1 || isDefault == '1';
    });
    selectAddress.value = defaultIndex >= 0 ? defaultIndex : 0;
  }

  void _prefetchMissingCityNames() {
    for (var addr in userAddressList) {
      if (addr is Map) {
        final city = addr['city'];
        final state = addr['state'];
        if (city is String && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(city)) {
          if (!cityNamesCache.containsKey(city) &&
              state is Map &&
              state['_id'] != null) {
            _fetchAndCacheCities(state['_id'].toString());
          }
        }
      }
    }
  }

  Future<void> _fetchAndCacheCities(String stateId) async {
    if (_prefetchedStates.contains(stateId)) return;
    _prefetchedStates.add(stateId);
    try {
      var response = await BasicProvider('cities/$stateId').getRequest();
      if (response != null && response['data'] is List) {
        for (var c in response['data']) {
          if (c is Map && c['_id'] != null && c['name'] != null) {
            cityNamesCache[c['_id'].toString()] = c['name'].toString();
          }
        }
      }
    } catch (e) {
      debugPrint('City lookup failed (${e.runtimeType}).');
    }
  }

  Future<void> removeAddress(String id, int _) async {
    try {
      HelperFunctions().showOverlayLoader();

      var response = await BasicProvider(
        'customer/addresses/${Uri.encodeComponent(id)}',
      ).postRequest({}).catchError(handleError);
      HelperFunctions().hideOverlayLoader();
      if (_isSuccessfulAddressWrite(response)) {
        final selectedId = selectedAddress is Map
            ? (selectedAddress as Map)['_id']?.toString()
            : null;
        final removedIndex = userAddressList.indexWhere(
          (address) => address is Map && address['_id']?.toString() == id,
        );
        if (removedIndex < 0) return;
        userAddressList.removeAt(removedIndex);
        _selectDefaultOrFirst(preserveId: selectedId);

        update();
      } else {
        HelperFunctions()
            .showSnackBarError('The address could not be removed.');
      }
    } catch (e) {
      HelperFunctions().hideOverlayLoader();
      debugPrint('Address removal failed (${e.runtimeType}).');
    }
  }

  void selectNewAddress(int index) {
    if (index >= 0 && index < userAddressList.length) {
      selectAddress.value = index;
    }
  }

  bool _isSuccessfulAddressWrite(dynamic response) {
    if (response == null) return false;
    if (response is! Map) return true;
    final status = int.tryParse(
      (response['status'] ?? response['statusCode'] ?? '').toString(),
    );
    final message = response['message']?.toString().toLowerCase();
    final error = response['error'];
    return response['success'] != false &&
        error == null &&
        message != 'error' &&
        message != 'failed' &&
        (status == null || (status >= 200 && status < 400));
  }
}
