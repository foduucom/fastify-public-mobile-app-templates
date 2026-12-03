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

## 13. Guest Checkout email OTP and delivery-contact implementation

**Date:** 2026-12-03
**Reason for this update:** In Checkout, a new customer could submit their details and reach the OTP page, but submitting the code displayed “This email is already registered. Please login instead.” The phone field was also visually grouped with account credentials, making a delivery-address requirement appear to be part of authentication. This section records the read-only backend contract, the client-side fix, and the latest phone-field placement requested by the user.

### Goal

Allow a guest to provide checkout details, create or access an account using the store's configured authentication method, verify an OTP once, and return to Checkout with the server cart and a saved delivery address ready for order placement. The delivery phone must appear inside the **Delivery address** section. For email OTP and email/password auth, it must not be sent as an auth credential.

### Backend contract checked read-only

The live `public-settings` request observed during this investigation returned `auth_preference.auth_method: email_otp`, `email_otp: true`, and `provider: smtp`. An older captured `log.txt` has `mobile_otp`; it is a different settings snapshot. Reproduction logs should capture the settings response and auth requests from the same run.

Read-only inspection of backend source under `/root/public_html/src` confirmed:

1. `POST /api/auth/register` creates the customer, stores an OTP, and sends it through the configured email OTP provider. A successful first registration returns HTTP 201. A later registration attempt with the same email returns the duplicate-email error (HTTP 409).
2. `POST /api/auth/verify-otp` finds the already-created customer by email or mobile, validates the OTP and its expiry, verifies the email, and establishes the customer session. The success body contains customer data and a token object at `data.token`; the backend also sets the auth cookie.
3. `POST /api/auth/resend-otp` replaces the pending code and sends the replacement through the configured channel. Resending must not call registration again.
4. `POST /api/customer/addresses/add` requires `name`, `email`, `mobile`, `street`, `city`, `state`, `country`, and `postal_code`. The delivery address API requires `mobile` regardless of the account auth method.
5. `POST /api/order/create` requires a valid `address_id` and loads the authenticated customer's server cart when no line items are included. It rejects an empty cart. `/api/cart/manage` accepts product and quantity data used to populate that cart.

No server source, settings, or database values were changed.

### Client changes

| File | Update |
| --- | --- |
| `lib/app/modules/auth/auth_settings_helper.dart` | Resolve the auth mode from `public-settings.auth_preference` so the app follows the configured backend method rather than inferring it from storefront HTML. |
| `lib/app/modules/auth/register/provider/register_provider.dart` | Check both HTTP status and explicit error/failure fields in response bodies. Checkout can inspect registration errors without an automatic toast and route duplicate accounts to the configured login method. Removed unused OTP helpers that called `auth/register` again. |
| `lib/app/modules/auth/otp/provider/otp_provider.dart` | Verify with `auth/verify-otp` and resend with `auth/resend-otp`. Validate response status/envelope, pass backend messages to the controller, and log only endpoint/status/outcome (no email or OTP values). |
| `lib/app/modules/auth/otp/controller.dart/otp_controller.dart` | Use the verification endpoint for both registration and login contexts; confirm the token against `auth/customer/profile` before publishing the signed-in state; preserve the Checkout redirect; block overlapping submits; show one actionable error and release loading state on failure; clear old digits and start the cooldown only after a resend succeeds. A failed resend remains retryable. |
| `lib/app/modules/auth/otp/view/otp_view.dart` | Keep the visible Submit button as the only verification trigger so completing the sixth digit cannot also fire an automatic request. |
| `lib/app/modules/auth/otp/view/otp_input_widget.dart` | Make its completion callback optional and allow the input widget to reset after a successful resend. |
| `lib/app/modules/checkout/controllers/checkout_controllers.dart` | Preserve duplicate-account login handling; use the entered phone as the address contact for all modes; require the delivery phone before calling the address API; keep the server-cart readiness and saved-address-ID checks before order creation. |
| `lib/app/modules/checkout/views/checkout_views.dart` | Place one phone field under **Delivery address → Delivery contact** for every auth mode; remove the field from the account-credentials group. In phone OTP mode it supplies the configured verification number and delivery contact. In email OTP/password modes it is labeled **Delivery phone number** and used only in the address payload. |

### Resulting flow

1. The guest enters account details, terms, delivery contact, and delivery address in the same Checkout form. The phone input is grouped under Delivery address.
2. Checkout sends one initial registration request. Existing accounts go through the configured login OTP path instead.
3. Submit sends one `auth/verify-otp` request. Resend sends `auth/resend-otp`; only a successful resend clears the old code and starts the cooldown.
4. On OTP success, the app extracts the token, validates the protected customer profile, attempts guest-cart synchronization, and navigates back to Checkout.
5. Checkout ensures the server cart is populated, saves or reuses a delivery address with a backend-required phone number, and sends its `address_id` to order creation.

Email OTP and email/password auth payloads remain email-based; the delivery phone is not added to their registration or login requests. In phone OTP mode, the same Delivery contact field provides the required auth phone because the active backend method requires it.

### Evidence and verification limits

