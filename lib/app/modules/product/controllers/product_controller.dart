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
  var productReviewCount = 0.obs;
  final RxMap<int, int> productRatingBreakdown = <int, int>{}.obs;
  final RxnInt selectedStarFilter = RxnInt();
  var isReviewLoading = false.obs;
  var isLoadingMoreProductReviews = false.obs;
  var hasMoreProductReviews = false.obs;
  var showAllProductReviews = false.obs;
  var reviewLoadError = ''.obs;
  int _reviewRequestGeneration = 0;
  int _productReviewsPage = 1;
  static const int _productReviewsPageSize = 10;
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

  /// Simple products can be purchased without a selected variant. Variable
  /// products and products that expose variant records require a valid choice.
  bool get requiresVariantSelection {
    final type =
        (productDetials['type'] ?? 'simple').toString().trim().toLowerCase();
    final variants = productDetials['variants'];
    return type == 'variable' ||
        type == 'variant' ||
        (variants is List && variants.isNotEmpty);
  }

  int? get selectedVariantStockLimit {
    final quantity = selectedVariantData?['quantity'] ??
        (requiresVariantSelection ? null : productDetials['quantity']);
    if (quantity is num) return quantity.toInt();
    return num.tryParse(quantity?.toString() ?? '')?.toInt();
  }

  bool get selectedVariantInStock {
    if (productDetials.isEmpty) return false;
    final variant = selectedVariantData;
    if (variant == null && requiresVariantSelection) return false;
    final Map<dynamic, dynamic> stockSource =
        variant ?? Map<dynamic, dynamic>.from(productDetials);
    final quantity = stockSource['quantity'];
    if (quantity != null) {
      final parsedQuantity = quantity is num
          ? quantity.toDouble()
          : double.tryParse(quantity.toString());
      if (parsedQuantity != null) return parsedQuantity > 0;
    }

    final status =
        (stockSource['stock_status'] ?? productDetials['stock_status'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    final inStockFlag = stockSource['in_stock'] ?? productDetials['in_stock'];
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
      (!requiresVariantSelection || selectedVariantData != null) &&
      selectedVariantInStock &&
      !isLoading.value;

  bool get isSelectedVariantAddedToCart {
    final productId =
        (productDetials['_id'] ?? productDetials['id'] ?? '').toString();
    final selectedVariantId =
        (selectedVariantData?['_id'] ?? selectedVariantData?['id'] ?? '')
            .toString();
    if (productId.isEmpty ||
        (requiresVariantSelection && selectedVariantId.isEmpty)) {
      return false;
    }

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

    final reviewProductId = productId?.toString().trim() ?? '';
    if (reviewProductId.isNotEmpty) isReviewLoading.value = true;
    try {
      await getProductDetials(id: productId);
    } finally {
      if (reviewProductId.isNotEmpty) {
        unawaited(getProductReviews(reviewProductId));
      } else {
        isReviewLoading.value = false;
      }
    }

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
      'product_id': productId,
      'rating': rating,
      'comment': trimmedSummary,
    };
    isReviewSubmitting.value = true;
    try {
      final response = await BasicProvider("customer/reviews")
          .postRequest(form)
          .catchError(handleError);
      if (response == null) return false;
      if (response is Map) {
        final status = response['status']?.toString().toLowerCase();
        if (status == 'error' || status == 'failed' || status == 'fail') {
          return false;
        }
      }
      selectedStarFilter.value = null;
      await getProductDetials(id: productId.toString());
      await getProductReviews(productId.toString());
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
    if (response is Map) {
      final productResponse = Map<String, dynamic>.from(response);
      final embeddedReviews = _parseProductReviews(productResponse);
      final summaryCount = _reviewCountFromMap(productResponse);
      if (embeddedReviews != null) {
        productReview.assignAll(embeddedReviews.items);
        productReviewCount.value =
            embeddedReviews.totalCount ?? embeddedReviews.items.length;
        _syncProductRatingBreakdown(embeddedReviews.breakdown);
      } else if (summaryCount != null) {
        productReviewCount.value = summaryCount;
        if (summaryCount == 0) {
          _syncProductRatingBreakdown(null);
        }
      }
    }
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

  /// Loads the public product review list. Review reads are public; only
  /// submitting a review requires a customer session.
  Future<void> getProductReviews(String id) async {
    final normalizedId = id.trim();
    if (normalizedId.isEmpty) {
      _reviewRequestGeneration++;
      isReviewLoading.value = false;
      reviewLoadError.value = 'Reviews could not be loaded.';
      return;
    }

    final requestGeneration = ++_reviewRequestGeneration;
    _productReviewsPage = 1;
    isReviewLoading.value = true;
    isLoadingMoreProductReviews.value = false;
    hasMoreProductReviews.value = false;
    reviewLoadError.value = '';
    try {
      final response = await BasicProvider(
        'customer/reviews/product/${Uri.encodeComponent(normalizedId)}',
      ).getRequest(
        queryParams: {
          'page': _productReviewsPage,
          'limit': _productReviewsPageSize,
        },
        includeAuth: false,
      );
      if (requestGeneration != _reviewRequestGeneration) return;
      final parsed = _parseProductReviews(response);
      if (parsed == null) {
        throw const FormatException('Unexpected product reviews response');
      }

      productReview.assignAll(parsed.items);
      final parsedCount = parsed.totalCount ?? parsed.items.length;
      final summaryCount = _reviewCountFromMap(
        Map<dynamic, dynamic>.from(productDetials),
      );
      productReviewCount.value = parsed.hasExplicitTotal
          ? parsedCount
          : (summaryCount != null && summaryCount > parsedCount
              ? summaryCount
              : parsedCount);
      hasMoreProductReviews.value =
          productReview.length < productReviewCount.value;
      productDetials['rating_count'] = productReviewCount.value;
      productDetials['average_rating'] = productReviewCount.value == 0
          ? null
          : parsed.averageRating ?? productDetials['average_rating'];
      _syncProductRatingBreakdown(parsed.breakdown);
    } catch (error) {
      // A failed public read must not expire a customer's session or appear as
      // a successful empty result. Keep embedded/cached review content visible.
      if (requestGeneration == _reviewRequestGeneration) {
        debugPrint('Product reviews unavailable: $error');
        reviewLoadError.value = 'Reviews could not be loaded.';
      }
    } finally {
      if (requestGeneration == _reviewRequestGeneration) {
        isReviewLoading.value = false;
      }
    }
  }

  Future<void> loadMoreProductReviews() async {
    if (isReviewLoading.value ||
        isLoadingMoreProductReviews.value ||
        !hasMoreProductReviews.value) {
      return;
    }

    final normalizedId = productId?.toString().trim() ?? '';
    if (normalizedId.isEmpty) return;

    final requestGeneration = _reviewRequestGeneration;
    final nextPage = _productReviewsPage + 1;
    isLoadingMoreProductReviews.value = true;
    reviewLoadError.value = '';
    try {
      final response = await BasicProvider(
        'customer/reviews/product/${Uri.encodeComponent(normalizedId)}',
      ).getRequest(
        queryParams: {'page': nextPage, 'limit': _productReviewsPageSize},
        includeAuth: false,
      );
      if (requestGeneration != _reviewRequestGeneration) return;

      final parsed = _parseProductReviews(response);
      if (parsed == null) {
        throw const FormatException('Unexpected product reviews response');
      }
      if (parsed.items.isEmpty) {
        hasMoreProductReviews.value = false;
        return;
      }

      productReview.addAll(parsed.items);
      _productReviewsPage = nextPage;

      final parsedCount = parsed.totalCount ?? 0;
      final summaryCount = _reviewCountFromMap(
        Map<dynamic, dynamic>.from(productDetials),
      );
      final knownCount = [
        productReviewCount.value,
        parsedCount,
        summaryCount ?? 0,
        productReview.length,
      ].reduce((current, value) => value > current ? value : current);
      productReviewCount.value = knownCount;
      hasMoreProductReviews.value = productReview.length < knownCount;
      _syncProductRatingBreakdown(
        parsed.breakdown ??
            (productRatingBreakdown.isNotEmpty
                ? Map<int, int>.from(productRatingBreakdown)
                : null),
      );
    } catch (error) {
      if (requestGeneration == _reviewRequestGeneration) {
        debugPrint('More product reviews unavailable: $error');
        reviewLoadError.value = 'More reviews could not be loaded.';
      }
    } finally {
      if (requestGeneration == _reviewRequestGeneration) {
        isLoadingMoreProductReviews.value = false;
      }
    }
  }

  Future<void> retryProductReviews() {
    return getProductReviews(productId?.toString() ?? '');
  }

  void toggleStarFilter(int star) {
    if (star < 1 || star > 5) return;
    selectedStarFilter.value = selectedStarFilter.value == star ? null : star;
  }

  void clearStarFilter() {
    selectedStarFilter.value = null;
  }

  String? get currentReviewerName => _extractUserString(
        AuthDetails.getUserDetails(),
        const ['name', 'full_name', 'username'],
      );

  String? get currentReviewerEmail => _extractUserString(
        AuthDetails.getUserDetails(),
        const ['email'],
      );

  void _syncProductRatingBreakdown(Map<int, int>? parsedBreakdown) {
    if (productReviewCount.value <= 0) {
      productRatingBreakdown.clear();
      selectedStarFilter.value = null;
      return;
    }
    if (parsedBreakdown != null && parsedBreakdown.isNotEmpty) {
      productRatingBreakdown.assignAll(parsedBreakdown);
      return;
    }
    if (productReview.isNotEmpty &&
        productReview.length >= productReviewCount.value) {
      final counts = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
      for (final raw in productReview) {
        if (raw is! Map) continue;
        final rating = num.tryParse((raw['rating'] ?? '').toString())?.round();
        if (rating != null && rating >= 1 && rating <= 5) {
          counts[rating] = (counts[rating] ?? 0) + 1;
        }
      }
      productRatingBreakdown.assignAll(counts);
      return;
    }
    productRatingBreakdown.clear();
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
    if (variant == null && requiresVariantSelection) {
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
        (variant?['_id'] ?? variant?['id'] ?? '').toString().trim();
    if (productIdValue.isEmpty ||
        (requiresVariantSelection && variantIdValue.isEmpty)) {
      HelperFunctions().showSnackBarError(
        'Product details are incomplete. Please refresh the product and try again.',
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

class _ParsedProductReviews {
  const _ParsedProductReviews({
    required this.items,
    this.totalCount,
    this.hasExplicitTotal = false,
    this.averageRating,
    this.breakdown,
  });

  final List<dynamic> items;
  final int? totalCount;
  final bool hasExplicitTotal;
  final double? averageRating;
  final Map<int, int>? breakdown;
}

_ParsedProductReviews? _parseProductReviews(dynamic response) {
  if (response is List) {
    final items = response.whereType<Map>().toList();
    return _ParsedProductReviews(
      items: items,
      totalCount: items.length,
      hasExplicitTotal: false,
    );
  }
  if (response is! Map) return null;

  final map = Map<dynamic, dynamic>.from(response);
  final status = map['status']?.toString().toLowerCase();
  if (map['success'] == false ||
      map['error'] != null ||
      status == 'error' ||
      status == 'failed' ||
      status == 'fail') {
    return null;
  }

  final totalFromParent = _reviewCountFromMap(map);
  final averageFromParent = _reviewAverageFromMap(map);
  final breakdownFromParent = _reviewBreakdownFromMap(map);
  for (final key in const [
    'reviews',
    'docs',
    'items',
    'results',
    'data',
    'result',
  ]) {
    if (!map.containsKey(key)) continue;
    final parsed = _parseProductReviews(map[key]);
    if (parsed == null) continue;

    final nestedTotal = parsed.totalCount;
    final total = totalFromParent ?? nestedTotal;
    final hasExplicitTotal = totalFromParent != null || parsed.hasExplicitTotal;
    return _ParsedProductReviews(
      items: parsed.items,
      totalCount: total != null && total > parsed.items.length
          ? total
          : parsed.items.length,
      hasExplicitTotal: hasExplicitTotal,
      averageRating: averageFromParent ?? parsed.averageRating,
      breakdown: breakdownFromParent ?? parsed.breakdown,
    );
  }
  return null;
}

int? _reviewCountFromMap(Map<dynamic, dynamic> map) {
  const countKeys = [
    'total_reviews',
    'totalReviews',
    'review_count',
    'reviews_count',
    'rating_count',
    'total_count',
    'totalCount',
    'total_docs',
    'totalDocs',
    'total',
    'count',
  ];
  for (final key in countKeys) {
    final value = map[key];
    if (value is num) return value.toInt();
    final parsed = int.tryParse(value?.toString() ?? '');
    if (parsed != null) return parsed;
  }

  for (final key in const ['summary', 'pagination', 'meta', 'rating']) {
    final nested = map[key];
    if (nested is Map) {
      final count = _reviewCountFromMap(Map<dynamic, dynamic>.from(nested));
      if (count != null) return count;
    }
  }
  return null;
}

double? _reviewAverageFromMap(Map<dynamic, dynamic> map) {
  for (final key in const [
    'average_rating',
    'averageRating',
    'avg_rating',
    'rating_average',
  ]) {
    final value = map[key];
    if (value is num) return value.toDouble();
    final parsed = double.tryParse(value?.toString() ?? '');
    if (parsed != null) return parsed;
  }

  for (final key in const ['summary', 'rating']) {
    final nested = map[key];
    if (nested is Map) {
      final average = _reviewAverageFromMap(Map<dynamic, dynamic>.from(nested));
      if (average != null) return average;
    }
  }
  return null;
}

Map<int, int>? _reviewBreakdownFromMap(Map<dynamic, dynamic> map) {
  final rawBreakdown = map['breakdown'];
  if (rawBreakdown is Map) {
    final normalized = <int, int>{};
    var foundStarKey = false;
    for (int star = 1; star <= 5; star++) {
      final hasKey = rawBreakdown.containsKey(star.toString()) ||
          rawBreakdown.containsKey(star);
      if (hasKey) foundStarKey = true;
      final value = rawBreakdown[star.toString()] ?? rawBreakdown[star];
      final count = value is num
          ? value.toInt()
          : int.tryParse(value?.toString() ?? '') ?? 0;
      normalized[star] = count < 0 ? 0 : count;
    }
    if (foundStarKey) return normalized;
  }

  for (final key in const ['summary', 'rating', 'data', 'result']) {
    final nested = map[key];
    if (nested is Map) {
      final breakdown =
          _reviewBreakdownFromMap(Map<dynamic, dynamic>.from(nested));
      if (breakdown != null) return breakdown;
    }
  }
  return null;
}

String? _extractUserString(dynamic source, List<String> keys) {
  if (source is! Map) return null;
  for (final key in keys) {
    final value = source[key]?.toString().trim();
    if (value != null && value.isNotEmpty && value.toLowerCase() != 'null') {
      return value;
    }
  }
  for (final nestedKey in const ['user', 'customer', 'userData', 'data']) {
    final nested = source[nestedKey];
    if (nested is Map) {
      final found = _extractUserString(nested, keys);
      if (found != null) return found;
    }
  }
  return null;
}
