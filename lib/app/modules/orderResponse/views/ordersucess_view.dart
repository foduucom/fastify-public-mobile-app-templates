import 'package:flutter/material.dart';
import '../controllers/ordersucess_controller.dart';
import '/app/routes/app_pages.dart';
import '/app/routes/auth_navigation.dart';
import 'package:get/get.dart';
import '/constants/dynamic_theme.dart';
import '/constants/helper_functions.dart';

class OrdersucessView extends GetView<OrderSuccessController> {
  OrdersucessView({Key? key}) : super(key: key);

  @override
  final controller = Get.put(OrderSuccessController());

  Widget _statusBadge(String text, Color background, Color foreground,
      {Color? border}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Text(text.toUpperCase(),
          style: TextStyle(
              color: foreground,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: .45)),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, IconData icon) {
    return Row(children: [
      Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
      const SizedBox(width: 9),
      Text(title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              )),
    ]);
  }

  Widget _card(BuildContext context, Widget child) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
      ),
      child: child,
    );
  }

  Widget _priceRow(BuildContext context, String label, String value,
      {bool strong = false, Color? valueColor}) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(
            child: Text(label,
                style: TextStyle(
                  fontSize: strong ? 15 : 14,
                  fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                  color: colors.onSurfaceVariant,
                ))),
        const SizedBox(width: 12),
        Text(value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: strong ? 16 : 14,
              fontWeight: FontWeight.w700,
              color: valueColor ?? colors.onSurface,
            )),
      ]),
    );
  }

  String _addressValue(dynamic value) {
    final displayValue = value is Map
        ? (value['name'] ?? '').toString().trim()
        : (value ?? '').toString().trim();
    if (RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(displayValue)) return '';
    return displayValue;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return WillPopScope(
      onWillPop: () async {
        Get.offAllNamed(Routes.BOTTOMBAR);
        return false;
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Order update',
              style: TextStyle(fontWeight: FontWeight.w700)),
          automaticallyImplyLeading: false,
          elevation: 0,
          backgroundColor: colors.surface,
          surfaceTintColor: Colors.transparent,
        ),
        body: Obx(() {
          final rawData = controller.item['data'];
          final orderData = rawData is Map ? rawData : controller.item;
          final hasItem = orderData.isNotEmpty;

          if (controller.isLoading.value && !hasItem) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text('Loading your order details',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)),
                if (controller.orderNo.value.isNotEmpty ||
                    (controller.id.value.isNotEmpty &&
                        controller.id.value != '0')) ...[
                  const SizedBox(height: 8),
                  Text(
                      'Order #${controller.orderNo.value.isNotEmpty ? controller.orderNo.value : controller.id.value}',
                      style: TextStyle(color: colors.onSurfaceVariant)),
                ],
                const SizedBox(height: 24),
                HelperFunctions().loadingIndicator(),
              ]),
            ));
          }

          if (!hasItem) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(
                  controller.orderLookupFailed.value
                      ? Icons.receipt_long_outlined
                      : Icons.info_outline,
                  size: 54,
                  color: colors.primary,
                ),
                const SizedBox(height: 16),
                Text(
                    controller.id.value.isNotEmpty && controller.id.value != '0'
                        ? 'Order received'
                        : 'Order status unavailable',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700)),
                if (controller.orderNo.value.isNotEmpty ||
                    (controller.id.value.isNotEmpty &&
                        controller.id.value != '0')) ...[
                  const SizedBox(height: 8),
                  Text(
                      'Order #${controller.orderNo.value.isNotEmpty ? controller.orderNo.value : controller.id.value}',
                      style: TextStyle(color: colors.onSurfaceVariant)),
                ],
                const SizedBox(height: 12),
                Text(controller.orderLookupFailed.value
                    ? 'We could not load the latest order details. Keep this reference and retry the status check before taking any payment action.'
                    : 'An order reference was not returned. Check your Orders before placing the order again.'),
                if (controller.orderLookupFailed.value &&
                    controller.id.value.isNotEmpty &&
                    controller.id.value != '0') ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: controller.isLoading.value
                        ? null
                        : controller.OrderDetail,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry order status'),
                  ),
                ],
              ]),
            ));
          }

          dynamic read(String key) => orderData[key];
          double amount(dynamic value) => double.tryParse('${value ?? 0}') ?? 0;
          final method = (read('payment_method') ?? '').toString();
          final isCod = ['cod', 'cash'].contains(method.toLowerCase());
          final rawPaymentStatus = read('payment_status')?.toString().trim();
          final paymentStatus =
              rawPaymentStatus == null || rawPaymentStatus.isEmpty
                  ? (isCod ? 'PENDING' : 'UNKNOWN')
                  : rawPaymentStatus.toUpperCase();
          final currency = (read('currency') ?? '₹').toString();
          final total = amount(read('total'));
          final subtotal =
              amount(read('subtotal')) > 0 ? amount(read('subtotal')) : total;
          final discount = amount(read('discount'));
          final shipping = amount(read('shipping_charges') ?? read('shipping'));
          final payments =
              read('payments') is List ? read('payments') as List : <dynamic>[];
          var paid = 0.0;
          for (final payment in payments) {
            if (payment is Map &&
                ['paid', 'success', 'completed']
                    .contains('${payment['status']}'.toLowerCase())) {
              paid += amount(payment['amount']);
            }
          }
          if (payments.isEmpty && paymentStatus == 'PAID' && !isCod) {
            paid = total;
          }
          final pending = (total - paid).clamp(0.0, double.infinity);
          final paymentConfirmed = paymentStatus == 'PAID' ||
              paymentStatus == 'SUCCESS' ||
              paymentStatus == 'COMPLETED';
          final paymentSettled = paymentConfirmed || (isCod && pending <= 0);
          final paymentFailed = paymentStatus == 'FAILED' ||
              paymentStatus == 'CANCELLED' ||
              paymentStatus == 'CANCELED';
          final paymentLabel = paymentSettled
              ? 'Confirmed'
              : paymentFailed
                  ? 'Not confirmed'
                  : isCod
                      ? 'Due on delivery'
                      : 'Confirming';
          final paymentColor = paymentSettled
              ? context.semanticColors.success
              : paymentFailed
                  ? colors.error
                  : context.semanticColors.warning;
          final orderNo =
              (read('order_no') ?? controller.orderNo.value).toString();
          final orderReference = orderNo.isNotEmpty
              ? orderNo
              : (controller.id.value == '0' ? '' : controller.id.value);
          final statusValue = read('status');
          final orderStatus = statusValue is Map
              ? (statusValue['name'] ?? 'Processing').toString()
              : (statusValue ?? 'Processing').toString();
          final address = read('address') is Map
              ? read('address') as Map
              : controller.address;
          final city = _addressValue(address['city']);
          final state = _addressValue(address['state']);
          final country = _addressValue(address['country']);
          final locality = [city, state, country]
              .where((value) => value.isNotEmpty)
              .join(', ');

          return Stack(children: [
            Positioned.fill(
                child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 116),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                        child: Column(children: [
                      paymentConfirmed || isCod
                          ? _successMark(colors)
                          : _pendingMark(colors, failed: paymentFailed),
                      const SizedBox(height: 14),
                      Text(
                          paymentConfirmed || isCod
                              ? 'Order placed successfully!'
                              : 'Order received',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(
                          isCod
                              ? 'Your order is confirmed. We’ll collect payment on delivery.'
                              : paymentConfirmed
                                  ? 'Your payment is confirmed and your order is being prepared.'
                                  : paymentFailed
                                      ? 'Payment is not confirmed. Check your Orders before trying again to avoid a duplicate payment.'
                                      : 'We are checking your payment status. Check your Orders before trying again to avoid a duplicate payment.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: colors.onSurfaceVariant)),
                    ])),
                    const SizedBox(height: 22),
                    _card(
                        context,
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(
                                          orderReference.isEmpty
                                              ? 'Order details'
                                              : 'Order #$orderReference',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                  fontWeight: FontWeight.w700)),
                                      const SizedBox(height: 5),
                                      Text('Your order has been received',
                                          style: TextStyle(
                                              fontSize: 13,
                                              color: colors.onSurfaceVariant)),
                                    ])),
                                const SizedBox(width: 8),
                                Flexible(
                                    child: _statusBadge(
                                        orderStatus,
                                        colors.primary.withValues(alpha: .1),
                                        colors.primary)),
                              ]),
                              const SizedBox(height: 14),
                              const Divider(height: 1),
                              const SizedBox(height: 14),
                              Row(children: [
                                Icon(Icons.payment_outlined,
                                    size: 19, color: colors.onSurfaceVariant),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Text(
                                        isCod
                                            ? 'Cash on delivery'
                                            : method.isEmpty
                                                ? 'Payment method unavailable'
                                                : method,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600))),
                                _statusBadge(
                                    paymentLabel,
                                    paymentColor.withValues(alpha: 0.14),
                                    paymentColor,
                                    border:
                                        paymentColor.withValues(alpha: 0.4)),
                              ]),
                              if (!isCod &&
                                  !paymentConfirmed &&
                                  !paymentFailed) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: controller.isLoading.value
                                        ? null
                                        : controller.OrderDetail,
                                    icon: const Icon(Icons.refresh, size: 18),
                                    label: const Text('Refresh payment status'),
                                  ),
                                ),
                              ],
                            ])),
                    const SizedBox(height: 14),
                    _card(
                        context,
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionTitle(context, 'Delivery address',
                                  Icons.location_on_outlined),
                              const SizedBox(height: 14),
                              if ((address['name'] ?? '').toString().isNotEmpty)
                                Text('${address['name']}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                              if ((address['address'] ?? '')
                                  .toString()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text('${address['address']}',
                                    style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                        height: 1.45)),
                              ],
                              if (locality.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(locality,
                                    style: TextStyle(
                                        color: colors.onSurfaceVariant)),
                              ],
                              if ((address['pincode'] ?? '')
                                  .toString()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text('Pincode: ${address['pincode']}',
                                    style: TextStyle(
                                        color: colors.onSurfaceVariant)),
                              ],
                              if ((address['mobile'] ?? '')
                                  .toString()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text('Mobile: ${address['mobile']}',
                                    style: TextStyle(
                                        color: colors.onSurfaceVariant)),
                              ],
                            ])),
                    const SizedBox(height: 14),
                    _card(
                        context,
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionTitle(context, 'Price summary',
                                  Icons.receipt_long_outlined),
                              const SizedBox(height: 12),
                              _priceRow(context, 'Subtotal',
                                  '$currency${subtotal.toStringAsFixed(2)}'),
                              if (discount > 0)
                                _priceRow(context, 'Discount',
                                    '-$currency${discount.toStringAsFixed(2)}',
                                    valueColor: context.semanticColors.success),
                              _priceRow(
                                  context,
                                  'Shipping',
                                  shipping > 0
                                      ? '$currency${shipping.toStringAsFixed(2)}'
                                      : 'FREE',
                                  valueColor: shipping == 0
                                      ? context.semanticColors.success
                                      : null),
                              const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 6),
                                  child: Divider(height: 1)),
                              _priceRow(context, 'Total amount',
                                  '$currency${total.toStringAsFixed(2)}',
                                  strong: true),
                              if (isCod) ...[
                                _priceRow(context, 'Amount paid',
                                    '$currency${paid.toStringAsFixed(2)}',
                                    valueColor: context.semanticColors.success),
                                _priceRow(context, 'Payable on delivery',
                                    '$currency${pending.toStringAsFixed(2)}',
                                    strong: true,
                                    valueColor: pending > 0
                                        ? context.semanticColors.warning
                                        : context.semanticColors.success),
                              ],
                            ])),
                  ]),
            )),
            Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(color: colors.surface, boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: .08),
                        blurRadius: 12,
                        offset: const Offset(0, -3)),
                  ]),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: controller.id.value.isEmpty ||
                                    controller.id.value == '0'
                                ? null
                                : () => AuthNavigation.toProtected(
                                      Routes.ORDER_DETAILS,
                                      arguments: {'id': controller.id.value},
                                    ),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(50),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('View order details'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Get.offAllNamed(Routes.BOTTOMBAR),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              minimumSize: const Size.fromHeight(50),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Continue shopping'),
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
          ]);
        }),
      ),
    );
  }

  Widget _successMark(ColorScheme colors) => Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
            color: colors.secondary.withValues(alpha: .12),
            shape: BoxShape.circle),
        child: Icon(Icons.check_rounded, color: colors.secondary, size: 42),
      );

  Widget _pendingMark(ColorScheme colors, {required bool failed}) => Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          color:
              (failed ? colors.error : colors.tertiary).withValues(alpha: .12),
          shape: BoxShape.circle,
        ),
        child: Icon(
          failed ? Icons.error_outline : Icons.hourglass_top_rounded,
          color: failed ? colors.error : colors.tertiary,
          size: 38,
        ),
      );
}