The available `error.txt` still records `auth/register` HTTP 201 followed by two `auth/register` HTTP 409 requests. It has no `auth/verify-otp` entry, so this log captures the old path and cannot confirm the updated app flow. The two requests match the earlier combination of OTP auto-submit and the explicit Submit button; auto-submit has been removed and verification is guarded against re-entry.

The touched Dart files were formatted with the bundled Dart formatter, and `git diff --check` passed. No tests, analyzer, build, on-device run, registration write, address write, or order write was performed. Before release, use a controlled test account and confirm the fresh app log shows one `auth/register`, one `auth/verify-otp`, and (if requested) one `auth/resend-otp`; then verify profile authorization, cart contents, address save, and order creation.

## 14. Complete Guest Checkout journey and implementation inventory

This section fills in the larger feature work that precedes the OTP repair. Section 13 documents the API-level OTP and phone-placement correction; this section describes how the whole Checkout path is intended to work from the guest cart through order details.

### Customer journey and user-visible form

1. A guest browses the storefront and adds products to the device's local guest cart.
2. The guest opens Checkout and sees an account/contact portion plus a delivery-address portion in one validated form. The current form collects:
   - Full name and email.
   - Password and confirmation only for email/password auth; both fields have visibility toggles.
   - The phone number in **Delivery address → Delivery contact** for every auth mode. It is used as the auth identifier only when the live backend mode is mobile OTP. In email OTP/password modes it is only a delivery contact and is excluded from auth request bodies.
   - Terms and Privacy acceptance.
   - Country, street, optional landmark, state, city, and postal code. Country/state choices are loaded from the existing region API; India is selected by default when present.
3. The bottom Checkout action reflects the configured auth mode: Create Account & Continue for password auth, Register & Verify Phone for mobile OTP, or Register & Verify Email for email OTP. It waits for auth settings, delivery regions, and checkout initialization, and blocks submission for empty carts, invalid fields, missing terms acceptance, or missing country/state.
4. A new OTP-mode account is created and the OTP view opens. The customer submits the code explicitly. On success, the app validates the session and returns to the same Checkout route. The customer reviews the retained checkout information and explicitly places the order; OTP verification itself does not place an order.
5. If registration reports an existing account, Checkout requests the configured sign-in method and carries `redirectRoute: Routes.CHECKOUT` into Login/OTP. Password-mode existing accounts are directed to Login with the email filled in.

`lib/app/modules/auth/register/views/register_view.dart` and `register_controller.dart` retain the standalone registration behavior: fields are selected from the live auth method, password/confirmation are checked in password mode, both password fields have show/hide controls, and Terms & Privacy acceptance is required. Checkout mirrors the applicable password controls and terms requirement for its own inline registration form.

### Guest cart, session, address, and order data path

| Stage | Client behavior and API data |
| --- | --- |
| Guest cart | `CartService` stores guest lines locally. After authentication, Checkout attempts idempotent synchronization using `POST /api/cart/manage` with `product_id`, optional `variant_id`, and the quantity needed to reach the recorded target. OTP session validation and password sign-in both lead to a server-cart readiness check. The sync plan prevents an ambiguous retry from incrementing the same quantity twice. Local lines are removed only after a cart-shaped backend acknowledgement confirms the target quantity. |
| Session | OTP success returns token metadata inside the backend customer data and sets an auth cookie. `AuthDetails.saveLoginResponse(..., markLoggedIn: false)` stores a provisional bearer token; the app calls protected `auth/customer/profile` and only then marks the customer signed in. The OTP route keeps the redirect destination and pops back to the existing Checkout when possible. |
| Delivery address | Before creating an address, Checkout fetches the authenticated customer's addresses and tries to match the entered details. Otherwise it posts the required address fields (name, email, mobile, street, city, state ID, country ID, postal code, plus optional landmark) to `/api/customer/addresses/add`. Because this backend add response returns a success message rather than a new address ID, the client refetches and matches the saved address to recover its ID. |
| Server cart gate | Before order creation, Checkout synchronizes any remaining guest lines and fetches the server cart without cache. It stops if synchronization fails, the fetch fails, or the server cart is empty; the local guest cart is retained for retry. |
| Order create | Checkout sends the saved `address_id`, selected `primary_method`/`payment_method`, and currency to `/api/order/create`; it does not rely on local guest-cart contents as backend order items. COD flags and any required secondary prepayment method are included when applicable. |
| Payment and order recovery | Order creation/payment actions are guarded against parallel taps. The pending order ID/order number are persisted for recovery, while payment secrets stay in memory. If payment fails or is cancelled after order creation, the order is retained for retry or for opening Order Details instead of silently creating another order. On payment/order success, Checkout routes to the existing Order Success screen with the order ID and order number; that screen loads the order and offers the Order Details action. |

The backend remains the authority for final order status (including delivery status). Since no live order was created during this work, the app's end-to-end order status and delivery transition were not runtime-verified.

### Current source map for the full journey

