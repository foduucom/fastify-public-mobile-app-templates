import 'package:foddu/app/data/basic_provider.dart';
import 'package:get/get.dart';

/// Owns the product detail review list while keeping Daksh's existing public
/// review endpoints unchanged. Filtering and paging are client side because the
/// target endpoint currently exposes no documented pagination contract.
class ProductReviewsController extends GetxController {
  ProductReviewsController({required this.productId});

  final String productId;
  static const int pageSize = 5;

  final RxList<Map<String, dynamic>> reviews = <Map<String, dynamic>>[].obs;
  final RxnInt selectedRating = RxnInt();
  final RxInt visiblePage = 1.obs;
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxString errorMessage = ''.obs;

  int _loadGeneration = 0;

  List<Map<String, dynamic>> get filteredReviews {
    final rating = selectedRating.value;
    if (rating == null) return reviews.toList(growable: false);
    return reviews
        .where((review) => _ratingOf(review) == rating)
        .toList(growable: false);
  }

  List<Map<String, dynamic>> get visibleReviews {
    final source = filteredReviews;
    final end = (visiblePage.value * pageSize).clamp(0, source.length).toInt();
    return source.take(end).toList(growable: false);
  }

  bool get canLoadMore => visibleReviews.length < filteredReviews.length;

  double get averageRating {
    final values =
        reviews.map(_ratingOf).where((rating) => rating > 0).toList();
    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a + b) / values.length;
  }

  Map<int, int> get ratingBreakdown => {
        for (var rating = 1; rating <= 5; rating++)
          rating: reviews.where((review) => _ratingOf(review) == rating).length,
      };

  @override
  void onInit() {
    super.onInit();
    loadReviews();
  }

  @override
  void onClose() {
    _loadGeneration++;
    super.onClose();
  }

  Future<void> loadReviews() async {
    final generation = ++_loadGeneration;
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final response = await BasicProvider(
        'public/reviews/product-wise/${Uri.encodeComponent(productId)}',
      ).getRequest(useCache: false);
      if (generation != _loadGeneration) return;
      final parsed = _extractReviews(response);
      if (parsed == null) {
        throw const FormatException('Unsupported review response');
      }
      reviews.assignAll(parsed);
      visiblePage.value = 1;
      selectedRating.value = null;
    } catch (_) {
      if (generation == _loadGeneration) {
        errorMessage.value = 'Reviews could not be loaded. Please try again.';
      }
    } finally {
      if (generation == _loadGeneration) isLoading.value = false;
    }
  }

  Future<bool> submitReview({
    required String summary,
    required int rating,
  }) async {
    final comment = summary.trim();
    if (isSubmitting.value || comment.isEmpty || rating < 1 || rating > 5) {
      return false;
    }

    isSubmitting.value = true;
    try {
      final response =
          await BasicProvider('public/reviews/product').postRequest({
        'product': productId,
        'rating': rating,
        'summary': comment,
      });
      if (response == null) return false;
      // The write already succeeded; a failed refresh must not invite a
      // duplicate submission. Keep the refresh error visible in the section.
      await loadReviews();
      return true;
    } catch (_) {
      errorMessage.value =
          'Your review could not be submitted. Please try again.';
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  void selectRating(int? rating) {
    selectedRating.value = rating;
    visiblePage.value = 1;
  }

  void showMore() {
    if (canLoadMore) visiblePage.value++;
  }

  static List<Map<String, dynamic>>? _extractReviews(dynamic response) {
    dynamic value = response;
    if (value is Map && value['data'] != null) value = value['data'];
    if (value is Map) {
      value = value['reviews'] ?? value['items'] ?? value['data'];
    }
    if (value is! List) return null;
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  static int _ratingOf(Map<String, dynamic> review) {
    final raw = review['rating'] ?? review['stars'];
    final value = raw is num ? raw.toDouble() : double.tryParse('$raw') ?? 0;
    return value.round().clamp(0, 5);
  }
}
