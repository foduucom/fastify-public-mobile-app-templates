import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_styles.dart';

/// Primary CTA button matching the parent website's `.jw-login-card #btnLoginSubmit`.
///
/// Uses `Theme.of(context).colorScheme.primary` dynamically and shows an inline
/// spinner inside the button while loading so the layout never jumps.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.enabled = true,
    this.loadingLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool enabled;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final interactive = enabled && !isLoading && onPressed != null;

    return Semantics(
      button: true,
      enabled: interactive,
      label: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          boxShadow: interactive && !isDark
              ? [
                  BoxShadow(
                    color: colorScheme.primary.withOpacity(0.24),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        child: ElevatedButton(
          onPressed: interactive ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: colorScheme.primary,
            foregroundColor: colorScheme.onPrimary,
            disabledBackgroundColor: colorScheme.primary.withOpacity(
              isLoading ? 0.85 : 0.45,
            ),
            disabledForegroundColor: colorScheme.onPrimary.withOpacity(0.9),
            elevation: 0,
            shadowColor: Colors.transparent,
            minimumSize: const Size(double.infinity, 52),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: isLoading
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          colorScheme.onPrimary,
                        ),
                      ),
                    ),
                    if (loadingLabel != null && loadingLabel!.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Text(
                        loadingLabel!.toUpperCase(),
                        style: AuthTextStyles.button(context).copyWith(
                          color: colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ],
                )
              : Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AuthTextStyles.button(context),
                ),
        ),
      ),
    );
  }
}
