// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_phone_helper.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/app/modules/auth/login/components/app_social_button.dart';
import 'package:foduu_ecommerce/app/modules/auth/login/components/app_password_field.dart';
import 'package:foduu_ecommerce/app/modules/auth/login/components/app_text.dart';
import 'package:foduu_ecommerce/app/modules/auth/login/components/app_text_field.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:foduu_ecommerce/components/buttons/primary_action_button.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import '../controllers/login_controller.dart';

class LoginView extends StatefulWidget {
  const LoginView({Key? key}) : super(key: key);

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  // Form keys belong to the mounted page, not the GetX controller. A controller
  // can outlive a route transition, while a GlobalKey must only be mounted once.
  final GlobalKey<FormState> _loginFormKey = GlobalKey<FormState>();
  LoginController get controller => Get.find<LoginController>();

  ColorScheme get colorScheme => Theme.of(Get.context!).colorScheme;
  TextTheme get textTheme => Theme.of(Get.context!).textTheme;

  @override
  Widget build(BuildContext context) {
    var width = Get.width;
    var height = Get.height;

    return Scaffold(
      appBar: AppBar(
        elevation: 0.0,
        leadingWidth: 77,
        actions: [
          Obx(() {
            if (!controller.authSettingsReady.value ||
                !controller.guestCheckoutEnabled.value) {
              return const SizedBox.shrink();
            }
            return InkWell(
              onTap: () {
                if (Get.previousRoute.isNotEmpty) {
                  Get.back();
                } else {
                  controller.box.write('isLogin', false);
                  Get.offAllNamed(Routes.BOTTOMBAR);
                }
              },
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(right: 10),
                  child: Text(
                    'SKIP',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 16,
                      fontFamily: 'Lato',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: width * 0.05),
          children: [
            SizedBox(height: height * 0.04),
            Obx(() {
              if (!controller.authSettingsReady.value) {
                return SizedBox(
                  height: height * 0.45,
                  child: const Center(child: CircularProgressIndicator()),
                );
              }

              if (!controller.customerAuthAvailable.value) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 28),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: _AuthUnavailablePanel(
                        onContactAdmin: () => Get.toNamed(Routes.CONTACT),
                      ),
                    ),
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: AppText(
                                "Hi, Welcome!",
                                fontSize: height * 0.04,
                                height: 1.1,
                                letterSpacing: 0,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Image.asset(
                              'assets/images/hello.png',
                              width: height * 0.045,
                              height: height * 0.045,
                              fit: BoxFit.contain,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        AppText(
                          "Sign in to continue shopping and manage your orders.",
                          fontSize: height * 0.018,
                          height: 1.4,
                          letterSpacing: 0,
                          maxLines: 3,
                          color: colorScheme.onSurfaceVariant,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: height * 0.05),
                  Form(
                    key: _loginFormKey,
                    child: Column(
                      children: [
                        // Email or Phone Field
                        Obx(() => controller.isMobileOtpMode.value
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppText(
                                    "Phone Number",
                                    fontSize: height * 0.016,
                                    height: 1.5,
                                    letterSpacing: 0,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurface,
                                  ),
                                  SizedBox(height: 4),
                                  IntlPhoneField(
                                    controller: controller.mobileController,
                                    decoration: InputDecoration(
                                      hintText: 'Phone Number',
                                      hintStyle: TextStyle(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                      border: OutlineInputBorder(
                                        borderSide: BorderSide(
                                            color: colorScheme.primary),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderSide: BorderSide(
                                            color: colorScheme.primary),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderSide: BorderSide(
                                            color: colorScheme.primary),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      contentPadding: EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 12),
                                      fillColor: colorScheme.surface,
                                      filled: true,
                                      prefixIcon: Icon(
                                        Icons.phone_android_outlined,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                    initialCountryCode: 'IN',
                                    languageCode: "en",
                                    onChanged: (phone) {
                                      controller.countryCode.value = phone
                                          .countryCode
                                          .replaceAll(RegExp(r'[^0-9]'), '');
                                      controller.countryIsoCode.value =
                                          phone.countryISOCode;
                                    },
                                    onCountryChanged: (country) {
                                      controller.countryCode.value = country
                                          .dialCode
                                          .replaceAll(RegExp(r'[^0-9]'), '');
                                      controller.countryIsoCode.value =
                                          country.code;
                                    },
                                    validator: (value) {
                                      if (value == null ||
                                          !AuthPhoneHelper
                                              .isValidCompleteNumber(
                                            value.completeNumber,
                                            countryIsoCode:
                                                value.countryISOCode,
                                          )) {
                                        return 'Please enter a valid phone number';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AppText(
                                    "Email",
                                    fontSize: height * 0.016,
                                    height: 1.5,
                                    letterSpacing: 0,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurface,
                                  ),
                                  SizedBox(height: 4),
                                  AppTextField(
                                    controller: controller.emailController,
                                    hintText: "Enter your email",
                                    keyboardType: TextInputType.emailAddress,
                                    prefixIcon: Icons.email_outlined,
                                    fontSize: height * 0.0165,
                                    textColor: colorScheme.onSurfaceVariant,
                                    hintColor: colorScheme.onSurfaceVariant,
                                    borderColor: colorScheme.primary,
                                    focusColor: colorScheme.primary,
                                    disabledColor: colorScheme.outline,
                                    fillColor: colorScheme.surface,
                                    validator: controller.validEmail,
                                  ),
                                ],
                              )),

                        Obx(() => controller.isPasswordMode.value
                            ? Column(
                                children: [
                                  SizedBox(height: height * 0.02),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      AppText(
                                        "Password",
                                        fontSize: height * 0.016,
                                        height: 1.5,
                                        letterSpacing: 0,
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurface,
                                      ),
                                      SizedBox(height: 4),
                                      AppPasswordField(
                                        controller:
                                            controller.passwordController,
                                        isVisible: controller.obsecuretext,
                                        onToggle:
                                            controller.togglePasswordVisibility,
                                        fontSize: height * 0.0165,
                                        hintText: "Enter your password",
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return "Please enter your password";
                                          }
                                          if (value.length < 6) {
                                            return "Password must be at least 6 characters";
                                          }
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                              )
                            : const SizedBox.shrink()),

                        SizedBox(height: height * 0.03),

                        // Send OTP Button
                        Obx(() {
                          if (controller.isLoading.value) {
                            return Center(
                              child: CircularProgressIndicator(
                                color: colorScheme.primary,
                              ),
                            );
                          } else {
                            return PrimaryActionButton(
                              text: controller.isPasswordMode.value
                                  ? 'Login'
                                  : 'Send OTP',
                              backgroundColor: colorScheme.primary,
                              textColor: colorScheme.onPrimary,
                              onPressed: () {
                                print(
                                    '${controller.isPasswordMode.value ? 'Login' : 'Send OTP'} button clicked');
                                HelperFunctions().closeKeyboard(context);
                                controller.onSubmit(_loginFormKey);
                              },
                            );
                          }
                        }),

                        SizedBox(height: height * 0.03),

                        // Divider with "Or sign in with"
                        Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: Theme.of(context).colorScheme.outline,
                                thickness: 1,
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                "Or sign in with :",
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: Theme.of(context).colorScheme.outline,
                                thickness: 1,
                              ),
                            ),
                          ],
                        ),

                        SizedBox(height: height * 0.03),

                        // Social Login Buttons
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppSocialButton(
                              imagePath: 'assets/images/google.png',
                              //onPressed: controller.handleGoogleSignIn,
                            ),
                            SizedBox(width: width * 0.05),
                            AppSocialButton(
                              imagePath: 'assets/images/apple.png',
                              //onPressed: controller.handleAppleSignIn,
                            ),
                            SizedBox(width: width * 0.05),
                            AppSocialButton(
                              imagePath: 'assets/images/facebook.png',
                              //onPressed: controller.handleFacebookSignIn,
                            ),
                          ],
                        ),

                        SizedBox(height: height * 0.04),

                        // Sign Up Link
                        Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Don\'t have an account?',
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: width * 0.04,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                              SizedBox(width: width * 0.01),
                              InkWell(
                                onTap: () {
                                  print('Sign up clicked');
                                  Get.offNamed(Routes.REGISTER,
                                      arguments: Get.arguments);
                                },
                                child: Text(
                                  'Sign up',
                                  style: TextStyle(
                                    fontFamily: 'Plus Jakarta Sans',
                                    fontSize: width * 0.04,
                                    fontWeight: FontWeight.bold,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: height * 0.05),
                      ],
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// Mirrors the storefront's disabled-login dialog while fitting a mobile page.
class _AuthUnavailablePanel extends StatelessWidget {
  const _AuthUnavailablePanel({required this.onContactAdmin});

  final VoidCallback onContactAdmin;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant.withOpacity(.45)),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withOpacity(.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.person_outline,
                    size: 21, color: colors.onSurface),
              ),
              const SizedBox(width: 10),
              Text(
                'Sign In',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.4,
                      color: colors.onSurface,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.person_off_outlined,
                size: 28, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Text(
            'Customer Logins Disabled',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Authentication is currently restricted for this store. Please contact the store admin for help.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.45,
                  color: colors.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onContactAdmin,
              icon: const Icon(Icons.support_agent_outlined, size: 20),
              label: const Text(
                'Contact Admin',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
