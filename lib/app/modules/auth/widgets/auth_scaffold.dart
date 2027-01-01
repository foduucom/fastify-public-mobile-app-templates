import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foduu_ecommerce/app/modules/auth/widgets/auth_text_styles.dart';
import 'package:foduu_ecommerce/components/brand_logo.dart';
import 'package:foduu_ecommerce/constants/constants.dart';

/// Responsive authentication layout matching the parent storefront's
/// `.jw-login-split` / `.jw-register-split` editorial aesthetic.
///
/// - **Phone (`< 840px`):** True layered `Stack` with the full-bleed hero
///   portrait behind and a `28px` top-rounded surface sheet floating cleanly on
///   top — zero sliver clipping, generous breathing room above form titles, and
///   smooth keyboard compaction.
/// - **Tablet / Web (`>= 840px`):** Side-by-side 48% / 52% split view with the
///   centered form card capped at `420px`.
///
/// Persistent `Hero` tags keep the top chrome and rounded sheet rock-steady
/// while smoothly cross-dissolving hero imagery between auth screens.
class AuthScaffold extends StatefulWidget {
  const AuthScaffold({
    super.key,
    required this.child,
    this.heroTitle,
    this.heroSubtitle = 'Welcome back to the world of fine jewelry.',
    this.heroAssetPath = 'assets/images/brand/auth_hero.jpg',
    this.heroAlignment = const Alignment(0, -0.35),
    this.showSkip = false,
    this.onSkip,
    this.showBackButton = false,
    this.onBack,
    this.heroFraction = 0.34,
    this.compactHero = false,
    this.slideOffsetX = 0.04,
  });

  final Widget child;
  final String? heroTitle;
  final String heroSubtitle;
  final String heroAssetPath;
  final Alignment heroAlignment;
  final bool showSkip;
  final VoidCallback? onSkip;
  final bool showBackButton;
  final VoidCallback? onBack;
  final double heroFraction;
  final bool compactHero;

  /// Horizontal micro-slide direction for the inner form content on entry.
  /// Positive glides in from the right (e.g. Login → Register);
  /// negative glides in from the left (e.g. Register → Login).
  final double slideOffsetX;

  static const double _sheetRadius = 28.0;

  @override
  State<AuthScaffold> createState() => _AuthScaffoldState();
}

