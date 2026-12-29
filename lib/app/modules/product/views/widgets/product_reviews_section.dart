import 'package:flutter/material.dart';
import 'package:foddu/app/modules/product/controllers/product_reviews_controller.dart';
import 'package:get/get.dart';

class ProductReviewsSection extends StatefulWidget {
  const ProductReviewsSection({super.key, required this.productId});

  final String productId;

  @override
  State<ProductReviewsSection> createState() => _ProductReviewsSectionState();
}

class _ProductReviewsSectionState extends State<ProductReviewsSection> {
  late final String _tag;
  late final ProductReviewsController _controller;

  @override
  void initState() {
    super.initState();
    _tag = 'product-reviews-${widget.productId}';
    _controller = Get.put(
      ProductReviewsController(productId: widget.productId),
      tag: _tag,
    );
  }

  @override
  void dispose() {
    if (Get.isRegistered<ProductReviewsController>(tag: _tag) &&
        identical(Get.find<ProductReviewsController>(tag: _tag), _controller)) {
      Get.delete<ProductReviewsController>(tag: _tag);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Customer reviews',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    )),
              ),
              OutlinedButton.icon(
                onPressed: () => _openReviewDialog(context),
                icon: const Icon(Icons.rate_review_outlined, size: 18),
                label: const Text('Write a review'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Obx(() {
            if (_controller.isLoading.value && _controller.reviews.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_controller.errorMessage.value.isNotEmpty &&
                _controller.reviews.isEmpty) {
              return _MessagePanel(
                message: _controller.errorMessage.value,
                actionLabel: 'Retry',
                onAction: _controller.loadReviews,
              );
            }
            if (_controller.reviews.isEmpty) {
              return const _MessagePanel(
                message: 'No reviews yet. Be the first to share your thoughts.',
              );
            }

            final breakdown = _controller.ratingBreakdown;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_controller.errorMessage.value.isNotEmpty)
                  _MessagePanel(
                    message: _controller.errorMessage.value,
                    actionLabel: 'Refresh',
                    onAction: _controller.loadReviews,
                  ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Text(_controller.averageRating.toStringAsFixed(1),
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: List.generate(
                                5,
                                (index) => Icon(
                                  index < _controller.averageRating.round()
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 19,
                                  color: Colors.amber.shade700,
                                ),
                              ),
                            ),
                            Text(
                                'Based on ${_controller.reviews.length} reviews',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _controller.selectedRating.value == null,
                      onSelected: (_) => _controller.selectRating(null),
                    ),
                    for (var rating = 5; rating >= 1; rating--)
                      FilterChip(
                        label: Text('$rating ★  ${breakdown[rating] ?? 0}'),
                        selected: _controller.selectedRating.value == rating,
                        onSelected: (_) => _controller.selectRating(
                          _controller.selectedRating.value == rating
                              ? null
                              : rating,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_controller.visibleReviews.isEmpty)
                  const _MessagePanel(message: 'No reviews match this rating.')
                else
                  ..._controller.visibleReviews.map(
                    (review) => _ReviewCard(review: review),
                  ),
                if (_controller.canLoadMore)
                  Center(
                    child: TextButton(
                      onPressed: _controller.showMore,
                      child: const Text('Load more reviews'),
                    ),
                  ),
                if (_controller.isLoading.value)
                  const LinearProgressIndicator(),
              ],
            );
          }),
        ],
      ),
    );
  }

  Future<void> _openReviewDialog(BuildContext context) async {
    final textController = TextEditingController();
    var rating = 5;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Write a review'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 2,
                  children: List.generate(
                    5,
                    (index) => IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setDialogState(() => rating = index + 1),
                      icon: Icon(
                        index < rating ? Icons.star : Icons.star_outline,
                        color: Colors.amber.shade700,
                      ),
                    ),
                  ),
                ),
                TextField(
                  controller: textController,
                  maxLength: 300,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Your review',
                    border: OutlineInputBorder(),
                  ),
                ),
                Obx(() => _controller.errorMessage.value.isNotEmpty
                    ? Text(
                        _controller.errorMessage.value,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
                      )
                    : const SizedBox.shrink()),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: _controller.isSubmitting.value
                  ? null
                  : () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            Obx(() => FilledButton(
                  onPressed: _controller.isSubmitting.value
                      ? null
                      : () async {
                          if (textController.text.trim().isEmpty) {
                            _controller.errorMessage.value =
                                'Please enter your review.';
                            return;
                          }
                          _controller.errorMessage.value = '';
                          final submitted = await _controller.submitReview(
                            summary: textController.text,
                            rating: rating,
                          );
                          if (submitted && dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                        },
                  child: _controller.isSubmitting.value
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit'),
                )),
          ],
        ),
      ),
    );
    textController.dispose();
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final Map<String, dynamic> review;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final customer = review['customer'];
    final name = (review['name'] ??
            review['customer_name'] ??
            (customer is Map ? customer['name'] : null) ??
            'Customer')
        .toString();
    final text = (review['summary'] ??
            review['comment'] ??
            review['review'] ??
            review['description'] ??
            '')
        .toString();
    final rawRating = review['rating'] ?? review['stars'] ?? 0;
    final rating = rawRating is num
        ? rawRating.round().clamp(0, 5).toInt()
        : int.tryParse('$rawRating')?.clamp(0, 5) ?? 0;
    final rawDate = review['created_at'] ?? review['updated_at'];
    final date = rawDate == null ? '' : _formatDate(rawDate.toString());

    return Card(
      margin: const EdgeInsets.only(top: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
                ),
                if (date.isNotEmpty)
                  Text(date,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      )),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: List.generate(
                rating,
                (_) => Icon(Icons.star_rounded,
                    size: 17, color: Colors.amber.shade700),
              ),
            ),
            if (text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(text, style: textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }

  static String _formatDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return '';
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Column(
          children: [
            Text(message, textAlign: TextAlign.center),
            if (actionLabel != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}
