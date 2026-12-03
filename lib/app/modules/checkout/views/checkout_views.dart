import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/address/controllers/address_list_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_phone_helper.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/app/routes/auth_navigation.dart';
import 'package:foduu_ecommerce/app/modules/address/widgets/region_picker_sheet.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shimmer/shimmer.dart';
import 'package:foduu_ecommerce/components/buttons/primary_action_button.dart';
import 'package:foduu_ecommerce/components/commonWidgets/secondary_app_header.dart';
import '/constants/helper_functions.dart';
import 'package:foduu_ecommerce/app/modules/cart/controllers/cart_controller.dart';
import '../controllers/checkout_controllers.dart';
import '/constants/theme.dart';

class CheckoutViews extends GetView<CheckOutController> {
  CheckoutViews({super.key});

  final cartController = Get.find<CartController>();

  @override
  Widget build(BuildContext context) {
    var width = Get.width;
    var height = Get.height;

    return Scaffold(
      appBar: const SecondaryAppHeader(
        title: "Checkout",
        showRight: false,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: width * 0.04,
          vertical: height * 0.015,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (controller.isGuestCheckoutActive) ...[
              Obx(() => _buildGuestProgress(
                    AuthDetails.loggedIn.value,
                    context,
                  )),
              SizedBox(height: height * 0.015),
            ],
            _buildAddressBar(width, height, context),
            SizedBox(height: height * 0.02),
            Obx(() =>
                controller.isGuestCheckoutFlow && !AuthDetails.loggedIn.value
                    ? const SizedBox.shrink()
                    : _buildPaymentMethodsSection(width, height, context)),
            SizedBox(height: height * 0.02),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(width, height, context),
    );
  }

  Widget _buildGuestProgress(bool isVerified, BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final activeStep = isVerified ? 2 : 1;
    final labels = ['Verify account', 'Delivery & payment'];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: List.generate(labels.length, (index) {
          final step = index + 1;
          final isActive = step == activeStep;
          final isComplete = step < activeStep;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index == 0 ? 10 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: isComplete || isActive ? 1 : 0.15,
                      minHeight: 4,
                      backgroundColor: colors.outlineVariant,
                      color: isComplete || isActive
                          ? colors.primary
                          : colors.outlineVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$step. ${labels[index]}',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isActive || isComplete
                              ? colors.primary
                              : colors.onSurfaceVariant,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w500,
                        ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Address Bar Widget (with guest sign-in card & edit functionality) ───────
  Widget _buildAddressBar(double width, double height, BuildContext context) {
    return Obx(() {
      if (!AuthDetails.loggedIn.value) {
        return controller.isGuestCheckoutActive
            ? _buildGuestAccountForm(width, height, context)
            : _buildSignInPrompt(width, height, context);
      }
      if (controller.isGuestCheckoutActive) {
        return _buildGuestDeliveryForm(width, height, context);
      }
      return _buildAuthenticatedAddressBar(width, height, context);
    });
  }

  Widget _buildSignInPrompt(double width, double height, BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: width * 0.94,
      padding: EdgeInsets.all(width * 0.045),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(height * 0.015),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sign in to continue',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'You can browse and keep items in your cart. Sign in to add a delivery address and place your order.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: controller.openLoginForCheckout,
              child: const Text('Sign in'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestAccountForm(
      double width, double height, BuildContext context) {
    return Obx(() => _buildGuestAccountFormForAuthType(
          width,
          height,
          context,
          controller.guestAuthType.value,
        ));
  }

  Widget _buildGuestAccountFormForAuthType(
    double width,
    double height,
    BuildContext context,
    String authType,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final isPhoneOtp = authType == 'mobile_otp';
    final isPassword = authType == 'password';
    return Container(
      width: width * 0.94,
      padding: EdgeInsets.all(width * 0.04),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(height * 0.015),
        border: Border.all(
          color: colorScheme.outline.withOpacity(0.25),
          width: 1,
        ),
      ),
      child: Form(
        key: controller.guestCheckoutFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Verify your account',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: height * 0.019,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                )),
            SizedBox(height: height * 0.006),
            Text(
              isPhoneOtp
                  ? 'Enter your name and phone number to verify your account. We’ll collect delivery details next.'
                  : isPassword
                      ? 'Create your account to continue. We’ll collect delivery details next.'
                      : 'Enter your name and email to verify your account. We’ll collect delivery details next.',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: height * 0.014,
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            SizedBox(height: height * 0.018),
            Obx(() {
              if (!controller.guestAuthReady.value) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (!controller.guestAuthAvailable.value) {
                return Text(
                  'Account registration is unavailable right now.',
                  style: TextStyle(color: colorScheme.error),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _guestTextField(
                    label: 'Full name',
                    controller: controller.guestNameController,
                    keyboardType: TextInputType.name,
                    validator: (value) => (value?.trim().length ?? 0) < 2
                        ? 'Enter your full name'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  if (!isPhoneOtp) ...[
                    _guestTextField(
                      label: 'Email address',
                      controller: controller.guestEmailController,
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) =>
                          GetUtils.isEmail(value?.trim() ?? '')
                              ? null
                              : 'Enter a valid email address',
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (isPhoneOtp) ...[
                    IntlPhoneField(
                      controller: controller.guestMobileController,
                      initialCountryCode: controller.guestPhoneCountryIso.value,
                      languageCode: 'en',
                      decoration: const InputDecoration(
                        labelText: 'Phone number',
                        helperText:
                            'We’ll send a verification code to this number.',
                        border: OutlineInputBorder(),
                      ),
                      onCountryChanged: (country) {
                        controller.guestPhoneCountryCode.value =
                            country.dialCode;
                        controller.guestPhoneCountryIso.value = country.code;
                      },
                      onChanged: (phone) {
                        controller.guestPhoneCountryCode.value =
                            phone.countryCode;
                        controller.guestPhoneCountryIso.value =
                            phone.countryISOCode;
                      },
                      validator: (phone) => phone == null ||
                              !AuthPhoneHelper.isValidCompleteNumber(
                                phone.completeNumber,
                                countryIsoCode:
                                    controller.guestPhoneCountryIso.value,
                              )
                          ? 'Enter a valid phone number'
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (isPassword) ...[
                    Obx(() => _guestTextField(
                          label: 'Create password',
                          controller: controller.guestPasswordController,
                          obscureText: !controller.isGuestPasswordVisible.value,
                          suffixIcon: IconButton(
                            tooltip: controller.isGuestPasswordVisible.value
                                ? 'Hide password'
                                : 'Show password',
                            icon: Icon(
                              controller.isGuestPasswordVisible.value
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () =>
                                controller.isGuestPasswordVisible.toggle(),
                          ),
                          validator: (value) => (value?.length ?? 0) < 6
                              ? 'Password must be at least 6 characters'
                              : null,
                        )),
                    const SizedBox(height: 12),
                    Obx(() => _guestTextField(
                          label: 'Confirm password',
                          controller: controller.guestConfirmPasswordController,
                          obscureText:
                              !controller.isGuestConfirmPasswordVisible.value,
                          suffixIcon: IconButton(
                            tooltip:
                                controller.isGuestConfirmPasswordVisible.value
                                    ? 'Hide password'
                                    : 'Show password',
                            icon: Icon(
                              controller.isGuestConfirmPasswordVisible.value
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                            ),
                            onPressed: () => controller
                                .isGuestConfirmPasswordVisible
                                .toggle(),
                          ),
                          validator: controller.validGuestPasswordConfirmation,
                        )),
                  ],
                  const SizedBox(height: 8),
                  Obx(() => Material(
                        type: MaterialType.transparency,
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: controller.guestTermsAccepted.value,
                          onChanged: (value) => controller
                              .guestTermsAccepted.value = value ?? false,
                          title: const Text(
                            'I agree to the Terms and Privacy Policy',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      )),
                ],
              );
            }),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => controller.openLoginForCheckout(
                  email: controller.guestEmailController.text,
                ),
                child: const Text('Already have an account? Sign in'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuestDeliveryForm(
      double width, double height, BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isPhoneOtp = controller.guestAuthType.value == 'mobile_otp';
    return Container(
      width: width * 0.94,
      padding: EdgeInsets.all(width * 0.04),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(height * 0.015),
        border: Border.all(
          color: colorScheme.outline.withOpacity(0.25),
          width: 1,
        ),
      ),
      child: Form(
        key: controller.guestDeliveryFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Delivery details',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: height * 0.019,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                )),
            SizedBox(height: height * 0.006),
            Text(
              'Your account is verified. Add where to send your order to continue.',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: height * 0.014,
                color: colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            if (isPhoneOtp) ...[
              _guestTextField(
                label: 'Email address',
                controller: controller.guestEmailController,
                keyboardType: TextInputType.emailAddress,
                validator: (value) => GetUtils.isEmail(value?.trim() ?? '')
                    ? null
                    : 'Enter a valid email address',
              ),
              const SizedBox(height: 12),
            ],
            Text('Delivery address',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                )),
            const SizedBox(height: 12),
            Text(
              'Delivery contact',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Obx(() {
              return IntlPhoneField(
                controller: controller.guestMobileController,
                initialCountryCode: controller.guestPhoneCountryIso.value,
                languageCode: 'en',
                decoration: InputDecoration(
                  labelText: 'Delivery phone number',
                  helperText: isPhoneOtp
                      ? 'Your verified number is filled in. You can use a different delivery number.'
                      : 'For courier updates.',
                  border: const OutlineInputBorder(),
                ),
                onCountryChanged: (country) {
                  controller.guestPhoneCountryCode.value = country.dialCode;
                  controller.guestPhoneCountryIso.value = country.code;
                },
                onChanged: (phone) {
                  controller.guestPhoneCountryCode.value = phone.countryCode;
                  controller.guestPhoneCountryIso.value = phone.countryISOCode;
                },
                validator: (phone) => phone == null ||
                        !AuthPhoneHelper.isValidCompleteNumber(
                          phone.completeNumber,
                          countryIsoCode: controller.guestPhoneCountryIso.value,
                        )
                    ? 'Enter a valid delivery phone number'
                    : null,
              );
            }),
            const SizedBox(height: 12),
            Obx(() => _guestRegionField(
                  context,
                  label: 'Country',
                  value: controller.isGuestCountryLoading.value
                      ? 'Loading countries…'
                      : controller.guestSelectedCountry['name']?.toString(),
                  errorText: controller.hasTriedGuestDelivery.value &&
                          controller.guestSelectedCountry.isEmpty
                      ? 'Select your country'
                      : null,
                  enabled: !controller.isGuestCountryLoading.value,
                  onTap: () async {
                    final country = await showRegionPicker(
                      context,
                      title: 'Select country',
                      searchHint: 'Search countries',
                      loader: controller.loadGuestCountries,
                      selectedId:
                          controller.guestSelectedCountry['_id']?.toString(),
                    );
                    if (country != null) {
                      controller.selectGuestCountry(country);
                    }
                  },
                )),
            const SizedBox(height: 12),
            _guestTextField(
              label: 'Street / address',
              controller: controller.guestStreetController,
              keyboardType: TextInputType.streetAddress,
              validator: (value) => value?.trim().isNotEmpty == true
                  ? null
                  : 'Enter your street address',
            ),
            const SizedBox(height: 12),
            _guestTextField(
              label: 'Landmark (optional)',
              controller: controller.guestLandmarkController,
              keyboardType: TextInputType.streetAddress,
            ),
            const SizedBox(height: 12),
            Obx(() => _guestRegionField(
                  context,
                  label: 'State',
                  value: controller.guestSelectedState['name']?.toString(),
                  errorText: controller.hasTriedGuestDelivery.value &&
                          controller.guestSelectedState.isEmpty
                      ? 'Select your state'
                      : null,
                  enabled: controller.guestSelectedCountry.isNotEmpty,
                  onTap: () async {
                    final state = await showRegionPicker(
                      context,
                      title: 'Select state',
                      searchHint: 'Search states',
                      loader: controller.loadGuestStates,
                      selectedId:
                          controller.guestSelectedState['_id']?.toString(),
                    );
                    if (state != null) controller.selectGuestState(state);
                  },
                )),
            const SizedBox(height: 12),
            _guestTextField(
              label: 'City',
              controller: controller.guestCityController,
              validator: (value) =>
                  value?.trim().isNotEmpty == true ? null : 'Enter your city',
            ),
            const SizedBox(height: 12),
            _guestTextField(
              label: 'Postal code',
              controller: controller.guestPostalCodeController,
              keyboardType: TextInputType.number,
              validator: (value) => value?.trim().isNotEmpty == true
                  ? null
                  : 'Enter your postal code',
            ),
          ],
        ),
      ),
    );
  }

  Widget _guestTextField({
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
    bool obscureText = false,
    String? Function(String?)? validator,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      textInputAction: TextInputAction.next,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        suffixIcon: suffixIcon,
      ),
    );
  }

  Widget _guestRegionField(
    BuildContext context, {
    required String label,
    required String? value,
    required VoidCallback onTap,
    bool enabled = true,
    String? errorText,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: const Icon(Icons.arrow_drop_down),
        ),
        child: Text(
          value?.isNotEmpty == true ? value! : 'Select $label',
          style: TextStyle(
            color: enabled
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).disabledColor,
          ),
        ),
      ),
    );
  }

  Widget _buildAuthenticatedAddressBar(
      double width, double height, BuildContext context) {
    return Container(
      width: width * 0.94,
      padding: EdgeInsets.symmetric(
        horizontal: width * 0.026,
        vertical: height * 0.012,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height * 0.015),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: height * 0.056,
            height: height * 0.056,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height * 0.01),
            ),
            alignment: Alignment.center,
            child: Center(
              child: Icon(
                Icons.location_on_outlined,
                size: height * 0.0315,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          SizedBox(width: width * 0.025),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  "Your Address",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: height * 0.018,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                SizedBox(height: height * 0.004),

                // Use selectedAddressString instead of selectedAddress
                Obx(() => Text(
                      controller.selectedAddressString.value.isNotEmpty
                          ? controller.selectedAddressString.value
                          : "No address selected. Please add an address.",
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: height * 0.013,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                        color: controller.selectedAddressString.value.isNotEmpty
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : Theme.of(context).colorScheme.error,
                      ),
                    )),
              ],
            ),
          ),

          // Edit icon - opens address form for editing
          GestureDetector(
            onTap: () {
              if (controller.selectedAddressString.value.isNotEmpty) {
                _showEditAddressBottomSheet(width, height, context);
              } else {
                // If no address selected, navigate to address list
                AuthNavigation.toProtected(Routes.ADDRESS_LIST,
                    arguments: {'selectMode': true})?.then((_) {
                  // Refresh address when coming back
                  controller.refreshAddress();
                });
              }
            },
            child: SizedBox(
              width: height * 0.035,
              height: height * 0.035,
              child: Obx(() => Icon(
                    controller.selectedAddressString.value.isNotEmpty
                        ? Icons.edit_outlined
                        : Icons.add_location_alt_outlined,
                    size: height * 0.02,
                    color: Theme.of(context).colorScheme.primary,
                  )),
            ),
          ),
        ],
      ),
    );
  }

  // ── Edit Address Bottom Sheet Method ───────────────────────────────────
  void _showEditAddressBottomSheet(
      double width, double height, BuildContext context) {
    // Get the selected address data from controller
    final selectedAddressMap = controller.selectedAddressData.value;

    print('Selected Address Map: $selectedAddressMap'); // Debug print
    print(
        'Selected Address Map Type: ${selectedAddressMap.runtimeType}'); // Debug print

    if (selectedAddressMap.isEmpty) {
      Get.snackbar(
        "Error",
        "No address selected to edit",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Theme.of(context).colorScheme.error,
        colorText: Theme.of(context).colorScheme.onError,
      );
      return;
    }

    // Make sure we're passing the address as a Map
    final addressData = Map<String, dynamic>.from(selectedAddressMap);

    print('Address Data to pass: $addressData'); // Debug print

    // Navigate to AddressFormView in edit mode
    AuthNavigation.toProtected(
      Routes.ADDRESS_FORM,
      arguments: {'isEdit': true, 'address': addressData},
    )?.then((result) {
      // Refresh address when coming back from edit
      if (result == true) {
        controller.refreshAddress();

        // Also refresh the address list controller to ensure data is in sync
        if (Get.isRegistered<AddressListController>()) {
          final addressController = Get.find<AddressListController>();
          addressController.refreshAddresses();
        }

        Get.snackbar(
          "Success",
          "Address updated successfully",
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Theme.of(context).colorScheme.primary,
          colorText: Theme.of(context).colorScheme.onPrimary,
          duration: Duration(seconds: 2),
        );
      }
    });
  }

  // ── Payment Methods Section (integrated from second design) ──────────────
  Widget _buildPaymentMethodsSection(
      double width, double height, BuildContext context) {
    return Container(
      width: width * 0.92,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: width * 0.36,
            child: Text(
              "Payment Method",
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: height * 0.02,
                fontWeight: FontWeight.w700,
                height: 1.75,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          SizedBox(height: height * 0.015),

          // Payment Options List (dynamic from controller)
          // CRITICAL: Wrap the entire payment options in Obx
          Obx(() {
            // Force a rebuild by accessing the observable
            final currentIndex = controller.selectedIndex.value;

            if (controller.isPaymentLoading.value &&
                controller.paymentOptions.isEmpty) {
              return _buildPaymentMethodShimmer(width, height, context);
            }

            if (controller.paymentOptions.isEmpty) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: height * 0.02),
                child: Center(
                  child: Text(
                    'No payment methods available',
                    style: TextStyle(
                      fontFamily: 'lato',
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }

            return ListView.separated(
              separatorBuilder: (_, __) => SizedBox(height: height * 0.012),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: controller.paymentOptions.length,
              itemBuilder: (context, index) {
                // Pass currentIndex to force comparison
                return _buildPaymentTile(
                  index,
                  width,
                  height,
                  currentIndex, // Pass current index for comparison
                  context,
                );
              },
            );
          }),
        ],
      ),
    );
  }

  // ── Individual Payment Tile (styling from first design, logic from second) ──
  Widget _buildPaymentTile(int index, double width, double height,
      int currentSelectedIndex, BuildContext context) {
    final option = controller.paymentOptions[index];
    // Use the passed currentSelectedIndex instead of accessing controller directly
    final isSelected = currentSelectedIndex == index;

    // Check if this is the credit card section (expanded view)
    if (option['method'] == "Credit Card" && isSelected) {
      return _buildCreditCardExpandedSection(width, height, context);
    }
    return GestureDetector(
      onTap: () {
        print('Tapped: ${option['method']} at index $index');
        controller.selectedIndex.value = index;
        controller.deliveryOption.value = option;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        width: width * 0.92,
        padding: EdgeInsets.symmetric(
          horizontal: width * 0.03,
          vertical: height * 0.018,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height * 0.015),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.outline.withOpacity(0.5),
            width: isSelected ? 1.5 : 1,
          ),
          color: isSelected
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.05)
              : Colors.transparent,
        ),
        child: Row(
          children: [
            // Payment method icon
            if (option['image'] != null)
              option['image']!.contains('.svg')
                  ? SvgPicture.asset(
                      option['image']!,
                      width: height * 0.03,
                      height: height * 0.03,
                      colorFilter: isSelected
                          ? ColorFilter.mode(
                              Theme.of(context).colorScheme.primary,
                              BlendMode.srcIn)
                          : null,
                    )
                  : Image.asset(
                      option['image']!,
                      width: height * 0.03,
                      height: height * 0.03,
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
            SizedBox(width: width * 0.025),
            Expanded(
              child: Text(
                option['method'].toString(),
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: height * 0.017,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  height: 1.4,
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            // Radio button with animation
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              width: height * 0.022,
              height: height * 0.022,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outline,
                  width: 2,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        curve: Curves.easeInOut,
                        width: height * 0.012,
                        height: height * 0.012,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  // ── Credit Card Expanded Section (from first design) ─────────────────────
  Widget _buildCreditCardExpandedSection(
      double width, double height, BuildContext context) {
    return Container(
      width: width * 0.92,
      padding: EdgeInsets.all(width * 0.03),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height * 0.015),
        border: Border.all(
            color: Theme.of(context).colorScheme.primary, width: 1.5),
      ),
      child: Column(
        children: [
          // Header row with Credit Card and chevron
          Row(
            children: [
              Image.asset(
                "assets/icon/Credit Card.png",
                width: height * 0.03,
                height: height * 0.03,
              ),
              SizedBox(width: width * 0.03),
              Expanded(
                child: Text(
                  "Credit Card",
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: height * 0.018,
                    fontWeight: FontWeight.w500,
                    height: 1.85,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: height * 0.03,
              ),
            ],
          ),
          SizedBox(height: height * 0.015),

          // Saved cards list (from controller)
          // Obx(() => ListView.separated(
          //       shrinkWrap: true,
          //       physics: const NeverScrollableScrollPhysics(),
          //       itemCount: controller.savedCards.length,
          //       separatorBuilder: (_, __) => SizedBox(height: height * 0.015),
          //       itemBuilder: (context, cardIndex) {
          //         return _buildSavedCardTile(cardIndex, width, height);
          //       },
          //     )),

          SizedBox(height: height * 0.015),

          // Add new card button
          _buildAddNewCardButton(width, height, context),
        ],
      ),
    );
  }

  // // ── Saved Card Tile ──────────────────────────────────────────────────────
  // Widget _buildSavedCardTile(int cardIndex, double width, double height) {
  //   final card = controller.savedCards[cardIndex];
  //   final isSelected = controller.selectedCardIndex.value == cardIndex;

  //   return GestureDetector(
  //     onTap: () => controller.selectedCardIndex.value = cardIndex,
  //     child: Container(
  //       width: width * 0.86,
  //       padding: EdgeInsets.all(width * 0.03),
  //       decoration: BoxDecoration(
  //         borderRadius: BorderRadius.circular(height * 0.015),
  //         border: Border.all(
  //           color: isSelected
  //               ? DefaultThemeColors.secondarymain
  //               : const Color(0xFFF0F0F0),
  //         ),
  //       ),
  //       child: Row(
  //         children: [
  //           Image.asset(
  //             card['icon'] ?? "assets/images/card.png",
  //             width: height * 0.035,
  //             height: height * 0.035,
  //           ),
  //           SizedBox(width: width * 0.03),
  //           Expanded(
  //             child: Text(
  //               card['number'] ?? "•••• 7658",
  //               style: TextStyle(
  //                 fontFamily: 'Plus Jakarta Sans',
  //                 fontSize: height * 0.018,
  //                 fontWeight: FontWeight.w500,
  //                 height: 1.85,
  //                 color: const Color(0xFF666666),
  //               ),
  //             ),
  //           ),
  //           Container(
  //             width: height * 0.025,
  //             height: height * 0.025,
  //             decoration: BoxDecoration(
  //               shape: BoxShape.circle,
  //               color: isSelected
  //                   ? DefaultThemeColors.secondarymain
  //                   : Colors.transparent,
  //               border: Border.all(
  //                 color: isSelected
  //                     ? DefaultThemeColors.secondarymain
  //                     : const Color(0xFFE0E0E0),
  //               ),
  //             ),
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  // ── Add New Card Button ──────────────────────────────────────────────────
  Widget _buildAddNewCardButton(
      double width, double height, BuildContext context) {
    return GestureDetector(
      onTap: () => controller.addNewCard(),
      child: Container(
        width: width * 0.86,
        height: height * 0.062,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height * 0.015),
          border: Border.all(color: Theme.of(context).colorScheme.primary),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add,
              size: height * 0.025,
              color: Theme.of(context).colorScheme.primary,
            ),
            SizedBox(width: width * 0.02),
            Text(
              "Add new card",
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: height * 0.018,
                fontWeight: FontWeight.w500,
                height: 1.85,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Shimmer Loader for Payment Methods (from second design) ──────────────
  Widget _buildPaymentMethodShimmer(
      double width, double height, BuildContext context) {
    return Shimmer.fromColors(
      enabled: true,
      direction: ShimmerDirection.ltr,
      loop: 0,
      period: const Duration(seconds: 1),
      baseColor: Theme.of(context).colorScheme.surfaceVariant,
      highlightColor:
          Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.1),
      child: Column(
        children: [
          _buildShimmerTile(width, height, context),
          SizedBox(height: height * 0.015),
          _buildShimmerTile(width, height, context),
        ],
      ),
    );
  }

  Widget _buildShimmerTile(double width, double height, BuildContext context) {
    return Container(
      width: width * 0.92,
      height: height * 0.065,
      padding: EdgeInsets.all(width * 0.03),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height * 0.015),
        border: Border.all(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: height * 0.035,
            height: height * 0.035,
            color: Colors.white,
          ),
          SizedBox(width: width * 0.03),
          Expanded(
            child: Container(
              height: height * 0.018,
              color: Colors.white,
            ),
          ),
          Container(
            width: height * 0.025,
            height: height * 0.025,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  // ── Order Summary Section (integrated from second design) ────────────────
  Widget _buildOrderSummary(double width, double height, BuildContext context) {
    final textTheme = txtTheme();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Order Summary',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Obx(() => _buildSummaryRow(
              'Subtotal',
              '₹${cartController.subTotal.value.toStringAsFixed(2)}',
              textTheme,
              width,
              height,
            )),
        const SizedBox(height: 8),
        Obx(() => cartController.savings > 0
            ? _buildSummaryRow(
                'You Save',
                '-₹${cartController.savings.toStringAsFixed(2)}',
                textTheme,
                width,
                height,
                valueColor: Theme.of(context)
                    .colorScheme
                    .primary, // Using primary for savings if it's "good"
              )
            : const SizedBox.shrink()),
        const SizedBox(height: 8),
        _buildSummaryRow('Delivery', '₹0.00', textTheme, width, height),
        const SizedBox(height: 12),
        Divider(color: Colors.grey.withValues(alpha: 0.3)),
        const SizedBox(height: 12),
        Obx(() => Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total',
                  style: textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  '₹${cartController.total.value.toStringAsFixed(2)}',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            )),
      ],
    );
  }

  Widget _buildSummaryRow(
    String label,
    String value,
    TextTheme textTheme,
    double width,
    double height, {
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: textTheme.bodyMedium),
        Text(
          value,
          style: textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  // ── Bottom Navigation Bar (from first design, integrated with order summary) ──
  // ── Bottom Navigation Bar (from first design, integrated with order summary) ──
  Widget _buildBottomBar(double width, double height, BuildContext context) {
    return Container(
      width: width,
      // Remove fixed height constraint - let content determine height
      padding: EdgeInsets.all(width * 0.05),
      child: Column(
        mainAxisSize: MainAxisSize.min, // Important: let Column size to minimum
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order Summary inside bottom bar
          _buildOrderSummary(width, height, context),

          SizedBox(height: height * 0.015),

          // Pay Now / Sign In Button
          Obx(() {
            final bool hasPendingOrder = controller.hasPendingOrder;
            final bool isCartEmpty =
                cartController.cartItems.isEmpty && !hasPendingOrder;
            final bool isLoggedIn = AuthDetails.loggedIn.value;
            final bool isRefreshing = controller.isRefreshingAccountState.value;
            final bool needsGuestRegistration =
                controller.isGuestCheckoutFlow &&
                    controller.isGuestCheckoutAllowed &&
                    !isLoggedIn;
            final bool isAuthSettingsLoading =
                needsGuestRegistration && !controller.guestAuthReady.value;
            final bool isAuthUnavailable = needsGuestRegistration &&
                controller.guestAuthReady.value &&
                !controller.guestAuthAvailable.value;
            final bool isCountryLoading = controller.isGuestCheckoutActive &&
                isLoggedIn &&
                controller.isGuestCountryLoading.value;
            final bool isProcessing = !controller.isCheckoutReady.value ||
                controller.isCheckoutProcessing.value ||
                controller.isCreatingOrder.value ||
                controller.isPreparingCheckout.value ||
                controller.isGuestRegistrationInProgress.value ||
                controller.isSavingGuestAddress.value ||
                isAuthSettingsLoading ||
                isCountryLoading ||
                isRefreshing;
            final String buttonText = isProcessing
                ? (isRefreshing
                    ? "Refreshing Account"
                    : isCountryLoading
                        ? "Loading delivery locations"
                        : isAuthSettingsLoading
                            ? "Loading sign-up options"
                            : controller.isCheckoutReady.value
                                ? "Processing Order"
                                : "Loading Checkout")
                : isAuthUnavailable
                    ? "Registration Unavailable"
                    : hasPendingOrder
                        ? (controller.canRetryPendingPayment
                            ? "Retry Payment"
                            : "View Order Details")
                        : isCartEmpty
                            ? "Cart is Empty"
                            : needsGuestRegistration
                                ? switch (controller.guestAuthType.value) {
                                    'password' => "Create Account & Continue",
                                    'mobile_otp' => "Continue with Phone",
                                    _ => "Continue with Email",
                                  }
                                : (isLoggedIn
                                    ? (controller.isGuestCheckoutActive
                                        ? "Place Order"
                                        : "Pay Now")
                                    : "Sign In to Place Order");
            return SizedBox(
              width: width * 0.90,
              height: height * 0.075,
              child: PrimaryActionButton(
                text: buttonText,
                isLoading: isProcessing,
                onPressed: isProcessing || isAuthUnavailable
                    ? null
                    : isCartEmpty
                        ? () {
                            HelperFunctions().showSnackBarError(
                                "Your cart is empty. Please add items to proceed.");
                            Get.offAllNamed(Routes.BOTTOMBAR);
                          }
                        : () {
                            if (hasPendingOrder) {
                              controller.processOrder();
                            } else if (needsGuestRegistration && !isLoggedIn) {
                              controller.startGuestCheckoutRegistration();
                            } else if (!isLoggedIn) {
                              controller.openLoginForCheckout();
                            } else {
                              controller.processOrder();
                            }
                          },
              ),
            );
          }),
        ],
      ),
    );
  }
}