| File or group | Role in the complete flow |
| --- | --- |
| `lib/app/modules/checkout/views/checkout_views.dart` | Guest registration/contact form, auth-dependent labels and password controls, delivery-contact field under Delivery address, address selectors, payment methods, order summary, and mode-dependent bottom action. |
| `lib/app/modules/checkout/controllers/checkout_controllers.dart` | Live auth-mode refresh; initial register/login routing; existing-account handling; Checkout redirect; delivery-region loading; address lookup/create/ID recovery; server-cart readiness; order creation, payment, and pending-order recovery. |
| `lib/core/services/cartServcie.dart` | Local guest cart persistence, server-cart operations, and acknowledgement-based guest cart synchronization with retry planning. |
| `lib/app/modules/auth/auth_settings_helper.dart` | Reads and normalizes the current backend auth method for Login, Registration, and Checkout. |
| `lib/app/modules/auth/login/views/login_view.dart`, its controller, and provider | Existing sign-in UI and API path used when Checkout detects an already-registered account; follows the backend's configured auth mode and preserves the Checkout redirect. The login flow is the reference for avoiding an OTP-only assumption when the backend is configured for email/password. |
| `lib/app/modules/auth/register/views/register_view.dart`, `lib/app/modules/auth/register/controllers/register_controller.dart`, and `lib/app/modules/auth/register/provider/register_provider.dart` | Standalone auth-mode-specific registration, password visibility/confirmation, terms validation, registration and login OTP requests, and result/error parsing. |
| `lib/app/modules/auth/otp/view/otp_view.dart`, `lib/app/modules/auth/otp/view/otp_input_widget.dart`, `lib/app/modules/auth/otp/controller.dart/otp_controller.dart`, and `lib/app/modules/auth/otp/provider/otp_provider.dart` | OTP entry, single explicit submission, verify/resend endpoint calls, retry/loading/error states, provisional session validation, guest cart handoff, and redirect to the requesting route. |
| `lib/app/modules/orderResponse/views/ordersucess_view.dart` and existing order details routes | Load/display the created order after Checkout completes and let the customer open order details. |

### Product and implementation boundaries

- Guest checkout is a client journey using existing backend APIs. This work does not create an unauthenticated order endpoint or change backend schema/authentication/address/order code.
- `auth_preference` controls authentication. `guest_checkout` controls whether an unauthenticated customer may enter the storefront. A delivery phone required by `customer/addresses/add` is not an email OTP or email/password credential.
- The mobile OTP number is still required for mobile OTP auth. It is collected in the Delivery contact field because that is the agreed form placement; the controller includes it in the auth payload only for mobile OTP.
- Order submission remains a separate explicit customer action after OTP returns to Checkout. The app does not place the order just because OTP verification succeeded.
- The `error.txt` snapshot currently available still contains the old second-registration 409s and no verify-OTP request. It must not be presented as runtime proof of the updated OTP path.
- Formatting and scoped `git diff --check` are the only checks completed here. No automated tests, analyzer, Flutter build, on-device journey, customer registration, address creation, payment, or order creation was run.

## 15. Conversation decisions and corrections recorded

This feature changed direction several times as the client requirements and backend contract became clearer. The following is the decision trail that future maintainers should preserve; it explains why the current form and API sequence look the way they do.

| Discussion point | Decision reflected in the client | Reason / invariant |
| --- | --- | --- |
| Guest checkout entry policy | `guest_checkout` controls whether an unauthenticated customer may browse the store. Disabled or unknown state follows Splash → Onboarding → Login, including on a returning install. | This is separate from the backend's customer authentication method and does not disable a valid authenticated session. |
| Cart is required on the backend | Guest lines are kept locally while browsing and must be synced to the authenticated customer's backend cart before an order can be created. | `/api/order/create` reads the server cart and rejects an empty one; a local-only cart is insufficient. |
| Checkout collects account and shipping details together | Checkout presents account creation/sign-in inputs and the delivery address in one validated form before the customer proceeds to order placement. | The backend's address/order APIs require an authenticated customer. This is a guest-first shopping journey, but the current backend flow is not anonymous order placement. |
| Use the active auth preference | The form/action and request bodies follow the latest `public-settings.auth_preference`; the code does not assume every store uses email OTP. | Email OTP, mobile OTP, and email/password have different required credentials and endpoints. |
| Phone belongs to delivery information | Mobile OTP collects the verified phone in the account step and reuses it as the prefilled **Delivery contact** after verification. Email OTP/password collect a delivery phone only in the delivery step. | This avoids asking for delivery-only information before OTP. Mobile OTP sends the phone as an auth identifier; the address API still requires `mobile` in all modes. The customer may change the delivery number after verification. |
| Email OTP uses email only | Email and OTP are used for email OTP. No phone is required for email OTP or email/password authentication. | Phone is not part of those authentication payloads; it remains a delivery-address field. |
| Existing account is not a registration success | A duplicate registration result (such as HTTP 409 / already registered) routes to the matching Login path instead of presenting an OTP that cannot verify a new registration. | Do not call registration repeatedly to request or verify OTP. The existing account must use the configured sign-in path. |
| OTP submission must be one explicit action | OTP digits do not auto-submit when the sixth digit is entered. Submit calls verification once; Resend calls the resend endpoint separately. | This removes the duplicate register/verification race visible in the earlier log and gives the user control over the request. |
| OTP success does not silently place an order | Successful OTP validates the session and returns to Checkout. The customer must review and explicitly place the order. | Authentication and purchase confirmation remain distinct user actions. |
| Backend is read-only for this work | Use the existing endpoints and request contracts; no server source, settings, schema, or database writes. | User explicitly limited implementation to existing mobile APIs and prohibited backend changes. |

