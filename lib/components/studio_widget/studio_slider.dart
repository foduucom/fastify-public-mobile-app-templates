// ignore_for_file: sort_child_properties_last, prefer_const_constructors

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:foduu_ecommerce/components/app_image_placeholder.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/app/controllers/api_exception_handle_controller.dart';
import 'package:foduu_ecommerce/app/modules/bottomar/controllers/bottombar_controller.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/constants.dart';
import 'package:foduu_ecommerce/constants/dynamic_theme.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

class FoduuSlider extends StatefulWidget {
  final sliderData;
  FoduuSlider({super.key, required this.sliderData});

  @override
  _FoduuSliderState createState() => _FoduuSliderState();
}

class _FoduuSliderState extends State<FoduuSlider>
    with AutomaticKeepAliveClientMixin, BaseController {
  int _currentPage = 0;
  final PageController _pageController = PageController(
    initialPage: 0,
  );
  Timer? _timer;
  List<String> _imageUrls = [];

  // Calculate slider height based on full_screen flag and height value
  double _getSliderHeight() {
    final bool isFullScreen = widget.sliderData['full_screen'] ?? false;
    if (isFullScreen) {
      // For full screen, calculate height based on width with 16:9 aspect ratio
      return Get.width * 9 / 16;
    } else {
      // Use the height from content_json, default to 200 if not provided
      final dynamic height = widget.sliderData['height'];
      return double.tryParse('$height') ?? 200.0;
    }
  }

  final Set<String> _loggedImageErrors = {};

  /// Slides from `slider.content`; empty when the map or list is missing.
  List get _slides {
    final slider = widget.sliderData['slider'];
    final content = slider is Map ? slider['content'] : null;
    return content is List ? content : const [];
  }

  String _resolveSlideImage(dynamic item) {
    final helper = HelperFunctions();
    final noImage = HelperFunctions.getNoImage();
    final direct = helper.getImage(item);
    if (direct.isNotEmpty && direct != noImage) return direct;
    if (item is Map) {
      final fallback = item['image'] ?? item['featured_image'];
      if (fallback != null) {
        final resolved = helper.getImage(fallback);
        if (resolved.isNotEmpty && resolved != noImage) return resolved;
      }
    }
    return noImage;
  }

  void _logImageIssueOnce(int index, String key, String reason) {
    if (!kDebugMode) return;
    final token = '$index|$key|$reason';
    if (!_loggedImageErrors.add(token)) return;
    final slides = _slides;
    final heading = (index < slides.length && slides[index] is Map)
        ? slides[index]['heading']?.toString() ?? ''
        : '';
    debugPrint(
        'FoduuSlider: image fallback on slide #$index ("$heading") url="$key" ($reason)');
  }

  void _resolveImageUrls() {
    _imageUrls = [
      for (final item in _slides) _resolveSlideImage(item),
    ];
  }

  List<Widget> _buildPageIndicator() {
    List<Widget> list = [];
    for (int i = 0; i < _imageUrls.length; i++) {
      list.add(i == _currentPage ? _indicator(true) : _indicator(false));
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    _resolveImageUrls();

    _timer = Timer.periodic(const Duration(seconds: 8), (Timer timer) {
      if (_imageUrls.isNotEmpty && _currentPage < _imageUrls.length - 1) {
        _currentPage++;
      } else {
        _currentPage = 0;
      }
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeIn,
        );
      }
    });
  }

  @override
  void didUpdateWidget(covariant FoduuSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sliderData != oldWidget.sliderData) {
      _resolveImageUrls();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _openShopTab() {
    if (Get.isRegistered<BottombarController>()) {
      Get.find<BottombarController>().onTabChange(3);
      Get.until(
          (route) => route.settings.name == Routes.BOTTOMBAR || route.isFirst);
    } else {
      Get.offAllNamed(Routes.BOTTOMBAR, arguments: {'index': 3});
    }
  }

  Future<void> _openExternal(String link) async {
    final Uri? url = Uri.tryParse(link);
    if (url != null && await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      HelperFunctions().showSnackBarError("Could not launch the link.");
    }
  }

  /// Web page links such as `shop.html?collection=x` open the Shop tab.
  void _openButton(_HeroButton button) {
    if (button.href.startsWith('http')) {
      _openExternal(button.href);
    } else {
      _openShopTab();
    }
  }

  void _onSlideTap(dynamic sliderItem) {
    final String title = sliderItem['heading']?.toString() ?? '';
    final String link = sliderItem['link']?.toString() ?? '';
    final String? sliderType = sliderItem['sliderType'];
    final buttons = _parseButtons(link);

    if (buttons.isNotEmpty) {
      _openButton(buttons.first);
    } else if (sliderType == 'categories') {
      Get.toNamed(Routes.SHOPPRODUCTLISTVIEW, arguments: {
        'source': 'category',
        'productId': sliderItem['link'],
        'name': title
      });
    } else if (sliderType == 'blog') {
      Get.toNamed(Routes.BLOG_DETAILS, arguments: {
        'id': sliderItem['link'],
      });
    } else if (link.isEmpty) {
      HelperFunctions().showSnackBarError("No link associated with this slide.");
    } else if (link.startsWith('http')) {
      _openExternal(link);
    } else {
      // If it's not a URL, it might be an internal page or invalid
      HelperFunctions()
          .showSnackBarError("Invalid link or unsupported slider type.");
    }
  }

  Widget _buildImage(int index, double height) {
    final url = index < _imageUrls.length ? _imageUrls[index] : '';
    final placeholder = AppImagePlaceholder(
      radius: 12,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
    );
    if (url.isEmpty || url == HelperFunctions.getNoImage()) {
      _logImageIssueOnce(index, url, 'missing or unresolved image URL');
      return placeholder;
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      errorWidget: (context, failedUrl, error) {
        _logImageIssueOnce(index, failedUrl, error.toString());
        return placeholder;
      },
      progressIndicatorBuilder: (context, url, progress) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(child: HelperFunctions().loadingIndicator()),
      ),
    );
  }

  Widget _buildCaption(dynamic sliderItem, bool compact) {
    final textTheme = Theme.of(context).textTheme;
    final String eyebrow = _plainText(sliderItem['heading']?.toString() ?? '');
    final String heading = sliderItem['sub_heading']?.toString() ?? '';
    final String description =
        _plainText(sliderItem['description']?.toString() ?? '');
    final buttons = _parseButtons(sliderItem['link']?.toString() ?? '');
    final double titleSize = compact ? 26 : 36;

    // Without a sub_heading the heading is the title, not an eyebrow.
    final bool hasTitle = _plainText(heading).isNotEmpty;
    final List<InlineSpan> titleSpans = _titleSpans(
        hasTitle ? heading : (sliderItem['heading']?.toString() ?? ''),
        titleSize);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasTitle && eyebrow.isNotEmpty) ...[
          Text(
            eyebrow.toUpperCase(),
            style: textTheme.labelSmall?.copyWith(
              color: AppAccents.gold,
              fontWeight: FontWeight.w600,
              letterSpacing: 2.4,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
        ],
        if (titleSpans.isNotEmpty)
          Text.rich(
            TextSpan(children: titleSpans),
            style: textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontSize: titleSize,
              fontWeight: FontWeight.w600,
              height: 1.15,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            description,
            style: textTheme.bodyMedium?.copyWith(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 13,
              height: 1.35,
            ),
            maxLines: compact ? 1 : 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (buttons.isNotEmpty) ...[
          SizedBox(height: compact ? 10 : 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [for (final button in buttons) _buildButton(button)],
          ),
        ],
      ],
    );
  }

  List<InlineSpan> _titleSpans(String html, double fontSize) {
    final spans = <InlineSpan>[];
    void add(String raw, {TextStyle? style}) {
      final text = _decode(raw);
      if (text.trim().isNotEmpty) {
        spans.add(TextSpan(text: text, style: style));
      } else if (text.isNotEmpty && spans.isNotEmpty) {
        spans.add(const TextSpan(text: ' '));
      }
    }

    var start = 0;
    for (final match in _scriptSpan.allMatches(html)) {
      add(html.substring(start, match.start));
      add(match.group(1)!,
          style: AppAccents.script(
              fontSize: fontSize * 1.15, color: AppAccents.gold));
      start = match.end;
    }
    add(html.substring(start));
    return spans;
  }

  Widget _buildButton(_HeroButton button) {
    final Color plum = Color.lerp(
        Theme.of(context).colorScheme.primary, Colors.black, 0.5)!;
    return Material(
      color: button.solid ? AppAccents.gold : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
          color: button.solid
              ? AppAccents.gold
              : Colors.white.withValues(alpha: 0.7),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openButton(button),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                button.label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: button.solid ? plum : Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              if (button.solid) ...[
                const SizedBox(width: 6),
                Icon(Icons.arrow_forward, size: 14, color: plum),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(
        context); // Call to the super method for AutomaticKeepAliveClientMixin
    if (widget.sliderData['slider'] is! Map) return const SizedBox.shrink();

    final double sliderHeight = _getSliderHeight();
    final slides = _slides;
    final bool compact = sliderHeight < 300;
    final Color scrim = Color.lerp(
        Theme.of(context).colorScheme.primary, Colors.black, 0.75)!;

    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        SizedBox(
          height: sliderHeight,
          child: slides.isEmpty
              ? Shimmer.fromColors(
                  child: Padding(
                    padding: pageSurroundingPadding,
                    child: Container(
                      width: Get.width,
                      height: sliderHeight,
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                )
              : ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                    },
                  ),
                  child: PageView.builder(
                      physics: const ClampingScrollPhysics(),
                      controller: _pageController,
                      onPageChanged: (int page) {
                        setState(() {
                          _currentPage = page;
                        });
                      },
                      itemCount: slides.length,
                      itemBuilder: (context, index) {
                        final sliderItem = slides[index];

                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _onSlideTap(sliderItem),
                          child: Padding(
                            padding: pageSurroundingPadding,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  _buildImage(index, sliderHeight),
                                  // Scrim for text visibility
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          scrim.withValues(alpha: 0.1),
                                          scrim.withValues(alpha: 0.65),
                                          scrim.withValues(alpha: 0.92),
                                        ],
                                        stops: const [0.1, 0.55, 1.0],
                                      ),
                                    ),
                                  ),
                                  // Caption scales down rather than overflow
                                  Positioned(
                                    left: 18,
                                    right: 18,
                                    top: 8,
                                    bottom: 24,
                                    child: LayoutBuilder(
                                      builder: (context, constraints) =>
                                          FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.bottomLeft,
                                        child: SizedBox(
                                          width: constraints.maxWidth,
                                          child: _buildCaption(
                                              sliderItem, compact),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                ),
        ),
        if (slides.length > 1)
          Positioned(
            bottom: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [..._buildPageIndicator()],
            ),
          )
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;
}

class _HeroButton {
  final String label;
  final String href;
  final bool solid;

  const _HeroButton(this.label, this.href, this.solid);
}

final RegExp _scriptSpan = RegExp(
  r'''<span[^>]*class=["'][^"']*kv-script[^"']*["'][^>]*>(.*?)</span>''',
  caseSensitive: false,
  dotAll: true,
);

final RegExp _anchor = RegExp(
  r'<a\b([^>]*)>(.*?)</a>',
  caseSensitive: false,
  dotAll: true,
);

final RegExp _href = RegExp(r'''href=["']([^"']*)["']''');

/// Strips tags (including inline SVG icons) and decodes common entities.
String _decode(String html) => html
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&')
    .replaceAll(RegExp(r'\s+'), ' ');

String _plainText(String html) => _decode(html).trim();

/// The `link` field may hold web markup with one or more button anchors.
List<_HeroButton> _parseButtons(String html) {
  final buttons = <_HeroButton>[];
  for (final match in _anchor.allMatches(html)) {
    final attributes = match.group(1)!;
    final label = _plainText(match.group(2)!);
    if (label.isEmpty) continue;
    buttons.add(_HeroButton(
      label,
      _decode(_href.firstMatch(attributes)?.group(1) ?? ''),
      attributes.contains('kv-hero-btn-solid'),
    ));
  }
  return buttons;
}

Widget _indicator(bool isActive) {
  return AnimatedContainer(
    duration: Duration(milliseconds: 300),
    height: 8,
    width: isActive ? 24 : 8,
    margin: const EdgeInsets.symmetric(horizontal: 4.0),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(50),
      color: isActive
          ? AppAccents.gold
          : Colors.white.withValues(alpha: 0.6),
    ),
  );
}
