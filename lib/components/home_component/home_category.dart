import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/components/commonWidgets/dynamic_horizontal_arrow_scroller.dart';
import '/components/category_media.dart';
import '/app/controllers/api_exception_handle_controller.dart';
import '/app/modules/category/views/category_dialog.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';
import 'home_common_widgets.dart';
import 'package:foduu_ecommerce/app/modules/shop/shop_navigation.dart';

class CategoryHome extends StatefulWidget {
  final dynamic categoryData;

  /// Overrides the default tap behavior (dialog / shop navigation) when set.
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
    var categories = contentJson['categories'] ?? [];
    if (categories.isEmpty) return const SizedBox.shrink();

    // ─── Layout Configuration ───
    // 'view': 'list' (default) or 'grid'
    String viewMode = contentJson['view'] ?? 'list';
    // 'style': 'circular' (default) or 'rectangular'
    String style = contentJson['layout'] ?? 'circular';
    // 'orientation': 'horizontal' (default) or 'vertical'
    String orientation = contentJson['list_view_type'] ?? 'horizontal';
    final mediaMode = CategoryMediaModeParsing.fromValue(
      contentJson['media_type'],
    );
    // 'columns': 2 (default)
    int columns = int.tryParse(contentJson['columns'].toString()) ?? 2;
    String heading = (contentJson['heading'] ?? contentJson['title'] ?? '')
        .toString()
        .trim();
    if (heading == '_' || heading == '-' || heading == '--') heading = '';
    String subheading =
        (contentJson['subheading'] ?? contentJson['subtitle'] ?? '')
            .toString()
            .trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (heading.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: StudioSectionHeader(
              title: heading,
              subtitle: subheading,
              onSeeAll: () => openShop(),
            ),
          ),
          const SizedBox(height: 12),
        ],
        viewMode == 'grid'
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: _buildGridView(categories, style, columns, mediaMode),
              )
            : _buildListView(categories, style, orientation, mediaMode),
        // Keep a compact, consistent gap before the next CMS section.
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildListView(List categories, String style, String orientation,
      CategoryMediaMode mediaMode) {
    if (orientation == 'vertical') {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) => _buildCategoryItem(
              categories[index], style,
              mediaMode: mediaMode, isVerticalList: true),
        ),
      );
    } else {
      // Circular items need about 96 logical pixels for the image and a
      // two-line label; keep only a small safety margin below that content.
      final listHeight = style == 'circular' ? 100.0 : 148.0;
      return SizedBox(
        height: listHeight,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.trackpad,
            },
          ),
          child: DynamicHorizontalArrowScroller(
            arrowSize: 32,
            iconSize: 19,
            scrollStep: 220,
            edgePadding: 4,
            itemCount: categories.length,
            builder: (context, scrollController) => ListView.separated(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (context, index) => _buildCategoryItem(
                categories[index],
                style,
                mediaMode: mediaMode,
              ),
            ),
          ),
        ),
      );
    }
  }

  Widget _buildGridView(
      List categories, String style, int columns, CategoryMediaMode mediaMode) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: style == 'circular'
            ? 0.8
            : style == 'overlay'
                ? _overlayGridAspectRatio
                : 1.1,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) => _buildCategoryItem(
          categories[index], style,
          mediaMode: mediaMode, isGrid: true),
    );
  }

  Widget _buildCategoryItem(
    dynamic category,
    String style, {
    required CategoryMediaMode mediaMode,
    bool isVerticalList = false,
    bool isGrid = false,
  }) {
    return GestureDetector(
      onTap: () {
        if (widget.onCategoryTap != null) {
          widget.onCategoryTap!(category);
          return;
        }
        {
          //------------
          List children = category['children'] ?? [];

          if (children.isNotEmpty) {
            // Instead of navigating to DETAILCATEGORY, show the dialog
            _showCategoryDialog(Get.context!, category, mediaMode);
          } else {
            // If no children, navigate directly to product list
            openShop(
              {
                'productId': category['_id'],
                'categorySlug': category['slug'],
                'name': category['name'],
                'source': 'category',
              },
            );
          }
          //------------
        }
      },
      child: style == 'rectangular'
          ? _buildRectangularItem(category, isVerticalList, mediaMode)
          : style == 'overlay'
              ? _buildOverlayItem(category,
                  mediaMode: mediaMode, isGrid: isGrid)
              : _buildCircularItem(category, isGrid, mediaMode),
    );
  }

  // Editorial overlay card matching modern e-commerce standards:
  // Compact ~168px height, ~130px width to distinctively differentiate from product cards.
  static const double _overlayGridAspectRatio = 0.82;
  double get _overlayCardWidth => (Get.width * 0.33).clamp(124.0, 140.0);

  Widget _buildOverlayItem(dynamic category,
      {required CategoryMediaMode mediaMode, bool isGrid = false}) {
    final colorScheme = Theme.of(context).colorScheme;
    final isIconOnly = mediaMode == CategoryMediaMode.icon;

    Widget card = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: CategoryMedia(
              category: category,
              mode: mediaMode,
              fit: BoxFit.cover,
              iconBadgeSize: 34,
              iconBadgeAtTop: true,
            ),
          ),
          if (!isIconOnly)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC000000)],
                  stops: [0.35, 1.0],
                ),
              ),
            ),
          Positioned(
            left: 10,
            right: 42,
            bottom: 10,
            child: DecoratedBox(
              decoration: isIconOnly
                  ? BoxDecoration(
                      color: colorScheme.surface.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(7),
                    )
                  : const BoxDecoration(),
              child: Padding(
                padding: isIconOnly
                    ? const EdgeInsets.symmetric(horizontal: 7, vertical: 4)
                    : EdgeInsets.zero,
                child: Text(
                  category['name'].toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isIconOnly ? colorScheme.onSurface : Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                size: 14,
                color: colorScheme.onPrimary,
              ),
            ),
          ),
        ],
      ),
    );
    return isGrid ? card : SizedBox(width: _overlayCardWidth, child: card);
  }

  Widget _buildCircularItem(
      dynamic category, bool isGrid, CategoryMediaMode mediaMode) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final catName = category['name']?.toString() ?? '';

    return Container(
      constraints: BoxConstraints(maxWidth: isGrid ? double.infinity : 82),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.surfaceContainerHighest,
              border: Border.all(
                color: colorScheme.outline.withOpacity(0.12),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: CategoryMedia(
              category: category,
              mode: mediaMode,
              circular: true,
              fit: BoxFit.cover,
              iconBadgeSize: 22,
            ),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: Text(
              catName,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showCategoryDialog(
    BuildContext context,
    Map<String, dynamic> category,
    CategoryMediaMode mediaMode,
  ) {
    // Show the dialog using the updated CategoryDialog class
    Get.dialog(
      CategoryDialog(category: category, mediaMode: mediaMode),
      barrierDismissible: true, // Allow tapping outside to close
    );
  }

  Widget _buildRectangularItem(
      dynamic category, bool isVerticalList, CategoryMediaMode mediaMode) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (isVerticalList) {
      final children = category['children'] is List
          ? category['children'] as List
          : const [];
      final radius = BorderRadius.circular(12);
      return Container(
        height: 96,
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: radius,
          border: Border.all(color: colorScheme.outline.withOpacity(0.15)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: 96,
              height: double.infinity,
              child: CategoryMedia(
                category: category,
                mode: mediaMode,
                fit: BoxFit.cover,
                iconBadgeSize: 26,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category['name']?.toString() ?? '',
                      style: textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (children.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${children.length} subcategories',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(Icons.chevron_right,
                  color: colorScheme.onSurfaceVariant, size: 20),
            ),
          ],
        ),
      );
    } else {
      // Horizontal rectangular card
      return Container(
        width: 150,
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outline.withOpacity(0.15)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: CategoryMedia(
                  category: category,
                  mode: mediaMode,
                  fit: BoxFit.cover,
                  iconBadgeSize: 28,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                category['name']?.toString() ?? '',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }
  }

  @override
  bool get wantKeepAlive => true;
}

class CategoryHomeShimmer extends StatelessWidget {
  const CategoryHomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Shimmer.fromColors(
      baseColor: colorScheme.surfaceVariant,
      highlightColor: colorScheme.surface,
      child: SizedBox(
        height: 110, // Reduced to match the new height
        child: ListView.separated(
          itemCount: 10,
          scrollDirection: Axis.horizontal,
          separatorBuilder: (context, index) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  width: 70,
                  height: 70,
                ),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(50),
                  ),
                  width: 40,
                  height: 10,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class CategoryPageShimmer extends StatelessWidget {
  const CategoryPageShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(
          4,
          (i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Shimmer.fromColors(
                  baseColor: colorScheme.surfaceVariant,
                  highlightColor: colorScheme.surface,
                  child: Container(
                    width: 140,
                    height: 14,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const CategoryHomeShimmer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
