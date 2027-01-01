import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/modules/bottomar/controllers/bottombar_controller.dart';
import 'package:foduu_ecommerce/components/app_image_placeholder.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';
import 'studio_common_widgets.dart';

class CategoryHome extends StatefulWidget {
  final dynamic categoryData;
  final void Function(dynamic category)? onCategoryTap;
  CategoryHome({super.key, required this.categoryData, this.onCategoryTap});

  @override
  State<CategoryHome> createState() => _TopCategoryHomeState();
}

class _TopCategoryHomeState extends State<CategoryHome>
    with AutomaticKeepAliveClientMixin, BaseController {
  @override
  Widget build(BuildContext context) {
    super.build(context);

    var contentJson = widget.categoryData ?? {};
    var rawCategories = contentJson['categories'] ?? contentJson['category'];
    List categories = [];
    if (rawCategories is List) {
      categories = rawCategories;
    } else if (rawCategories is Map) {
      if (rawCategories['data'] is List) {
        categories = rawCategories['data'];
      } else if (rawCategories['docs'] is List) {
        categories = rawCategories['docs'];
      }
    }
    var title = contentJson['heading'] ?? '';
    var subtitle = contentJson['subheading'] ?? '';
    print('🔥 ${title}');
    print("🔥 ${subtitle}");

    if (categories.isEmpty) return const SizedBox.shrink();

    // ─── Layout Configuration ───
    // 'view': 'list' (default) or 'grid'
    String viewMode = contentJson['view'] ?? 'list';
    // 'style': 'circular' (default) or 'rectangular'
    String style = contentJson['layout'] ?? 'circular';
    // 'orientation': 'horizontal' (default) or 'vertical'
    String orientation = contentJson['list_view_type'] ?? 'horizontal';
    // 'columns': 2 (default)
    int columns = int.tryParse(contentJson['columns'].toString()) ?? 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty)
          Padding(
            padding: pageSurroundingPadding,
            child: StudioSectionHeader(
              title: title,
              subtitle: subtitle,
              onSeeAll: () {
                // Navigate to the CATEGORY tab of the BottomBar instead of
                // pushing a standalone CategorySearchFilterView route.
                final bottombarController = Get.find<BottombarController>();
                bottombarController.onTabChange(1);
                Get.until((route) => route.settings.name == Routes.BOTTOMBAR);
              },
            ),
          ),
        Padding(
          padding: pageSurroundingPadding,
          child: viewMode == 'grid'
              ? _buildGridView(categories, style, columns)
              : _buildListView(categories, style, orientation),
        ),
      ],
    );
  }

  Widget _buildListView(List categories, String style, String orientation) {
    if (orientation == 'vertical') {
      return ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) =>
            _buildCategoryItem(categories[index], style, isVerticalList: true),
      );
    } else {
      final bool isOverlay = style == 'overlay';
      return SizedBox(
        // Adjust height based on style
        height: isOverlay
            ? _OverlayCategoryCard.tallHeight
            : (style == 'circular' ? 110 : 140),
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
            },
          ),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, __) => SizedBox(width: isOverlay ? 12 : 4),
            itemBuilder: (context, index) =>
                _buildCategoryItem(categories[index], style),
          ),
        ),
      );
    }
  }

  Widget _buildGridView(List categories, String style, int columns) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: style == 'circular' ? 0.7 : 1.1,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) =>
          _buildCategoryItem(categories[index], style, isGrid: true),
    );
  }

  Widget _buildCategoryItem(dynamic category, String style,
      {bool isVerticalList = false, bool isGrid = false}) {
    return CategoryGridItem(
      category: category,
      style: style,
      isVerticalList: isVerticalList,
      isGrid: isGrid,
      onTap: widget.onCategoryTap,
    );
  }

  @override
  bool get wantKeepAlive => true;
}

/// Reusable category card, used both by [CategoryHome] (CMS sections) and by
/// any screen that needs the same card styling for a directly-fetched category
/// list (e.g. the category search/filter grid).
class CategoryGridItem extends StatelessWidget {
  final dynamic category;
  final String style;
  final bool isVerticalList;
  final bool isGrid;
  final void Function(dynamic category)? onTap;

  const CategoryGridItem({
    super.key,
    required this.category,
    this.style = 'circular',
    this.isVerticalList = false,
    this.isGrid = false,
    this.onTap,
  });

  bool get _hasImage => category['featured_image'] != null;

  Widget _categoryImage({
    required BuildContext context,
    required double? width,
    required double? height,
    required BoxFit fit,
    IconData? icon,
    bool isCircular = false,
    Widget? fallback,
  }) {
    Widget placeholder() => fallback != null
        ? fallback
        : isCircular
        ? AppImagePlaceholder.circular(
            width: width,
            height: height,
            fit: fit,
          )
        : AppImagePlaceholder(
            width: width,
            height: height,
            fit: fit,
            radius: 0,
          );

    final resolvedUrl = HelperFunctions().getImage(category['featured_image']);
    if (!_hasImage ||
        resolvedUrl.isEmpty ||
        resolvedUrl == HelperFunctions.getNoImage()) {
      return placeholder();
    }
    return CachedNetworkImage(
      imageUrl: resolvedUrl,
      width: width,
      height: height,
      fit: fit,
      errorWidget: (_, __, ___) => placeholder(),
      progressIndicatorBuilder: (_, __, ___) =>
          HelperFunctions().loadingIndicator(),
    );
  }

