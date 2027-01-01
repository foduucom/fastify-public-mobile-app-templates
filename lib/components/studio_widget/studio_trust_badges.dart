import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:foduu_ecommerce/components/safe_network_svg.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/constants/foduuCachedImageNetwork.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'studio_common_widgets.dart';

/// Renders one of three layouts, chosen from the card data:
/// headings only → ticker, any footer → testimonials, otherwise → grid.
class TrustBadgesComponent extends StatelessWidget {
  final Map<String, dynamic> contentJson;

  const TrustBadgesComponent({Key? key, required this.contentJson})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final rawCards =
        contentJson['cards'] ?? contentJson['items'] ?? contentJson['badges'];
    if (rawCards is! List || rawCards.isEmpty) return const SizedBox.shrink();

    final cards = rawCards.whereType<Map>().map(_BadgeCard.fromMap).toList();
    if (cards.isEmpty) return const SizedBox.shrink();

    final eyebrow = studioText(contentJson['eyebrow']);
    final title = studioText(contentJson['title'] ?? contentJson['heading']);
    var subtitle =
        studioText(contentJson['subtitle'] ?? contentJson['subheading']);

    final isTestimonial = cards.any((c) => c.footer.isNotEmpty);
    final isTicker = !isTestimonial && cards.every((c) => c.text.isEmpty);

    // A subtitle made of stars is the rating, not a line of copy.
    final sectionStars = _countStars(subtitle);
    if (isTestimonial && sectionStars > 0) subtitle = '';

    final Widget body;
    if (isTicker) {
      final headings =
          cards.map((c) => c.heading).where((h) => h.isNotEmpty).toList();
      if (headings.isEmpty) return const SizedBox.shrink();
      body = _TrustTicker(items: headings);
    } else if (isTestimonial) {
      body = _TestimonialCarousel(cards: cards, sectionStars: sectionStars);
    } else {
      body = _TrustGrid(cards: cards);
    }

    final hasHeader = eyebrow.isNotEmpty || title.isNotEmpty;

    return Padding(
      // The ticker runs edge to edge.
      padding:
          EdgeInsets.symmetric(vertical: pageSurroundingPadding.vertical / 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasHeader) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  if (eyebrow.isNotEmpty) ...[
                    StudioEyebrow(text: eyebrow),
                    const SizedBox(height: 8),
                  ],
                  StudioSectionHeader(title: title, subtitle: subtitle),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (isTicker)
            body
          else
            Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: pageSurroundingPadding.horizontal / 2),
              child: body,
            ),
        ],
      ),
    );
  }
}

int _countStars(String value) => '★'.allMatches(value).length.clamp(0, 5);

class _BadgeCard {
  final String heading;
  final String text;
  final String footer;
  final String subtitle;
  final dynamic image;

  const _BadgeCard({
    required this.heading,
    required this.text,
    required this.footer,
    required this.subtitle,
    required this.image,
  });

  factory _BadgeCard.fromMap(Map card) {
    final subtitle = studioText(card['subtitle']);
    var text = studioText(card['text'] ?? card['description']);
    if (text.isEmpty && _countStars(subtitle) == 0) text = subtitle;
    return _BadgeCard(
      heading: studioText(card['heading'] ?? card['title']),
      text: text,
      footer: studioText(card['footer']),
      subtitle: subtitle,
      image: card['image'] ?? card['icon'],
    );
  }
}

/// Endless horizontal strip of headings, like the site's marquee.
class _TrustTicker extends StatefulWidget {
  final List<String> items;

  const _TrustTicker({required this.items});

  @override
  State<_TrustTicker> createState() => _TrustTickerState();
}

