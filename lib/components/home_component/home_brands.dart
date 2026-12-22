import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/shop/shop_navigation.dart';
import 'package:foduu_ecommerce/components/app_network_image.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';

import 'home_common_widgets.dart';

/// Renders a Brand Details section returned by Foduu Studio.
class BrandHome extends StatefulWidget {
  final Map<String, dynamic> contentJson;
  final ValueChanged<Map<String, dynamic>>? onBrandTap;

  const BrandHome({super.key, required this.contentJson, this.onBrandTap});

  @override
  State<BrandHome> createState() => _BrandHomeState();
}

class _BrandHomeState extends State<BrandHome> {
  final List<Map<String, dynamic>> _brands = [];
  final List<Map<String, dynamic>> _providedBrands = [];
  final ScrollController _horizontalController = ScrollController();
  ScrollPosition? _parentScrollPosition;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _checkedRemotePagination = false;
  bool _canScrollRight = false;
  bool _canScrollLeft = false;
  int _page = 1;
  int _requestVersion = 0;

  int get _itemCount {
    final view = (widget.contentJson['brand_view'] ??
            widget.contentJson['view'] ??
            'list')
        .toString()
        .toLowerCase();
    if (view == 'grid') {
      final rows = int.tryParse(widget.contentJson['rows']?.toString() ?? '');
      final columns =
          int.tryParse(widget.contentJson['columns']?.toString() ?? '');
      if (rows != null && rows > 0 && columns != null && columns > 0) {
        return (rows * columns).clamp(1, 1000).toInt();
      }
      return 10;
    }
    final raw = widget.contentJson['no_of_items'] ??
        widget.contentJson['count'] ??
        widget.contentJson['number_of_items'];
    final parsed = int.tryParse(raw?.toString() ?? '');
    if (parsed == null || parsed < 1) return 10;
    return parsed > 1000 ? 1000 : parsed;
  }

  String get _brandType =>
      (widget.contentJson['brand_type'] ?? 'all_brands').toString();

  bool get _isSpecific => _brandType == 'specific_brands';

  bool get _infiniteScroll => widget.contentJson['infinite_scroll'] == true;

