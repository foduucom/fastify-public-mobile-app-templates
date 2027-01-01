import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;

/// Safely fetches and renders a remote SVG without letting HTTP errors,
/// 404 HTML pages, or malformed payloads throw unhandled exceptions inside
/// `vector_graphics_compiler`.
class SafeNetworkSvg extends StatefulWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final AlignmentGeometry alignment;
  final ColorFilter? colorFilter;
  final Widget? fallback;

  const SafeNetworkSvg({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.colorFilter,
    this.fallback,
  });

  static const int _maxCacheEntries = 64;
  static const int _maxFailedEntries = 128;
  static const Duration _timeout = Duration(seconds: 10);

  static final LinkedHashMap<String, Uint8List> _validCache =
      LinkedHashMap<String, Uint8List>();
  static final LinkedHashSet<String> _failedUrls = LinkedHashSet<String>();
  static final Map<String, Future<Uint8List?>> _inFlight = {};

  /// Clears in-memory SVG caches (intended for unit/widget tests).
  @visibleForTesting
  static void clearCache() {
    _validCache.clear();
    _failedUrls.clear();
    _inFlight.clear();
  }

  /// Validates that [bytes] appear to contain an SVG document rather than an
  /// HTML error page or empty response.
  @visibleForTesting
  static bool isLikelySvgBytes(Uint8List bytes) {
    if (bytes.isEmpty) return false;
    final sampleLength = bytes.length > 512 ? 512 : bytes.length;
    final head = utf8
        .decode(bytes.sublist(0, sampleLength), allowMalformed: true)
        .replaceFirst('\uFEFF', '')
        .trimLeft()
        .toLowerCase();
    if (head.isEmpty) return false;
    if (head.startsWith('<!doctype html') || head.startsWith('<html')) {
      return false;
    }
    return head.contains('<svg');
  }

  static void _logFailureOnce(String url, String reason) {
    if (_failedUrls.contains(url)) return;
    if (_failedUrls.length >= _maxFailedEntries) {
      _failedUrls.remove(_failedUrls.first);
    }
    _failedUrls.add(url);
    if (kDebugMode) {
      debugPrint('SafeNetworkSvg: fallback for $url ($reason)');
    }
  }

  static void _putCache(String url, Uint8List bytes) {
    _validCache.remove(url);
    if (_validCache.length >= _maxCacheEntries) {
      _validCache.remove(_validCache.keys.first);
    }
    _validCache[url] = bytes;
  }

  static Future<Uint8List?> _load(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return Future.value(null);
    final cached = _validCache[trimmed];
    if (cached != null) return Future.value(cached);
    if (_failedUrls.contains(trimmed)) return Future.value(null);

    final pending = _inFlight[trimmed];
    if (pending != null) return pending;

    final future = _fetchAndValidate(trimmed);
    _inFlight[trimmed] = future;
    future.whenComplete(() => _inFlight.remove(trimmed)).ignore();
    return future;
  }

  static Future<Uint8List?> _fetchAndValidate(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
      _logFailureOnce(url, 'invalid URI');
      return null;
    }
    try {
      final response = await http.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        _logFailureOnce(url, 'HTTP ${response.statusCode}');
        return null;
      }
      final bytes = response.bodyBytes;
      if (!isLikelySvgBytes(bytes)) {
        final contentType = response.headers['content-type'] ?? 'unknown';
        _logFailureOnce(url, 'invalid SVG body (content-type: $contentType)');
        return null;
      }
      _putCache(url, bytes);
      return bytes;
    } catch (e) {
      _logFailureOnce(url, e.toString());
      return null;
    }
  }

  @override
  State<SafeNetworkSvg> createState() => _SafeNetworkSvgState();
}

class _SafeNetworkSvgState extends State<SafeNetworkSvg> {
  Uint8List? _bytes;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _syncLoad();
  }

  @override
  void didUpdateWidget(covariant SafeNetworkSvg oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _syncLoad();
    }
  }

  void _syncLoad() {
    final url = widget.url.trim();
    final cached = SafeNetworkSvg._validCache[url];
    if (cached != null) {
      _bytes = cached;
      _failed = false;
      return;
    }
    if (url.isEmpty || SafeNetworkSvg._failedUrls.contains(url)) {
      _bytes = null;
      _failed = true;
      return;
    }

    _bytes = null;
    _failed = false;
    SafeNetworkSvg._load(url).then((bytes) {
      if (!mounted || widget.url.trim() != url) return;
      setState(() {
        _bytes = bytes;
        _failed = bytes == null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final fallback = widget.fallback ??
        SizedBox(width: widget.width, height: widget.height);
    if (_failed || _bytes == null) return fallback;

    return SvgPicture.memory(
      _bytes!,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      alignment: widget.alignment,
      colorFilter: widget.colorFilter,
      placeholderBuilder: (_) => fallback,
      errorBuilder: (context, error, stackTrace) {
        SafeNetworkSvg._validCache.remove(widget.url.trim());
        SafeNetworkSvg._logFailureOnce(widget.url.trim(), 'parse error: $error');
        return fallback;
      },
    );
  }
}
