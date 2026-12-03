import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '/constants/constants.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

class HelperFunctions {
  static double parseAmount(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is Map) {
      for (final key in ['amount', 'value', 'price']) {
        final parsed = parseAmount(value[key]);
        if (parsed > 0) return parsed;
      }
      return 0.0;
    }
    final normalized = value.toString().replaceAll(',', '').trim();
    final direct = double.tryParse(normalized);
    if (direct != null) return direct;
    final match = RegExp(r'-?\d+(?:\.\d+)?').firstMatch(normalized);
    return match == null ? 0.0 : (double.tryParse(match.group(0)!) ?? 0.0);
  }

  static String getNoImage() {
    // return 'https://st4.depositphotos.com/14953852/24787/v/450/depositphotos_247872612-stock-illustration-no-image-available-icon-vector.jpg';
    return 'https://static.vecteezy.com/system/resources/thumbnails/004/141/669/small/no-photo-or-blank-image-icon-loading-images-or-missing-image-mark-image-not-available-or-image-coming-soon-sign-simple-nature-silhouette-in-frame-isolated-illustration-vector.jpg';
  }

  void closeKeyboard(BuildContext context) {
    FocusScopeNode currentFocus = FocusScope.of(context);
    if (!currentFocus.hasPrimaryFocus && currentFocus.focusedChild != null) {
      FocusManager.instance.primaryFocus!.unfocus();
    }
  }

  void showSnackBarError(String message) {
    Get.snackbar("Error!", message,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        isDismissible: true,
        dismissDirection: DismissDirection.horizontal,
        // animationDuration: Duration(microseconds: 2000),
        duration: const Duration(seconds: 3));
  }

  void showSnackBarSuccess(String message) {
    Get.snackbar("Success!", message,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        isDismissible: true,
        dismissDirection: DismissDirection.horizontal,
        duration: const Duration(seconds: 5));
  }

  Widget loadingIndicator({color, themePrimaryColor}) {
    return Center(
        child: CircularProgressIndicator(
      strokeWidth: 1.9,
      color: color,
    ));
  }

  void showOverlayLoader({barrierDismissible = false}) {
    Get.dialog(
      Center(
        child: Container(
          height: 130,
          width: 100,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.8),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 30,
                    width: 30,
                    child: HelperFunctions().loadingIndicator(),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    "Loading...",
                    style: TextStyle(fontSize: 14, color: Colors.black),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      barrierDismissible: barrierDismissible,
    );
  }

  void hideOverlayLoader() {
    if (Get.isDialogOpen == true) {
      try {
        final ctx = Get.overlayContext ?? Get.context;
        if (ctx != null && Navigator.of(ctx, rootNavigator: true).canPop()) {
          Navigator.of(ctx, rootNavigator: true).pop();
        } else {
          Get.back();
        }
      } catch (_) {
        Get.back();
      }
    }
  }

  //---------------START: For Image Picker from Gallery or Camera ---------------//
  Future<String> getImageFromGalleryOrCamera(imageSource) async {
    final ImagePicker pickedFile = ImagePicker();
    final XFile? image = await pickedFile.pickImage(source: imageSource);
    if (image != null) {
      File file = File(image.path);
      if (file.absolute.path.endsWith(".jpg") ||
          file.absolute.path.endsWith(".jpeg") ||
          file.absolute.path.endsWith(".png") ||
          file.absolute.path.endsWith(".webp")) {
        var compressImage = await compressFile(file);
        return compressImage!.path;
      } else {
        HelperFunctions().showSnackBarError("Invalid image format!");
        return "";
      }
    }
    return "";
  }

  Future<XFile?> compressFile(File file) async {
    final filePath = file.absolute.path;
    // Create output file path
    // eg:- "Volume/VM/abcd_out.jpeg"
    final lastIndex;
    var compressFormat;
    if (filePath.endsWith(".jpg") || filePath.endsWith(".jpeg")) {
      lastIndex = filePath.lastIndexOf(RegExp(r'.jp'));
      compressFormat = CompressFormat.jpeg;
    } else if (filePath.endsWith(".png")) {
      lastIndex = filePath.lastIndexOf(RegExp(r'.png'));
      compressFormat = CompressFormat.png;
    } else if (filePath.endsWith(".webp")) {
      lastIndex = filePath.lastIndexOf(RegExp(r'.webp'));
      compressFormat = CompressFormat.webp;
    } else {
      lastIndex = filePath.lastIndexOf(RegExp(r'.jpeg'));
      compressFormat = CompressFormat.jpeg;
    }

    final splitted = filePath.substring(0, (lastIndex));
    final outPath = "${splitted}_out${filePath.substring(lastIndex)}";
    var result = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      outPath,
      quality: 70,
      format: compressFormat,
    );
    // print(file.lengthSync());
    // print(result!.lengthSync());
    return result;
  }
  //---------------END: For Image Picker from Gallery or Camera ---------------//

  //---------------START: For Multiple Image Picker from Gallery or Camera ---------------//
  Future<List<String>> getMultiplesImagesFromGalleryOrCamera() async {
    final ImagePicker pickedFile = ImagePicker();
    final List<XFile>? images =
        await pickedFile.pickMultiImage(imageQuality: 60);
    final List<String> imagesPath = [];
    if (images != null) {
      for (var image in images) {
        File file = File(image.path);
        var compressImage = await compressFile(file);
        imagesPath.add(compressImage!.path);
      }
      return imagesPath;
    }
    return imagesPath;
  }
  //---------------END: For Image Picker from Gallery or Camera ---------------//

  final int timerMaxSeconds = 60;

  int currentSeconds = 0;
  String get timerText =>
      '${((timerMaxSeconds - currentSeconds) ~/ 60).toString().padLeft(2, '0')}: ${((timerMaxSeconds - currentSeconds) % 60).toString().padLeft(2, '0')}';

  Future<String> Otptimer() async {
    final interval = const Duration(seconds: 1);

    // startTimeout([int? milliseconds]) {
    var duration = interval;
    Timer.periodic(duration, (timer) {
      print(timer.tick);
      currentSeconds = timer.tick;
      if (timer.tick >= timerMaxSeconds) {
        timer.cancel();
      }
    });
    // }
    return "";
  }

  var _chars = 'AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz1234567890';
  Random _rnd = Random();

  String getRandomString(int length) => String.fromCharCodes(Iterable.generate(
      length, (_) => _chars.codeUnitAt(_rnd.nextInt(_chars.length))));

  String likeCountFormat(count) {
    if (count is String) {
      count = int.parse(count);
    }
    if (count == 0) {
      return "0";
    }
    if (count >= 1000 && count <= 1100) {
      return (count / 1000).toString() + "K";
    }
    if (count >= 1100) {
      return (count / 1000).toStringAsFixed(1) + "K";
    }

    return count.toString();
  }

  static defaultdialogbox(String title) {
    return Get.defaultDialog(
        barrierDismissible: false,
        titlePadding: const EdgeInsets.only(top: 0),
        title: '',
        titleStyle: const TextStyle(fontSize: 0),
        content: Column(
          children: [
            Icon(Icons.check_circle, size: 50),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ));
  }

  void showOverlayIconDialog(
      {barrierDismissible = false,
      icon = Icons.check_circle,
      text = "Success"}) {
    Get.dialog(
      Center(
        child: Container(
          height: 170,
          width: 250,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    child: Icon(icon, size: 50),
                  ),
                  SizedBox(height: 10),
                  Text(
                    text,
                    style: TextStyle(fontSize: 16, color: Colors.black),
                  ),
                  SizedBox(
                    height: 10,
                  ),
                  ElevatedButton(
                    onPressed: () {
                      Get.back();
                    },
                    child: Text("OK"),
                  )
                ],
              ),
            ),
          ),
        ),
      ),
      barrierDismissible: barrierDismissible,
    );
  }

  String toCarbonToHumanDateFormat(String dateTimeToFromat) {
    DateTime dateTime = DateTime.parse(dateTimeToFromat);
    String formattedDate = DateFormat('dd-MM-yyyy').format(dateTime);
    return formattedDate;
  }

  static double lowestPrice(List<dynamic> variantIds) {
    if (variantIds.isEmpty) return 0.0;
    double? minPrice;
    for (var variant in variantIds) {
      double currentPrice =
          parseAmount(variant['sale_price'] ?? variant['price']);
      if (minPrice == null || currentPrice < minPrice) {
        minPrice = currentPrice;
      }
    }
    return minPrice ?? 0.0;
  }

  static double highestPrice(List<dynamic> variantIds) {
    double maxPrice = 0;
    for (var variant in variantIds) {
      double currentPrice =
          parseAmount(variant['sale_price'] ?? variant['price']);
      if (currentPrice > maxPrice) {
        maxPrice = currentPrice;
      }
    }
    return maxPrice;
  }

  static Future<Map<String, dynamic>> getDeviceDetails() async {
    DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();

    if (kIsWeb) {
      var webBrowserInfo = await deviceInfo.webBrowserInfo;
      return {
        'type': 'web',
        'mobile_name': webBrowserInfo.browserName.toString(),
        'brand': webBrowserInfo.vendor ?? 'Unknown',
        'version': webBrowserInfo.appVersion ?? 'Unknown',
        'device_identifier': webBrowserInfo.userAgent ?? 'Unknown',
      };
    } else if (Platform.isAndroid) {
      var androidInfo = await deviceInfo.androidInfo;
      return {
        'type': Platform.operatingSystem,
        'mobile_name': androidInfo.model,
        'brand': androidInfo.manufacturer,
        'version': androidInfo.version.release,
        'device_identifier': androidInfo.id.toString(),
      };
    } else {
      var iosInfo = await deviceInfo.iosInfo;
      return {
        'type': Platform.operatingSystem,
        'mobile_name': iosInfo.utsname.machine,
        'brand': iosInfo.model,
        'version': iosInfo.systemVersion,
        'device_identifier': iosInfo.identifierForVendor,
      };
    }
  }

  String getImage(dynamic featuredImage, {bool? isLog, String? moduleName}) {
    // Case 0: featuredImage is a List
    if (featuredImage is List && featuredImage.isNotEmpty) {
      featuredImage = featuredImage.first;
    }

    // Case 1: featuredImage is a Map
    if (featuredImage is Map) {
      // First try to use download_url if present (e.g. for customer avatars)
      final downloadUrl =
          featuredImage['download_url'] ?? featuredImage['downloadUrl'];
      if (downloadUrl != null && downloadUrl.toString().isNotEmpty) {
        final fixedUrl = _fixImageUrl(downloadUrl.toString());
        if (isLog == true) {
          print('Resolved image from download_url $moduleName => $fixedUrl');
        }
        return fixedUrl;
      }

      final path = featuredImage['filePath'] ??
          featuredImage['filepath'] ??
          featuredImage['filename'];

      if (path != null && path.toString().isNotEmpty) {
        final imageUrl = '${url}images/$path';

        if (isLog == true) {
          print('swapnil path $moduleName => $imageUrl');
          print("Path image from module $moduleName => ${path}");
        }
        return imageUrl;
      }
    }

    if (featuredImage is String && featuredImage.isNotEmpty) {
      if (featuredImage.startsWith('http://') ||
          featuredImage.startsWith('https://')) {
        return _fixImageUrl(featuredImage);
      }

      // A bare MongoDB ObjectId (24 hex chars, no path separators) is not a
      // valid image path — guard against the cart/manage response inconsistency.
      final isRawId = RegExp(r'^[a-f0-9]{24}$').hasMatch(featuredImage);
      if (isRawId) return HelperFunctions.getNoImage();

      final imageUrl = '${url}images/$featuredImage';

      if (isLog == true) {
        print('swapnil path $moduleName => $imageUrl');
      }

      return imageUrl;
    }

    // Fallback
    return HelperFunctions.getNoImage();
  }

  String _fixImageUrl(String imageUrl) => fixImageUrl(imageUrl);

  /// Rewrites internal tenant hosts (e.g. *.foduu.store, *.vbought.com, or raw mongo ID subdomains)
  /// to the current public [websiteDomain] so that images resolve with 200 OK via Cloudflare.
  String fixImageUrl(String imageUrl) {
    if (imageUrl.isEmpty) return imageUrl;
    final uri = Uri.tryParse(imageUrl);
    if (uri == null || uri.host.isEmpty) return imageUrl;

    if (uri.host != websiteDomain) {
      final isTenantSubdomain = uri.host.endsWith('.vbought.com') ||
          uri.host.endsWith('.foduu.store') ||
          RegExp(r'^[a-f0-9]{24}\.').hasMatch(uri.host);
      if (isTenantSubdomain) {
        return imageUrl.replaceFirst(uri.host, websiteDomain);
      }
    }
    return imageUrl;
  }

  /// Resolves a product's display image from any of the shapes the API
  /// returns a product in: a nested `product_id` object (order line items),
  /// a plain product object (reviews), a `featured_image`/`gallery` pair,
  /// or a direct `image` field. Falls back through each in turn, then to
  /// [getNoImage].
  static String resolveProductImage(dynamic product) {
    try {
      if (product is Map) {
        final productObj = product['product_id'] is Map
            ? product['product_id'] as Map
            : product['product'] is Map
                ? product['product'] as Map
                : product;
        final variant =
            product['variant'] is Map ? product['variant'] as Map : null;
        final candidates = <dynamic>[
          if (variant != null) ...[
            variant['featured_image'],
            variant['front_image'],
            variant['image'],
          ],
          product['image'],
          product['featured_image'],
          product['front_image'],
          productObj['featured_image'],
          productObj['front_image'],
          productObj['image'],
          if (productObj['images'] is List) ...(productObj['images'] as List),
        ];

        for (final candidate in candidates) {
          if (candidate == null) continue;
          final resolved = HelperFunctions().getImage(candidate);
          if (resolved.isNotEmpty && resolved != getNoImage()) return resolved;
        }

        final frontImageId = productObj['front_image']?.toString() ?? '';
        final gallery = productObj['gallery'];
        if (gallery is List && frontImageId.isNotEmpty) {
          final match = gallery.firstWhere(
            (image) =>
                image is Map &&
                (image['_id'] ?? image['id'])?.toString() == frontImageId,
            orElse: () => null,
          );
          if (match is Map) {
            final resolved = HelperFunctions().getImage(match);
            if (resolved.isNotEmpty && resolved != getNoImage())
              return resolved;
          }
        }
      } else if (product is String) {
        return HelperFunctions().getImage(product);
      }
    } catch (e) {
      debugPrint('resolveProductImage error: $e');
    }
    return getNoImage();
  }

  /// Returns a readable address/location label and suppresses unresolved
  /// Mongo ObjectIds instead of showing database identifiers to customers.
  static String displayReferenceName(dynamic value) {
    final display = value is Map
        ? (value['name'] ?? value['label'] ?? '').toString().trim()
        : (value ?? '').toString().trim();
    return RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(display) ? '' : display;
  }
}
