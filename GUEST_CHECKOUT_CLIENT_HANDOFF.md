# Guest Checkout Setting: Detailed Client Handoff

## 1. Why this feature exists

The mobile app needs to support two store experiences from one codebase. The store owner configures whether unauthenticated customers may shop as guests. The app reads that choice from the existing `public-settings` API and adjusts its startup, navigation, cart, and checkout behavior.

The two local project copies discussed in the conversation have different customer-entry behavior:

- `fastify-public-mobile-app-templates` is the guest-first version. A guest can browse, keep a local cart, open Checkout, and is asked to sign in when a protected checkout action needs an account.
- `fastify-public-mobile-app-templates-2` is the login-first version. The unauthenticated customer goes through onboarding and then sees Login before entering the shopping experience.

The desired result is to select between those experiences through a setting in the current app. The user explicitly requested a **client-side implementation**. No backend work is part of this change.

## 2. Product rules agreed in the conversation

The guest-checkout flag only changes the unauthenticated customer experience. It must not send an already authenticated customer to Login.

| Customer/session state | Setting | Expected behavior |
| --- | --- | --- |
| Authenticated session is valid | `true` | Splash → BottomBar/Home |
| Authenticated session is valid | `false` | Splash → BottomBar/Home |
| First app launch, unauthenticated | `true` | Splash → Onboarding → BottomBar/Home as a guest |
| Returning, unauthenticated | `true` | Splash → BottomBar/Home as a guest |
| First app launch, unauthenticated | `false` | Splash → Onboarding → Login |
| Returning, unauthenticated | `false` | Splash → Onboarding → Login; do not route directly from Splash to Login |
| Session expires while app is open | `true` | Clear session and continue in guest mode at BottomBar/Home |
| Session expires while app is open | `false` | Clear session and route to Onboarding; onboarding completion routes to Login |
| Customer explicitly logs out | `true` | Return to BottomBar/Home as a guest |
| Customer explicitly logs out | `false` | Return to Onboarding; onboarding completion routes to Login |

“Returning unauthenticated” intentionally means Onboarding is shown again when the setting is `false`, even when the persisted `isIntroViewed` flag is already true. This requirement was clarified after the initial plan: the desired path is **Splash → Onboarding → Login**, not Splash → Login.

With guest checkout enabled, preserve the existing guest-first checkout behavior. A guest can enter Checkout to review the order and is asked to authenticate when the protected address or order-placement action requires it. Authentication must preserve the Checkout destination and the guest cart must remain available for the existing guest-cart synchronization behavior.

With guest checkout disabled, unauthenticated customers must not bypass the onboarding/login entry flow by opening a protected app route directly. The Login screen’s guest Skip action must not be available in this mode.

## 3. API and response shape

The captured response is in the project’s `log.txt`. The request is:

```text
GET https://foduu-electro.foduu.store/api/public-settings
```

The relevant values appear under `data.storeSettings`:

```json
{
  "status": "success",
  "data": {
    "storeSettings": {
      "guest_checkout": {
        "enabled": true
      },
      "guest_checkout_enabled": true
    }
  }
}
```

The sample has both values set to Boolean `true`. The same response also contains unrelated store configuration, such as `auth_preference`, theme colors, comment settings, contact details, logos, and currency.

The two guest-checkout keys are aliases for this client implementation:

- Preferred/canonical: `storeSettings.guest_checkout.enabled`
- Compatibility fallback: `storeSettings.guest_checkout_enabled`

The guest-checkout flag is **not** the same as `auth_preference`. The latter still selects the available customer login mode (for example email OTP, password, or mobile OTP). Guest checkout decides whether an unauthenticated customer may enter the storefront as a guest.

The current settings extractor supports both `response.storeSettings` and `response.data.storeSettings`; the captured log uses the latter.

## 4. Setting parsing, conflict handling, and persistence

Implementation is centralized in `lib/core/config/app_config.dart` so the UI and routing code use one resolved value instead of each reading raw response keys independently.

### Resolution order

1. Parse `guest_checkout.enabled` if it is a Boolean or the string `"true"` / `"false"` (case-insensitive, whitespace trimmed).
2. If the nested value is absent or invalid, parse the flat `guest_checkout_enabled` alias using the same accepted forms.
3. If both values are valid but conflict, the nested value wins. A debug-only diagnostic records the conflict.
4. If neither value is valid in the current response, keep the last valid value already known for the active store.
5. If no valid value has ever been received for the active store, `isGuestCheckoutEnabled` returns `false`. This is the current fail-closed default: the app requires authentication for unauthenticated entry.

Examples:

