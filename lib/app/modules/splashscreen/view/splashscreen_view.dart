import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/splashscreen/controller/splash_screen_controller.dart';
import 'package:foduu_ecommerce/app/modules/splashscreen/view/circular_loading_indicator.dart';
import 'package:get/get.dart';

class SplashscreenView extends GetView<SplashScreenController> {
  const SplashscreenView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: Center(child: Obx(() {
          final isLoading = controller.isLoading.value;
          final error = controller.startupError.value;
          return Padding(
            padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: Image.asset(
                    'assets/images/foduu_electro_launcher.png',
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 32),
                if (isLoading) ...[
                  CircularLoadingIndicator(
                    progress: controller.progressValue.value,
                    size: 56,
                    strokeWidth: 4,
                    centerText:
                        '${(controller.progressValue.value * 100).round()}%',
                  ),
                  const SizedBox(height: 18),
                  Text(
                    controller.statusMessage.value,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Getting things ready for you',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ] else if (error != null) ...[
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 36,
                    color: colors.error,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    controller.statusMessage.value,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: controller.fetchSettings,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                      TextButton(
                        onPressed: controller.continueWithSavedSettings,
                        child: const Text('Continue'),
                      ),
                    ],
                  ),
                ],
                Text(
                  '© 2026 OCTAGON · All rights reserved',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        })),
      ),
    );
  }
}
