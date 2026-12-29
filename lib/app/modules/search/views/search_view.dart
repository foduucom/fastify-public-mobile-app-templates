import 'package:cached_network_image/cached_network_image.dart';
import 'package:foduu_ecommerce/components/app_image_placeholder.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:foduu_ecommerce/app/modules/product/views/product_view.dart';
import 'package:foduu_ecommerce/app/modules/product/bindings/product_binding.dart';
import 'package:foduu_ecommerce/core/foduuStudio/foduu_studio_layout_view.dart';
import '../../../../components/studio_widget/studio_search_bar_rounded.dart';
import '../../../../components/studio_widget/studio_products.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';

import '../controllers/search_controller.dart';

class SearchView extends GetView<SearchsController> {
  const SearchView({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Search',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => HelperFunctions().closeKeyboard(context),
        child: Obx(() {
          final isSearchMode = controller.queryText.value.trim().isNotEmpty;

          return Column(
            children: [
              if (controller.sectionTypes.contains('search'))
                _SearchBar(controller: controller),
              Expanded(
                child:
                    _buildBody(context, colorScheme, textTheme, isSearchMode),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ColorScheme colorScheme,
      TextTheme textTheme, bool isSearchMode) {
    // ── Browse mode: CMS-authored layout, when the backend has one ──
    if (!isSearchMode && controller.widgetList.isNotEmpty) {
      return Column(
        children: [
          _buildRecentlyViewed(context, colorScheme, textTheme),
          Expanded(
            child: FoduuStudioLayoutView(
              onRefresh: () =>
                  controller.fetchLayout(SearchsController.pageSlug),
              widgetList: controller.widgetList,
              isLoading: controller.isLayoutLoading,
            ),
          ),
        ],
      );
    }

    // ── Browse mode, backend/CMS gave nothing: show nothing ──
    if (!isSearchMode &&
        controller.widgetList.isEmpty &&
        !controller.isLayoutLoading.value) {
      return _buildRecentlyViewed(context, colorScheme, textTheme);
    }

    // ── Initial loading state (search) ──
    if (controller.isSearching.value &&
        controller.searchProduct.isEmpty &&
        controller.searchCategories.isEmpty &&
        controller.searchBlogs.isEmpty) {
      return _buildGridShimmer(colorScheme);
    }

    return RefreshIndicator(
      onRefresh: () async {
        controller.getSearchSuggestion(
            text: controller.searchTextController.text);
      },
      child: SingleChildScrollView(
        controller: controller.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRecentlyViewed(context, colorScheme, textTheme),
            // ── CMS FREE-WILL SECTIONS (banner, rich_text, etc.) ──
            ...controller.buildWidgetsExcluding(['search', 'products']),

            // ── RECENT SEARCHES (CHIPS) ──
            if (controller.recentSearchList.isNotEmpty &&
                controller.queryText.value.trim().isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Recent Searches",
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        TextButton(
                          onPressed: controller.clearRecentSearches,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 0),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Clear All',
                            style: textTheme.labelLarge?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: controller.recentSearchList.take(6).map((item) {
                        return InputChip(
                          label: Text(item['name']?.toString() ?? ''),
                          avatar: Icon(Icons.history,
                              size: 16, color: colorScheme.onSurfaceVariant),
                          deleteIcon: Icon(Icons.close,
                              size: 16, color: colorScheme.onSurfaceVariant),
                          onDeleted: () => controller.removeRecentSearch(item),
                          backgroundColor: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.4),
                          side: BorderSide.none,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          labelStyle: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurface,
                              fontWeight: FontWeight.w500),
                          onPressed: () {
                            controller.searchTextController.text =
                                item['name']?.toString() ?? '';
                            controller.getSearchSuggestion(
                                text: controller.searchTextController.text);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

            // ── EMPTY STATE ──
            if (!controller.isSearching.value &&
                controller.searchProduct.isEmpty &&
                controller.searchCategories.isEmpty &&
                controller.searchBlogs.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Column(
                    children: [
                      Icon(Icons.search_off_rounded,
                          size: 80,
                          color: colorScheme.outline.withValues(alpha: 0.5)),
                      const SizedBox(height: 16),
                      Text("No results found",
                          style: textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text("Try searching with a different keyword.",
                          style:
                              TextStyle(color: colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),

            // ── RESULT GROUPS, in the order the CMS lays them out ──
            for (final type in controller.resultOrder) ...[
              if (type == 'products')
                ..._buildProductsGroup(textTheme, colorScheme),
              if (type == 'categories')
                ..._buildCategoriesGroup(textTheme, colorScheme),
              if (type == 'blog') ..._buildBlogsGroup(textTheme, colorScheme),
            ],

            // ── PAGINATION LOADER ──
            if (!controller.searchesProducts)
              const SizedBox(height: 40)
            else if (controller.isFetchingMore.value)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: CupertinoActivityIndicator(radius: 14),
                ),
              )
            else if (!controller.hasNextPage &&
                controller.searchProduct.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text("No more products",
                      style: TextStyle(color: colorScheme.onSurfaceVariant)),
                ),
              )
            else
              const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentlyViewed(
    BuildContext context,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return Obx(() {
      final products = controller.recentlyViewedProducts.products;
      if (controller.queryText.value.trim().isNotEmpty || products.isEmpty) {
        return const SizedBox.shrink();
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _groupTitle('Recently viewed', textTheme, colorScheme),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: products.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final product = products[index];
                final id = product['id']?.toString() ?? '';
                final name = product['name']?.toString() ?? '';
                final imageUrl = product['imageUrl']?.toString() ?? '';
                return SizedBox(
                  width: 104,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: id.isEmpty
                        ? null
                        : () => Get.to(
                              () => ProductView(tag: id),
                              binding: ProductBinding(productId: id),
                              arguments: {'productId': id},
                            ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 104,
                            height: 88,
                            child: imageUrl.isEmpty
                                ? const AppImagePlaceholder(radius: 10)
                                : CachedNetworkImage(
                                    imageUrl: imageUrl,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) =>
                                        const AppImagePlaceholder(radius: 10),
                                    errorWidget: (_, __, ___) =>
                                        const AppImagePlaceholder(radius: 10),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      );
    });
  }

  Widget _groupTitle(String text, TextTheme textTheme, ColorScheme cs) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
        child: Text(text,
            style: textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold, color: cs.onSurface)),
      );

  // ── Products ──
  List<Widget> _buildProductsGroup(TextTheme textTheme, ColorScheme cs) {
    final isSearchMode = controller.queryText.value.trim().isNotEmpty;
    return [
      _groupTitle(
          isSearchMode ? "Products" : "Discover Products", textTheme, cs),
      _buildProductControls(textTheme, cs),
      if (controller.searchProduct.isNotEmpty)
        TrendingProductSection(
          externalProducts: controller.searchProduct,
          externalHasMore: controller.hasNextPage,
          externalIsLoadingMore: controller.isFetchingMore.value,
          onLoadMore: controller.loadNextPage,
          hideHeader: true,
          onProductTap: (product) {
            final productId = product['_id']?.toString() ?? '';
            final productName = product['name']?.toString() ?? '';
            if (productId.isNotEmpty) {
              controller.saveRecentSearch(
                  id: productId, name: productName, type: 'product');
              Get.to(
                () => ProductView(tag: productId),
                binding: ProductBinding(productId: productId),
                arguments: {'productId': productId},
              );
            }
          },
          contentJson: const {
            'view': 'grid',
            'layout': 'standard',
            'columns': '2',
          },
        )
      else if (controller.queryText.value.trim().isNotEmpty &&
          !controller.isSearching.value)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Text('No products match these filters.',
              style:
                  textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ),
    ];
  }

  Widget _buildProductControls(TextTheme textTheme, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PopupMenuButton<String>(
            initialValue: controller.selectedSort.value,
            onSelected: controller.selectSort,
            itemBuilder: (_) => SearchsController.sortOptions.entries
                .map((entry) => CheckedPopupMenuItem<String>(
                      value: entry.key,
                      checked: controller.selectedSort.value == entry.key,
                      child: Text(entry.value['label']!),
                    ))
                .toList(),
            child: _filterChip(
              label: 'Sort: ${controller.selectedSortLabel}',
              icon: Icons.swap_vert,
              cs: cs,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: controller.selectBrand,
            itemBuilder: (_) => [
              CheckedPopupMenuItem<String>(
                value: '',
                checked: controller.selectedBrand.value.isEmpty,
                child: const Text('All brands'),
              ),
              ...controller.availableBrands.map((brand) {
                final value = brand['slug']?.toString() ??
                    brand['_id']?.toString() ??
                    brand['id']?.toString() ??
                    '';
                return CheckedPopupMenuItem<String>(
                  value: value,
                  checked: controller.selectedBrand.value == value,
                  child: Text(brand['name']?.toString() ?? 'Brand'),
                );
              }),
            ],
            child: _filterChip(
              label: controller.selectedBrand.value.isEmpty
                  ? 'Brand'
                  : (controller.availableBrands
                          .firstWhereOrNull((brand) =>
                              (brand['slug']?.toString() ??
                                  brand['_id']?.toString() ??
                                  brand['id']?.toString()) ==
                              controller.selectedBrand.value)?['name']
                          ?.toString() ??
                      'Brand'),
              icon: Icons.storefront_outlined,
              cs: cs,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required IconData icon,
    required ColorScheme cs,
  }) {
    return Chip(
      avatar: Icon(icon, size: 16, color: cs.primary),
      label: Text(label),
      backgroundColor: cs.surfaceContainerHighest.withValues(alpha: 0.45),
      side: BorderSide(color: cs.outline.withValues(alpha: 0.2)),
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(color: cs.onSurface, fontSize: 12),
    );
  }

  // ── Categories ──
  List<Widget> _buildCategoriesGroup(TextTheme textTheme, ColorScheme cs) {
    if (controller.searchCategories.isEmpty) return const [];
    return [
      _groupTitle("Categories", textTheme, cs),
      SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: controller.searchCategories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, i) {
            final category = controller.searchCategories[i];
            final name = category['name']?.toString() ?? '';
            return GestureDetector(
              onTap: () {
                controller.saveRecentSearch(
                    id: category['_id']?.toString() ?? '',
                    name: name,
                    type: 'category');
                final rawChildren = category['children'];
                final children = rawChildren is List ? rawChildren : [];
                Get.toNamed(Routes.SHOPPRODUCTLISTVIEW, arguments: {
                  'source': 'category',
                  if (children.isNotEmpty) 'categoryId': category['_id'],
                  if (children.isEmpty) 'productId': category['_id'],
                  'categorySlug': category['slug'],
                  'name': name,
                  if (children.isNotEmpty) 'children': children,
                });
              },
              child: SizedBox(
                width: 76,
                child: Column(
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: cs.surfaceContainerHighest,
                        border: Border.all(
                            color: cs.outline.withValues(alpha: 0.15)),
                      ),
                      child: ClipOval(
                        child: (HelperFunctions()
                                    .getImage(category['featured_image'])
                                    .isNotEmpty &&
                                HelperFunctions()
                                        .getImage(category['featured_image']) !=
                                    HelperFunctions.getNoImage())
                            ? CachedNetworkImage(
                                fit: BoxFit.cover,
                                imageUrl: HelperFunctions()
                                    .getImage(category['featured_image']),
                                errorWidget: (_, __, ___) =>
                                    const AppImagePlaceholder.circular(
                                  size: 66,
                                ),
                              )
                            : const AppImagePlaceholder.circular(
                                size: 66,
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall
                            ?.copyWith(fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ];
  }

  // ── Blogs ──
  List<Widget> _buildBlogsGroup(TextTheme textTheme, ColorScheme cs) {
    if (controller.searchBlogs.isEmpty) return const [];
    return [
      _groupTitle("Blogs", textTheme, cs),
      ...controller.searchBlogs.map((blog) {
        final title = blog.title;
        final excerpt = blog.cleanExcerpt;
        final placeholder = const AppImagePlaceholder(
          width: 72,
          height: 72,
          radius: 10,
          fit: BoxFit.cover,
        );
        return InkWell(
          onTap: () {
            if (blog.id.isEmpty) return;
            controller.saveRecentSearch(id: blog.id, name: title, type: 'blog');
            Get.toNamed(Routes.BLOG_DETAILS,
                arguments: {'id': blog.id, 'blog': blog});
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CachedNetworkImage(
                    imageUrl: blog.imageUrl ?? HelperFunctions.getNoImage(),
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => placeholder,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      if (excerpt.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(excerpt,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    ];
  }

  // ── Grid Shimmer Loading Effect ──
  Widget _buildGridShimmer(ColorScheme colorScheme) {
    return Shimmer.fromColors(
      baseColor: colorScheme.surfaceContainerHighest,
      highlightColor: colorScheme.surface,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.58,
        ),
        itemCount: 6,
        itemBuilder: (_, __) => Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

// ─── Search Bar ─────────────────────────────────────────────────────────────

class _SearchBar extends StatelessWidget {
  final SearchsController controller;

  const _SearchBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: SearchBarRounded(
        searchHintText: controller.searchPlaceholder,
        SearchsController: controller.searchTextController,
        onChanged: (value) {
          controller.onSearchChanged(value);
        },
      ),
    );
  }
}
