import 'package:flutter/material.dart';
import '/components/order_product_image.dart';
import 'package:foduu_ecommerce/components/buttons/appbutton.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import '/app/modules/bottomar/controllers/bottombar_controller.dart';
import '/app/routes/app_pages.dart';
import '/app/routes/auth_navigation.dart';
import '/constants/dynamic_theme.dart';
import '/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';
import '/app/modules/Profie/orders/controller/orders_controller.dart';

class OrdersView extends GetView<OrdersController> {
  const OrdersView({super.key});

  @override
  Widget build(BuildContext context) {
    final height = Get.height;
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          centerTitle: true,
          elevation: 0,
          title: Text(
            'Orders'.tr,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: height * 0.025,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: RefreshIndicator(
          onRefresh: () async => controller.onRefresh(),
          child: Obx(
            () => controller.isLoading.isFalse && controller.orderList.isEmpty
                ? controller.loadFailed.value
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(height: Get.height * 0.18),
                          OrderLoadError(onRetry: controller.onRefresh),
                        ],
                      )
                    : const NoOrders()
                : ListView.separated(
                    controller: controller.scrollController,
                    padding: const EdgeInsets.symmetric(
                        vertical: 16, horizontal: 14),
                    itemCount: controller.isLoading.isTrue &&
                            controller.orderList.isEmpty
                        ? 6
                        : controller.orderList.length +
                            (controller.loadFailed.value &&
                                    controller.orderList.isNotEmpty
                                ? 1
                                : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (controller.isLoading.isTrue &&
                          controller.orderList.isEmpty) {
                        return const OrderListShimmer();
                      }
                      if (controller.loadFailed.value &&
                          controller.orderList.isNotEmpty &&
                          index == 0) {
                        return OrderRefreshWarning(
                            onRetry: controller.onRefresh);
                      }
                      return OrderCard(
                        item: controller.orderList[index -
                            (controller.loadFailed.value &&
                                    controller.orderList.isNotEmpty
                                ? 1
                                : 0)],
                        listIndex: index -
                            (controller.loadFailed.value &&
                                    controller.orderList.isNotEmpty
                                ? 1
                                : 0),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

// ─── Order Card ────────────────────────────────────────────────────────────────

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.item, required this.listIndex});

  final dynamic item;
  final int listIndex;

  void _openOrder() {
    final rawId = (item['_id'] ?? item['id'] ?? '').toString();
    if (rawId.isNotEmpty) {
      AuthNavigation.toProtected(
        Routes.ORDER_DETAILS,
        arguments: {'id': rawId},
      );
    }
  }

  String _getFirstProductName() {
    try {
      final products = item['products'];
      if (products is! List || products.isEmpty) return 'Order';

      final first = products.first;
      if (first == null || first is! Map) return 'Order';

      final directName = first['name']?.toString();
      if (directName != null && directName.isNotEmpty) return directName;

      final productObj = first['product_id'];
      if (productObj is Map) {
        return productObj['name']?.toString() ?? 'Order';
      }

      return 'Order';
    } catch (e) {
      return 'Order';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final orderId = (item['order_no'] ?? '').toString();
    final paymentMethod = (item['payment_method'] ?? '').toString();
    final isCod = ['cod', 'cash'].contains(paymentMethod.toLowerCase());
    final rawPaymentStatus =
        (item['payment_status'] ?? 'Payment status unavailable').toString();
    final paymentStatus = (isCod && rawPaymentStatus.toLowerCase() == 'pending')
        ? 'COD - Pending'
        : rawPaymentStatus;
    final rawOrderStatus =
        item['status'] is Map ? item['status']['name'] : item['status'];
    final orderStatus = (rawOrderStatus ?? '').toString().trim();
    final currency = (item['currency'] ?? '₹').toString();
    final total = (item['total'] ?? '0').toString();
    final createdAt = item['created_at']?.toString();
    final orderDate = (createdAt != null && createdAt.isNotEmpty)
        ? HelperFunctions().toCarbonToHumanDateFormat(createdAt)
        : '';
    final products = item['products'];
    final productCount = (products is List) ? products.length : 0;

    final firstProduct =
        products is List && products.isNotEmpty ? products.first : null;
    final productName = _getFirstProductName();

    return GestureDetector(
      onTap: _openOrder,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.outline.withOpacity(0.25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // ── Product Image ──────────────────────────────
                OrderProductImage(
                  orderLine: firstProduct,
                  width: 68,
                  height: 68,
                  radius: 8,
                  fit: BoxFit.cover,
                ),
                const SizedBox(width: 12),

                // ── Order Info ─────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              productName,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                fontFamily: 'lato',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (productCount > 1)
                            Container(
                              margin: const EdgeInsets.only(left: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: theme.primary.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '+${productCount - 1} more',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: theme.primary,
                                  fontFamily: 'lato',
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        orderId.isEmpty ? 'Order' : 'Order #$orderId',
                        style: textTheme.bodySmall?.copyWith(
                          color: theme.onSurface.withValues(alpha: 0.4),
                          fontSize: 11,
                          fontFamily: 'lato',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (orderDate.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          orderDate,
                          style: textTheme.bodySmall?.copyWith(
                            color: theme.onSurface.withValues(alpha: 0.35),
                            fontSize: 11,
                            fontFamily: 'lato',
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        orderStatus.isEmpty
                            ? 'Order status unavailable'
                            : 'Order: $orderStatus',
                        style: textTheme.bodySmall?.copyWith(
                          color: theme.onSurfaceVariant,
                          fontSize: 11,
                          fontFamily: 'lato',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$currency$total',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: theme.primary,
                              fontSize: 14,
                              fontFamily: 'lato',
                            ),
                          ),
                          Flexible(
                            child: _StatusBadge(status: paymentStatus),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _openOrder,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: theme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: Text(
                      'View order & tracking',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.onPrimary,
                        fontFamily: 'lato',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class OrderLoadError extends StatelessWidget {
  const OrderLoadError({super.key, required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined,
              size: 48, color: colors.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            'Your orders could not be loaded',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Check your connection and try again. Pull down to refresh too.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class OrderRefreshWarning extends StatelessWidget {
  const OrderRefreshWarning({super.key, required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.errorContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: colors.onErrorContainer, size: 18),
            const SizedBox(width: 8),
            const Expanded(
                child: Text('Refresh failed. Showing saved results.')),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

// ─── Status Badge ──────────────────────────────────────────────────────────────

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    Color color;
    switch (status.toLowerCase()) {
      case 'delivered':
      case 'paid':
      case 'completed':
        color = context.semanticColors.success;
        break;
      case 'cod - pending':
      case 'pending':
      case 'unpaid':
      case 'processing':
        color = context.semanticColors.warning;
        break;
      case 'cancelled':
      case 'failed':
        color = theme.error;
        break;
      default:
        color = theme.onSurfaceVariant;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              status.tr,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                fontFamily: 'lato',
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

// ─── Shimmer ───────────────────────────────────────────────────────────────────

class OrderListShimmer extends StatelessWidget {
  const OrderListShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).colorScheme;
    return Shimmer.fromColors(
      baseColor: theme.surfaceContainerHighest,
      highlightColor: theme.surface,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.outline.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: theme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 10,
                    width: double.infinity,
                    decoration: BoxDecoration(
                        color: theme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(5)),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 10,
                    width: 140,
                    decoration: BoxDecoration(
                        color: theme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(5)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        height: 10,
                        width: 60,
                        decoration: BoxDecoration(
                            color: theme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(5)),
                      ),
                      Container(
                        height: 10,
                        width: 72,
                        decoration: BoxDecoration(
                            color: theme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(5)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── No Orders ─────────────────────────────────────────────────────────────────

class NoOrders extends StatelessWidget {
  const NoOrders({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: pageSurroundingPadding,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 30),
            child: Image(image: AssetImage('assets/images/emptyimagecart.png')),
          ),
          const SizedBox(height: 20),
          Text(
            'whoops_no_order_yet'.tr,
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                fontFamily: 'Plus Jakarta Sans'),
          ),
          const SizedBox(height: 10),
          Text(
            'look_like_you_have_no_orders_yet.'.tr,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontFamily: 'lato'),
          ),
          const SizedBox(height: 20),
          AppButton(
            keypressEvent: () {
              Get.find<BottombarController>().onTabChange(0);
              Get.back();
              Get.back();
            },
            itemText: 'start Shopping'.tr,
          ),
        ],
      ),
    );
  }
}