### Scope clarification: guest access versus guest ordering

The implementation enables a guest to enter the store, build a local cart, and reach Checkout. The current checkout continuation then creates an account or signs into an existing one before syncing the cart and placing the order. Address creation and order creation require the authenticated customer and server cart under the inspected backend contract. Therefore, describe the delivered capability as **guest browsing/cart with account creation or sign-in during checkout**. Do not promise “place an order without an account” unless the backend later provides and authorizes an anonymous-cart/address/order API.

## 16. Authentication-mode behavior matrix

This matrix is intended to prevent the phone/email confusion reported during implementation. It summarizes which values are used at each stage; it does not mean every mode sends every field.

| Current backend auth mode | Checkout account fields | Create-account request | Existing-account path | OTP step | Delivery address payload |
| --- | --- | --- | --- | --- | --- |
| `email_otp` | Name, email; no password or auth phone | `POST /api/auth/register` with name and email | Request email sign-in code through `POST /api/auth/login`, then OTP with login context | New account: OTP view uses register context and `POST /api/auth/verify-otp`; existing account: login context uses the same verification endpoint | Name, email, delivery mobile, street, city, state/country IDs, postal code, optional landmark |
| `mobile_otp` | Name and phone; email can be collected for contact/address | `POST /api/auth/register` with name, normalized mobile, and country code; then request sign-in OTP through `POST /api/auth/login` | Request sign-in OTP through `POST /api/auth/login` | Login-context OTP uses normalized mobile/country code and `POST /api/auth/verify-otp` | Same address fields; mobile is the verified delivery phone |
| `password` | Name, email, password, confirm password; password fields have visibility controls | `POST /api/auth/register` with name, email, password | Route to Login with email prefilled; Login uses email/password | No OTP in the normal registration/sign-in path | Same address fields, including delivery mobile; phone is not sent as an auth credential |

For phone input, the UI keeps the entered national number and selected country calling code separately. In mobile OTP mode, `AuthPhoneHelper` normalizes and validates them before registration/sign-in. The address request uses the normalized delivery number expected by the current address API. Do not label this field as a sign-in phone in email OTP or password mode.

## 17. Detailed Checkout state sequence and stop conditions

The checkout flow is intentionally gated. Each step has a specific success condition; a failure leaves the customer on a recoverable screen and prevents a downstream request with incomplete identifiers.

| Step | Action and data dependency | Continue only when | On failure |
| --- | --- | --- | --- |
| 1. Initialize Checkout | Load auth preference, country/state data, payment methods, server/local cart and checkout account state. | Required initialization is finished; auth mode is available; address selectors are usable. | Show a retryable/loading message; do not submit while settings or locations are loading. |
| 2. Validate form | Validate name/email and mode-specific credentials, delivery phone/address, selected country/state, and Terms & Privacy acceptance. | Form validation passes and local guest cart has at least one line. | Show field/form feedback; do not call register or sign-in API. |
| 3. Create account or sign in | Call the auth API for the selected mode. Check HTTP result and response body; distinguish duplicate account from other failures. | Registration/sign-in initiation succeeds or existing-account handling explicitly sends the user to Login/OTP. | Keep Checkout data available; show backend error or route to the existing-account sign-in path. |
| 4. Verify OTP when configured | OTP page sends one verify request; resend uses its own endpoint. | Verification succeeds, a token is extracted, and protected customer-profile request succeeds. | Keep customer on OTP/Login path with one actionable error; failed resend does not clear entered digits or consume a new cooldown. |
| 5. Establish authenticated state | Persist provisional token, check `/api/auth/customer/profile`, then complete login state. Attempt guest-cart sync and refresh cart/wishlist data. | App recognizes a valid signed-in customer and checkout can continue. | Clear invalid provisional session and return to sign-in with explanation. |
| 6. Prepare server cart | Sync local lines idempotently; fetch current server cart with cache disabled. | Every intended guest line is acknowledged and server cart is non-empty. | Stop; preserve local cart for retry; do not submit address/order against an empty or unknown server cart. |
| 7. Resolve delivery address | Fetch saved addresses; match current form details or post a new address. Refetch after add to obtain its ID. | A valid address ID is recovered and stored in `selectedAddressData`. | Stop and ask to correct/retry address; do not call order creation without an ID. |
| 8. Confirm payment and create order | Customer selects a payment method and confirms Place Order. Submit address ID, payment method, currency, and COD/prepayment options as needed. | Backend returns an order response/identifier. | Stop duplicate taps; retain enough state to recover if an order was created but payment did not finish. |
| 9. Complete payment or recover pending order | Run the selected gateway/COD flow; persist order ID/order number for pending-order recovery. | Payment/order success is established by the existing order flow. | Keep the existing order available for payment retry or Order Details; avoid blindly creating a second order. |
| 10. Show order result | Route with order ID/number to Order Success; load the order and offer Order Details. | Existing order response screen resolves the order. | Show order lookup/recovery path; delivery status remains backend-managed. |

