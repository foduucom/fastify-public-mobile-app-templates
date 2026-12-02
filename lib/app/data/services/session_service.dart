import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:foduu_ecommerce/app/data/basic_provider.dart';
import 'package:foduu_ecommerce/app/modules/Profie/profile/controllers/profile_controller.dart';
import 'package:foduu_ecommerce/app/modules/auth/auth_details.dart';
import 'package:foduu_ecommerce/app/routes/app_pages.dart';
import 'package:foduu_ecommerce/constants/app_exceptions.dart';
import 'package:foduu_ecommerce/constants/firebase_notification.dart';
import 'package:foduu_ecommerce/constants/helper_functions.dart';
import 'package:foduu_ecommerce/core/services/cartServcie.dart';
import 'package:foduu_ecommerce/core/services/wishlistService.dart';
import 'package:foduu_ecommerce/core/config/app_config.dart';
import 'package:foduu_ecommerce/services/api_cache.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Single owner of "is this session still valid" decisions.
///
/// - [expire] is the only place a dead session is torn down. It is idempotent
///   (many in-flight requests can fail with 401 at once), does all local work
///   first so it can never hang on Firebase/network, navigates exactly once
///   and shows the "session expired" notice only after the signed-out
///   destination is on screen.
/// - [validateAtLaunch] confirms the stored session before Splash chooses the
///   next route, so an expired session follows the store's guest-checkout rule.
class SessionService {
  SessionService._();

  static bool _isExpiring = false;

  /// Shown after the signed-out destination is visible, never while routes are
  /// being replaced when a snackbar would attach to a dying Scaffold.
  static String? pendingNotice;

  /// Settings that are not user data and must survive a sign-out.
  static const _keptKeys = [
    'auth_preference',
    'store_name',
    'isIntroViewed',
    // Shopping state belongs to the customer, not the authenticated session.
    // Keep unconfirmed guest-cart lines when a token expires or the customer
    // signs out.
    'local_cart',
  ];

  static void showPendingNotice() {
    final notice = pendingNotice;
    if (notice == null) return;
    pendingNotice = null;
    HelperFunctions().showSnackBarError(notice);
  }

  /// Wipes the local session: storage, caches, reactive login flag and the
  /// user data held in long-lived services. Pure local work, never awaits
  /// Firebase or the network.
  static Future<void> clearLocalSession() async {
    final box = GetStorage();
    final keysToKeep = [
      ..._keptKeys,
      'app_config_${AppConfig.instance.websiteDomain}',
    ];
    final kept = {for (final k in keysToKeep) k: box.read(k)};
    await box.erase();
    for (final e in kept.entries) {
      if (e.value != null) await box.write(e.key, e.value);
    }
    unawaited(ApiCache.clear());
    AuthDetails.loggedIn.value = false;
    try {
      if (Get.isRegistered<WishListService>()) {
        WishListService.to.wishListItems.clear();
      }
      if (Get.isRegistered<CartService>()) {
        CartService.to.restoreGuestCartAfterSessionEnd();
      }
      if (Get.isRegistered<ProfileController>()) {
        Get.find<ProfileController>().profiledata.clear();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('SessionService reset error: $e');
    }
  }

  /// Best-effort FCM topic cleanup. Fire-and-forget: Firebase can hang when
  /// unreachable and must never block sign-out.
  static void unsubscribeFromPushInBackground(String? userId) {
    unawaited(FirebaseHelpers.afterLogoutUnsubscribe(userId: userId));
  }

  /// Tears down a genuinely expired session (401/403 on an authenticated
  /// call). Never call this for network errors or 5xx.
  static Future<void> expire({String? message}) async {
    // Already torn down (or never signed in): nothing to do.
    if (_isExpiring || !AuthDetails.isUserLogin()) return;
    _isExpiring = true;
    try {
      if (kDebugMode) {
        debugPrint('SessionService.expire: ${message ?? "session ended"}');
      }
      final userData = GetStorage().read('userData');
      final userId = userData is Map ? userData['_id']?.toString() : null;

      await clearLocalSession();
      unsubscribeFromPushInBackground(userId);

      final guestCheckoutEnabled = AppConfig.instance.isGuestCheckoutEnabled;
      pendingNotice = guestCheckoutEnabled
          ? "Your session expired. You are browsing as a guest."
          : "Your session expired. Please sign in again.";
      final destination =
          guestCheckoutEnabled ? Routes.BOTTOMBAR : Routes.ONBOARDING;
      if (Get.currentRoute != destination) {
        Get.offAllNamed(destination);
      }
      Future.delayed(const Duration(milliseconds: 400), showPendingNotice);
    } finally {
      _isExpiring = false;
    }
  }

  /// Called before `runApp`. Returns true when the stored session is still
  /// usable. A definitive rejection (401/403) clears the session silently
  /// and queues the notice for Login; offline/timeouts/5xx keep the session.
  static Future<bool> validateAtLaunch() async {
    if (!AuthDetails.isUserLogin()) return false;
    final token = AuthDetails.getToken();
    if (token == null || token.isEmpty) {
      await clearLocalSession();
      return false;
    }
    try {
      final profile = await BasicProvider('auth/customer/profile')
          .getRequest(useCache: false, retry: false)
          .timeout(const Duration(seconds: 8));
      if (profile != null) GetStorage().write('userData', profile);
    } on UnAuthorizedException {
      final userData = GetStorage().read('userData');
      final userId = userData is Map ? userData['_id']?.toString() : null;
      await clearLocalSession();
      unsubscribeFromPushInBackground(userId);
      pendingNotice = "Your session seems to be expired!";
      return false;
    } catch (_) {
      // Offline / timeout / 5xx: keep the session, normal calls will retry.
    }
    return true;
  }
}
