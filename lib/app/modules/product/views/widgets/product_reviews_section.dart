import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/modules/product/controllers/product_controller.dart';
import 'package:foduu_ecommerce/components/cart_auth_bottom_sheet.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';

const Color _reviewStarColor = Color(0xFFF9A11B);

/// Displays the product's Customer Reviews summary card, rating breakdown,
/// review list, and inline/modal review composer matching the parent storefront.
class ProductReviewsSection extends StatelessWidget {
  const ProductReviewsSection({
    super.key,
    required this.controller,
    this.onRequireAuth,
    this.isLoggedInOverride,
  });

  final ProductController controller;
  final VoidCallback? onRequireAuth;
  final bool Function()? isLoggedInOverride;

  bool _isLoggedIn() =>
      isLoggedInOverride?.call() ??
      (AuthDetails.loggedIn.value || AuthDetails.isUserLogin());

  void _handleRequireAuth() {
    if (onRequireAuth != null) {
      onRequireAuth!();
      return;
    }
    showCartAuthBottomSheet(
      title: 'Sign in to write a review',
      message: 'Sign in to share your experience with this product.',
      icon: Icons.rate_review_outlined,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Obx(() {
      final reviews = controller.productReview;
      final reviewCount = controller.productReviewCount.value;
      final breakdown = Map<int, int>.from(controller.productRatingBreakdown);
      final selectedStar = controller.selectedStarFilter.value;
      final isExpanded = controller.showAllProductReviews.value;
      final isLoading = controller.isReviewLoading.value;
      final isSubmitting = controller.isReviewSubmitting.value;
      final isLoggedIn = _isLoggedIn();
      final rawAvg = num.tryParse(
        controller.productDetials['average_rating']?.toString() ?? '',
      )?.toDouble();
      final resolvedCount = reviewCount > 0 ? reviewCount : reviews.length;
      final averageRating = (rawAvg != null && rawAvg > 0)
          ? rawAvg
          : _computeFallbackAverage(reviews);

      final filteredReviews = selectedStar == null
          ? reviews.toList(growable: false)
          : reviews.where((raw) {
              if (raw is! Map) return false;
              final rating = num.tryParse(
                (raw['rating'] ?? 0).toString(),
              )?.round();
              return rating == selectedStar;
            }).toList(growable: false);

      final visibleReviews =
          isExpanded ? filteredReviews : filteredReviews.take(5).toList();

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Divider(
              height: 1,
              color: colors.outlineVariant.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 18),
            _ReviewSummaryCard(
              averageRating: averageRating,
              reviewCount: resolvedCount,
              breakdown: breakdown,
              selectedStar: selectedStar,
              isLoading: isLoading && reviews.isEmpty,
              loadError: controller.reviewLoadError.value,
              isSubmitting: isSubmitting,
              onToggleStarFilter: controller.toggleStarFilter,
              onRetry: controller.retryProductReviews,
              onWriteReviewTap: () {
                if (!isLoggedIn) {
                  _handleRequireAuth();
                } else {
                  showProductReviewSheet(context, controller);
                }
              },
            ),
            if (resolvedCount > 0 || reviews.isNotEmpty || isLoading) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Ratings & Reviews ($resolvedCount)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (selectedStar != null) ...[
                    const SizedBox(width: 8),
                    InputChip(
                      label: Text('$selectedStar★ only'),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: controller.clearStarFilter,
                      deleteIconColor: colors.primary,
                      labelStyle: text.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                      backgroundColor: colors.primary.withValues(alpha: 0.10),
                      side: BorderSide.none,
                      visualDensity: VisualDensity.standard,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              if (reviews.isEmpty && isLoading)
                const _ReviewsLoadingSkeleton()
              else if (reviews.isEmpty &&
                  (controller.reviewLoadError.value.isNotEmpty ||
                      resolvedCount > 0))
                _ReviewsErrorState(
                  message: controller.reviewLoadError.value.isNotEmpty
                      ? controller.reviewLoadError.value
                      : 'Review details are not available right now.',
                  isLoading: isLoading,
                  onRetry: controller.retryProductReviews,
                )
              else if (filteredReviews.isEmpty && selectedStar != null)
                _FilteredEmptyState(
                  selectedStar: selectedStar,
                  hasMore: controller.hasMoreProductReviews.value,
                  isLoadingMore: controller.isLoadingMoreProductReviews.value,
                  onClearFilter: controller.clearStarFilter,
                  onLoadMore: controller.loadMoreProductReviews,
                )
              else
                Column(
                  children: [
                    for (var index = 0; index < visibleReviews.length; index++)
                      _ReviewListItem(
                        review: visibleReviews[index] is Map
                            ? Map<dynamic, dynamic>.from(visibleReviews[index])
                            : <dynamic, dynamic>{},
                        showDivider: index < visibleReviews.length - 1,
                      ),
                  ],
                ),
            ],
            if (filteredReviews.isNotEmpty &&
                (filteredReviews.length > 5 ||
                    controller.hasMoreProductReviews.value ||
                    (selectedStar == null && resolvedCount > 5))) ...[
              const SizedBox(height: 14),
              if (!isExpanded)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.onSurface,
                      side: BorderSide(color: colors.outlineVariant),
                      minimumSize: const Size(double.infinity, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () =>
                        controller.showAllProductReviews.value = true,
                    child: Text(
                      selectedStar == null
                          ? 'View all $resolvedCount reviews'
                          : 'View all matching reviews',
                    ),
                  ),
                )
              else if (controller.isLoadingMoreProductReviews.value)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.primary,
                      ),
                    ),
                  ),
                )
              else if (controller.hasMoreProductReviews.value)
                Center(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.onSurface,
                      side: BorderSide(color: colors.outlineVariant),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: controller.loadMoreProductReviews,
                    icon: const Icon(Icons.expand_more, size: 18),
                    label: Text(
                      controller.reviewLoadError.value.isNotEmpty
                          ? 'Retry loading reviews'
                          : 'Load more reviews',
                    ),
                  ),
                )
              else
                Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        controller.showAllProductReviews.value = false,
                    icon: const Icon(Icons.expand_less, size: 18),
                    label: const Text('Show fewer reviews'),
                  ),
                ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      );
    });
  }

  static double? _computeFallbackAverage(List<dynamic> reviews) {
    var sum = 0.0;
    var count = 0;
    for (final raw in reviews) {
      if (raw is! Map) continue;
      final rating = num.tryParse((raw['rating'] ?? '').toString())?.toDouble();
      if (rating != null && rating > 0) {
        sum += rating.clamp(0.0, 5.0);
        count++;
      }
    }
    if (count == 0) return null;
    return sum / count;
  }
}