The controls against multiple submissions are complementary: Checkout prevents concurrent registration/order actions, OTP prevents concurrent verification, cart sync records an idempotent plan, and order creation has its own in-flight guard. A response timeout can still leave the outcome uncertain; the cart/address/order re-fetch checks are what reconcile state before retrying.

## 18. Error and log interpretation from this chat

| Reported symptom / evidence | What it indicates | Correct handling documented here |
| --- | --- | --- |
| Checkout showed “This email is already registered. Please login instead.” | The backend had already created the customer; trying registration again cannot verify that customer and returns duplicate-account HTTP 409. | Treat duplicate as existing-account state and use configured Login/OTP. Verify through `auth/verify-otp`, not another registration call. |
| OTP page appeared, but submitting the entered code returned the duplicate-email error | Registration and verification were conflated somewhere in the path, or a repeated registration request was triggered; the error is not an OTP mismatch response. | Register once, then call verify once. Keep OTP page Submit explicit and do not invoke registration on OTP submit/resend. |
| Earlier `error.txt` contains register 201 then register 409 requests and no `verify-otp` | That captured build/run did not demonstrate the corrected verification request. The repeated 409s are consistent with registering an already-created email again. | Capture a fresh log after installing the current build. Expect one register initiation and one verify request; verify resend separately if used. |
| Screenshot used email OTP, but form/request demanded phone as sign-in | UI placement/label and auth payload were incorrectly coupling delivery contact with email authentication. | Keep phone inside Delivery address. For email OTP/password auth, omit phone from auth requests; retain it for the address API. |
| Backend responds “Cart is empty” despite local product lines | The order endpoint reads the authenticated server cart, while the mobile guest cart is local until synced. | Sync with `/api/cart/manage`, fetch `/api/cart` without cache, and stop before order creation unless server cart has items. |
| Address add succeeds but Checkout cannot create order | Address-add response may not contain a usable address identifier. | Fetch addresses again, match the submitted values, recover `_id`/`id`, and block order creation if no address ID is found. |
| Startup says theme unavailable/loading and never reaches app | The root theme gate had hidden the Splash route that needed to fetch public settings/theme. | Splash now owns startup settings/theme resolution and provides Retry/Continue; no separate theme-only gate should block the routed app. |

Do not use old `log.txt` and current `public-settings` as though they were necessarily captured from one configuration. The old log showed `mobile_otp`; the read-only live settings check later showed `email_otp` with SMTP. Every reproduction should record the settings response and subsequent auth calls from the same app launch, with personal data and OTP values redacted.

## 19. Release handoff checklist

The code and API work is documented, but release confidence still requires a current controlled run. Capture the result of each item for the actual deployed store configuration:

1. Record `public-settings.auth_preference` and guest-checkout values from the same run; confirm the UI mode and CTA match them.
2. Verify email OTP with a new email: exactly one register request, one explicit verify request, profile validation, and return to the same Checkout with the cart intact.
3. Verify an existing email: no repeated account creation; correct configured sign-in flow; Checkout redirect retained after successful login.
4. Verify mobile OTP separately: number normalization/country code, correct mobile auth payload, verification, and prefill of the verified number as the delivery contact; also confirm a different delivery number can be entered.
5. Verify password mode: password/confirmation validation and visibility, registration, immediate login, then delivery phone only in the address API payload.
6. Confirm guest cart line quantities/variants on the server after sync; force a failed sync and verify local cart stays available and order creation is blocked.
7. Confirm address reuse and new-address creation both produce a resolvable address ID; test a missing/failed refetch and ensure order creation stops.
8. Exercise COD and each enabled online gateway; include COD secondary-prepayment configuration where the store uses it. Confirm pending-order retry does not create duplicate orders.
9. Confirm Order Success loads the created order, Order Details opens the same order, and any delivery status shown comes from the backend response.
10. Separately exercise guest-checkout enabled/disabled startup, returning onboarding behavior, logout, session expiry, settings unavailable/cache fallback, and direct protected-route attempts.
11. Run project formatting/analyzer/tests/build and Android/iOS device checks in the release environment. These checks were not run as part of this documentation update.

No backend credential, customer PII, OTP, or secret belongs in the handoff or captured evidence. Backend inspection remains read-only; use redacted request/response shapes and status codes when updating this report.

## 20. Checkout account-first sequencing update

**Date:** 2026-12-03
**Aim:** Make the guest checkout easier to finish by asking for authentication information first and collecting delivery information only after authentication succeeds. Preserve the agreed guest cart, account verification, address, payment, and explicit order-placement behavior.

**Reason for update:** Checkout previously placed account credentials and the complete delivery form inside one `Form`. Its single validation call blocked the OTP request until delivery phone, country, state, street, city, and postal code were entered. Those address fields are required to save an address for an order, but are not required to verify the customer's account. The long form also exposed payment options before account verification and did not make the existing-account path easy to find.

### Implementation report

#### Cart expectation setting

- Added guest-only copy beside the Cart total: guest shopping is available, but an account is needed to place an order.
- The existing Checkout button and route remain in place.

#### Account verification step

