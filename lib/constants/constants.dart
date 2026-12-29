import 'package:flutter/material.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';

/// Compatibility getters keep existing callers on the active tenant config.
/// Tenant values are resolved once in `main()` before API and socket services
/// are registered; URLs are derived on access so domain changes cannot leave
/// stale API or image hosts behind.
String get appMode => AppConfig.instance.appMode;

String get websiteDomain => AppConfig.instance.websiteDomain;
set websiteDomain(String value) => AppConfig.instance.websiteDomain = value;

String get url => AppConfig.instance.url;
String get socketUrl => AppConfig.instance.socketUrl;
set socketUrl(String value) => AppConfig.instance.socketUrl = value;

String get ACCESS_KEY => AppConfig.instance.accessKey;
set ACCESS_KEY(String value) => AppConfig.instance.accessKey = value;

String get assetURL => AppConfig.instance.assetUrl;
String get apiURL => AppConfig.instance.apiUrl;

String get appName => AppConfig.instance.appName;
String get supportEmail => AppConfig.instance.supportEmail;
set supportEmail(String value) => AppConfig.instance.supportEmail = value;
String get supportContact => AppConfig.instance.supportContact;
set supportContact(String value) => AppConfig.instance.supportContact = value;

bool get isOtpLogin => AppConfig.instance.isOtpLogin;
set isOtpLogin(bool value) => AppConfig.instance.isOtpLogin = value;

const Latofont = TextStyle(fontFamily: 'lato');

const pageSurroundingPadding =
    EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0);
const pageGridPadding = EdgeInsets.symmetric(horizontal: 12.0);

BorderRadiusGeometry themeBorderRadius = BorderRadius.circular(30.0);
ShapeBorder themeShapeBorderRadius =
    RoundedRectangleBorder(borderRadius: themeBorderRadius);

/// ****************** Design Properties ****************** ///
ButtonStyle themeButton = ButtonStyle(
  shape: MaterialStateProperty.all<RoundedRectangleBorder>(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(05),
    ),
  ),
  elevation: MaterialStateProperty.all(0),
);