  @override
  void initState() {
    super.initState();
    _horizontalController.addListener(_onHorizontalScroll);
    _initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _attachParentScrollListener();
      _scheduleHorizontalCueUpdate();
    });
  }

  @override
  void didUpdateWidget(covariant BrandHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(oldWidget.contentJson, widget.contentJson)) {
      _initialize();
    }
  }

  @override
  void dispose() {
    _requestVersion++;
    _horizontalController.removeListener(_onHorizontalScroll);
    _horizontalController.dispose();
    _parentScrollPosition?.removeListener(_onParentScroll);
    super.dispose();
  }

  void _initialize() {
    final version = ++_requestVersion;
    _page = 1;
    _hasMore = false;
    _checkedRemotePagination = false;
    _loading = false;
    _loadingMore = false;
    _canScrollLeft = false;
    _canScrollRight = false;

    final raw = widget.contentJson['brands'];
    final initial = _asBrandList(raw);
    _providedBrands
      ..clear()
      ..addAll(initial);
    _brands
      ..clear()
      ..addAll(initial.take(_itemCount));

    final pagination = raw is Map ? raw : const <String, dynamic>{};
    _hasMore = _infiniteScroll && _responseHasMore(pagination);
    _checkedRemotePagination = raw is Map &&
        (raw.containsKey('hasNextPage') || raw.containsKey('next'));
    if (_isSpecific) {
      _hasMore = _infiniteScroll && _providedBrands.length > _brands.length;
    }
    if (raw is Map) {
      final next = pagination['next'];
      _page = int.tryParse(next?.toString() ?? '') ??
          ((int.tryParse(pagination['current_page']?.toString() ?? '') ?? 1) +
              1);
    } else {
      // CMS's first set can be sampled or sorted differently from /brands, so
      // start the generic endpoint at page one and dedupe against CMS brands.
      _page = 1;
    }

    // The CMS response owns the visible first set. All and Random continue from
    // page one of the existing /brands endpoint on first scroll, deduping the
    // result because CMS ordering and random sampling can differ. Specific
    // selections are paged locally from the complete selected brand array.
    if (raw == null && _infiniteScroll && !_isSpecific) {
      _page = 1;
      _fetchBrands(version: version, initial: true);
    }
    if (mounted) setState(() {});
    _scheduleHorizontalCueUpdate();
  }

  List<Map<String, dynamic>> _asBrandList(dynamic raw) {
    dynamic list = raw;
    if (raw is Map) {
      list = raw['data'] ?? raw['brands'] ?? raw['docs'];
      if (list is Map) return _asBrandList(list);
    }
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((brand) => (brand['name'] ?? brand['title'] ?? '')
            .toString()
            .trim()
            .isNotEmpty)
        .toList();
  }

  bool _responseHasMore(Map raw) {
    if (raw['hasNextPage'] is bool) return raw['hasNextPage'] == true;
    final next = raw['next'];
    return next != null && next.toString().isNotEmpty;
  }

  void _onHorizontalScroll() {
    if (!_horizontalController.hasClients) return;
    final position = _horizontalController.position;
    _updateHorizontalCue();
    if (position.maxScrollExtent > 4 && position.extentAfter < 180) {
      _loadMore();
    }
  }

  void _updateHorizontalCue() {
    if (!_horizontalController.hasClients || !mounted) return;
    final position = _horizontalController.position;
    final canScrollLeft = position.pixels > 4;
    final canScrollRight = position.extentAfter > 4;
    if (_canScrollLeft == canScrollLeft && _canScrollRight == canScrollRight) {
      return;
    }
    setState(() {
      _canScrollLeft = canScrollLeft;
      _canScrollRight = canScrollRight;
    });
  }

  void _attachParentScrollListener() {
    if (!mounted) return;
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;
    _parentScrollPosition = scrollable.position;
    _parentScrollPosition?.addListener(_onParentScroll);
  }

  void _onParentScroll() {
    final view = (widget.contentJson['brand_view'] ??
            widget.contentJson['view'] ??
            'list')
        .toString()
        .toLowerCase();
    final listType =
        (widget.contentJson['list_view_type'] ?? 'horizontal').toString();
    if (view != 'grid' && listType != 'vertical') return;
    final position = _parentScrollPosition;
    if (position != null && position.hasPixels && position.extentAfter < 240) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (!_infiniteScroll || _loading || _loadingMore) return;
    if (_isSpecific) {
      if (!_hasMore) return;
      final start = _brands.length;
      final next = _providedBrands.skip(start).take(_itemCount).toList();
      setState(() {
        _brands.addAll(next);
        _hasMore = _brands.length < _providedBrands.length;
      });
      _scheduleHorizontalCueUpdate();
      return;
    }
    if (_checkedRemotePagination && !_hasMore) return;
    await _fetchBrands(initial: false, version: _requestVersion);
  }

  Future<void> _fetchBrands(
      {required bool initial, required int version}) async {
    if (initial && _loading) return;
    if (!initial && (_loadingMore || (_checkedRemotePagination && !_hasMore))) {
      return;
    }
    setState(() {
      if (initial) {
        _loading = true;
      } else {
        _loadingMore = true;
      }
    });

    final requestedPage = _page;
    final params = <String, dynamic>{
      'page': requestedPage.toString(),
      'count': _itemCount.toString(),
    };

    var continueUntilNewBrand = false;
    try {
      final response = await BasicProvider('brands').getRequest(
        queryParams: params,
      );
      if (!mounted || version != _requestVersion) return;

      final nested = response is Map ? response : const <String, dynamic>{};
      final incoming = _asBrandList(nested);
      if (_brandType == 'random_brands') {
        incoming.shuffle(Random(Object.hash(_brandType, requestedPage,
            widget.contentJson['id'] ?? widget.contentJson['heading'])));
      }
      final hasMore = _responseHasMore(nested);
      final ids = _brands.map(_brandKey).where((id) => id.isNotEmpty).toSet();
      final newBrands =
          incoming.where((brand) => ids.add(_brandKey(brand))).toList();
      continueUntilNewBrand = hasMore && newBrands.isEmpty;

      setState(() {
        if (initial) _brands.clear();
        _brands.addAll(newBrands);
        if (_brandType == 'all_brands') {
          _brands.sort((a, b) => (a['name'] ?? '')
              .toString()
              .toLowerCase()
              .compareTo((b['name'] ?? '').toString().toLowerCase()));
        }
        _checkedRemotePagination = true;
        _hasMore = _infiniteScroll && hasMore;
        _page = int.tryParse(nested['next']?.toString() ?? '') ??
            (requestedPage + 1);
      });
    } catch (_) {
      if (mounted && version == _requestVersion) {
        setState(() {
          _hasMore = false;
          _checkedRemotePagination = true;
        });
      }
    } finally {
      if (mounted && version == _requestVersion) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
        if (continueUntilNewBrand) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && version == _requestVersion) _loadMore();
          });
        } else {
          _scheduleHorizontalCueUpdate();
        }
      }
    }
  }

  void _scheduleHorizontalCueUpdate() {
    final view = (widget.contentJson['brand_view'] ??
            widget.contentJson['view'] ??
            'list')
        .toString()
        .toLowerCase();
    final listType =
        (widget.contentJson['list_view_type'] ?? 'horizontal').toString();
    if (view == 'grid' || listType != 'horizontal') return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_horizontalController.hasClients) return;
      _updateHorizontalCue();
    });
  }

  bool get _mayLoadMoreHorizontally =>
      _infiniteScroll &&
      (_isSpecific ? _hasMore : (!_checkedRemotePagination || _hasMore));

  void _onHorizontalCueTap() {
    if (!_horizontalController.hasClients) {
      _loadMore();
      return;
    }
    final position = _horizontalController.position;
    if (position.extentAfter > 4) {
      _horizontalController.animateTo(
        position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else if (_mayLoadMoreHorizontally) {
      _loadMore();
    }
  }

  String _brandKey(Map<String, dynamic> brand) =>
      (brand['_id'] ?? brand['id'] ?? brand['slug'] ?? brand['name'] ?? '')
          .toString();

  void _openBrand(Map<String, dynamic> brand) {
    if (widget.onBrandTap != null) {
      widget.onBrandTap!(brand);
      return;
    }
    // Shop filters use brand slugs, matching the brand chips in ShopView.
    final id = (brand['slug'] ?? brand['_id'] ?? brand['id'] ?? '').toString();
    if (id.isEmpty) return;
    openShop({
      'source': 'brand',
      'brandId': id,
      'name': (brand['name'] ?? brand['title'] ?? 'Brand').toString(),
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_brands.isEmpty && !_loading) return const SizedBox.shrink();

    final view = (widget.contentJson['brand_view'] ??
            widget.contentJson['view'] ??
            'list')
        .toString()
        .toLowerCase();
    final listType = (widget.contentJson['list_view_type'] ?? 'horizontal')
        .toString()
        .toLowerCase();
    final heading =
        (widget.contentJson['heading'] ?? widget.contentJson['title'] ?? '')
            .toString()
            .trim();
    final subheading = (widget.contentJson['subheading'] ??
            widget.contentJson['subtitle'] ??
            '')
        .toString()
        .trim();

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        // Grid and vertical modes are inside the page's main scrollable.
        if (notification.depth == 0 && notification.metrics.extentAfter < 240) {
          _loadMore();
        }
        return false;
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (heading.isNotEmpty || subheading.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: StudioSectionHeader(
                title: heading.isNotEmpty ? heading : subheading,
                subtitle: heading.isNotEmpty && subheading.isNotEmpty
                    ? subheading
                    : null,
                onSeeAll: () => openShop(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_loading && _brands.isEmpty)
            const SizedBox(
              height: 92,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (view == 'grid')
            _buildGrid(context)
          else if (listType == 'vertical')
            _buildVerticalList(context)
          else
            _buildHorizontalList(context),
          if (_loadingMore && (view == 'grid' || listType == 'vertical'))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                  child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildHorizontalList(BuildContext context) {
    final hasMoreCue = _mayLoadMoreHorizontally;
    final showRightCue = _canScrollRight || (hasMoreCue && !_loadingMore);
    return SizedBox(
      height: 44,
      child: Stack(
        children: [
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: ListView.separated(
              controller: _horizontalController,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _brands.length + (_loadingMore ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                if (index >= _brands.length) {
                  return Container(
                    constraints: const BoxConstraints(minWidth: 70),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant),
                    ),
                    alignment: Alignment.center,
                    child: const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                final brand = _brands[index];
                return _BrandChip(
                  name: (brand['name'] ?? brand['title'] ?? 'Brand').toString(),
                  onTap: () => _openBrand(brand),
                );
              },
            ),
          ),
          if (_canScrollLeft)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: _BrandScrollCue(
                icon: Icons.chevron_left_rounded,
                label: 'Scroll brands left',
                onTap: () => _horizontalController.animateTo(
                  0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                ),
              ),
            ),
          if (showRightCue)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: _BrandScrollCue(
                icon: Icons.chevron_right_rounded,
                label: _canScrollRight
                    ? 'Scroll brands right'
                    : 'Load more brands',
                onTap: _loadingMore ? null : _onHorizontalCueTap,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVerticalList(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (var index = 0; index < _brands.length; index++) ...[
              if (index > 0) const SizedBox(height: 10),
              _BrandCard(
                brand: _brands[index],
                onTap: () => _openBrand(_brands[index]),
                horizontal: true,
                vertical: true,
              ),
            ],
          ],
        ),
      );

  Widget _buildGrid(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 900
        ? 5
        : width >= 600
            ? 4
            : 3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _brands.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.08,
        ),
        itemBuilder: (context, index) => _BrandCard(
          brand: _brands[index],
          onTap: () => _openBrand(_brands[index]),
        ),
      ),
    );
  }
}

class _BrandScrollCue extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _BrandScrollCue({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: onTap != null,
      label: label,
      child: Container(
        width: 38,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [colors.surface.withValues(alpha: 0), colors.surface],
          ),
        ),
        alignment: Alignment.centerRight,
        child: IconButton(
          onPressed: onTap,
          tooltip: label,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 34, height: 40),
          icon: Icon(icon, size: 23, color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _BrandChip extends StatelessWidget {
  final String name;
  final VoidCallback onTap;

  const _BrandChip({required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 86, maxWidth: 220),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.outlineVariant, width: 1.1),
          ),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: colors.onSurface,
                ),
          ),
        ),
      ),
    );
  }
}

class _BrandCard extends StatelessWidget {
  final Map<String, dynamic> brand;
  final VoidCallback onTap;
  final bool horizontal;
  final bool vertical;

  const _BrandCard({
    required this.brand,
    required this.onTap,
    this.horizontal = false,
    this.vertical = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = (brand['name'] ?? brand['title'] ?? 'Brand').toString();
    final rawImage =
        brand['featured_image'] ?? brand['featured_image_url'] ?? brand['logo'];
    final imageUrl =
        rawImage == null ? '' : HelperFunctions().getImage(rawImage);
    final mark = Container(
      width: horizontal ? 66 : null,
      height: 66,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .6)),
      ),
      child: imageUrl.isEmpty || imageUrl == HelperFunctions.getNoImage()
          ? Icon(Icons.storefront_outlined, color: colors.onSurfaceVariant)
          : AppNetworkImage(url: imageUrl, fit: BoxFit.contain),
    );

    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: horizontal && !vertical ? 170 : null,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: colors.outlineVariant.withValues(alpha: .45)),
          ),
          child: horizontal
              ? Row(
                  children: [
                    mark,
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(width: 76, child: mark),
                    const SizedBox(height: 8),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