- Split the guest form into separate account and delivery forms with independent `GlobalKey<FormState>` keys.
- The account form validates only fields required by the configured auth mode:
  - Mobile OTP: name and a valid mobile number with country code.
  - Email OTP: name and a valid email address.
  - Password: name, email, password, and confirmation.
- Terms & Privacy acceptance remains before account registration.
- Delivery regions and address fields no longer block account registration or OTP. Loading countries in the background does not disable the account step.
- Added an existing-account **Sign in** action outside the registration-only UI. It remains available while registration settings load or when registration is unavailable.
- Payment methods are hidden until the guest is authenticated.

**Backend constraint:** The current registration contract requires a name when creating a new customer. Therefore, name remains in the account step. This is not delivery-address data. Phone-only OTP for an unregistered customer would require backend behavior that is not part of this client update.

#### OTP experience and return to Checkout

- OTP destination text masks the email or phone number so the customer can confirm where the code was sent without displaying the full contact value.
- When OTP was opened from Checkout, a **Wrong contact? Go back to edit** action returns to Checkout. The Checkout controller retains the entered account values.
- OTP still uses the explicit Submit action and existing separate resend endpoint. OTP verification does not place an order.

#### Delivery, payment, and order step

- After the authenticated session is validated, Checkout switches to the delivery form and shows the second progress step.
- Name and phone entered for mobile OTP remain available to prefill delivery contact. The customer may edit the delivery number after verification.
- When a mobile OTP account has no email, Checkout collects one in the delivery step because the current address API requires it. Email OTP/password customers reuse the email collected for authentication.
- Delivery form validation, country/state checks, and delivery phone validation happen when the customer selects **Place Order**.
- Before order creation, the client confirms guest-cart synchronization, saves or reuses the address and resolves its current ID, and requires a selected payment method.
- Address matching is refreshed from the current delivery form values on each attempt, so edited details do not silently reuse a previously cached address ID.
- The customer still explicitly places the order. Existing payment, pending-order recovery, and Order Success behavior continue downstream.

### Current guest journey

1. Cart explains that guest shopping is available and an account is needed to place an order.
2. Checkout shows the account step first. It validates only the active auth method's required fields: name plus mobile for mobile OTP; name plus email for email OTP; and name, email, password, and confirmation for password registration. Account Terms & Privacy consent remains in this step.
3. OTP identifies the masked email or phone destination. For Checkout OTP, the customer can return to edit the contact; the Checkout controller retains entered values. OTP remains an explicit Submit action, with resend handled separately.
4. After a valid session is confirmed and guest cart synchronization is attempted, Checkout returns to the delivery step. It preuses the entered name and phone where available. Mobile OTP customers provide an email at this stage if their account has none, because the current delivery-address API requires it. The customer can use a different delivery phone if needed.
5. Delivery fields, country/state, and address ID are validated/resolved when the customer explicitly places the order. The server cart must be ready, a valid delivery address ID must be available, and a payment option must be selected before order creation. OTP success does not place an order.

The guest Checkout view now has separate account and delivery forms and a two-step progress cue. Payment options are hidden until account verification completes. Existing-account sign-in remains available even if registration cannot be used. Cart, address, payment, order-recovery, and Order Success behavior remain downstream of authentication.

The registered route renders `CheckoutViews` from `lib/app/modules/checkout/views/checkout_views.dart`; `lib/app/modules/checkout/views/checkout_view.dart` is not the route selected by `Routes.CHECKOUT` in `app_pages.dart`.

### Files changed for this sequencing update

| File | Update |
| --- | --- |
| `lib/app/modules/cart/views/cart_view.dart` | Added the guest account requirement beside the total and Checkout action. |
| `lib/app/modules/checkout/views/checkout_views.dart` | Added account/delivery forms, auth-mode-specific account inputs, two-step progress, post-auth payment visibility, delivery-phone reuse, and an existing-account link that remains visible when registration is unavailable. |
| `lib/app/modules/checkout/controllers/checkout_controllers.dart` | Separated account and delivery validation; removed delivery-region gates from registration; validates delivery at order submission; resolves address IDs using current form values. |
| `lib/app/modules/auth/otp/view/otp_view.dart` | Added masked email/phone destination copy and a Checkout-specific return-to-edit action. |
| `GUEST_CHECKOUT_CLIENT_HANDOFF.md` | Recorded the aim, reason, implementation details, flow, constraints, and verification status. |

This section supersedes the earlier same-form sequencing described in sections 13, 14, and 17. Authentication modes and backend request contracts remain unchanged. No backend code or API was changed for this update.

### Verification status

The touched Dart files were formatted with the bundled Dart SDK and a scoped `git diff --check` passed. No tests, analyzer, build, or on-device guest checkout journey was run. Before release, verify mobile OTP, email OTP, password registration, sign-in when registration is unavailable, OTP failure/resend/edit, delivery validation after authentication, a changed delivery phone, guest-cart synchronization, address ID recovery, payment, and order creation with a controlled store/account.

## 21. Consolidated conversation report: Cart through Order Success

