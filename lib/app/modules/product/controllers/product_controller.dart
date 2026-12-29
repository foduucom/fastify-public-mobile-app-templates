import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/data/services/recently_viewed_products_service.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/constants/product_helper.dart';

class ProductController extends GetxController
    with BaseController, GetTickerProviderStateMixin {
  ProductController({this.initialProductId});

  final String? initialProductId;

  var isLoading = false.obs;
  var productDetials = {}.obs;
  var reviewsData = {}.obs;
  var isLoadingReviews = false.obs;
  var reviewLoadError = ''.obs;
  var isSubmittingReview = false.obs;
  var selectedReviewRating = RxnInt();
  var isAddingToCart = false.obs;
  var box = GetStorage();
  var pageController = PageController();
  int _currentPage = 0;
  var selectedPageIndex = 0.obs;

  var productId;

  var labelVariant = [].obs;
  var labels = [].obs;
  var variantString = ''.obs;
  var joinedVariants = ''.obs;
  Map<String, String> selectedVariants = {};
  var selectedVariantIndex = 0.obs;
  var selectedVariant = {}.obs;
  var productVariantOption = List<dynamic>.empty();
  int _reviewsRequestId = 0;

  Map<String, dynamic>? get selectedVariantData {
    final variants = productDetials['variants'];
    final index = selectedVariantIndex.value;
    if (variants is! List || index < 0 || index >= variants.length) return null;
    final variant = variants[index];
    return variant is Map ? Map<String, dynamic>.from(variant) : null;
  }

  bool get requiresVariantSelection {
    final type = (productDetials['type'] ?? 'simple').toString().toLowerCase();
    final variants = productDetials['variants'];
    return type == 'variable' ||
        type == 'variant' ||
        (variants is List && variants.isNotEmpty);
  }

  int? get selectedVariantStockLimit {
    final raw = selectedVariantData?['quantity'] ??
        (requiresVariantSelection ? null : productDetials['quantity']);
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '');
  }

  bool get selectedVariantInStock {
    if (productDetials.isEmpty) return false;
    final variant = selectedVariantData;
    if (variant == null && requiresVariantSelection) return false;
    final source = variant ?? Map<String, dynamic>.from(productDetials);
    final rawQuantity = source['quantity'];
    if (rawQuantity != null) {
      final quantity = rawQuantity is num
          ? rawQuantity.toDouble()
          : double.tryParse(rawQuantity.toString());
      if (quantity != null) return quantity > 0;
    }
    final status =
        (source['stock_status'] ?? productDetials['stock_status'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    final inStock = source['in_stock'] ?? productDetials['in_stock'];
    return inStock != false &&
        inStock?.toString().toLowerCase() != 'false' &&
        status != 'out_of_stock' &&
        status != 'out of stock';
  }

  bool get canIncrementQuantity {
    final stock = selectedVariantStockLimit;
    final limit = stock != null && stock < 10 ? stock : 10;
    return selectedVariantInStock && count.value < limit;
  }

  bool get canAddSelectedVariant =>
      selectedVariantInStock &&
      (!requiresVariantSelection || selectedVariantData != null) &&
      !isAddingToCart.value;

  final count = 1.obs;
  late AnimationController controller;
  late Animation<double> scaleAnimation;

  @override
  Future<void> onInit() async {
    super.onInit();
    selectedVariantIndex.value = 0;
    pageController = PageController(
        initialPage: _currentPage, viewportFraction: 0.8, keepPage: true);
    try {
      final routeId = Get.parameters['productId']?.trim();
      final argument = Get.arguments;
      final argumentId =
          argument is Map ? argument['productId']?.toString().trim() : null;
      final resolvedId = [initialProductId, routeId, argumentId]
          .map((value) => value?.trim())
          .firstWhere((value) => value != null && value.isNotEmpty,
              orElse: () => null);
      productId = resolvedId ?? box.read('tempProductId')?.toString();
      if (resolvedId != null) box.write('tempProductId', resolvedId);
    } catch (e) {
      print('product details init error $e');
    }

    if (productId == null || productId.toString().trim().isEmpty) return;
    await getProductDetials(id: productId);
    await getProductReviews(id: productId);

    getVariantDetails();
    controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 300),
    );
    scaleAnimation = Tween<double>(begin: 1.0, end: 1.5).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeInOut),
    );
  }

  String getDate(String dateString) {
    DateTime dateTime = DateTime.parse(dateString);

    DateFormat dateFormat = DateFormat("dd MMM, yyyy");
    String formattedDate = dateFormat.format(dateTime);
    return formattedDate;
  }

  Future<void> getProductDetials({required String id}) async {
    isLoading.value = true;
    try {
      final response = await BasicProvider("products/$id")
          .getRequest()
          .catchError(handleError);
      if (response is Map) {
        productDetials.value = Map<String, dynamic>.from(response);
        try {
          final viewedProduct = Map<String, dynamic>.from(productDetials)
            ..['imageUrl'] = ProductHelper.getProductImage(
              Map<String, dynamic>.from(productDetials),
            );
          RecentlyViewedProductsService.instance.record(viewedProduct);
        } catch (error) {
          debugPrint('Could not save recently viewed product: $error');
        }
      }
    } catch (error) {
      debugPrint('Product details unavailable: $error');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> getProductReviews({required String id}) async {
    final requestId = ++_reviewsRequestId;
    isLoadingReviews.value = true;
    reviewLoadError.value = '';
    try {
      final response = await BasicProvider("review/product/$id")
          .getRequest()
          .catchError(handleError);
      if (requestId != _reviewsRequestId) return;
      if (response is Map) {
        final data = Map<String, dynamic>.from(response);
        final summary = data['summary'];
        final reviews = data['reviews'];
        if (summary is Map && reviews is Map && reviews['docs'] is List) {
          reviewsData.value = data;
        } else {
          reviewsData.clear();
          reviewLoadError.value = 'Review details are unavailable right now.';
        }
      } else {
        reviewsData.clear();
        reviewLoadError.value = 'Reviews could not be loaded.';
      }
    } catch (error) {
      debugPrint('Product reviews unavailable: $error');
      if (requestId == _reviewsRequestId) {
        reviewsData.clear();
        reviewLoadError.value = 'Reviews could not be loaded. Please retry.';
      }
    } finally {
      if (requestId == _reviewsRequestId) isLoadingReviews.value = false;
    }
  }

  Future<void> retryProductReviews() async {
    final id = productId?.toString().trim() ?? '';
    if (id.isEmpty) return;
    await getProductReviews(id: id);
  }

  Future<void> postReview(
      {required String comment, required int rating}) async {
    if (isSubmittingReview.value) return;
    if (comment.trim().isEmpty || rating < 1 || rating > 5) {
      HelperFunctions().showSnackBarError('Add a comment and valid rating.');
      return;
    }
    isSubmittingReview.value = true;
    try {
      final body = {
        "product_id": productId,
        "comment": comment.trim(),
        "rating": rating,
      };
      final response = await BasicProvider("review/create")
          .postRequest(body)
          .catchError(handleError);
      if (response == null) return;
      HelperFunctions().showSnackBarSuccess("Review added successfully.");
      await getProductReviews(id: productId.toString());
    } catch (error) {
      debugPrint('Product review submission failed: $error');
    } finally {
      isSubmittingReview.value = false;
    }
  }

  void getVariantDetails() {
    if (productDetials['type'] == 'variable' ||
        productDetials['type'] == 'variant') {
      labels.clear();
      labelVariant.clear();
      selectedVariant.clear();
      List<String> selectedVariantValues = [];

      var attributes = productDetials['attributes'];
      if (attributes != null && attributes is List) {
        for (var item in attributes) {
          labels.add(item['name']);
          labelVariant.add(item['values']);
          if (item['values'].isNotEmpty) {
            String initialValue = item['values'][0].toString();
            selectedVariantValues.add(initialValue);
            selectedVariant[item['name'].toString()] = initialValue;
          }
        }
      }
      joinedVariants.value = selectedVariantValues.join(' / ');
      updateVariantIndex();
    }
  }

  void onSelectVariant(String label, String variant) {
    selectedVariant[label] = variant;
    updateJoinedVariants();
  }

  void updateJoinedVariants() {
    List<String> variantList = [];
    for (var label in labels) {
      variantList.add(selectedVariant[label] ?? '');
    }
    joinedVariants.value = variantList.join(' / ');
    updateVariantIndex();
  }

  void updateVariantIndex() {
    var variants = productDetials['variants'];
    if (variants != null && variants is List) {
      for (int i = 0; i < variants.length; i++) {
        var variantAttrs = variants[i]['attributes'];
        if (variantAttrs != null && variantAttrs is Map) {
          bool isMatch = true;
          // Check if all selected attributes match this variant
          selectedVariant.forEach((key, value) {
            if (variantAttrs[key] != value) {
              isMatch = false;
            }
          });

          if (isMatch) {
            selectedVariantIndex.value = i;
            _clampQuantityToStock();
            return;
          }
        }
      }
    }
    selectedVariantIndex.value = -1;
    _clampQuantityToStock();
  }

  bool containsExactSize(String variants, String target) {
    List<String> parts = variants.split(' / ');
    return parts.contains(target);
  }

  Future<bool> addToCart() async {
    if (!canAddSelectedVariant) {
      HelperFunctions().showSnackBarError(
        selectedVariantInStock
            ? 'Select an available product option first.'
            : 'This product option is currently out of stock.',
      );
      return false;
    }
    final variantId = (selectedVariantData?['_id'] ??
            selectedVariantData?['id'] ??
            productDetials['variant_id'] ??
            '')
        .toString();
    if (requiresVariantSelection && variantId.isEmpty) {
      HelperFunctions().showSnackBarError('Select a valid product option.');
      return false;
    }
    final productIdentity =
        (productDetials['_id'] ?? productDetials['id'] ?? productId ?? '')
            .toString();
    if (productIdentity.isEmpty) {
      HelperFunctions().showSnackBarError('Product details are unavailable.');
      return false;
    }
    final stock = selectedVariantStockLimit;
    if (stock != null && count.value > stock) count.value = stock;
    isAddingToCart.value = true;
    try {
      final response = await CartService.to.manageCart(
        productId: productIdentity,
        variantId: variantId,
        quantity: count.value,
        product: Map<String, dynamic>.from(productDetials),
      );
      if (AuthDetails.isUserLogin() && response == null) return false;
      return true;
    } catch (error) {
      debugPrint('Product could not be added to cart: $error');
      HelperFunctions().showSnackBarError('Could not add this item to cart.');
      return false;
    } finally {
      isAddingToCart.value = false;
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

  void _clampQuantityToStock() {
    final stock = selectedVariantStockLimit;
    final effectiveMax = stock == null ? 10 : stock.clamp(0, 10);
    if (effectiveMax <= 0) {
      count.value = 1;
      return;
    }
    if (count.value > effectiveMax) count.value = effectiveMax;
  }

  List<dynamic> get visibleReviews {
    final reviewData = reviewsData['reviews'];
    final rawDocs = reviewData is Map ? reviewData['docs'] : null;
    final docs = rawDocs is List ? rawDocs : <dynamic>[];
    final rating = selectedReviewRating.value;
    if (rating == null) return docs;
    return docs.where((entry) {
      if (entry is! Map) return false;
      return int.tryParse(entry['rating']?.toString() ?? '') == rating;
    }).toList(growable: false);
  }

  void toggleReviewRating(int rating) {
    selectedReviewRating.value =
        selectedReviewRating.value == rating ? null : rating;
  }

  void decrement() {
    if (count.value != 1) {
      count.value--;
    }
  }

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

  @override
  void dispose() {
    super.dispose();
    pageController.dispose();
  }
}