  void _defaultNavigate() {
    final rawChildren = category['children'];
    List children = rawChildren is List ? rawChildren : [];

    final Map<String, dynamic> args = children.isNotEmpty
        ? {
            'source': 'category',
            'categoryId': category['_id'],
            'categorySlug': category['slug'],
            'name': category['name'],
            'children': children,
          }
        : {
            'productId': category['_id'],
            'categorySlug': category['slug'],
            'name': category['name'],
            'source': 'category',
          };

    if (Get.isRegistered<BottombarController>()) {
      Get.find<BottombarController>().openShopWithCategory(args);
    } else {
      Get.toNamed(Routes.SHOPPRODUCTLISTVIEW, arguments: args);
    }
  }

  void _navigate() => onTap != null ? onTap!(category) : _defaultNavigate();

  @override
  Widget build(BuildContext context) {
    if (style == 'overlay') {
      return _OverlayCategoryCard(
        category: category,
        categoryImage: _categoryImage,
        isBanner: isVerticalList,
        onTap: _navigate,
      );
    }
    return GestureDetector(
      onTap: _navigate,
      child: style == 'rectangular'
          ? _buildRectangularItem(context, isVerticalList)
          : _buildCircularItem(context, isGrid, isVerticalList: isVerticalList),
    );
  }

  Widget _buildCircularItem(BuildContext context, bool isGrid,
      {bool isVerticalList = false}) {
    return Column(
      mainAxisSize: isGrid ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (isVerticalList)
          _buildCircularImage(context, 60, 60)
        else if (isGrid)
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 1.0,
                child: _buildCircularImage(context),
              ),
            ),
          )
        else
          _buildCircularImage(context, 70, 65),
        const SizedBox(height: 6),
        SizedBox(
          width: isGrid ? null : 80,
          child: Text(
            category['name'].toString(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: isGrid ? 11 : 12,
                ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        )
      ],
    );
  }

  Widget _buildCircularImage(BuildContext context,
      [double? width, double? height]) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(context).colorScheme.surfaceVariant,
      ),
      child: ClipOval(
        child: _categoryImage(
          context: context,
          width: width,
          height: height,
          fit: BoxFit.cover,
          icon: Icons.category_outlined,
          isCircular: true,
        ),
      ),
    );
  }

  Widget _buildRectangularItem(BuildContext context, bool isVerticalList) {
    final colorScheme = Theme.of(context).colorScheme;

    if (isVerticalList) {
      // Style used in the main Category Page
      return Container(
        height: 100,
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: colorScheme.outline.withOpacity(0.1),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 100,
              decoration: BoxDecoration(
                color: colorScheme.surfaceVariant,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(10),
                ),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(10),
                ),
                child: _categoryImage(
                  context: context,
                  width: 100,
                  height: null,
                  fit: BoxFit.cover,
                  icon: Icons.category,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      category['name'].toString(),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (category['children'] is List &&
                        (category['children'] as List).isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${(category['children'] as List).length} subcategories',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Icon(Icons.chevron_right, size: 20),
            ),
          ],
        ),
      );
    } else {
      // Horizontal rectangular card
      return Container(
        width: 140,
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outline.withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                child: _categoryImage(
                  context: context,
                  width: double.infinity,
                  height: null,
                  fit: BoxFit.cover,
                  icon: Icons.category,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                category['name'].toString(),
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }
  }
}

typedef _CategoryImageBuilder = Widget Function({
  required BuildContext context,
  required double? width,
  required double? height,
  required BoxFit fit,
  IconData? icon,
  bool isCircular,
  Widget? fallback,
});

/// Full-image category card with a plum-tinted bottom scrim, serif name and an
/// "Explore" caption. Tall in horizontal lists, a full-width banner in vertical
/// ones; grids size it to the cell.
class _OverlayCategoryCard extends StatelessWidget {
  static const double tallWidth = 220;
  static const double tallHeight = 280;
  static const double bannerHeight = 150;

  final dynamic category;
  final _CategoryImageBuilder categoryImage;
  final bool isBanner;
  final VoidCallback onTap;

  const _OverlayCategoryCard({
    required this.category,
    required this.categoryImage,
    required this.isBanner,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Darkened primary stays a deep plum in both light and dark themes.
    final Color plum =
        Color.lerp(theme.colorScheme.primary, Colors.black, 0.6)!;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: isBanner ? double.infinity : tallWidth,
        height: isBanner ? bannerHeight : tallHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: plum,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            categoryImage(
              context: context,
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              icon: Icons.category,
              fallback: _buildPlaceholder(theme, plum),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    plum.withValues(alpha: 0),
                    plum.withValues(alpha: 0.9),
                  ],
                  stops: const [0.35, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category['name'].toString(),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Text(
                          'EXPLORE',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.6,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward,
                            size: 14, color: Colors.white),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Shown when a category has no image (or it fails to load).
  Widget _buildPlaceholder(ThemeData theme, Color plum) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(theme.colorScheme.primary, Colors.black, 0.2)!,
            plum,
          ],
        ),
      ),
      child: Align(
        alignment:
            isBanner ? const Alignment(0.75, -0.2) : const Alignment(0, -0.3),
        child: Icon(
          Icons.diamond_outlined,
          size: isBanner ? 56 : 64,
          color: AppAccents.gold.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class CategoryHomeShimmer extends StatelessWidget {
  const CategoryHomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
        baseColor: Theme.of(context).colorScheme.surfaceVariant,
        highlightColor: Theme.of(context).colorScheme.surface,
        child: SizedBox(
          height: 100,
          child: ListView.separated(
            itemCount: 10,
            scrollDirection: Axis.horizontal,
            separatorBuilder: (context, index) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              return Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(50)),
                    width: 70,
                    height: 70,
                  ),
                  const SizedBox(height: 5),
                  Container(
                    decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(50)),
                    width: 40,
                    height: 10,
                  ),
                ],
              );
            },
          ),
        ));
  }
}
