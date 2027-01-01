import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_styles.dart';

enum AuthBannerTone { info, success, error }

/// Contextual alert banner styled after the parent storefront's
/// `.jw-login-registered-alert` (soft tinted card, left accent bar, circular
/// icon badge, bold title, concise body, optional action/dismiss button).
class AuthFeedbackBanner extends StatelessWidget {
  const AuthFeedbackBanner({
    super.key,
    required this.title,
    required this.message,
    this.tone = AuthBannerTone.info,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  });

  final String title;
  final String message;
  final AuthBannerTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color accent;
    final IconData icon;
    switch (tone) {
      case AuthBannerTone.success:
        accent = colorScheme.primary;
        icon = Icons.check_rounded;
      case AuthBannerTone.error:
        accent = colorScheme.error;
        icon = Icons.error_outline_rounded;
      case AuthBannerTone.info:
        accent = colorScheme.primary;
        icon = Icons.info_outline_rounded;
    }

    final bgColor = accent.withOpacity(isDark ? 0.14 : 0.06);
    final borderColor = accent.withOpacity(isDark ? 0.30 : 0.18);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(9),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        size: 18,
                        color: tone == AuthBannerTone.error
                            ? colorScheme.onError
                            : colorScheme.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: AuthTextStyles.label(context).copyWith(
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            message,
                            style: AuthTextStyles.helper(context).copyWith(
                              fontSize: 13,
                            ),
                          ),
                          if (actionLabel != null && onAction != null) ...[
                            const SizedBox(height: 8),
                            GestureDetector(
                              onTap: onAction,
                              child: Text(
                                actionLabel!,
                                style: AuthTextStyles.link(
                                  context,
                                  weight: FontWeight.w600,
                                ).copyWith(
                                  fontSize: 13,
                                  color: accent,
                                  decoration: TextDecoration.underline,
                                  decorationColor: accent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (onDismiss != null)
                      IconButton(
                        onPressed: onDismiss,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
