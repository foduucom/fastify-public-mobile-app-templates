import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:foduu_ecommerce/app/modules/address/controllers/address_list_controller.dart';
import 'package:foduu_ecommerce/app/modules/cart/controllers/cart_controller.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import '../controllers/checkout_controller.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/theme.dart';
import 'package:foduu_ecommerce/components/buttons/bottombutton.dart';
import 'package:foduu_ecommerce/components/oderdetail.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

class CheckOutView extends GetView<CheckOutController> {
  CheckOutView({Key? key}) : super(key: key);

  final cartController = Get.find<CartController>();

  AddressListController get _addrCtrl => Get.find<AddressListController>();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Payment Details',
                style: txtTheme()
                    .titleLarge!
                    .copyWith(fontWeight: FontWeight.bold, fontFamily: 'Lato'),
              ),
              const Text(
                'Step 3 of 3',
                style: TextStyle(fontFamily: 'lato', fontSize: 12),
              ),
            ],
          ),
          elevation: 0,
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: pageSurroundingPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Delivery Address',
                            style: TextStyle(
                              fontFamily: 'Lato',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildDeliveryAddressCard(context),
                          const SizedBox(height: 20),
                          const Divider(thickness: 1),
                          const SizedBox(height: 20),
                          const Text(
                            'Payment Method',
                            style: TextStyle(
                              fontFamily: 'Lato',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Obx(() {
                            if (controller.isPaymentLoading.value &&
                                controller.paymentOptions.isEmpty) {
                              return const PaymentMethodShimmer();
                            }
                            if (controller.paymentOptions.isEmpty) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 24),
                                child: Center(
                                  child: Text(
                                    'No payment methods available',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              );
                            }
                            return ListView.separated(
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: controller.paymentOptions.length,
                              itemBuilder: (context, index) {
                                return _buildPaymentTile(index);
                              },
                            );
                          }),
                        ],
                      ),
                    ),
                    const Divider(thickness: 10),
                    Obx(() => controller.paymentRetryAvailable.value
                        ? Padding(
                            padding: pageSurroundingPadding,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .errorContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                controller.paymentRetryMessage.value,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink()),
                    Padding(
                      padding: pageSurroundingPadding,
                      child: _buildOrderSummary(context),
                    ),
                    const SizedBox(height: 90),
                  ],
                ),
              ),
            ),
            Obx(
              () => bottomButton(
                buttonText: controller.paymentRetryAvailable.value
                    ? 'Retry Payment'
                    : 'Place Order',
                priceText: cartController.total.value.toString(),
                keypressEvent: () => controller.processOrder(),
                otherText: 'View Details',
                opacity: 1.0,
                deliveryAmount: '0.0',
                totalAmount: cartController.total.value.toString(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Delivery address card ─────────────────────────────────────────────

  Widget _buildDeliveryAddressCard(BuildContext context) {
    return Obx(() {
      final ctrl = _addrCtrl;
      if (ctrl.isLoading.value && ctrl.userAddressList.isEmpty) {
        return const SizedBox(
          height: 50,
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }
      if (ctrl.userAddressList.isEmpty) {
        return Row(
          children: [
            const Text('No address selected.', style: TextStyle(fontSize: 13)),
            TextButton(
              onPressed: () => Get.toNamed(Routes.ADDRESS_LIST),
              child: const Text('Add Address', style: TextStyle(fontSize: 13)),
            ),
          ],
        );
      }
      final addr = ctrl.selectedAddress;
      if (addr == null) return const SizedBox.shrink();
      final streetLine = [
        if (addr['street']?.toString().isNotEmpty == true) addr['street'],
        if (addr['landmark']?.toString().isNotEmpty == true) addr['landmark'],
      ].join(', ');
      final cityLine = [
        addr['city'] is Map ? addr['city']['name'] : addr['city'],
        addr['state']?['name'],
        addr['postal_code'] ?? addr['pincode'],
      ].where((e) => e != null && e.toString().isNotEmpty).join(', ');

      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest
              .withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: Theme.of(context).colorScheme.outline, width: 0.9),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (addr['name'] != null)
                    Text(
                      addr['name'].toString(),
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          fontFamily: 'Lato'),
                    ),
                  if (streetLine.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(streetLine,
                        style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurface)),
                  ],
                  if (cityLine.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(cityLine,
                        style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant)),
                  ],
                ],
              ),
            ),
            TextButton(
              onPressed: () => Get.toNamed(Routes.ADDRESS_LIST),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(40, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Edit',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Lato')),
            ),
          ],
        ),
      );
    });
  }

  // ── Payment tile ──────────────────────────────────────────────────────

  Widget _buildPaymentTile(int index) {
    final option = controller.paymentOptions[index];
    return GestureDetector(
      onTap: () {
        controller.selectedIndex.value = index;
        controller.deliveryOption.value = option;
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Obx(
          () => Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            child: Row(
              children: [
                const SizedBox(width: 10),
                SvgPicture.asset(
                  option['image'] ?? 'assets/icon/card.svg',
                  width: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    option['method'].toString(),
                    style: const TextStyle(fontFamily: 'lato', fontSize: 16),
                  ),
                ),
                Container(
                  width: 25,
                  height: 25,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(width: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(6.0),
                    child: Container(
                      height: 7.0,
                      width: 7.0,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: controller.selectedIndex.value == index
                            ? Colors.red
                            : Colors.transparent,
                      ),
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

  // ── Order summary ─────────────────────────────────────────────────────

  Widget _buildOrderSummary(BuildContext context) {
    final textTheme = txtTheme();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Order Details:',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Obx(() {
          double originalBagTotal = cartController.bagPriceAmount.value;
          double itemSavings = cartController.discountAmount.value;
          double couponDiscountAmount =
              double.tryParse(cartController.couponDiscountAmount.value) ?? 0.0;
          double taxableValue =
              cartController.subTotalAmount.value - couponDiscountAmount;
          double totalTaxAmount = cartController.tax.value;
          double finalTotal = cartController.totalAmount.value;

          List<ItemTaxBreakdown> breakdown = cartController.taxBreakdownList
              .map((e) => ItemTaxBreakdown(
                    name: e['name']?.toString() ?? 'Product',
                    variantName: e['variant_name']?.toString(),
                    taxPercent:
                        double.tryParse(e['tax_percent']?.toString() ?? '0') ??
                            0.0,
                    taxAmount:
                        double.tryParse(e['tax_amount']?.toString() ?? '0') ??
                            0.0,
                  ))
              .toList();

          return PriceBreakdownWidget(
            originalBagTotal: originalBagTotal,
            itemSavings: itemSavings,
            couponCode: cartController.viewCouponCode.value == 'Apply Coupon'
                ? ''
                : cartController.viewCouponCode.value,
            couponDiscountPrefix: cartController.viewCouponPrefix.value,
            couponDiscountAmount: couponDiscountAmount,
            taxableValue: taxableValue,
            totalTaxAmount: totalTaxAmount,
            itemTaxBreakdown: breakdown,
            finalTotal: finalTotal,
          );
        }),
      ],
    );
  }
}

// ── Shimmer placeholder ───────────────────────────────────────────────

class PaymentMethodShimmer extends StatelessWidget {
  const PaymentMethodShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      enabled: true,
      direction: ShimmerDirection.ltr,
      loop: 0,
      period: const Duration(seconds: 1),
      baseColor: Theme.of(context).primaryColor,
      highlightColor: const Color.fromARGB(255, 197, 197, 197),
      child: Column(
        children: [
          _shimmerTile(),
          const SizedBox(height: 20),
          _shimmerTile(),
        ],
      ),
    );
  }

  Widget _shimmerTile() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        border: Border.all(),
        borderRadius: BorderRadius.circular(3),
      ),
      width: Get.width,
      height: 45,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                height: 30,
                width: 30,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(50),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                height: 14,
                width: 100,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ],
          ),
          Container(
            height: 20,
            width: 20,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(50),
            ),
          ),
        ],
      ),
    );
  }
}
