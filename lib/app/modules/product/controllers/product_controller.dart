import 'dart:async';
import "package:share_plus/share_plus.dart";
import "package:foduu_ecommerce/constants/constants.dart";
import "package:foduu_ecommerce/constants/helper_functions.dart";
import "package:foduu_ecommerce/constants/product_helper.dart";
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';
import 'package:foduu_ecommerce/services/recently_viewed_service.dart';

class ProductController extends GetxController
    with BaseController, GetTickerProviderStateMixin {
  RxList<String> sizes = <String>[].obs;
  var activeIndex = 0.obs;
  var isDescriptionExpanded = false.obs;

  void toggleDescription() {
    isDescriptionExpanded.value = !isDescriptionExpanded.value;
  }

  var isLoading = false.obs;
  var offerCode = 'FODUUKART10';
  var isCopied = false.obs;
  var productDetials = {}.obs;
  var pinCodeController;
  var box = GetStorage();
  var productGallery = List.empty().obs;
  var pageController = PageController();
  int _currentPage = 0;
  var similarProduct = [].obs;
  var selectedPageIndex = 0.obs;
  var isAlreadyInCart = false.obs;

  var getYourSize = "S".obs;
  var productReview = [].obs;
  var isReviewSubmitting = false.obs;
  var categoriesId = [];
  List<String> cateogries = [];
  var reviewTextController = TextEditingController();

  var productId;

  var labelVariant = [].obs;
  var labels = [].obs;
  var variantString = ''.obs;
  var joinedVariants = ''.obs;
  Map<String, String> selectedVariants = {};
  var selectedVariantIndex = 0.obs;
  var selectedVariant = {}.obs;
  var productVariantOption = List<dynamic>.empty();

  Map<String, dynamic>? get selectedVariantData {
    final variants = productDetials['variants'];
    final index = selectedVariantIndex.value;
    if (variants is! List || index < 0 || index >= variants.length) return null;
    final variant = variants[index];
    return variant is Map ? Map<String, dynamic>.from(variant) : null;
  }

  int? get selectedVariantStockLimit {
    final quantity = selectedVariantData?['quantity'];
    if (quantity is num) return quantity.toInt();
    return int.tryParse(quantity?.toString() ?? '');
  }

  bool get selectedVariantInStock {
    final variant = selectedVariantData;
    if (variant == null) return false;
    final quantity = selectedVariantStockLimit;
    if (quantity != null) return quantity > 0;

    final status =
        (variant['stock_status'] ?? productDetials['stock_status'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    final inStockFlag = variant['in_stock'] ?? productDetials['in_stock'];
    return inStockFlag != false &&
        inStockFlag?.toString().toLowerCase() != 'false' &&
        status != 'out_of_stock' &&
        status != 'out of stock';
  }

  bool get canIncrementQuantity {
    final stock = selectedVariantStockLimit;
    final limit = stock != null && stock < 10 ? stock : 10;
    return selectedVariantInStock && count.value < limit;
  }

  bool get canAddSelectedVariant =>
      selectedVariantData != null && selectedVariantInStock && !isLoading.value;

  bool get isSelectedVariantAddedToCart {
    final productId =
        (productDetials['_id'] ?? productDetials['id'] ?? '').toString();
    final selectedVariantId =
        (selectedVariantData?['_id'] ?? selectedVariantData?['id'] ?? '')
            .toString();
    if (productId.isEmpty || selectedVariantId.isEmpty) return false;

    return CartService.to.cartItems.any((item) {
      final product = item['product_id'] ?? item['product'];
      final variant = item['variant_id'] ?? item['variant'];
      final cartProductId = product is Map
          ? (product['_id'] ?? product['id'] ?? '').toString()
          : (product ?? '').toString();
      final cartVariantId = variant is Map
          ? (variant['_id'] ?? variant['id'] ?? '').toString()
          : (variant ?? '').toString();
      return cartProductId == productId && cartVariantId == selectedVariantId;
    });
  }

  // var pinCodeController;
  final count = 1.obs;
  final checkController = TextEditingController();
  late AnimationController controller;
  late Animation<double> scaleAnimation;

  // Add these to your controller
  RxList<String> colors = <String>[].obs;
  var selectedSizeIndex =
      0.obs; // ✅ CHANGE: from activeIndex to selectedSizeIndex
  RxInt selectedColorIndex = 0.obs;
  var selectedImageIndex = 0.obs;

  // ── Recommended / Related Products ──
  var relatedProducts = [].obs;
  var isRelatedLoading = false.obs;

  @override
  Future<void> onInit() async {
    super.onInit();
    selectedVariantIndex.value = 0;
    pageController = PageController(
        initialPage: _currentPage, viewportFraction: 0.8, keepPage: true);
    pinCodeController = TextEditingController();
    try {
      final routeProductId = Get.parameters['productId']?.toString();
      final arguments = Get.arguments;
      final argumentProductId =
          arguments is Map ? arguments['productId']?.toString() : null;
      productId = (routeProductId?.trim().isNotEmpty ?? false)
          ? routeProductId
          : ((argumentProductId?.trim().isNotEmpty ?? false)
              ? argumentProductId
              : box.read('tempProductId'));
      if (productId != null) box.write('tempProductId', productId);
    } catch (e) {
      print('product details init error $e');
    }

    await getProductDetials(id: productId);

    if (productDetials.containsKey('categories') &&
        productDetials['categories'] != null) {
      categoriesId.addAll(productDetials['categories']);
    }

    categoriesId.forEach((element) {
      cateogries.add("${element['_id']}");
    });

    final slug = productDetials['slug']?.toString() ?? '';
    if (slug.isNotEmpty) {
      getRelatedProducts(slug);
    }
    // The category-wise endpoint currently returns 404 on this store. Related
    // products is the supported source and is fetched above when a slug exists.
    extractAttributes();
    // ✅ ADD THIS: Initialize selectors after extracting attributes
    initializeSelectors();
    getVariantDetails();
    controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 300),
    );
    scaleAnimation = Tween<double>(begin: 1.0, end: 1.5).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeInOut),
    );
  }

  // Add this method to initialize selectors
  void initializeSelectors() {
    // Initialize color selector
    if (colors.isNotEmpty) {
      selectedColorIndex.value = 0;
    }

    // Initialize size selector
    if (sizes.isNotEmpty) {
      selectedSizeIndex.value = 0;
    }

    // Update variant with initial selections
    updateSelectedVariant();
  }

  // Call this after getProductDetials()
  void extractAttributes() {
    if (productDetials['attributes'] != null) {
      for (var attribute in productDetials['attributes']) {
        if (attribute['name'] == 'size') {
          sizes.value = List<String>.from(attribute['values']);
        }
        if (attribute['name'] == 'color') {
          colors.value = List<String>.from(attribute['values']);
        }
      }
    }
  }

  void updateSelectedVariant() {
    if (productDetials['variants'] == null ||
        productDetials['variants'] is! List) return;

    List variants = productDetials['variants'];
    int variantIndex = -1;

    String? targetSize =
        sizes.isNotEmpty ? sizes[selectedSizeIndex.value].toLowerCase() : null;
    String? targetColor = colors.isNotEmpty
        ? colors[selectedColorIndex.value].toLowerCase()
        : null;

    print("Target Attributes - Size: $targetSize, Color: $targetColor");

    for (int i = 0; i < variants.length; i++) {
      var variant = variants[i];
      var variantAttributes = variant['attributes'];

      if (variantAttributes != null && variantAttributes is Map) {
        // Match by attributes
        bool isMatch = true;
        if (targetSize != null &&
            variantAttributes['size']?.toString().toLowerCase() != targetSize) {
          isMatch = false;
        }
        if (targetColor != null &&
            variantAttributes['color']?.toString().toLowerCase() !=
                targetColor) {
          isMatch = false;
        }

        if (isMatch) {
          variantIndex = i;
          break;
        }
      } else {
        // Fallback to name matching
        String variantName =
            variant['variant_name']?.toString().toLowerCase() ??
                variant['name']?.toString().toLowerCase() ??
                '';

        if (targetSize != null && targetColor != null) {
          List<String> formats = [
            '$targetColor / $targetSize',
            '$targetColor/$targetSize',
            '$targetSize / $targetColor',
            '$targetSize/$targetColor',
          ];
          if (formats.any((f) => variantName == f)) {
            variantIndex = i;
            break;
          }
        } else if (targetSize != null && variantName == targetSize) {
          variantIndex = i;
          break;
        } else if (targetColor != null && variantName == targetColor) {
          variantIndex = i;
          break;
        }
      }
    }

    if (variantIndex != -1) {
      selectedVariantIndex.value = variantIndex;
      selectedImageIndex.value = 0;
      print(
          "Matched variant at index $variantIndex: ${variants[variantIndex]}");
    } else {
      print("No variant matched for attributes.");
    }
  }

  Future<void> getSimilarProduct(List category) async {
    try {
      similarProduct.clear();
      var response =
          await BasicProvider("public/product/categorywise").postRequest(
        {"categories": category},
      ).catchError((e) {
        print("⚠️ Similar products endpoint not available: $e");
        return null;
      });
      if (response == null || response['data'] == null) return;
      similarProduct.clear();
      similarProduct.addAll(response['data']);
    } catch (e) {
      print('similar product error $e');
    }
  }

  /// Fetch recommended products via the related-products API (matches vIsioninfra).
  /// Enriches incomplete summaries from the product detail endpoint.
  Future<void> getRelatedProducts(String slug) async {
    isRelatedLoading.value = true;
    try {
      relatedProducts.clear();
      var response = await BasicProvider("products/related/$slug")
          .getRequest()
          .catchError((e) {
        print("⚠️ Related products endpoint not available: $e");
        return null;
      });
      final dynamic data = response is Map ? response['data'] : null;
      final dynamic nestedItems = data is Map
          ? (data['products'] ??
              data['related_products'] ??
              data['relatedProducts'] ??
              data['items'] ??
              data['results'])
          : null;
      final dynamic responseItems = response is Map
          ? (data is List
              ? data
              : (nestedItems is List
                  ? nestedItems
                  : (response['products'] ??
                      response['related_products'] ??
                      response['relatedProducts'] ??
                      response['items'] ??
                      response['results'])))
          : null;
      final itemsList = responseItems is List ? responseItems : <dynamic>[];
      if (itemsList.isNotEmpty) {
        final items = itemsList
            .where((p) =>
                p is Map &&
                (p['_id'] ?? p['id']).toString() != productId.toString())
            .map((p) => Map<String, dynamic>.from(p as Map))
            .toList();

        final enrichedItems = <Map<String, dynamic>>[];
        for (var start = 0; start < items.length; start += 4) {
          final end = (start + 4 < items.length) ? start + 4 : items.length;
          final batch = items.sublist(start, end);
          enrichedItems
              .addAll(await Future.wait(batch.map(_enrichRelatedProduct)));
        }
        relatedProducts.assignAll(enrichedItems);
      }
    } catch (e) {
      print('related product error $e');
    } finally {
      isRelatedLoading.value = false;
    }
  }

  Future<Map<String, dynamic>> _enrichRelatedProduct(
      Map<String, dynamic> product) async {
    final normalized = ProductHelper.normalizeProductSummary(product);
    if (ProductHelper.hasUsablePrice(normalized) &&
        ProductHelper.hasUsableRatingSummary(normalized)) {
      return normalized;
    }

    final id = (product['_id'] ?? product['id'])?.toString() ?? '';
    if (id.isEmpty) return normalized;
    try {
      final response = await BasicProvider('products/$id').getRequest();
      final detail = response is Map && response['data'] is Map
          ? Map<String, dynamic>.from(response['data'] as Map)
          : (response is Map
              ? Map<String, dynamic>.from(response)
              : <String, dynamic>{});
      final nestedDetail = detail['product'] is Map
          ? Map<String, dynamic>.from(detail['product'] as Map)
          : detail;
      return ProductHelper.normalizeProductSummary({
        ...normalized,
        ...nestedDetail,
      });
    } catch (error) {
      debugPrint('Related product summary unavailable for $id: $error');
      return normalized;
    }
  }

  // dynamic validCheck() {
  //   if (checkController.text.isEmpty) {
  //     return 'Please enter a PIN code';
  //   } else if (checkController.text.length < 6) {
  //     return 'PIN code must be at least 6 characters';
  //   }
  //   return null;
  // }

  List color = [
    const Color(0xFFE6E6FA),
    const Color(0xFFF5F5F5),
    const Color(0xFFB0C4DE),
  ];

  String getDate(String dateString) {
    DateTime dateTime = DateTime.parse(dateString);

    DateFormat dateFormat = DateFormat("dd MMM, yyyy");
    String formattedDate = dateFormat.format(dateTime);
    return formattedDate;
  }

  Future<bool> postReview(
      {required String summary, required int rating}) async {
    final trimmedSummary = summary.trim();
    if (trimmedSummary.isEmpty || rating < 1 || rating > 5) return false;
    if (productId == null || productId.toString().trim().isEmpty) return false;
    if (isReviewSubmitting.value) return false;

    var form = {
      'product': productId,
      'rating': rating,
      'summary': trimmedSummary,
    };
    isReviewSubmitting.value = true;
    try {
      final response = await BasicProvider("public/reviews/product")
          .postRequest(form)
          .catchError(handleError);
      if (response == null) return false;
      if (response is Map) {
        final status = response['status']?.toString().toLowerCase();
        if (status == 'error' || status == 'failed' || status == 'fail') {
          return false;
        }
      }
      await getProductDetials(id: productId.toString());
      return true;
    } catch (error) {
      debugPrint('Product review submission failed: $error');
      return false;
    } finally {
      isReviewSubmitting.value = false;
    }
  }

  Future<void> getProductDetials({required String id}) async {
    isLoading.value = true;
    var response = await BasicProvider("products/$id")
        .getRequest()
        .catchError(handleError);
    if (response == null) {
      isLoading.value = false;
      return;
    }
    isLoading.value = false;

    productDetials.value = response;
    final embeddedReviews = response is Map
        ? (response['reviews'] is List
            ? response['reviews'] as List
            : (response['data'] is Map && response['data']['reviews'] is List
                ? response['data']['reviews'] as List
                : null))
        : null;
    if (embeddedReviews != null) productReview.assignAll(embeddedReviews);
    if (Get.isRegistered<RecentlyViewedService>()) {
      unawaited(RecentlyViewedService.to
          .record(Map<String, dynamic>.from(productDetials)));
    }

    if (productDetials['gallery'] != null) {
      productGallery.value = productDetials['gallery'];
    }

    // First try to extract from attributes (more reliable)
    if (productDetials['attributes'] != null &&
        productDetials['attributes'].isNotEmpty) {
      var attributes = productDetials['attributes'];

      for (var attr in attributes) {
        String attrName = attr['name']?.toString().toLowerCase() ?? '';

        if (attrName.contains('color')) {
          // Extract colors from attributes
          List<String> colorValues = List<String>.from(attr['values'] ?? []);
          colors.assignAll(colorValues);
          print("Extracted colors from attributes: $colors");
        } else if (attrName.contains('size')) {
          // Extract sizes from attributes
          List<String> sizeValues = List<String>.from(attr['values'] ?? []);
          sizes.assignAll(sizeValues);
          print("Extracted sizes from attributes: $sizes");
        }
      }
    }

    // If attributes didn't have data, extract from variants
    if (sizes.isEmpty && colors.isEmpty) {
      if (productDetials['variants'] != null) {
        List<dynamic> variants = productDetials['variants'];

        Set<String> uniqueSizes = {};
        Set<String> uniqueColors = {};

        for (var variant in variants) {
          String variantName =
              variant['variant_name']?.toString().toLowerCase() ?? '';

          // Check if it's a size
          if (variantName.contains('s') ||
              variantName.contains('m') ||
              variantName.contains('l') ||
              variantName.contains('xl') ||
              variantName.contains('xxl') ||
              variantName.contains('xs')) {
            uniqueSizes.add(variantName.toUpperCase());
          }
          // Check if it's a color (common color names)
          else if (variantName.isNotEmpty &&
              (variantName.contains('red') ||
                  variantName.contains('blue') ||
                  variantName.contains('green') ||
                  variantName.contains('black') ||
                  variantName.contains('white') ||
                  variantName.contains('yellow') ||
                  variantName.contains('purple') ||
                  variantName.contains('pink') ||
                  variantName.contains('brown') ||
                  variantName.contains('gray') ||
                  variantName.contains('grey'))) {
            uniqueColors
                .add(variantName[0].toUpperCase() + variantName.substring(1));
          }
          // If it's not clearly a size or color, check the variant's attributes if available
          else if (variantName.isNotEmpty && variant['attributes'] != null) {
            // You can add logic here to check variant-specific attributes
            // For now, just add to colors
            uniqueColors
                .add(variantName[0].toUpperCase() + variantName.substring(1));
          }
        }

        sizes.assignAll(uniqueSizes.toList());
        colors.assignAll(uniqueColors.toList());

        print("Extracted sizes from variants: $sizes");
        print("Extracted colors from variants: $colors");
      }
    }

    // Initialize selectors with the extracted data
    initializeSelectors();
  }

  void getVariantDetails() {
    if (productDetials['type'] == 'variable' ||
        productDetials['type'] == 'variant') {
      if (productDetials['variant_options'] != null) {
        var options = productDetials['variant_options'];
        if (options is String) {
          productVariantOption = json.decode(options);
        } else {
          productVariantOption = options;
        }

        List<String> selectedVariantList = [];
        for (var item in productVariantOption) {
          labels.add(item['label']);
          labelVariant.add(item['variants']);
          if (item['variants'] != null && item['variants'].isNotEmpty) {
            String initialVariant = item['variants'][0].toString();
            selectedVariantList.add(initialVariant);
            selectedVariant[item['label']] = initialVariant;
          }
        }
        joinedVariants.value = selectedVariantList.join('/');
      }
    }
  }

  void onSelectVariant(String label, String variant) {
    selectedVariant[label] = variant;
    updateJoinedVariants();
  }

  void updateJoinedVariants() {
    List<String> variantList = [];
    for (var label in selectedVariant.keys) {
      variantList.add(selectedVariant[label]!);
    }
    joinedVariants.value = variantList.join('/');
    print('joingt+++++ $joinedVariants');
    updateVariantIndex();
  }

  void updateVariantIndex() {
    final variantIds = productDetials['variant_ids'];
    final variants = productDetials['variants'];
    if (variantIds is! List || variants is! List) return;

    final matchedIndex = variantIds.indexWhere((entry) =>
        entry is Map && entry['variant']?.toString() == joinedVariants.value);
    if (matchedIndex < 0 || matchedIndex >= variants.length) return;

    selectedVariantIndex.value = matchedIndex;
    final stock = selectedVariantStockLimit;
    if (stock != null && count.value > stock) {
      count.value = stock > 0 ? stock : 1;
    }
    if (selectedImageIndex.value != 0) selectedImageIndex.value = 0;
  }

  bool containsExactSize(String variants, String target) {
    // Split the string into parts based on the delimiter
    List<String> parts = variants.split('/');
    // Check if any part matches the target size
    return parts.contains(target);
  }

  Future<bool?> addToCart() async {
    final variant = selectedVariantData;
    if (variant == null) {
      HelperFunctions().showSnackBarError(
        'This product option is not available. Please choose another option.',
      );
      return null;
    }
    final productIdValue =
        (productDetials['_id'] ?? productDetials['id'] ?? productId ?? '')
            .toString()
            .trim();
    final variantIdValue =
        (variant['_id'] ?? variant['id'] ?? '').toString().trim();
    if (productIdValue.isEmpty || variantIdValue.isEmpty) {
      HelperFunctions().showSnackBarError(
        'This product option is missing its identifier. Please refresh the product and try again.',
      );
      return null;
    }
    if (!selectedVariantInStock) {
      HelperFunctions()
          .showSnackBarError('This option is currently out of stock.');
      return null;
    }
    final stock = selectedVariantStockLimit;
    if (stock != null && count.value > stock) {
      count.value = stock;
    }

    final isGuestCart = !AuthDetails.isUserLogin();
    isLoading.value = true;
    try {
      final response = await CartService.to.manageCart(
          productId: productIdValue,
          variantId: variantIdValue,
          quantity: count.value,
          product: Map<String, dynamic>.from(productDetials));
      // Guest cart writes are local and intentionally return null. For an
      // authenticated cart, null or an explicit failure status means the
      // server write was not confirmed. Capture mode before awaiting because
      // an expired session may be cleared while the request is in flight.
      if (isGuestCart) return true;
      if (response == null) return false;
      final status = response['status'];
      if (status is num && status >= 400) return false;
      final statusText = status?.toString().toLowerCase();
      if (statusText == 'error' ||
          statusText == 'failed' ||
          statusText == 'fail') {
        return false;
      }
      return true;
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onReady() {
    super.onReady();
  }

  void increment() {
    if (canIncrementQuantity) {
      count.value++;
    }
  }

  void decrement() {
    if (count.value != 1) {
      count.value--;
    }
  }

  @override
  void dispose() {
    super.dispose();
    pageController.dispose();
  }

  List size = [
    {
      "size": "S",
    },
    {
      "size": "M",
    },
    {
      "size": "L",
    },
    {
      "size": "XL",
    },
  ];

  static String productShareUrl(String slug) =>
      '${url}product/${Uri.encodeComponent(slug.trim())}';

  void shareContent(BuildContext context) {
    final slug = (productDetials['slug'] ?? '').toString().trim();
    if (slug.isEmpty) {
      HelperFunctions().showSnackBarError('Product link is not available yet');
      return;
    }

    final name = (productDetials['name'] ?? '').toString().trim();
    final urlToShare = productShareUrl(slug);
    final text = name.isEmpty
        ? 'Check this out on $appName\n$urlToShare'
        : 'Check out $name on $appName\n$urlToShare';

    final renderBox = context.findRenderObject() as RenderBox?;
    final origin = renderBox != null
        ? renderBox.localToGlobal(Offset.zero) & renderBox.size
        : null;

    Share.share(
      text,
      subject: name.isEmpty ? appName : name,
      sharePositionOrigin: origin,
    );
  }
}