class _AuthScaffoldState extends State<AuthScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: Offset(widget.slideOffsetX, 0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutCubic,
      ),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Color _scrimBase(ColorScheme colorScheme) {
    // Blend the store's dynamic primary with deep charcoal so white overlay
    // typography always maintains WCAG AA+ contrast for every tenant theme.
    return Color.lerp(const Color(0xFF140F1A), colorScheme.primary, 0.28)!;
  }

  String get _resolvedHeroTitle {
    final custom = widget.heroTitle?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    final configured = appName.trim();
    return configured.isNotEmpty ? configured : 'JewelCraft';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final disableAnimations = media.disableAnimations;
    final isWide = media.size.width >= 840;
    final colorScheme = Theme.of(context).colorScheme;

    final animatedForm = disableAnimations
        ? widget.child
        : FadeTransition(
            opacity: _fadeAnim,
            child: SlideTransition(
              position: _slideAnim,
              child: widget.child,
            ),
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: colorScheme.background,
        resizeToAvoidBottomInset: true,
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: isWide
              ? _buildWideLayout(context, animatedForm)
              : _buildMobileLayout(context, animatedForm),
        ),
      ),
    );
  }

  Widget _buildWideLayout(BuildContext context, Widget formChild) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Expanded(
          flex: 48,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _HeroVisualLayer(
                assetPath: widget.heroAssetPath,
                alignment: widget.heroAlignment,
                scrimColor: _scrimBase(colorScheme),
                title: _resolvedHeroTitle,
                subtitle: widget.heroSubtitle,
                bottomInset: 0,
                wide: true,
              ),
              _TopChromeBar(
                title: _resolvedHeroTitle,
                showBackButton: widget.showBackButton,
                onBack: widget.onBack,
                showSkip: false,
                wide: true,
              ),
            ],
          ),
        ),
        Expanded(
          flex: 52,
          child: Container(
            color: colorScheme.background,
            child: SafeArea(
              child: Stack(
                children: [
                  if (widget.showSkip && widget.onSkip != null)
                    Positioned(
                      top: 16,
                      right: 24,
                      child: TextButton(
                        onPressed: widget.onSkip,
                        child: Text(
                          'SKIP',
                          style: AuthTextStyles.link(context).copyWith(
                            fontSize: 13,
                            letterSpacing: 1.1,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 48,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: formChild,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context, Widget formChild) {
    final media = MediaQuery.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final keyboardOpen = media.viewInsets.bottom > 80;
    final screenHeight = media.size.height;

    // Consistent hero height across Login & Register so the sheet edge never
    // jumps vertically during transitions; only OTP / Forgot use compact mode.
    final baseHeroHeight = widget.compactHero
        ? (screenHeight * 0.25).clamp(210.0, 245.0)
        : (screenHeight * widget.heroFraction).clamp(270.0, 325.0);
    final heroHeight = keyboardOpen
        ? (media.padding.top + 86.0).clamp(124.0, 152.0)
        : baseHeroHeight;

    final sheetTopOffset = heroHeight - AuthScaffold._sheetRadius;
    const animDuration = Duration(milliseconds: 240);

    return LayoutBuilder(
      builder: (context, constraints) {
        final minSheetHeight = (constraints.maxHeight - sheetTopOffset)
            .clamp(0.0, double.infinity);

        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const ClampingScrollPhysics(),
          child: Stack(
            children: [
              // Layer 1 (behind): Full-bleed editorial hero photo + scrim + copy.
              AnimatedContainer(
                duration: animDuration,
                curve: Curves.easeOutCubic,
                height: heroHeight,
                width: double.infinity,
                child: _HeroVisualLayer(
                  assetPath: widget.heroAssetPath,
                  alignment: widget.heroAlignment,
                  scrimColor: _scrimBase(colorScheme),
                  title: _resolvedHeroTitle,
                  subtitle: widget.heroSubtitle,
                  compact: keyboardOpen || widget.compactHero,
                  bottomInset: AuthScaffold._sheetRadius,
                  wide: false,
                ),
              ),

              // Layer 2 (on top): True rounded overlapping sheet with generous top padding.
              AnimatedPadding(
                duration: animDuration,
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.only(top: sheetTopOffset),
                child: Hero(
                  tag: 'auth_sheet_surface',
                  createRectTween: (begin, end) =>
                      RectTween(begin: begin, end: end),
                  flightShuttleBuilder: (
                    flightContext,
                    animation,
                    flightDirection,
                    fromHeroContext,
                    toHeroContext,
                  ) {
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: colorScheme.background,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AuthScaffold._sheetRadius),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.10),
                            blurRadius: 24,
                            offset: const Offset(0, -6),
                          ),
                        ],
                      ),
                    );
                  },
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: double.infinity,
                      constraints: BoxConstraints(minHeight: minSheetHeight),
                      decoration: BoxDecoration(
                        color: colorScheme.background,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AuthScaffold._sheetRadius),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.10),
                            blurRadius: 24,
                            offset: const Offset(0, -6),
                          ),
                        ],
                      ),
                      child: SafeArea(
                        top: false,
                        minimum: const EdgeInsets.only(bottom: 16),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
                          child: formChild,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Layer 3 (topmost): Persistent floating logo + SKIP / Back bar.
              _TopChromeBar(
                title: _resolvedHeroTitle,
                showBackButton: widget.showBackButton,
                onBack: widget.onBack,
                showSkip: widget.showSkip,
                onSkip: widget.onSkip,
                wide: false,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroVisualLayer extends StatelessWidget {
  const _HeroVisualLayer({
    required this.assetPath,
    required this.alignment,
    required this.scrimColor,
    required this.title,
    required this.subtitle,
    this.compact = false,
    this.bottomInset = 0,
    this.wide = false,
  });

  final String assetPath;
  final Alignment alignment;
  final Color scrimColor;
  final String title;
  final String subtitle;
  final bool compact;
  final double bottomInset;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Hero(
      tag: 'auth_hero_visual',
      flightShuttleBuilder: (
        flightContext,
        animation,
        flightDirection,
        fromHeroContext,
        toHeroContext,
      ) {
        final fromLayer = fromHeroContext.widget is Hero
            ? (fromHeroContext.widget as Hero).child
            : const SizedBox.shrink();
        final toLayer = toHeroContext.widget is Hero
            ? (toHeroContext.widget as Hero).child
            : const SizedBox.shrink();

        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInOutCubic,
        );

        return Stack(
          fit: StackFit.expand,
          children: [
            fromLayer,
            FadeTransition(
              opacity: curved,
              child: toLayer,
            ),
          ],
        );
      },
      child: Material(
        color: Colors.transparent,
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Solid base tint while asset decodes.
              Container(color: scrimColor),

              // Editorial photography with tailored per-screen focal alignment.
              Image.asset(
                assetPath,
                fit: BoxFit.cover,
                alignment: alignment,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),

              // Airy top scrim keeping the white wordmark crisp without
              // darkening the subject's forehead or face.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topPadding + 78,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.38),
                        Colors.black.withOpacity(0.14),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),

              // Bottom-to-top primary-tinted scrim matching storefront CSS.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      scrimColor.withOpacity(0.90),
                      scrimColor.withOpacity(0.42),
                      scrimColor.withOpacity(0.05),
                    ],
                    stops: const [0.0, 0.46, 1.0],
                  ),
                ),
              ),

              // Bottom-left editorial copy anchored cleanly above sheet curve.
              if (!compact || wide)
                Positioned(
                  left: wide ? 44 : 24,
                  right: wide ? 44 : 24,
                  bottom: (wide ? 48 : 18) + bottomInset,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: wide
                            ? AuthTextStyles.heroTitleWide(context)
                            : AuthTextStyles.heroTitle(context),
                      ),
                      SizedBox(height: wide ? 10 : 5),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AuthTextStyles.heroSubtitle(context, wide: wide),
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

class _TopChromeBar extends StatelessWidget {
  const _TopChromeBar({
    required this.title,
    this.showBackButton = false,
    this.onBack,
    this.showSkip = false,
    this.onSkip,
    this.wide = false,
  });

  final String title;
  final bool showBackButton;
  final VoidCallback? onBack;
  final bool showSkip;
  final VoidCallback? onSkip;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + (wide ? 24 : 8),
      left: wide ? 32 : 18,
      right: wide ? 32 : 18,
      child: Hero(
        tag: 'auth_top_bar',
        flightShuttleBuilder: (
          flightContext,
          animation,
          flightDirection,
          fromHeroContext,
          toHeroContext,
        ) {
          final target = toHeroContext.widget;
          return target is Hero ? target.child : const SizedBox.shrink();
        },
        child: Material(
          type: MaterialType.transparency,
          child: SizedBox(
            height: 40,
            child: Row(
              children: [
                if (showBackButton) ...[
                  _FrostedCircleButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    tooltip: 'Back',
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                ],
                Semantics(
                  label: title,
                  image: true,
                  child: BrandLogo(
                    height: wide ? 38 : 30,
                    forceLight: true,
                  ),
                ),
                const Spacer(),
                if (showSkip && onSkip != null)
                  _FrostedPillButton(
                    label: 'SKIP',
                    onTap: onSkip!,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FrostedPillButton extends StatelessWidget {
  const _FrostedPillButton({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.black.withOpacity(0.32),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(100),
          side: BorderSide(
            color: Colors.white.withOpacity(0.34),
            width: 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(100),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            child: Text(
              label,
              style: AuthTextStyles.actionPill(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _FrostedCircleButton extends StatelessWidget {
  const _FrostedCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: Colors.black.withOpacity(0.32),
        shape: CircleBorder(
          side: BorderSide(
            color: Colors.white.withOpacity(0.34),
            width: 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              icon,
              size: 15,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
