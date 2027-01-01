import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/forgotepassword/controllers/forgotepassword_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_primary_button.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_scaffold.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_styles.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:get/get.dart';

class ForgotepasswordView extends GetView<ForgotepasswordController> {
  const ForgotepasswordView({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      heroSubtitle: 'We will help you regain access securely.',
      compactHero: true,
      showBackButton: true,
      onBack: () => isOtpLogin
          ? Get.offAllNamed(Routes.MOBILELOGIN)
          : Get.offAllNamed(Routes.LOGIN),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Forgot Password'.tr,
            style: AuthTextStyles.pageTitle(context),
          ),
          const SizedBox(height: 8),
          Text(
            'Request a one-time reset code to restore access to your account.'
                .tr,
            style: AuthTextStyles.pageSubtitle(context),
          ),
          const SizedBox(height: 28),
          AuthPrimaryButton(
            label: 'Send OTP'.tr,
            onPressed: () {
              // Preserved existing behavior until reset flow is wired in controller.
            },
          ),
          const SizedBox(height: 22),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Text(
                  'Back to'.tr,
                  style: AuthTextStyles.body(context),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(4),
                  onTap: () {
                    isOtpLogin
                        ? Get.offAllNamed(Routes.MOBILELOGIN)
                        : Get.offAllNamed(Routes.LOGIN);
                  },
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
    );
  }
}
