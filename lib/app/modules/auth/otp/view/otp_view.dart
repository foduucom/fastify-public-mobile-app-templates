import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/otp/controller.dart/otp_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_primary_button.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_scaffold.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_styles.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/constants/otp_timer.dart';
import 'package:get/get.dart';
import 'package:sms_autofill/sms_autofill.dart';

class OTPView extends GetView<OtpController> {
  const OTPView({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AuthScaffold(
      heroSubtitle: 'One quick step to protect your account.',
      compactHero: true,
      showBackButton: true,
      onBack: () => Get.back(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Obx(() {
            final heading = controller.otpContext.value == OtpContext.register
                ? 'Verify Your Account'
                : controller.otpContext.value == OtpContext.forgotPassword
                    ? 'Verify Reset Code'
                    : 'Verify Code';
            return Text(
              heading.tr,
              style: AuthTextStyles.pageTitle(context),
            );
          }),
          const SizedBox(height: 8),
          Obx(() {
            final destination = controller.mobile.value.isNotEmpty
                ? '+${controller.countryCode.value} ${controller.mobile.value}'
                : controller.email.value;
            return RichText(
              text: TextSpan(
                text: 'Enter the verification code sent to '.tr,
                style: AuthTextStyles.pageSubtitle(context),
                children: [
                  TextSpan(
                    text: destination,
                    style: AuthTextStyles.pageSubtitle(context).copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 30),

          // Pin code autofill input
          Obx(() => PinFieldAutoFill(
                codeLength: controller.otpLength.value,
                keyboardType: TextInputType.number,
                decoration: BoxLooseDecoration(
                  radius: const Radius.circular(10),
                  gapSpace: 10,
                  strokeWidth: 1.2,
                  textStyle: AuthTextStyles.input(context).copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  bgColorBuilder: FixedColorBuilder(
                    isDark ? colorScheme.surfaceVariant : colorScheme.surface,
                  ),
                  strokeColorBuilder: PinListenColorBuilder(
                    colorScheme.primary,
                    colorScheme.outline,
                  ),
                ),
                autoFocus: true,
                cursor: Cursor(
                  width: 2,
                  height: 22,
                  color: colorScheme.primary,
                  radius: const Radius.circular(1),
                  enabled: true,
                ),
                onCodeSubmitted: (value) {
                  if (value.length == controller.otpLength.value) {
                    HelperFunctions().closeKeyboard(context);
                    controller.verifyOtp(otp: value);
                  }
                },
                onCodeChanged: (value) {
                  if (value != null) {
                    controller.otpCode.value = value;
                    if (value.length == controller.otpLength.value) {
                      HelperFunctions().closeKeyboard(context);
                      controller.verifyOtp(otp: value);
                    }
                  }
                },
              )),
          const SizedBox(height: 28),

          Obx(() => AuthPrimaryButton(
                label: 'Verify & Continue'.tr,
                isLoading: controller.isLoading.value,
                loadingLabel: 'Verifying...',
                onPressed: () {
                  HelperFunctions().closeKeyboard(context);
                  controller.verifyOtp(otp: controller.otpCode.value);
                },
              )),
          const SizedBox(height: 20),

          // Timer or resend prompt
          Center(
            child: Obx(() {
              if (!controller.isResendVisible.value) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Resend code in '.tr,
                      style: AuthTextStyles.body(context),
                    ),
                    OtpTimer(
                      onEnd: () => controller.isResendVisible(true),
                      timeDuration: 60,
                    ),
                  ],
                );
              }
              return Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    "Didn't receive a code?".tr,
                    style: AuthTextStyles.body(context),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: controller.resendOtp,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Text(
                        'Resend'.tr,
                        style: AuthTextStyles.link(context),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}
