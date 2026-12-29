import "package:share_plus/share_plus.dart";
import "package:foddu/constants/constants.dart";
import "package:foddu/constants/helper_functions.dart";
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:foddu/app/controllers/api_exception_handle_controller.dart';
import 'package:foddu/app/data/basic_provider.dart';
import 'package:foddu/app/modules/auth/auth_details.dart';
import 'package:foddu/core/services/cartServcie.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/intl.dart';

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
  final int _currentPage = 0;
  var similarProduct = [].obs;
  var selectedPageIndex = 0.obs;
  var isAlreadyInCart = false.obs;
  var getYourSize = "S".obs;
  var categoriesId = [];
  List<String> cateogries = [];

  var productId;

  var labelVariant = [].obs;
  var labels = [].obs;
  var variantString = ''.obs;
  var joinedVariants = ''.obs;
  Map<String, String> selectedVariants = {};
  var selectedVariantIndex = 0.obs;
  var selectedVariant = {}.obs;
  var productVariantOption = List<dynamic>.empty();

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

  /// The storefront uses a small quantity picker even when inventory is high.
  /// Keep that existing UX limit and tighten it when the selected option has
  /// a smaller known stock quantity.
  static const int maxPurchaseQuantity = 10;

  Map<dynamic, dynamic>? get selectedVariantData {
    final variants = productDetials['variants'];
    final index = selectedVariantIndex.value;
    if (variants is! List || index < 0 || index >= variants.length) return null;
    final variant = variants[index];
    return variant is Map ? variant : null;
  }

  bool get requiresVariantSelection {
    final variants = productDetials['variants'];
    return variants is List && variants.isNotEmpty;
  }

  int? get selectedVariantStockLimit {
    final stockSource = selectedVariantData ?? productDetials;
    final rawQuantity = stockSource['quantity'];
    if (rawQuantity is num) return rawQuantity.toInt();
    return num.tryParse(rawQuantity?.toString().trim() ?? '')?.toInt();
  }

  int get maxSelectableQuantity {
    final stock = selectedVariantStockLimit;
    if (stock == null) return maxPurchaseQuantity;
    return stock.clamp(0, maxPurchaseQuantity).toInt();
  }

  bool get isSelectedVariantInStock {
    final stockSource = selectedVariantData ?? productDetials;
    final stock = selectedVariantStockLimit;
    if (stock != null && stock <= 0) return false;

    final status =
        (stockSource['stock_status'] ?? productDetials['stock_status'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    return status != 'out_of_stock' && status != 'outofstock';
  }

  bool get canAddSelectedVariant {
    final variants = productDetials['variants'];
    if (variants is! List || variants.isEmpty) return false;
    if (requiresVariantSelection && selectedVariantData == null) return false;
    final variantId = selectedVariantData?['_id']?.toString().trim() ?? '';
    if (requiresVariantSelection && variantId.isEmpty) return false;
    return isSelectedVariantInStock &&
        count.value >= 1 &&
        count.value <= maxSelectableQuantity &&
        maxSelectableQuantity > 0 &&
        !isLoading.value;
  }

  void _clampQuantityToSelectedStock() {
    final maximum = maxSelectableQuantity;
    if (maximum <= 0) {
      count.value = 1;
    } else if (count.value > maximum) {
      count.value = maximum;
    } else if (count.value < 1) {
      count.value = 1;
    }
  }

  @override
  Future<void> onInit() async {
    super.onInit();
    selectedVariantIndex.value = 0;
    pageController = PageController(
        initialPage: _currentPage, viewportFraction: 0.8, keepPage: true);
    pinCodeController = TextEditingController();
    try {
      final argument = Get.arguments;
      final argumentProductId = argument is Map
          ? argument['productId']?.toString().trim()
          : argument?.toString().trim();
      final routeProductId = Get.parameters['productId']?.trim();
      final resolvedProductId = [routeProductId, argumentProductId]
          .whereType<String>()
          .firstWhere((value) => value.isNotEmpty, orElse: () => '');
      productId = resolvedProductId.isNotEmpty
          ? resolvedProductId
          : box.read('tempProductId');
      if (productId != null && productId.toString().trim().isNotEmpty) {
        productId = productId.toString().trim();
        box.write('tempProductId', productId);
      }
    } catch (e) {
      print('product details init error $e');
    }

    if (productId == null || productId.toString().trim().isEmpty) {
      isLoading.value = false;
      return;
    }

    await getProductDetials(id: productId.toString());

    if (productDetials.containsKey('categories') &&
        productDetials['categories'] != null) {
      categoriesId.addAll(productDetials['categories']);
    }

    for (var element in categoriesId) {
      cateogries.add("${element['_id']}");
    }

    getSimilarProduct(cateogries);
    extractAttributes();
    // ✅ ADD THIS: Initialize selectors after extracting attributes
    initializeSelectors();
    getVariantDetails();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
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
        productDetials['variants'] is! List) {
      return;
    }

    List variants = productDetials['variants'];
    int variantIndex = -1;

    final targetSize =
        selectedSizeIndex.value >= 0 && selectedSizeIndex.value < sizes.length
            ? sizes[selectedSizeIndex.value].trim().toLowerCase()
            : null;
    final targetColor = selectedColorIndex.value >= 0 &&
            selectedColorIndex.value < colors.length
        ? colors[selectedColorIndex.value].trim().toLowerCase()
        : null;

    // Clear any previous match first so an unavailable combination cannot
    // silently add the previously selected variant to the cart.
    selectedVariantIndex.value = -1;

    for (int i = 0; i < variants.length; i++) {
      var variant = variants[i];
      if (variant is! Map) continue;
      final rawAttributes = variant['attributes'];
      final variantAttributes = <String, String>{};
      if (rawAttributes is Map) {
        for (final entry in rawAttributes.entries) {
          variantAttributes[entry.key.toString().toLowerCase()] =
              entry.value.toString().trim().toLowerCase();
        }
      }

      if (variantAttributes.isNotEmpty) {
        // Match by attributes
        bool isMatch = true;
        if (targetSize != null && variantAttributes['size'] != targetSize) {
          isMatch = false;
        }
        if (targetColor != null && variantAttributes['color'] != targetColor) {
          isMatch = false;
        }

        if (isMatch) {
          variantIndex = i;
          break;
        }
      } else {
        // Fallback to name matching
        final variantName = (variant['variant_name'] ?? variant['name'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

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
      _clampQuantityToSelectedStock();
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

  Future<void> getProductDetials({required String id}) async {
    isLoading.value = true;
    try {
      final response = await BasicProvider("products/$id")
          .getRequest()
          .catchError(handleError);
      if (response == null || response is! Map) return;

      final payload = response['data'] is Map ? response['data'] : response;
      if (payload is! Map) return;
      productDetials.assignAll(Map<String, dynamic>.from(payload));

      final gallery = productDetials['gallery'];
      if (gallery is List) productGallery.assignAll(gallery);

      // First try to extract from attributes (more reliable)
      if (productDetials['attributes'] is List &&
          (productDetials['attributes'] as List).isNotEmpty) {
        final attributes = productDetials['attributes'] as List;

        for (var attr in attributes) {
          if (attr is! Map) continue;
          String attrName = attr['name']?.toString().toLowerCase() ?? '';

          if (attrName.contains('color')) {
            // Extract colors from attributes
            final colorValues = _stringValues(attr['values']);
            colors.assignAll(colorValues);
            print("Extracted colors from attributes: $colors");
          } else if (attrName.contains('size')) {
            // Extract sizes from attributes
            final sizeValues = _stringValues(attr['values']);
            sizes.assignAll(sizeValues);
            print("Extracted sizes from attributes: $sizes");
          }
        }
      }

      // If attributes didn't have data, extract from variants
      if (sizes.isEmpty && colors.isEmpty) {
        if (productDetials['variants'] is List) {
          final variants = productDetials['variants'] as List;

          final uniqueSizes = <String>{};
          final uniqueColors = <String>{};
          const knownColors = {
            'red',
            'blue',
            'green',
            'black',
            'white',
            'yellow',
            'purple',
            'pink',
            'brown',
            'gray',
            'grey',
            'orange',
            'beige',
            'navy',
            'silver',
            'gold',
            'cream',
            'maroon',
            'teal',
            'tan',
          };

          for (var variant in variants) {
            if (variant is! Map) continue;
            final attributes = variant['attributes'];
            if (attributes is Map) {
              for (final entry in attributes.entries) {
                final key = entry.key.toString().toLowerCase();
                final value = entry.value.toString().trim();
                if (key.contains('size') && value.isNotEmpty) {
                  uniqueSizes.add(value);
                } else if (key.contains('color') && value.isNotEmpty) {
                  uniqueColors.add(value);
                }
              }
            } else {
              final name =
                  (variant['variant_name'] ?? variant['name'] ?? '').toString();
              final parts = name
                  .split(RegExp(r'\s*[/,|]\s*'))
                  .map((part) => part.trim())
                  .where((part) => part.isNotEmpty);
              for (final part in parts) {
                final normalized = part.toLowerCase();
                if (RegExp(r'^(xxxs|xxs|xs|s|m|l|xl|xxl|xxxl|\d+)$')
                    .hasMatch(normalized)) {
                  uniqueSizes.add(part.toUpperCase());
                } else if (knownColors.contains(normalized)) {
                  uniqueColors.add(part);
                }
              }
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
    } finally {
      isLoading.value = false;
    }
  }

  List<String> _stringValues(dynamic values) => values is List
      ? values.map((value) => value.toString()).toList()
      : <String>[];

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

        if (productVariantOption is! List) return;
        labels.clear();
        labelVariant.clear();
        selectedVariant.clear();

        List<String> selectedVariantList = [];
        for (var item in productVariantOption) {
          if (item is! Map || item['variants'] is! List) continue;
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
    final variants = productDetials['variants'];
    if (variants is! List) return;
    selectedVariantIndex.value = -1;
    for (int i = 0; i < variants.length; i++) {
      final variant = variants[i];
      if (variant is Map &&
          joinedVariants.value == variant['variant']?.toString()) {
        selectedVariantIndex.value = i;
        _clampQuantityToSelectedStock();
        return;
      }
    }
    _clampQuantityToSelectedStock();
  }

  bool containsExactSize(String variants, String target) {
    // Split the string into parts based on the delimiter
    List<String> parts = variants.split('/');
    // Check if any part matches the target size
    return parts.contains(target);
  }

  Future<bool> addToCart() async {
    final variants = productDetials['variants'];
    if (!canAddSelectedVariant || variants is! List || variants.isEmpty) {
      if (!isSelectedVariantInStock || maxSelectableQuantity <= 0) {
        HelperFunctions().showSnackBarError('This option is out of stock.');
        return false;
      }
      if (count.value > maxSelectableQuantity) {
        HelperFunctions().showSnackBarError(
            'Only $maxSelectableQuantity item(s) are available.');
        _clampQuantityToSelectedStock();
        return false;
      }
      HelperFunctions().showSnackBarError('This product is unavailable.');
      return false;
    }
    final index = selectedVariantIndex.value;
    if (index < 0 || index >= variants.length || variants[index] is! Map) {
      HelperFunctions().showSnackBarError(
          'Please select an available product option before adding to cart.');
      return false;
    }
    final variantId = variants[index]['_id']?.toString() ?? '';
    if (variantId.isEmpty || productId == null) {
      HelperFunctions()
          .showSnackBarError('This product cannot be added right now.');
      return false;
    }

    isLoading.value = true;
    try {
      final response = await CartService.to.manageCart(
          productId: productId,
          variantId: variantId,
          quantity: count.value,
          product: Map<String, dynamic>.from(productDetials));
      // Guest additions are saved locally and intentionally return null;
      // signed-in additions need a non-null server response before success UI.
      return !AuthDetails.isUserLogin() || response != null;
    } finally {
      isLoading.value = false;
    }
  }

  void increment() {
    if (count.value < maxSelectableQuantity &&
        count.value < maxPurchaseQuantity &&
        isSelectedVariantInStock) {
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
