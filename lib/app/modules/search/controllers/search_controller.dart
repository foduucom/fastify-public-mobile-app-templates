import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/data/services/recently_viewed_products_service.dart';
import 'package:foduu_ecommerce/core/foduuStudio/foduu_studio_layout_mixin.dart';
import 'package:foduu_ecommerce/models/blog_model.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class SearchsController extends GetxController
    with BaseController, FoduuStudioLayoutMixin {
  static const String pageSlug = 'search';

  /// Max categories / blogs previewed in the unified results.
  static const int _previewLimit = 10;

  var searchProduct = [].obs;
  final queryText = ''.obs;
  var searchCategories = [].obs;
  var searchBlogs = <BlogModel>[].obs;
  var recentSearchList = [].obs;
  final recentlyViewedProducts = RecentlyViewedProductsService.instance;
  final availableBrands = <Map<String, dynamic>>[].obs;
  final selectedBrand = ''.obs;
  final selectedSort = 'newest'.obs;

  var isSearching = false.obs; // True for initial load
  var isFetchingMore = false.obs; // True for pagination load

  var box = GetStorage();
  late TextEditingController searchTextController;
  late ScrollController scrollController;

  // Pagination Trackers
  int currentPage = 1;
  bool hasNextPage = false;

  Timer? _debounce;
  int _searchToken = 0;
  List<BlogModel>? _blogCache;

  // ── CMS-allotted entities ──
  // The backend CMS decides what the search bar covers: an entity is searched
  // only when its section (`products`, `categories`, `blog`) is part of the
  // `search` page layout. Without any layout we fall back to products only.
  bool get _hasLayout => sectionTypes.isNotEmpty;
  bool get searchesProducts => !_hasLayout || sectionTypes.contains('products');
  bool get searchesCategories => sectionTypes.contains('categories');
  bool get searchesBlogs => sectionTypes.contains('blog');

  /// Entity result groups in the order the CMS lays them out.
  List<String> get resultOrder {
    if (!_hasLayout) return const ['products'];
    return sectionTypes
        .where((t) => t == 'products' || t == 'categories' || t == 'blog')
        .toList();
  }

  /// CMS-authored hint for the search bar, with a fallback.
  String get searchPlaceholder {
    final placeholder = contentJsonFor('search')?['placeholder'];
    if (placeholder is String && placeholder.trim().isNotEmpty) {
      return placeholder;
    }
    final parts = <String>['products'];
    if (searchesCategories) parts.add('categories');
    if (searchesBlogs) parts.add('blogs');
    return 'Search ${parts.join(', ')}...';
  }

  @override
  void onInit() {
    searchTextController = TextEditingController();
    scrollController = ScrollController();

    // Listen to scrolling to trigger pagination
    scrollController.addListener(_scrollListener);

    getRecentSearch();
    fetchBrands();
    // The page renders its own dedicated search field above the CMS
    // layout, so skip any `search` block from the CMS config to avoid
    // showing a second, redundant search bar.
    excludeSectionTypes = const ['search'];
    fetchLayout(pageSlug);
    super.onInit();
  }

  static const Map<String, Map<String, String>> sortOptions = {
    'newest': {
      'label': 'Newest',
      'sort_by': 'created_at',
      'sort_order': 'desc'
    },
    'price_low': {
      'label': 'Price: Low to High',
      'sort_by': 'price',
      'sort_order': 'asc'
    },
    'price_high': {
      'label': 'Price: High to Low',
      'sort_by': 'price',
      'sort_order': 'desc'
    },
    'featured': {'label': 'Featured', 'featured': 'true'},
    'trending': {'label': 'Trending', 'trending': 'true'},
  };

  String get selectedSortLabel =>
      sortOptions[selectedSort.value]?['label'] ?? 'Newest';

  Future<void> fetchBrands() async {
    try {
      final response =
          await BasicProvider('brands').getRequest().catchError(handleError);
      final dynamic raw = response is Map ? response['data'] : response;
      if (raw is List) {
        availableBrands.assignAll(raw
            .whereType<Map>()
            .map((brand) => Map<String, dynamic>.from(brand))
            .where((brand) =>
                (brand['name']?.toString().trim().isNotEmpty ?? false)));
      }
    } catch (error) {
      debugPrint('Search brand filters unavailable: $error');
    }
  }

  Map<String, String> _productQuery(int page, {String? search}) {
    final query = <String, String>{'page': page.toString()};
    final normalizedSearch = (search ?? queryText.value).trim();
    if (normalizedSearch.isNotEmpty) query['search'] = normalizedSearch;
    final sort = sortOptions[selectedSort.value] ?? sortOptions['newest']!;
    for (final key in const ['sort_by', 'sort_order', 'featured', 'trending']) {
      final value = sort[key];
      if (value != null) query[key] = value;
    }
    if (selectedBrand.value.isNotEmpty) query['brand'] = selectedBrand.value;
    return query;
  }

  void selectSort(String value) {
    if (!sortOptions.containsKey(value) || selectedSort.value == value) return;
    selectedSort.value = value;
    getSearchSuggestion(text: queryText.value);
  }

  void selectBrand(String value) {
    if (selectedBrand.value == value) return;
    selectedBrand.value = value;
    getSearchSuggestion(text: queryText.value);
  }

  @override
  void onClose() {
    _debounce?.cancel();
    searchTextController.dispose();
    scrollController.dispose();
    super.onClose();
  }

  void _scrollListener() {
    // If we are near the bottom of the page, NOT already fetching, and there is a next page
    if (scrollController.position.pixels >=
        scrollController.position.maxScrollExtent - 200) {
      if (!isFetchingMore.value && hasNextPage) {
        loadNextPage();
      }
    }
  }

  void getRecentSearch() {
    var recent = box.read('recentSearch');
    if (recent != null) {
      recentSearchList.addAll(List.from(recent));
    }
  }

  void clearRecentSearches() {
    recentSearchList.clear();
    box.remove('recentSearch');
  }

  void removeRecentSearch(dynamic item) {
    recentSearchList.remove(item);
    box.write('recentSearch', recentSearchList.toList());
  }

  void saveRecentSearch({
    required String id,
    required String name,
    required String type,
  }) {
    final exists =
        recentSearchList.any((e) => e['productId'] == id && e['type'] == type);
    if (!exists) {
      recentSearchList.add({'productId': id, 'name': name, 'type': type});
      box.write('recentSearch', recentSearchList.toList());
    }
  }

  // ── Initial Load (Page 1) ──
  Future<void> loadAllProducts({int? requestToken}) async {
    final token = requestToken ?? ++_searchToken;
    try {
      currentPage = 1;
      hasNextPage = false;
      isSearching.value = true;
      searchProduct.clear();

      var response = await BasicProvider('products')
          .getRequest(queryParams: _productQuery(currentPage, search: ''))
          .catchError(handleError);

      if (token != _searchToken) return;
      _parseAndSetProducts(response, isRefresh: true);
    } catch (e) {
      if (token == _searchToken) {
        debugPrint('Search browse request failed.');
      }
    } finally {
      if (token == _searchToken) isSearching.value = false;
    }
  }

  // ── Typing entry point: debounced ──
  void onSearchChanged(String text) {
    queryText.value = text;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      getSearchSuggestion(text: text);
    });
  }

  // ── Search Load (Page 1) ──
  void getSearchSuggestion({required String text}) async {
    _debounce?.cancel();
    queryText.value = text;
    final token = ++_searchToken;
    isFetchingMore.value = false;

    if (text.trim().isEmpty) {
      searchCategories.clear();
      searchBlogs.clear();
      await loadAllProducts(requestToken: token);
      return;
    }

    // Categories and blogs run alongside products, only if the CMS allots them.
    final others = Future.wait([
      if (searchesCategories) _searchCategories(text, token),
      if (searchesBlogs) _searchBlogs(text, token),
    ]);
    if (!searchesCategories) searchCategories.clear();
    if (!searchesBlogs) searchBlogs.clear();
    if (!searchesProducts) {
      isSearching.value = true;
      searchProduct.clear();
      await others;
      if (token == _searchToken) isSearching.value = false;
      return;
    }

    try {
      currentPage = 1;
      hasNextPage = false;
      isSearching.value = true;
      searchProduct.clear();

      var response = await BasicProvider('products')
          .getRequest(queryParams: _productQuery(currentPage, search: text))
          .catchError(handleError);

      if (token != _searchToken) return; // a newer search superseded this one
      _parseAndSetProducts(response, isRefresh: true);
    } catch (e) {
      debugPrint('❌ search error: $e');
    } finally {
      await others;
      if (token == _searchToken) isSearching.value = false;
    }
  }

  // ── Categories ──
  Future<void> _searchCategories(String text, int token) async {
    try {
      final response = await BasicProvider('category').getRequest(queryParams: {
        'search': text.trim(),
        'page': '1'
      }).catchError(handleError);
      if (token != _searchToken) return;
      final List data = response is List
          ? response
          : (response is Map && response['data'] is List
              ? response['data']
              : []);
      searchCategories.assignAll(data.take(_previewLimit).toList());
    } catch (e) {
      debugPrint('❌ search categories error: $e');
    }
  }

  // ── Blogs ──
  // The blogs endpoint has no server-side search, so fetch one page once and
  // match title / excerpt / author on the device.
  Future<void> _searchBlogs(String text, int token) async {
    try {
      _blogCache ??= await _loadBlogs();
      if (token != _searchToken) return;
      final q = text.trim().toLowerCase();
      searchBlogs.assignAll(_blogCache!
          .where((b) =>
              b.title.toLowerCase().contains(q) ||
              b.cleanExcerpt.toLowerCase().contains(q) ||
              b.authorName.toLowerCase().contains(q))
          .take(_previewLimit)
          .toList());
    } catch (e) {
      debugPrint('❌ search blogs error: $e');
    }
  }

  Future<List<BlogModel>> _loadBlogs() async {
    final response = await BasicProvider('blogs?count=50&page=1')
        .getRequest()
        .catchError(handleError);
    Object? raw;
    if (response is Map) {
      final inner = response['data'];
      raw = inner is Map ? inner['data'] : inner;
    } else if (response is List) {
      raw = response;
    }
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => BlogModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  // ── Pagination Load (Page 2+) ──
  void loadNextPage() async {
    final token = _searchToken;
    try {
      isFetchingMore.value = true;
      currentPage++;

      // Check if we are searching or just browsing all
      var response = await BasicProvider('products')
          .getRequest(queryParams: _productQuery(currentPage))
          .catchError(handleError);

      if (token != _searchToken) return;
      _parseAndSetProducts(response, isRefresh: false);
    } catch (e) {
      if (token == _searchToken) {
        debugPrint('Search pagination request failed.');
        currentPage--; // Revert page number on failure
      }
    } finally {
      if (token == _searchToken) isFetchingMore.value = false;
    }
  }

  // ── Parser ──
  // API shape: { status, data: { data: [...], total, current_page, has_next } }
  void _parseAndSetProducts(dynamic response, {required bool isRefresh}) {
    if (response == null) return;

    if (response is Map) {
      // Unwrap outer { data: { data: [...], has_next } }
      final outer = response['data'];
      if (outer is Map) {
        final List newItems = (outer['data'] as List?) ?? [];
        if (isRefresh) {
          searchProduct.assignAll(newItems);
        } else {
          searchProduct.addAll(newItems);
        }
        hasNextPage = outer['has_next'] == true;
        return;
      }

      // Flat { data: [...] }
      if (response.containsKey('data') && response['data'] is List) {
        final List newItems = response['data'];
        if (isRefresh) {
          searchProduct.assignAll(newItems);
        } else {
          searchProduct.addAll(newItems);
        }
        hasNextPage =
            response['has_next'] == true || response['hasNextPage'] == true;
        return;
      }

      if (isRefresh) searchProduct.clear();
      hasNextPage = false;
    } else if (response is List) {
      if (isRefresh) {
        searchProduct.assignAll(response);
      } else {
        searchProduct.addAll(response);
      }
      hasNextPage = false;
    }
  }
}
