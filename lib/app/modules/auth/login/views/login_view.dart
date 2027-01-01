import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foduu_ecommerce/app/modules/auth/login/controllers/login_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_feedback_banner.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_primary_button.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_scaffold.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_field.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_styles.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';

class LoginView extends StatefulWidget {
  const LoginView({Key? key}) : super(key: key);

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  bool _showRegisteredAlert = false;

  LoginController get controller => Get.find<LoginController>();

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    if (args is Map && args['registered'] == true) {
      _showRegisteredAlert = true;
    }
  }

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
      heroSubtitle: 'Welcome back to the world of fine jewelry.',
      heroAlignment: const Alignment(0, -0.35),
      slideOffsetX: -0.04,
      showSkip: true,
      onSkip: _handleSkip,
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_showRegisteredAlert) ...[
                AuthFeedbackBanner(
                  title: 'Account Created Successfully!',
                  message: 'Please sign in with your details to access your account.',
                  tone: AuthBannerTone.success,
                  onDismiss: () => setState(() => _showRegisteredAlert = false),
                ),
                const SizedBox(height: 20),
              ],

              // Editorial heading + subtitle matching parent storefront
              Text(
                'Welcome Back'.tr,
                style: AuthTextStyles.pageTitle(context),
              ),
              const SizedBox(height: 6),
              Obx(() {
                final subtitle = controller.isMobileOtpMode
                    ? 'Enter your mobile number to receive a one-time code'
                    : controller.isOtpMode
                        ? 'Sign in with a verification code sent to your email'
                        : 'Sign in to continue to your account';
                return Text(
                  subtitle.tr,
                  style: AuthTextStyles.pageSubtitle(context),
                );
              }),
              const SizedBox(height: 28),

              // Unavailable auth-settings retry banner
              Obx(() {
                if (controller.authSettingsReady.value &&
                    controller.authModeUnavailable) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: AuthFeedbackBanner(
                      title: 'Connection Needed',
                      message:
                          'Store sign-in settings could not be loaded right now.',
                      tone: AuthBannerTone.error,
                      actionLabel: 'Retry',
                      onAction: controller.refreshAuthSettings,
                    ),
                  );
                }
                return const SizedBox.shrink();
              }),

              // Email OR Mobile OTP input
              Obx(() {
                if (controller.isMobileOtpMode) {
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
                          autofillHints: const [
                            AutofillHints.countryCode,
                          ],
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
                          textInputAction: TextInputAction.done,
                          autofillHints: const [
                            AutofillHints.telephoneNumber,
                          ],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(15),
                          ],
                          prefixIcon: const Icon(Icons.phone_outlined),
                          onFieldSubmitted: (_) => _handleSubmit(),
                          validator: (value) {
                            final digits =
                                (value ?? '').replaceAll(RegExp(r'\D'), '');
                            return digits.length >= 7 && digits.length <= 15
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
                  textInputAction: controller.isOtpMode
                      ? TextInputAction.done
                      : TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  prefixIcon: const Icon(Icons.mail_outline_rounded),
                  onFieldSubmitted: controller.isOtpMode
                      ? (_) => _handleSubmit()
                      : null,
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Please enter an email address'.tr;
                    }
                    if (!GetUtils.isEmail(trimmed)) {
                      return 'Please enter a valid email address'.tr;
                    }
                    return null;
                  },
                );
              }),

              // Password field & Forgot Password row (only in password mode)
              Obx(() {
                if (controller.isOtpMode) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 18),
                    AuthTextField(
                      label: 'Password',
                      hintText: 'Enter your password',
                      controller: controller.passwordController,
                      isPassword: true,
                      keyboardType: TextInputType.visiblePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      onFieldSubmitted: (_) => _handleSubmit(),
                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return 'Please enter a valid password'.tr;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {
                          HelperFunctions().closeKeyboard(context);
                          Get.toNamed(Routes.FORGETPASSWORD);
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          minimumSize: const Size(48, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'Forgot Password?'.tr,
                          style: AuthTextStyles.link(
                            context,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),

              const SizedBox(height: 26),

              // Full-width primary CTA with inline loading spinner
              Obx(() {
                final buttonLabel = controller.isOtpMode
                    ? 'Send OTP'.tr
                    : 'Sign In'.tr;
                return AuthPrimaryButton(
                  label: buttonLabel,
                  isLoading: controller.isLoading.value,
                  loadingLabel: controller.isOtpMode ? 'Sending...' : 'Signing in...',
                  onPressed: _handleSubmit,
                );
              }),

              const SizedBox(height: 22),

              // Subtle register prompt matching `.jw-login-footer`
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    Text(
                      "Don't have an account?".tr,
                      style: AuthTextStyles.body(context),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () {
                        HelperFunctions().closeKeyboard(context);
                        Get.offNamed(
                          Routes.REGISTER,
                          arguments: controller.authRedirectArguments,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Text(
                          'Create one'.tr,
                          style: AuthTextStyles.link(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Quiet trust indicator reflecting passwordless/secure auth
              Obx(() {
                final trustText = controller.isOtpMode
                    ? 'Passwordless one-time code verification'
                    : 'Encrypted & secure sign-in';
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 14,
                      color: colorScheme.onSurfaceVariant.withOpacity(0.7),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        trustText.tr,
                        style: AuthTextStyles.helper(context).copyWith(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant.withOpacity(0.75),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
