import 'dart:async';

// import 'package:flutter_stripe/flutter_stripe.dart';

import 'package:foduu_ecommerce/core/config/app_config.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:foduu_ecommerce/core/studio_socket_routing.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import '/constants/constants.dart';
import '/core/services/cartServcie.dart';
import '/constants/dynamic_theme.dart';
import 'core/foduuStudio/register_default_widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import '/app/routes/app_pages.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:foduu_ecommerce/constants/firebase_notification.dart';
import 'package:foduu_ecommerce/services/local_storage_notification_service.dart';
import 'package:foduu_ecommerce/services/notification_sync_service.dart';
import 'package:foduu_ecommerce/services/recently_viewed_service.dart';
import 'package:foduu_ecommerce/services/payment_service.dart';
import 'firebase_options.dart';
import 'package:foduu_ecommerce/components/resilience/reconnecting_banner.dart';
import 'package:foduu_ecommerce/services/api_cache.dart';
import 'package:foduu_ecommerce/services/api_health_service.dart';

bool _guestPolicyRedirectPending = false;

void _enforceGuestEntryPolicy(String? routeName) {
  if (routeName == null ||
      routeName.isEmpty ||
      AppConfig.instance.isGuestCheckoutEnabled ||
      AuthDetails.isUserLogin() ||
      _guestPolicyRedirectPending) {
    return;
  }

  const routesAvailableBeforeLogin = {
    Routes.SPLASH,
    Routes.ONBOARDING,
    Routes.INTRO,
    Routes.LOGIN,
    Routes.REGISTER,
    Routes.OTP,
    Routes.MOBILELOGIN,
    Routes.MOBILELOGINOTP,
    Routes.FORGETPASSWORD,
    Routes.CREATENEWPASSWORD,
  };
  if (routesAvailableBeforeLogin.contains(routeName)) return;

  _guestPolicyRedirectPending = true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!AuthDetails.isUserLogin() &&
        !AppConfig.instance.isGuestCheckoutEnabled &&
        Get.currentRoute != Routes.ONBOARDING) {
      Get.offAllNamed(Routes.ONBOARDING);
    }
    _guestPolicyRedirectPending = false;
  });
}

Future<void> main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  await GetStorage.init();
  await ApiCache.init();
  final appConfig = await AppConfig.init();
  Get.put(ApiHealthService(), permanent: true);

  Get.put(LocalStorageNotificationService());
  Get.put(NotificationSyncService());
  Get.put(RecentlyViewedService());
  Get.put(CartService());
  Get.put(PaymentService()); // Initialize PaymentService
  Get.put(WishListService());

  if (kIsWeb) {
    Get.put(StudioSocketRouting(initialSlug: appConfig.initialSlug));
  }

  // Initialize dynamic theme from storage
  await DynamicThemeManager().init();

  // Register ThemeController globally
  Get.put(ThemeController());

  // Register all dynamic layout widgets
  registerDefaultWidgets();

  runApp(const MyApp(initialRoute: Routes.SPLASH));
  FlutterNativeSplash.remove();

  // These tasks are best-effort and run after the first frame. Firebase config,
  // push permissions, and network requests must not prevent the app UI opening.
  if (!kIsWeb) unawaited(_initializeFirebaseServices());
}

Future<void> _initializeFirebaseServices() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 10));
    unawaited(_initializeNotificationHandlers());
    await FirebaseHelpers.getFCMToken().timeout(const Duration(seconds: 10));
    await FirebaseHelpers.syncTopics();
  } catch (error, stackTrace) {
    debugPrint('Firebase startup skipped: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

Future<void> _initializeNotificationHandlers() async {
  try {
    await FirebaseHelpers.firebaseInitialise();
  } catch (error, stackTrace) {
    debugPrint('Notification handler setup failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

class MyApp extends StatelessWidget {
  final String initialRoute;
  const MyApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ThemeController>(
      builder: (themeController) {
        return GetMaterialApp(
          debugShowCheckedModeBanner: false,
          title: appName,
          initialRoute: initialRoute,
          getPages: AppPages.routes,
          routingCallback: (routing) =>
              _enforceGuestEntryPolicy(routing?.current),
          theme: themeController.lightTheme,
          darkTheme: themeController.darkTheme,
          themeMode: themeController.themeMode,
          builder: (context, child) {
            return ResilienceShell(child: child ?? const SizedBox.shrink());
          },
        );
      },
    );
  }
}