**Purpose:** This section consolidates the end-to-end flow analysis and the account-first Checkout implementation discussed in this conversation. Sections 1–19 preserve the earlier guest setting, startup, authentication, OTP API, cart synchronization, address, and release history. Section 20 records the implementation details of the latest sequence change. This section ties those details together into one current customer journey and records the findings that informed the change.

### What the flow review found

- The actual `Routes.CHECKOUT` page is `CheckoutViews` in `lib/app/modules/checkout/views/checkout_views.dart`. `lib/app/modules/checkout/views/checkout_view.dart` is another/older view and is not the page instantiated by that route. Review and future changes to the guest Checkout journey should start with the registered `CheckoutViews` route.
- The product capability is guest browsing and local cart building, followed by account creation or sign-in during Checkout. It is not anonymous order placement: the current address and order APIs require an authenticated customer, a saved address ID, and a populated server cart.
- Before the sequence update, the account and complete delivery form shared one `Form`. The registration action validated both together, so delivery phone/address/region fields blocked OTP even when they were not authentication inputs.
- Before the sequence update, payment methods appeared during the unauthenticated Checkout step, the screen had no visible guest progress cue, and the customer had no early account-needed notice in Cart. Existing-account sign-in was only discoverable through duplicate-account handling.
- The OTP view showed the full email when present but did not identify the destination for phone OTP. It also had no Checkout-specific prompt to return and edit the entered contact.
- The account and address fields differ by auth mode. A mobile OTP phone is both the authentication identifier and a useful delivery contact; email OTP/password use email for authentication, while delivery phone is still required later by the address API.
- The order and payment path already contains important recovery behavior: server-cart checks, address ID lookup/refetch, concurrent-submit guards, pending-order persistence, payment retry/Order Details, and distinct success/pending/failed payment copy. The sequencing update keeps these downstream safeguards in place.

### Current end-to-end guest journey

1. **Cart:** Guest items remain in the local cart. Cart now tells the customer that an account is required before an order can be placed. The customer can proceed to Checkout as a guest.
2. **Account step:** Checkout shows only the account fields for the active `auth_preference`, plus Terms & Privacy consent. Delivery address fields are not part of this form and country/state loading does not block this step. An existing customer can choose Sign in even if registration settings are unavailable.
3. **Registration/sign-in initiation:** For a new customer, the existing registration contract is used. For a recognized existing account, Checkout uses the configured sign-in path. The app continues to honor mobile OTP, email OTP, or email/password settings; this update does not replace those modes.
4. **OTP when configured:** OTP displays a masked destination. A Checkout-origin OTP has a return-to-edit action; returning keeps the Checkout controllers and entered values. Submit verifies explicitly and Resend calls its separate endpoint. OTP success does not create an order.
5. **Session and cart handoff:** The OTP controller validates the returned session against the customer profile, publishes authenticated state only after validation, attempts guest-cart synchronization, and navigates back to the requesting Checkout route. Checkout then refreshes authenticated cart/account state.
6. **Delivery step:** Checkout now reveals its delivery form after authentication. The customer provides required delivery contact/address fields. Mobile OTP reuses the entered phone as a prefill but permits a different delivery phone. If a mobile-auth profile has no email, the form asks for one here because the current address API requires it. Country/state remain region-API selections.
7. **Order readiness:** On Place Order, Checkout validates delivery fields and country/state, synchronizes and refreshes the server cart, saves or reuses the address, and resolves a valid current address ID. It stops if a required check fails.
8. **Payment and order creation:** The authenticated customer selects a payment option and explicitly confirms placement. The existing COD confirmation/prepayment and online gateway paths run after validation. The order request uses the backend address ID and server cart; a local-only cart is insufficient.
9. **Payment recovery and result:** If an order exists but gateway payment is cancelled or fails, Checkout retains the pending order and offers retry or Order Details instead of blindly creating another order. When the order flow routes to Order Success/Order Update, that screen loads the order and distinguishes confirmed, pending, and failed payment states.

### Account and delivery field matrix

| Auth mode | New customer before OTP/registration | Existing customer sign-in | After authentication, for delivery/order |
| --- | --- | --- | --- |
| `mobile_otp` | Name, mobile/country code, and account consent. Name remains because the current registration contract requires it. | Mobile/country code; name and delivery fields are not registration prerequisites. | Email if absent from the account, delivery phone (prefilled from the verified number but editable), country, street, optional landmark, state, city, postal code. |
| `email_otp` | Name, email, and account consent. | Email; name and delivery fields are not sign-in prerequisites. | Delivery phone, country, street, optional landmark, state, city, postal code. The auth email is reused. |
| `password` | Name, email, password, confirmation, and account consent; account is created and signed in through the existing password flow. | Email and password; name and delivery fields are not sign-in prerequisites. | Delivery phone, country, street, optional landmark, state, city, postal code. The auth email is reused. |

The current backend contract remains a hard boundary: customer registration requires a name; address creation requires name, email, mobile, street, city, state, country, and postal code; order creation requires authentication, an address ID, and a server cart. Getting to OTP with only a phone for a brand-new account would require backend support not added here.

### Complete change inventory from the sequencing implementation