class _ReviewSummaryCard extends StatelessWidget {
  const _ReviewSummaryCard({
    required this.averageRating,
    required this.reviewCount,
    required this.breakdown,
    required this.selectedStar,
    required this.isLoading,
    required this.loadError,
    required this.isSubmitting,
    required this.onToggleStarFilter,
    required this.onRetry,
    required this.onWriteReviewTap,
  });

  final double? averageRating;
  final int reviewCount;
  final Map<int, int> breakdown;
  final int? selectedStar;
  final bool isLoading;
  final String loadError;
  final bool isSubmitting;
  final ValueChanged<int> onToggleStarFilter;
  final VoidCallback onRetry;
  final VoidCallback onWriteReviewTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSummary =
        reviewCount > 0 && averageRating != null && averageRating! > 0;
    final totalFromBreakdown =
        breakdown.values.fold<int>(0, (sum, count) => sum + count);
    final hasBreakdown =
        hasSummary && breakdown.isNotEmpty && totalFromBreakdown > 0;
    final denominator = reviewCount > 0 ? reviewCount : totalFromBreakdown;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.6),
        ),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: colors.shadow.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final title = Text(
                'Customer Reviews',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              );
              final writeReviewButton = TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: colors.primary,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: isSubmitting ? null : onWriteReviewTap,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Write a review'),
              );

              if (constraints.maxWidth < 300) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    Align(
                      alignment: Alignment.centerRight,
                      child: writeReviewButton,
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 8),
                  writeReviewButton,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          if (isLoading && !hasSummary)
            const SizedBox(
              height: 52,
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (!hasSummary && loadError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 24,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ratings are temporarily unavailable',
                    textAlign: TextAlign.center,
                    style: text.titleSmall?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Please try again in a moment.',
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (!hasSummary)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        5,
                        (_) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Icon(
                            Icons.star_rounded,
                            size: 20,
                            color: colors.outlineVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No reviews yet',
                      style: text.titleSmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Be the first to share your experience with this product.',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final scoreBlock = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      averageRating!.toStringAsFixed(1),
                      style: text.headlineMedium?.copyWith(
                        fontSize: 34,
                        height: 1.0,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      label:
                          '${averageRating!.toStringAsFixed(1)} out of 5 stars',
                      child: ExcludeSemantics(
                        child: RatingBarIndicator(
                          rating: averageRating!.clamp(0.0, 5.0).toDouble(),
                          unratedColor:
                              colors.outlineVariant.withValues(alpha: 0.45),
                          itemBuilder: (_, __) => const Icon(
                            Icons.star_rounded,
                            color: _reviewStarColor,
                          ),
                          itemCount: 5,
                          itemSize: 17,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Based on $reviewCount ${reviewCount == 1 ? 'review' : 'reviews'}',
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                );

                if (!hasBreakdown) return scoreBlock;

                final breakdownBars = Column(
                  children: [
                    for (int star = 5; star >= 1; star--)
                      _RatingBreakdownRow(
                        star: star,
                        count: breakdown[star] ?? 0,
                        total: denominator,
                        isSelected: selectedStar == star,
                        onTap:
                            (breakdown[star] ?? 0) > 0 || selectedStar == star
                                ? () => onToggleStarFilter(star)
                                : null,
                      ),
                  ],
                );

                if (constraints.maxWidth < 300) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      scoreBlock,
                      const SizedBox(height: 14),
                      breakdownBars,
                    ],
                  );
                }

                final scoreBlockWidth =
                    (constraints.maxWidth * 0.4).clamp(116.0, 140.0).toDouble();
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(width: scoreBlockWidth, child: scoreBlock),
                    const SizedBox(width: 16),
                    Expanded(child: breakdownBars),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _RatingBreakdownRow extends StatelessWidget {
  const _RatingBreakdownRow({
    required this.star,
    required this.count,
    required this.total,
    required this.isSelected,
    this.onTap,
  });

  final int star;
  final int count;
  final int total;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final ratio = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;

    return Semantics(
      button: onTap != null,
      selected: isSelected,
      label: '$star ${star == 1 ? 'star' : 'stars'}, $count reviews',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
            decoration: isSelected
                ? BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  )
                : null,
            child: Row(
              children: [
                SizedBox(
                  width: 11,
                  child: Text(
                    '$star',
                    style: text.labelSmall?.copyWith(
                      color: isSelected ? colors.primary : colors.onSurface,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.star_rounded,
                  size: 12,
                  color: _reviewStarColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: colors.surfaceContainerHighest
                          .withValues(alpha: 0.85),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isSelected ? colors.primary : _reviewStarColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 22,
                  child: Text(
                    '$count',
                    textAlign: TextAlign.end,
                    style: text.labelSmall?.copyWith(
                      color:
                          isSelected ? colors.primary : colors.onSurfaceVariant,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewListItem extends StatelessWidget {
  const _ReviewListItem({
    required this.review,
    required this.showDivider,
  });

  final Map<dynamic, dynamic> review;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final reviewer = review['user'] ?? review['customer'] ?? review['user_id'];
    final rawName = (review['name'] ??
            (reviewer is Map
                ? (reviewer['name'] ??
                    reviewer['full_name'] ??
                    reviewer['username'])
                : null))
        ?.toString()
        .trim();
    final displayName =
        (rawName != null && rawName.isNotEmpty) ? rawName : 'Customer';
    final initial = displayName.substring(0, 1).toUpperCase();
    final isMine = review['is_mine'] == true;
    final verifiedValue =
        review['verified_purchase'] ?? review['is_verified_purchase'];
    final isVerifiedPurchase = verifiedValue == true ||
        verifiedValue?.toString().toLowerCase() == 'true';
    final rating =
        num.tryParse((review['rating'] ?? 0).toString())?.round().clamp(0, 5) ??
            0;
    final content =
        (review['summary'] ?? review['comment'] ?? review['review'] ?? '')
            .toString()
            .trim();
    final rawDate = (review['created_at'] ??
            review['createdAt'] ??
            review['updated_at'] ??
            review['updatedAt'] ??
            '')
        .toString()
        .trim();
    final formattedDate = _formatReviewDate(rawDate);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(
                bottom: BorderSide(
                  color: colors.outlineVariant.withValues(alpha: 0.55),
                ),
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: colors.surfaceContainerHighest,
                child: Text(
                  initial,
                  style: text.labelLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isMine) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'You',
                              style: text.labelSmall?.copyWith(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (isVerifiedPurchase) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Verified purchase',
                        style: text.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (formattedDate.isNotEmpty) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    formattedDate,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: text.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Semantics(
            label: '$rating out of 5 stars',
            child: ExcludeSemantics(
              child: Row(
                children: List.generate(
                  5,
                  (index) => Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Icon(
                      index < rating
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 16,
                      color: index < rating
                          ? _reviewStarColor
                          : colors.outlineVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (content.isNotEmpty) ...[
            const SizedBox(height: 8),
            _ExpandableReviewText(content: content),
          ],
        ],
      ),
    );
  }

  static String _formatReviewDate(String value) {
    if (value.isEmpty) return '';
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return DateFormat.yMMMd().format(parsed.toLocal());
  }
}

class _ExpandableReviewText extends StatefulWidget {
  const _ExpandableReviewText({required this.content});

  final String content;

  @override
  State<_ExpandableReviewText> createState() => _ExpandableReviewTextState();
}

class _ExpandableReviewTextState extends State<_ExpandableReviewText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isLong = widget.content.length > 180;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.content,
          maxLines: (!isLong || _expanded) ? null : 4,
          overflow: (!isLong || _expanded)
              ? TextOverflow.visible
              : TextOverflow.ellipsis,
          style: text.bodyMedium?.copyWith(
            color: colors.onSurface.withValues(alpha: 0.9),
            height: 1.5,
          ),
        ),
        if (isLong)
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _expanded ? 'Show less' : 'Read more',
                style: text.labelMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReviewComposerForm extends StatefulWidget {
  const _ReviewComposerForm({
    required this.controller,
    this.onSubmitted,
  });

  final ProductController controller;
  final VoidCallback? onSubmitted;

  @override
  State<_ReviewComposerForm> createState() => _ReviewComposerFormState();
}

class _ReviewComposerFormState extends State<_ReviewComposerForm> {
  final TextEditingController _reviewController = TextEditingController();
  int _rating = 0;
  String? _validationError;

  static const List<String> _ratingLabels = [
    'Tap a star to rate',
    'Poor',
    'Fair',
    'Good',
    'Very good',
    'Excellent',
  ];

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final trimmed = _reviewController.text.trim();
    if (_rating < 1 || _rating > 5) {
      setState(() {
        _validationError =
            'Please select a star rating before submitting your review.';
      });
      return;
    }
    if (trimmed.isEmpty) {
      setState(() {
        _validationError = 'Please enter your review before submitting.';
      });
      return;
    }

    setState(() => _validationError = null);
    final submitted = await widget.controller.postReview(
      summary: trimmed,
      rating: _rating,
    );
    if (!mounted) return;
    if (submitted) {
      _reviewController.clear();
      setState(() {
        _rating = 0;
        _validationError = null;
      });
      widget.onSubmitted?.call();
      if (Get.overlayContext != null) {
        HelperFunctions().showSnackBarSuccess('Review submitted successfully');
      }
    } else {
      setState(() {
        _validationError =
            'Review could not be submitted. Your draft is still here.';
      });
      if (Get.overlayContext != null) {
        HelperFunctions().showSnackBarError(
          'Review could not be submitted. Your draft is still here.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Your Rating',
              style: text.labelLarge?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              _ratingLabels[_rating],
              style: text.bodySmall?.copyWith(
                color: _rating > 0 ? _reviewStarColor : colors.onSurfaceVariant,
                fontWeight: _rating > 0 ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (index) {
            final starValue = index + 1;
            final active = starValue <= _rating;
            return Semantics(
              button: true,
              selected: active,
              label: 'Rate $starValue ${starValue == 1 ? 'star' : 'stars'}',
              onTap: () => setState(() {
                _rating = starValue;
                if (_validationError != null) _validationError = null;
              }),
              child: ExcludeSemantics(
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => setState(() {
                    _rating = starValue;
                    if (_validationError != null) _validationError = null;
                  }),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Icon(
                        active
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 28,
                        color: active ? _reviewStarColor : colors.outline,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _reviewController,
          maxLength: 300,
          minLines: 3,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) {
            if (_validationError != null) {
              setState(() => _validationError = null);
            }
          },
          decoration: InputDecoration(
            hintText: 'Share your experience with this product...',
            filled: true,
            fillColor: colors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: colors.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: colors.outlineVariant),
            ),
          ),
        ),
        if (_validationError != null) ...[
          const SizedBox(height: 4),
          Text(
            _validationError!,
            style: text.bodySmall?.copyWith(color: colors.error),
          ),
        ],
        const SizedBox(height: 10),
        Obx(
          () => SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed:
                  widget.controller.isReviewSubmitting.value ? null : _submit,
              child: widget.controller.isReviewSubmitting.value
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
                    )
                  : const Text(
                      'Submit Review',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Opens the modal bottom sheet for writing a product review.
Future<void> showProductReviewSheet(
  BuildContext context,
  ProductController controller,
) {
  final colors = Theme.of(context).colorScheme;
  final text = Theme.of(context).textTheme;
  final posterName = controller.currentReviewerName;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(sheetContext).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: colors.outlineVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Write a Review',
                      style: text.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: 'Close',
                  ),
                ],
              ),
              Text(
                'Your feedback helps other shoppers make better decisions.',
                style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
              if (posterName != null && posterName.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Posting as $posterName',
                  style: text.bodySmall?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _ReviewComposerForm(
                controller: controller,
                onSubmitted: () {
                  if (Navigator.of(sheetContext).canPop()) {
                    Navigator.of(sheetContext).pop();
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ReviewsLoadingSkeleton extends StatelessWidget {
  const _ReviewsLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Shimmer.fromColors(
      baseColor: colors.surfaceContainerHighest,
      highlightColor: colors.surface,
      child: Column(
        children: List.generate(
          2,
          (index) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 110,
                      height: 12,
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: 90,
                  height: 12,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  height: 12,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewsErrorState extends StatelessWidget {
  const _ReviewsErrorState({
    required this.message,
    required this.isLoading,
    required this.onRetry,
  });

  final String message;
  final bool isLoading;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: isLoading ? null : onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _FilteredEmptyState extends StatelessWidget {
  const _FilteredEmptyState({
    required this.selectedStar,
    required this.hasMore,
    required this.isLoadingMore,
    required this.onClearFilter,
    required this.onLoadMore,
  });

  final int selectedStar;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback onClearFilter;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No $selectedStar-star reviews in the loaded results.',
            style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: onClearFilter,
                child: const Text('Clear filter'),
              ),
              if (hasMore)
                TextButton(
                  onPressed: isLoadingMore ? null : onLoadMore,
                  child: const Text('Load more reviews'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
