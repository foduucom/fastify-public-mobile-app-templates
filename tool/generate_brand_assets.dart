// Builds every brand image from tool/brand/source.webp.
//
//   dart run tool/generate_brand_assets.dart
//   dart run flutter_launcher_icons
//   dart run flutter_native_splash:create
import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart';

const _out = 'assets/images/brand';
const _res = 'android/app/src/main/res';

/// Columns left of this belong to the "JC" emblem (the divider starts at 508).
const _emblemRight = 480;

void main() {
  final source =
      decodeWebP(File('tool/brand/source.webp').readAsBytesSync())!;
  Directory(_out).createSync(recursive: true);

  final full = _trim(source);
  final fullDark = _lightenText(full);
  final emblem = _trim(
    copyCrop(source, x: 0, y: 0, width: _emblemRight, height: source.height),
  );

  _save('$_out/logo_full.png', _resize(full, width: 1000));
  _save('$_out/logo_full_dark.png', _resize(fullDark, width: 1000));
  _save('$_out/emblem.png', _centered(emblem, canvas: 512, height: 480));

  // Opaque: iOS rejects launcher icons with an alpha channel.
  _save(
    '$_out/icon_1024.png',
    _centered(emblem, canvas: 1024, height: 720, white: true),
  );
  // Adaptive icons are masked; content must stay inside the central 66%.
  _save(
    '$_out/icon_foreground.png',
    _centered(emblem, canvas: 1024, height: 520),
  );
  // Android 12 shows the splash icon inside a 768px circle on a 1152px canvas.
  _save(
    '$_out/splash_android12.png',
    _centered(emblem, canvas: 1152, height: 560),
  );
  _save('$_out/splash.png', _resize(full, width: 1000));
  _save('$_out/splash_dark.png', _resize(fullDark, width: 1000));

  // Status bar icons are drawn from the alpha channel only.
  final silhouette = Image.from(emblem);
  for (final p in silhouette) {
    p
      ..r = 255
      ..g = 255
      ..b = 255;
  }
  const densities = {
    'mdpi': 24,
    'hdpi': 36,
    'xhdpi': 48,
    'xxhdpi': 72,
    'xxxhdpi': 96,
  };
  densities.forEach((density, size) {
    _save(
      '$_res/drawable-$density/ic_stat_notification.png',
      _centered(silhouette, canvas: size, height: (size * 0.92).round()),
    );
  });
}

/// Crops away the transparent margin around the artwork.
Image _trim(Image image) {
  var left = image.width, top = image.height, right = 0, bottom = 0;
  for (final p in image) {
    if (p.a < 32) continue;
    left = math.min(left, p.x);
    top = math.min(top, p.y);
    right = math.max(right, p.x);
    bottom = math.max(bottom, p.y);
  }
  return copyCrop(
    image,
    x: left,
    y: top,
    width: right - left + 1,
    height: bottom - top + 1,
  );
}

/// The purple wordmark disappears on dark surfaces, so recolour it. Gold pixels
/// are left alone (their blue channel is always below green).
Image _lightenText(Image image) {
  final result = Image.from(image);
  for (final p in result) {
    if (p.a > 0 && p.b > p.g) {
      p
        ..r = 245
        ..g = 238
        ..b = 250;
    }
  }
  return result;
}

Image _resize(Image image, {int? width, int? height}) => copyResize(
      image,
      width: width,
      height: height,
      interpolation: Interpolation.cubic,
    );

Image _centered(
  Image art, {
  required int canvas,
  required int height,
  bool white = false,
}) {
  final scaled = _resize(art, height: height);
  final base = Image(width: canvas, height: canvas, numChannels: 4);
  if (white) fill(base, color: ColorRgba8(255, 255, 255, 255));
  final result = compositeImage(
    base,
    scaled,
    dstX: (canvas - scaled.width) ~/ 2,
    dstY: (canvas - scaled.height) ~/ 2,
  );
  return white ? result.convert(numChannels: 3) : result;
}

void _save(String path, Image image) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(encodePng(image));
  stdout.writeln('$path ${image.width}x${image.height}');
}