| Nested key | Flat key | Resolved value |
| --- | --- | --- |
| `true` | `true` | `true` |
| `false` | `false` | `false` |
| `false` | `true` | `false` (nested key wins; diagnostic in debug builds) |
| missing | `true` | `true` |
| invalid | `false` | `false` |
| missing/invalid | missing/invalid | Previously saved value, or `false` if none exists |

The runtime field `guestCheckoutEnabled` is nullable so code can distinguish “not received” from a real `false`. UI/routing uses `isGuestCheckoutEnabled`, which intentionally treats unknown as disabled.

The parsed value is written in the existing GetStorage namespace `app_config_<websiteDomain>`. This keeps a store’s policy associated with its domain. `SessionService.clearLocalSession()` preserves this namespace when it clears authentication data, so logout and session expiry do not erase public store configuration.

## 5. Startup and route-decision sequence

### Before the change

`main.dart` selected BottomBar or Onboarding from locally stored login/onboarding flags before the public setting was resolved. That made it impossible to reliably enforce the store’s login-first preference on a returning guest.

### Current sequence

1. `main()` initializes local storage, app configuration, services, theme state, and route registrations.
2. The app always opens `Routes.SPLASH`.
3. Splash checks a stored authenticated session with `SessionService.validateAtLaunch()` when the local auth flag indicates a signed-in customer. A valid session continues as authenticated. A definitive expired/invalid session is cleared. Network errors do not automatically clear an otherwise stored session.
4. Splash calls `BasicProvider('public-settings').getRequest(retry: false)` and passes the response to `AppConfig.applyPublicSettings()`. The call has an 18-second outer timeout; the provider can still return its cached response when the network is unavailable.
5. The resolved guest-checkout value is applied before Splash chooses the next route.
6. Routing is based on the current authenticated state first, then the guest-checkout policy and onboarding state.

The resulting decision is equivalent to:

```text
if authenticated:
    BottomBar
else if guest checkout is disabled or unknown:
    Onboarding
else if onboarding was already completed:
    BottomBar as guest
else:
    Onboarding
```

When settings cannot be fetched, Splash still makes a route decision using the last persisted value. A clean install with no saved setting uses `false`, which routes an unauthenticated user to Onboarding. The API provider supports its normal local cache fallback for transient network failures; therefore an offline launch can use an older cached settings response.

The former post-first-frame session validation in `main.dart` was removed so Splash performs session validation before deciding where to route. Firebase initialization remains best-effort and occurs in the background. Startup settings and theme handling now belong to Splash; the root app builder no longer replaces the routed app with a separate theme-required gate.

## 6. Onboarding and authentication transitions

Two onboarding completion controllers exist in this app, and both were updated:

- `lib/app/modules/onboarding/controllers/onboarding_controller.dart` handles the current onboarding flow.
- `lib/app/modules/intro/controllers/intro_controller.dart` handles the separate intro flow if it is used by a route or older entry point.

Both mark onboarding as viewed and then choose the destination:

- Signed-in customer → BottomBar.
- Guest checkout enabled → BottomBar as a guest.
- Guest checkout disabled/unknown and unauthenticated → Login.

The Login screen is not allowed to turn the disabled flow back into guest access. In `lib/app/modules/auth/login/controllers/login_controller.dart`, the latest guest setting is exposed as a reactive value after Login refreshes public auth settings. In `lib/app/modules/auth/login/views/login_view.dart`, Skip appears only after the settings refresh is ready and only when guest checkout is enabled. If the setting is disabled or the refresh has not completed, Skip stays hidden.

Login, registration, OTP, and password recovery remain allowed routes for unauthenticated customers because they are part of the authentication process. The selected login form still comes from the existing auth-settings logic; this feature does not replace or change those auth modes.

When an authenticated user completes Login, existing logic sends the user to BottomBar unless the login flow carried a redirect destination, such as Checkout. The existing Checkout redirect should remain intact for guest checkout enabled.

## 7. Entry-point and checkout enforcement

### Global navigation guard

`lib/main.dart` uses GetX `routingCallback` to watch route changes. When the setting is disabled and `AuthDetails.isUserLogin()` is false, routes outside the startup, onboarding, and authentication allowlist are redirected to `Routes.ONBOARDING`.

This is a client navigation guard, not route middleware enforced by a server. It is intended to cover accidental/direct in-app route calls (including a notification or deep link that resolves to a protected route) in addition to the normal UI path. The callback schedules the redirect after the current frame, so a future review should confirm that no protected screen visibly flashes before the redirect on target devices.

### Cart and Checkout

`lib/app/modules/cart/views/cart_view.dart` keeps the existing branches for signed-in users. For a guest:

- Setting `true` → open Checkout so the guest can review the order.
- Setting `false` → return to Onboarding, which leads to Login when completed.

`lib/app/modules/checkout/controllers/checkout_controllers.dart` retains the guest-enabled Login redirect with `redirectRoute: Routes.CHECKOUT`. If the disabled-mode sign-in action is reached despite the broader route guard, it sends the unauthenticated customer to Onboarding instead of directly to Login.

The existing order-processing auth checks remain important. The change does not make addresses or order placement guest-capable when those existing flows require an authenticated customer.

### Logout and session expiry

`lib/app/modules/bottomar/controllers/bottombar_controller.dart` routes to BottomBar after logout if guest checkout is enabled; otherwise it routes to Onboarding. `lib/app/data/services/session_service.dart` uses the same choice when a session expires. The session notice is shown after the destination route is installed.

Session cleanup also retains the active `app_config_<websiteDomain>` record. This is required so the app can still know whether guest entry is permitted immediately after clearing user-specific data.

## 8. File-by-file implementation map

| File | Responsibility in this feature |
| --- | --- |
| `lib/core/config/app_config.dart` | Parse nested/flat settings, resolve conflicts, cache per-store value, expose the fail-closed getter. |
| `lib/main.dart` | Always enter through Splash and guard unauthenticated route navigation when guests are disabled. The root builder keeps Splash visible even before a backend theme is available. |
| `lib/app/modules/splashscreen/controller/splash_screen_controller.dart` | Validate the stored session, make a bounded settings request, apply settings/theme, expose retry/continue recovery, and choose the first user route. |
| `lib/app/modules/splashscreen/view/splashscreen_view.dart` | Render startup progress and settings failure actions within the existing Splash screen. |
| `lib/app/modules/onboarding/controllers/onboarding_controller.dart` | Route current onboarding completion to Login or BottomBar from auth + setting state. |
| `lib/app/modules/intro/controllers/intro_controller.dart` | Apply the same decision to the alternate intro completion path. |
| `lib/app/modules/auth/login/controllers/login_controller.dart` | Keep the Login UI aware of the latest guest-checkout setting after settings refresh. |
| `lib/app/modules/auth/login/views/login_view.dart` | Hide the guest Skip action while disabled or while settings are loading. |
| `lib/app/modules/auth/auth_details.dart` | Clarify that onboarding state is a routing hint, not the final guest policy. |
| `lib/app/data/services/session_service.dart` | Preserve the store setting during session cleanup and route expired sessions according to policy. |
| `lib/app/modules/bottomar/controllers/bottombar_controller.dart` | Route explicit logout according to the guest-checkout setting. |
| `lib/app/modules/cart/views/cart_view.dart` | Preserve guest Checkout when enabled and return disabled-mode guests to Onboarding. |
| `lib/app/modules/checkout/controllers/checkout_controllers.dart` | Keep the enabled-mode Checkout → Login → Checkout redirect and guard the disabled mode. |

## 9. Scope and important limitations

The implementation is entirely in the Flutter client. No backend endpoint, schema, database setting, or server-side order logic was changed.

The client setting controls what this app displays and which routes it allows an unauthenticated customer to enter. It does not independently enforce authorization on remote APIs. Do not describe this client-only change as server-side security enforcement or backend guest-order support.

Settings refresh occurs on the Splash startup path and when Login refreshes public auth settings. There is not currently a dedicated app-resume refresh or a general live-settings observer that reroutes an already-open app immediately after a store owner changes the flag. This is a possible follow-up improvement if policy changes must take effect without an app restart.

When the flag is unknown on a fresh install, the current code chooses the conservative login-first experience. This behavior was proposed and implemented as the fallback, but the product owner should confirm it remains the desired default for deployments that omit both keys.

## 10. Suggested follow-up and validation plan

No tests, static analysis, or on-device flow verification were run in this chat. A follow-up agent should validate the existing implementation before release and can add automated coverage as follows.

### Settings parsing coverage

Test all of these independently:

1. Nested `true` only.
2. Nested `false` only.
3. Flat `true` only.
4. Flat `false` only.
5. Both values equal.
6. Both valid but conflicting; nested value wins.
7. Nested malformed and flat valid.
8. Both malformed or missing, with and without a last-known stored value.
9. Values represented as JSON booleans and supported string booleans.
10. Two different website domains do not share the saved value.
11. Session cleanup preserves the active store setting.

### Navigation/device journeys

For both setting values, cover:

- Fresh unauthenticated install.
- Returning unauthenticated install with `isIntroViewed == true`.
- Valid authenticated session.
- Definitively expired session at launch.
- Logout and session expiry while in the app.
- Direct attempt to navigate to BottomBar, cart, Checkout, product, and notification/deep-link destinations while disabled.
- Login Skip visibility before/during/after public-settings refresh.
- Registration and each supported OTP/password login method.
- Checkout sign-in return destination when guest checkout is enabled.
- Guest cart persistence and synchronization after a guest signs in.
- API unavailable with a previously cached value and API unavailable with no known value.
- Switching the setting on the server and relaunching the app.

Verify the Splash loading, retry, and continue states with no local theme and an unavailable settings API. Confirm Continue reaches the intended Onboarding/Login experience and never leaves the customer behind a theme-only screen.

### Preserve these invariants during future work

- A valid authenticated customer goes to BottomBar regardless of `guest_checkout`.
- Disabled mode for unauthenticated users is Splash → Onboarding → Login, including returning users.
- Enabled mode retains guest-first shopping and the existing Checkout redirect after sign-in.
- The login method continues to follow the current `auth_preference` handling.
- Public setting state remains associated with the active store/domain and survives session clearing.
- Keep the change client-side unless the user separately authorizes backend work.

## 11. Startup recovery implementation update

**Date:** 2026-12-02
**Reason:** The user reported that startup never reached the expected app screen and instead showed “Store theme unavailable” or “Loading store theme.” They requested that startup problems be handled on Splash instead of introducing a separate blocking screen.

### Finding from the report and current code

The root `GetMaterialApp.builder` checked `ThemeController.hasTheme` and replaced the routed app with `_ThemeRequiredGate` when no valid light theme was cached. The Splash route/controller was responsible for requesting `public-settings` and applying the server theme. This meant a clean install without a cached theme could have its Splash route hidden by the gate before Splash could make the request. The log excerpt also showed a cold launch with no stored light or dark theme. Later theme parsing and socket log entries are not evidence that the same cold-start flow completed its settings request.

The API response in `log.txt` contains both `guest_checkout.enabled: true` and `guest_checkout_enabled: true`, plus `app_theme_color.light` and `.dark`. The change keeps these existing settings parsing rules. The observed socket connection errors (`studio.foduu.store:0`) and the Android insufficient-storage install message are recorded separately in the logs; this startup change does not claim to repair those issues.

### Changes made

| File | Update |
| --- | --- |
| `lib/main.dart` | Removed `_ThemeRequiredGate` and its separate settings retry request. The app builder now keeps the routed app visible, so Splash can run regardless of whether a cached theme exists. Existing Splash initial routing and guest-route guard remain in place. |
| `lib/app/modules/splashscreen/controller/splash_screen_controller.dart` | Made Splash the single startup path for session validation, public-settings loading, theme application, and route selection. Public settings use `retry: false` plus an 18-second outer timeout; `BasicProvider` still provides its existing cached-response fallback. A missing/unusable theme palette no longer blocks navigation because the theme manager supplies its neutral shell palette. When settings cannot be loaded, Splash exposes a retry action and a continue action; Continue routes using the last saved guest setting, or the existing fail-closed `false` default when no setting is known. |
| `lib/app/modules/splashscreen/view/splashscreen_view.dart` | Reworked the existing Splash presentation to show the store image, startup progress/status, and an inline settings error with Retry and Continue actions. No separate theme error screen is used. |

### Resulting startup behavior

- Valid settings and a usable theme: Splash applies the settings/theme, then routes according to authenticated state and guest-checkout policy.
- Valid settings but missing or unusable theme colors: Splash continues with the neutral shell theme and routes normally.
- Transient network failure with cached public settings: the provider returns cached settings and Splash applies/routes from that snapshot.
- Settings unavailable with no usable cached response: Splash stays visible with Retry and Continue. Retry attempts startup again. Continue uses the persisted guest policy; unknown policy remains disabled/fail-closed and sends an unauthenticated customer to Onboarding.
- A valid authenticated session still routes to BottomBar regardless of guest policy. A definitive expired session is cleared by the existing session validation before routing.

### Verification status and limits

The three changed Dart files were formatted with the bundled Dart formatter, and `git diff --check` passed when scoped to those files. No tests, analyzer, build, or on-device verification were run for this startup update. The settings timeout/error UX and route behavior still need the device journeys listed above. No backend behavior was changed. The neutral shell is a startup fallback, not a replacement for a valid store-provided theme.

## 12. Work and verification status

The guest-checkout implementation files listed in section 8 were changed in the earlier feature work. The startup recovery changes and their limited verification are documented in section 11. Flutter tests, static analysis, builds, backend checks, and device verification were not run for this startup recovery update.

Other pre-existing modified files in the working tree were not part of this feature document and should not be reverted as part of follow-up work.
