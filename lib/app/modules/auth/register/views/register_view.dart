import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foduu_ecommerce/app/modules/auth/register/controllers/register_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_feedback_banner.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_primary_button.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_scaffold.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_field.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_styles.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({Key? key}) : super(key: key);

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _formKey = GlobalKey<FormState>();
  RegisterController get controller => Get.find<RegisterController>();

  void _handleSkip() {
    controller.box.write('isLogin', false);
    Get.offAllNamed(Routes.BOTTOMBAR);
  }

  void _handleSubmit() {
    HelperFunctions().closeKeyboard(context);
    controller.onSubmit(_formKey);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AuthScaffold(
      heroTitle: 'Bridal Heritage',
      heroSubtitle: 'Begin your journey with timeless craftsmanship.',
      heroAssetPath: 'assets/images/brand/auth_register_hero.jpg',
      heroAlignment: const Alignment(0, -0.82),
      showSkip: true,
      onSkip: _handleSkip,
      slideOffsetX: 0.04,
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create Account'.tr,
                style: AuthTextStyles.pageTitle(context),
              ),
              const SizedBox(height: 6),
              Text(
                'Join us for exclusive access to new collections'.tr,
                style: AuthTextStyles.pageSubtitle(context),
              ),
              const SizedBox(height: 26),

              // Unavailable auth-settings notice
              Obx(() {
                if (controller.authSettingsReady.value &&
                    !controller.authModeAvailable.value) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: AuthFeedbackBanner(
                      title: 'Connection Needed',
                      message:
                          'Store registration settings could not be loaded right now.',
                      tone: AuthBannerTone.error,
                      actionLabel: 'Retry',
                      onAction: controller.refreshAuthSettings,
                    ),
                  );
                }
                return const SizedBox.shrink();
              }),

              // Full name
              AuthTextField(
                label: 'Full Name',
                hintText: 'Priya Sharma',
                controller: controller.nameController,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                prefixIcon: const Icon(Icons.person_outline_rounded),
                validator: (value) {
                  if (value == null || value.trim().length < 2) {
                    return 'Enter valid name'.tr;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),

              // Email OR Mobile number
              Obx(() {
                if (controller.isMobileOtpMode.value) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 96,
                        child: AuthTextField(
                          label: 'Code',
                          hintText: '+91',
                          controller: controller.countryCodeController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.countryCode],
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(5),
                          ],
                          validator: (value) {
                            final digits =
                                (value ?? '').replaceAll(RegExp(r'\D'), '');
                            return digits.isNotEmpty && digits.length <= 4
                                ? null
                                : 'Invalid';
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AuthTextField(
                          label: 'Mobile Number',
                          hintText: '98765 43210',
                          controller: controller.mobileController,
                          keyboardType: TextInputType.phone,
                          textInputAction: controller.isPasswordMode.value
                              ? TextInputAction.next
                              : TextInputAction.done,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(15),
                          ],
                          prefixIcon: const Icon(Icons.phone_outlined),
                          onFieldSubmitted: controller.isPasswordMode.value
                              ? null
                              : (_) => _handleSubmit(),
                          validator: (value) {
                            final length = (value ?? '')
                                .replaceAll(RegExp(r'\D'), '')
                                .length;
                            return length >= 7 && length <= 15
                                ? null
                                : 'Please enter a valid mobile number'.tr;
                          },
                        ),
                      ),
                    ],
                  );
                }

                return AuthTextField(
                  label: 'Email',
                  hintText: 'priya@email.com',
                  controller: controller.emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: controller.isPasswordMode.value
                      ? TextInputAction.next
                      : TextInputAction.done,
                  autofillHints: const [AutofillHints.email],
                  prefixIcon: const Icon(Icons.mail_outline_rounded),
                  onFieldSubmitted: controller.isPasswordMode.value
                      ? null
                      : (_) => _handleSubmit(),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Email required'.tr;
                    }
                    if (!GetUtils.isEmail(trimmed)) {
                      return 'Enter valid email'.tr;
                    }
                    return null;
                  },
                );
              }),

              // Password (only in password mode)
              Obx(() {
                if (!controller.isPasswordMode.value) {
                  return const SizedBox.shrink();
                }
                return Column(
                  children: [
                    const SizedBox(height: 18),
                    AuthTextField(
                      label: 'Password',
                      hintText: 'Minimum 6 characters',
                      controller: controller.passwordController,
                      isPassword: true,
                      keyboardType: TextInputType.visiblePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      onFieldSubmitted: (_) => _handleSubmit(),
                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return 'Password must be 6+ characters'.tr;
                        }
                        return null;
                      },
                    ),
                  ],
                );
              }),

              const SizedBox(height: 16),

              // Terms & Conditions checkbox aligned flush with inputs above
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 24,
                    height: 40,
                    child: OverflowBox(
                      maxWidth: 40,
                      maxHeight: 40,
                      child: Obx(
                        () => Checkbox(
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          side: BorderSide(
                            color: colorScheme.outline,
                            width: 1.3,
                          ),
                          activeColor: colorScheme.primary,
                          checkColor: colorScheme.onPrimary,
                          value: controller.isChecked.value,
                          onChanged: controller.onChecked,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Get.toNamed(Routes.TERMSANDCONDITION),
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'I accept '.tr,
                            style: AuthTextStyles.helper(context).copyWith(
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            'Terms & Conditions'.tr,
                            style: AuthTextStyles.link(
                              context,
                              weight: FontWeight.w500,
                            ).copyWith(
                              fontSize: 13.5,
                              decoration: TextDecoration.underline,
                              decorationColor: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Submit CTA
              Obx(() {
                final label = controller.isOtpMode.value
                    ? 'Send OTP'.tr
                    : 'Create Account'.tr;
                return AuthPrimaryButton(
                  label: label,
                  isLoading: controller.isLoading.value,
                  loadingLabel: controller.isOtpMode.value
                      ? 'Sending...'
                      : 'Creating...',
                  onPressed: _handleSubmit,
                );
              }),

              const SizedBox(height: 22),

              // Sign in redirect
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    Text(
                      'Already have an account?'.tr,
                      style: AuthTextStyles.body(context),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () => Get.offNamed(
                        Routes.LOGIN,
                        arguments: controller.authRedirectArguments,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Text(
                          'Sign In'.tr,
                          style: AuthTextStyles.link(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