| File | Change made in this conversation |
| --- | --- |
| `lib/app/modules/cart/views/cart_view.dart` | Added account-needed disclosure beside the guest cart total while keeping the existing Checkout button/route. |
| `lib/app/modules/checkout/views/checkout_views.dart` | Split guest account and delivery forms; made account inputs auth-mode-specific; moved delivery phone/address/region fields after authentication; reused mobile OTP phone as editable delivery contact; added progress, hid payment choices until authentication, and added an existing-account Sign in action outside the registration-only state. |
| `lib/app/modules/checkout/controllers/checkout_controllers.dart` | Added separate account/delivery form keys and delivery-attempt state; removed delivery region/address checks from account registration; validates delivery at order submission; re-resolves the address from current form values instead of trusting a stale cached address ID. Existing cart/account guards remain. |
| `lib/app/modules/auth/otp/view/otp_view.dart` | Masks email and phone destinations and adds a Checkout-specific return-to-edit action. Existing explicit Submit and separate resend behavior remain. |
| `GUEST_CHECKOUT_CLIENT_HANDOFF.md` | Added the aim/reason and implementation record in sections 20–21; updated the phone-placement decision and mobile OTP release checklist to match the new flow. |

No Order Success, payment gateway, auth provider, or backend endpoint was changed as part of this sequencing update. Their behavior was traced and is documented above as existing downstream flow. Earlier auth/settings/OTP fixes are recorded in sections 1–19 and must not be attributed to the latest form-sequencing change.

### Reviewed but not changed in this sequencing update

- Address autofill, postal-code keyboard/localization, and country-default behavior were identified as possible later form improvements. The current region picker and India default were not changed.
- The Order Success/Order Update screen already separates payment-confirmed, pending, failed, and COD states and warns about duplicate payment. Suggested follow-up polish—such as a more prominent order-reference copy action and delivery-contact reassurance—was not implemented here.
- Payment gateway behavior and total/fee calculation were not changed. Existing payment selection, COD confirmation/prepayment, online gateways, and pending-order recovery remain as documented in earlier sections.
- The mobile registration/login OTP initiation contract was not changed or live-tested. Its register-then-login-code sequence follows the existing client/backend contract described earlier in this handoff.

### Verification and remaining release work

- Dart formatting completed for the four changed Dart files using the bundled Dart SDK.
- Scoped `git diff --check` passed for the updated handoff and changed Dart files.
- No tests, analyzer, build, live registration, address write, order write, or device journey was run.
- Release validation still needs fresh runs for each auth mode, an existing customer, OTP edit/resend/failure, unavailable registration, post-auth delivery validation, edited delivery phone, failed/successful cart sync, address ID recovery, COD/online payment, pending-payment retry, and Order Success details. Capture logs from the same settings/auth configuration and redact PII and OTP values.

## 22. Updated disabled guest-checkout experience

**Date:** 2026-12-03
**Decision:** The customer requested that `guest_checkout.enabled: false` no longer lock unauthenticated customers out of the storefront. This section supersedes the earlier login-first entry policy in sections 2, 5, 6, and 7.

- Guests may browse the storefront and use the local cart regardless of the setting. First launch may still show Onboarding; completing it enters the storefront. Returning unauthenticated launches enter the storefront directly.
- Cart opens Checkout for guests regardless of the setting. When guest checkout is disabled, Checkout presents a sign-in prompt; address and order placement require an authenticated session. The sign-in action preserves Checkout as the return destination, and leaving Login returns to the prior Checkout screen.
- When guest checkout is enabled, the existing guest registration, delivery, cart synchronization, and order flow remains available.
- Logout and session expiry return customers to the storefront as guests regardless of the setting. The setting now governs the checkout path only.
- `lib/app/modules/checkout/views/checkout_views.dart` is the Checkout screen registered in `app_pages.dart`. `checkout_view.dart` is not the currently routed screen.

The implementation updates the global route behavior, Splash, both onboarding completion paths, logout/session expiry, Cart, Login's ability to leave back to browsing, and Checkout. The setting remains client-side UX configuration; backend order authorization remains authoritative.

## 23. Account-route guard and route audit

**Date:** 2026-12-03
**Reason:** Removing the old global login-first guard made storefront routes available to guests, but also exposed account-only destinations to unauthenticated navigation. These routes now redirect through Login before their bindings can request customer data.

- Address list/form, order history/details/success, support tickets/details, and My Reviews require a persisted login flag plus a non-empty customer access token. Login keeps these account destinations as its return target.
- Guest-triggered navigation that carries arguments uses `AuthNavigation`, so order IDs, ticket IDs, selected-address mode, and address edit data survive Login/OTP and return to the requested screen.
- Checkout, Cart, storefront browsing, and Wishlist remain accessible to guests. The Profile tab has its own guest UI. Add Profile remains available to the password-recovery completion flow.
- Removed a duplicate `ADDRESS_FORM` route registration that mapped to `AddressListView`; the remaining route maps to `AddressFormView`.
- `RequireCustomerAuthMiddleware` is a client navigation guard only. Customer APIs must continue enforcing their own authorization.

The focused middleware tests cover guest redirect, return arguments, authenticated access, public Checkout/Wishlist routes, and the single Address Form route. The full Flutter test suite passed after this update. No on-device route journey, login, support-ticket write, address write, or order API operation was performed.