class _TrustTickerState extends State<_TrustTicker>
    with SingleTickerProviderStateMixin {
  static const double _pixelsPerSecond = 35;
  static const Duration _maxTickDelta = Duration(milliseconds: 50);

  final ScrollController _controller = ScrollController();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _reduceMotion = false;
  bool _startScheduled = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion) {
      if (_ticker.isActive) _ticker.stop();
      _last = Duration.zero;
    } else if (!_ticker.isActive && !_startScheduled) {
      _startScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startScheduled = false;
        if (!mounted || _reduceMotion || _ticker.isActive) return;
        _last = Duration.zero;
        _ticker.start();
      });
    }
  }

  void _onTick(Duration elapsed) {
    final rawDelta = elapsed - _last;
    _last = elapsed;
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (!position.hasContentDimensions || position.maxScrollExtent <= 0) return;
    final delta = rawDelta.isNegative
        ? Duration.zero
        : (rawDelta > _maxTickDelta ? _maxTickDelta : rawDelta);
    if (delta == Duration.zero) return;
    _controller.jumpTo(position.pixels +
        _pixelsPerSecond *
            delta.inMicroseconds /
            Duration.microsecondsPerSecond);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // Gold only reads on a dark strip; in dark mode primary is light.
    final separatorColor = theme.brightness == Brightness.dark
        ? colorScheme.onPrimary
        : AppAccents.gold;
    final style = theme.textTheme.labelMedium?.copyWith(
      color: colorScheme.onPrimary,
      letterSpacing: 1.8,
      fontWeight: FontWeight.w500,
    );
    final height =
        MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 12) * 1.6 +
            20;

    return Semantics(
      label: widget.items.join(', '),
      child: ExcludeSemantics(
        child: Container(
          height: height,
          color: colorScheme.primary,
          child: ListView.builder(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            // With reduced motion the strip stays still and is swiped by hand.
            physics: _reduceMotion
                ? const ClampingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            itemCount: _reduceMotion ? widget.items.length : null,
            itemBuilder: (context, index) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    widget.items[index % widget.items.length].toUpperCase(),
                    maxLines: 1,
                    style: style,
                  ),
                ),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: separatorColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two-column grid whose rows size to their content.
class _TrustGrid extends StatelessWidget {
  final List<_BadgeCard> cards;

  const _TrustGrid({required this.cards});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(100) / 100;

    var columns = width >= 600 ? 4 : 2;
    // Very large text on a narrow phone: one column keeps words whole.
    if (width / textScale < 240) columns = 1;
    if (cards.length < columns) columns = cards.length;

    return Column(
      children: [
        for (var start = 0; start < cards.length; start += columns) ...[
          if (start > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = start; i < start + columns; i++) ...[
                  if (i > start) const SizedBox(width: 12),
                  Expanded(
                    child: i < cards.length
                        ? _buildCard(context, cards[i])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCard(BuildContext context, _BadgeCard card) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: _buildIcon(card, colorScheme.primary),
          ),
          if (card.heading.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              card.heading,
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontSize: 17,
                height: 1.2,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (card.text.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              card.text,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIcon(_BadgeCard card, Color color) {
    final fallback = Icon(_fallbackIcon(card.heading), color: color, size: 24);
    final image = card.image;
    if (image == null || image.toString().isEmpty) return fallback;

    final url = HelperFunctions().getImage(image);
    if (url.toLowerCase().contains('.svg')) {
      return SafeNetworkSvg(
        url: url,
        height: 24,
        width: 24,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        fallback: fallback,
      );
    }
    return FoduuCachedNetworkImage(
      image: url,
      height: 24,
      width: 24,
      fit: BoxFit.contain,
    );
  }

  IconData _fallbackIcon(String heading) {
    final lower = heading.toLowerCase();
    if (lower.contains('hallmark') ||
        lower.contains('bis') ||
        lower.contains('purity')) {
      return Icons.verified_outlined;
    }
    if (lower.contains('buyback') ||
        lower.contains('exchange') ||
        lower.contains('return')) {
      return Icons.published_with_changes_rounded;
    }
    if (lower.contains('diamond') ||
        lower.contains('certif') ||
        lower.contains('stone')) {
      return Icons.workspace_premium_outlined;
    }
    if (lower.contains('ship') ||
        lower.contains('delivery') ||
        lower.contains('insur')) {
      return Icons.local_shipping_outlined;
    }
    return Icons.verified_user_outlined;
  }
}

/// Swipeable quotes. All pages share the height of the longest one, so no
/// quote is ever clipped.
class _TestimonialCarousel extends StatefulWidget {
  final List<_BadgeCard> cards;
  final int sectionStars;

  const _TestimonialCarousel({
    required this.cards,
    required this.sectionStars,
  });

  @override
  State<_TestimonialCarousel> createState() => _TestimonialCarouselState();
}

class _TestimonialCarouselState extends State<_TestimonialCarousel> {
  final ScrollController _controller = ScrollController();
  int _page = 0;
  double _pageWidth = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  void _onScroll() {
    if (_pageWidth <= 0) return;
    final page = (_controller.offset / _pageWidth)
        .round()
        .clamp(0, widget.cards.length - 1);
    if (page != _page) setState(() => _page = page);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            _pageWidth = constraints.maxWidth;
            return ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: SingleChildScrollView(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                physics: const PageScrollPhysics(),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final card in widget.cards)
                        SizedBox(
                          width: _pageWidth,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: _buildQuote(context, card),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.cards.length > 1) ...[
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < widget.cards.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colorScheme.primary
                        .withValues(alpha: i == _page ? 1 : 0.3),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildQuote(BuildContext context, _BadgeCard card) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final ownStars = _countStars(card.subtitle);
    final stars = ownStars > 0 ? ownStars : widget.sectionStars;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colorScheme.primary.withValues(alpha: 0.05),
          colorScheme.surface,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (stars > 0) ...[
            Semantics(
              label: '$stars out of 5 stars',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < stars; i++)
                    const Icon(Icons.star_rounded,
                        size: 18, color: AppAccents.gold),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (card.heading.isNotEmpty)
            Text(
              '“${card.heading}”',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontSize: 20,
                height: 1.4,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w500,
              ),
            ),
          if (card.text.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              card.text,
              textAlign: TextAlign.center,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (card.footer.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              card.footer,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
