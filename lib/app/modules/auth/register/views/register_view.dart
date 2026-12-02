import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_phone_helper.dart';
import 'package:foduu_ecommerce/app/modules/auth/login/components/app_text.dart';
import 'package:foduu_ecommerce/app/modules/auth/login/components/app_text_field.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/components/buttons/primary_action_button.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:get/get.dart';

import '../controllers/register_controller.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({Key? key}) : super(key: key);

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  // Keep the key scoped to this mounted route so overlapping navigation frames
  // cannot mount the same controller-owned GlobalKey twice.
  final GlobalKey<FormState> _registerFormKey = GlobalKey<FormState>();
  RegisterController get controller => Get.find<RegisterController>();

  ColorScheme get colorScheme => Theme.of(Get.context!).colorScheme;

  @override
  Widget build(BuildContext context) {
    final height = Get.height;
    final width = Get.width;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: width * 0.05),
          children: [
            SizedBox(height: height * 0.04),

            // Header
            Container(
              margin: const EdgeInsets.only(left: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(
                    "Create Account",
                    fontSize: height * 0.036,
                    height: 1.15,
                    letterSpacing: 0,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  const SizedBox(height: 8),
                  AppText(
                    "Sign up to get started",
                    fontSize: height * 0.018,
                    height: 1.4,
                    letterSpacing: 0,
                    maxLines: 2,
                    color: colorScheme.onSurfaceVariant,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),

            SizedBox(height: height * 0.04),

            // Never expose a cached auth form while current store settings are
            // being resolved, or when the backend says customer auth is off.
            Obx(() => !controller.authSettingsReady.value
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : !controller.customerAuthAvailable.value
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Customer registration is currently unavailable for this store. Please contact the store admin.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colorScheme.onSurfaceVariant),
                        ),
                      )
                    : Form(
                        key: _registerFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Full Name Field
                            AppText(
                              "Full Name",
                              fontSize: height * 0.016,
                              height: 1.5,
                              letterSpacing: 0,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                            const SizedBox(height: 4),
                            AppTextField(
                              controller: controller.nameController,
                              hintText: "John Doe",
                              keyboardType: TextInputType.name,
                              prefixIcon: Icons.person_outline,
                              fontSize: height * 0.0165,
                              textColor: colorScheme.onSurface,
                              hintColor: colorScheme.onSurfaceVariant,
                              borderColor: colorScheme.primary,
                              focusColor: colorScheme.primary,
                              disabledColor: colorScheme.outline,
                              fillColor: colorScheme.surface,
                              validator: controller.validName,
                            ),

                            SizedBox(height: height * 0.02),

                            Obx(() => controller.isMobileOtpMode.value
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                        AppText('Phone Number',
                                            fontSize: height * 0.016,
                                            height: 1.5,
                                            letterSpacing: 0,
                                            fontWeight: FontWeight.w600,
                                            color: colorScheme.onSurface),
                                        const SizedBox(height: 4),
                                        IntlPhoneField(
                                          controller:
                                              controller.mobileController,
                                          initialCountryCode: 'IN',
                                          languageCode: 'en',
                                          decoration: InputDecoration(
                                              hintText: 'Phone Number',
                                              border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8))),
                                          onCountryChanged: (country) {
                                            controller.countryCode.value =
                                                country.dialCode.replaceAll(
                                                    RegExp(r'[^0-9]'), '');
                                            controller.countryIsoCode.value =
                                                country.code;
                                          },
                                          onChanged: (phone) {
                                            controller.countryCode.value =
                                                phone.countryCode.replaceAll(
                                                    RegExp(r'[^0-9]'), '');
                                            controller.countryIsoCode.value =
                                                phone.countryISOCode;
                                          },
                                          validator: (phone) => phone == null ||
                                                  !AuthPhoneHelper
                                                      .isValidCompleteNumber(
                                                    phone.completeNumber,
                                                    countryIsoCode:
                                                        phone.countryISOCode,
                                                  )
                                              ? 'Please enter a valid phone number'
                                              : null,
                                        ),
                                      ])
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                        // Email Address Field
                                        AppText(
                                          "Email Address",
                                          fontSize: height * 0.016,
                                          height: 1.5,
                                          letterSpacing: 0,
                                          fontWeight: FontWeight.w600,
                                          color: colorScheme.onSurface,
                                        ),
                                        const SizedBox(height: 4),
                                        AppTextField(
                                          controller:
                                              controller.emailController,
                                          hintText: "name@example.com",
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          prefixIcon: Icons.email_outlined,
                                          fontSize: height * 0.0165,
                                          textColor: colorScheme.onSurface,
                                          hintColor:
                                              colorScheme.onSurfaceVariant,
                                          borderColor: colorScheme.primary,
                                          focusColor: colorScheme.primary,
                                          disabledColor: colorScheme.outline,
                                          fillColor: colorScheme.surface,
                                          validator: controller.validEmail,
                                        ),
                                      ])),

                            SizedBox(height: height * 0.02),

                            Obx(() => controller.isPasswordMode.value
                                ? TextFormField(
                                    controller: controller.passwordController,
                                    obscureText:
                                        !controller.isPasswordVisible.value,
                                    decoration: InputDecoration(
                                        labelText: 'Password',
                                        hintText: 'Enter your password',
                                        suffixIcon: IconButton(
                                          tooltip:
                                              controller.isPasswordVisible.value
                                                  ? 'Hide password'
                                                  : 'Show password',
                                          icon: Icon(
                                              controller.isPasswordVisible.value
                                                  ? Icons.visibility_off
                                                  : Icons.visibility),
                                          onPressed: () => controller
                                              .isPasswordVisible
                                              .toggle(),
                                        )),
                                    validator: controller.validPassword,
                                  )
                                : const SizedBox.shrink()),
                            Obx(() => controller.isPasswordMode.value
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: TextFormField(
                                      controller:
                                          controller.confirmPasswordController,
                                      obscureText: !controller
                                          .isConfirmPasswordVisible.value,
                                      decoration: InputDecoration(
                                        labelText: 'Confirm Password',
                                        hintText: 'Repeat your password',
                                        suffixIcon: IconButton(
                                          tooltip: controller
                                                  .isConfirmPasswordVisible
                                                  .value
                                              ? 'Hide password'
                                              : 'Show password',
                                          icon: Icon(controller
                                                  .isConfirmPasswordVisible
                                                  .value
                                              ? Icons.visibility_off
                                              : Icons.visibility),
                                          onPressed: () => controller
                                              .isConfirmPasswordVisible
                                              .toggle(),
                                        ),
                                      ),
                                      validator:
                                          controller.validPasswordConfirmation,
                                    ),
                                  )
                                : const SizedBox.shrink()),

                            // Terms & Privacy Policy Checkbox
                            Obx(() => Row(
                                  children: [
                                    Checkbox(
                                      value: controller.isChecked.value,
                                      onChanged: (_) =>
                                          controller.toggleCheckbox(),
                                      activeColor: colorScheme.primary,
                                      checkColor: colorScheme.onPrimary,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    Expanded(
                                      child: Wrap(
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            "I agree to the ",
                                            style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontWeight: FontWeight.w500,
                                              fontSize: width * 0.035,
                                              color:
                                                  context.onSurfaceVariantColor,
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => Get.toNamed(
                                                Routes.TERMS_CONDITIONS),
                                            child: Text(
                                              'Terms',
                                              style: TextStyle(
                                                fontFamily: 'Plus Jakarta Sans',
                                                fontSize: width * 0.035,
                                                fontWeight: FontWeight.bold,
                                                color: colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            " & ",
                                            style: TextStyle(
                                              fontFamily: 'Plus Jakarta Sans',
                                              fontWeight: FontWeight.w500,
                                              fontSize: width * 0.035,
                                              color:
                                                  context.onSurfaceVariantColor,
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => Get.toNamed(
                                                Routes.PRIVACY_POLICY),
                                            child: Text(
                                              'Privacy Policy',
                                              style: TextStyle(
                                                fontFamily: 'Plus Jakarta Sans',
                                                fontSize: width * 0.035,
                                                fontWeight: FontWeight.bold,
                                                color: colorScheme.primary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                )),

                            SizedBox(height: height * 0.03),

                            // Register & Send OTP Button
                            Obx(() => PrimaryActionButton(
                                  text: controller.isPasswordMode.value
                                      ? 'Create Account'
                                      : 'Register & Send OTP',
                                  backgroundColor: colorScheme.primary,
                                  textColor: colorScheme.onPrimary,
                                  isLoading: controller.isLoading.value,
                                  onPressed: controller.isLoading.value
                                      ? null
                                      : () =>
                                          controller.onSubmit(_registerFormKey),
                                )),

                            SizedBox(height: height * 0.035),

                            // Sign In Link
                            Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Already have an account?',
                                    style: TextStyle(
                                      fontFamily: 'Plus Jakarta Sans',
                                      fontSize: width * 0.038,
                                      color: context.onSurfaceVariantColor,
                                    ),
                                  ),
                                  SizedBox(width: width * 0.015),
                                  InkWell(
                                    onTap: () => Get.offNamed(Routes.LOGIN,
                                        arguments: Get.arguments),
                                    child: Text(
                                      'Sign in',
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: width * 0.038,
                                        fontWeight: FontWeight.bold,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )),
          ],
        ),
      ),
    );
  }
}
