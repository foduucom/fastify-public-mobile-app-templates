# Agent handoff: Guest shopping, checkout, and configurable customer auth

## Commit covered

- **Commit:** `a30c8c13` (`Improved guest shopping and checkout, including returning customers to checkout after sign-in...`)
- **Date:** 2026-12-01
- **Scope:** 20 files across app startup/session handling, authentication, cart and checkout, a product card, and diagnostic logs.

This note describes the intent and implementation in that commit so a follow-up coding agent can continue the work with the same product goal in mind.

### Repository snapshot and scope update

- This handoff began as documentation for `a30c8c13`; later related commits are also present, including `c06212de` and current checkout `ac60f76d` (use `git log` for exact commit subjects and ordering).
- This file now also records continuation work completed through **2026-12-02**, including support, wishlist, notifications, recently viewed, product purchase/reviews, and invoice download.
- The current checkout has a local, uncommitted invoice client change matching a backend route confirmed by read-only inspection. Runtime download has not yet been confirmed.
- The project Git root is `/Users/flutterdev/Desktop/fastify-public-mobile-app-templates`; this handoff is saved at that root.

## Product goal

Let shoppers browse the store as guests, keep a guest's path through the cart and checkout intact, and ask them to authenticate only when the protected checkout action requires it. After successful authentication, return them to the checkout flow they started instead of dropping them at Home. The app's customer login and registration UI should follow the store's current public authentication settings, including email OTP, mobile OTP, and email/password modes.

The intended customer journey is:

1. A first-time shopper completes onboarding and lands on the main app without being forced to log in.
2. The shopper can browse and add items to a guest cart.
3. From the cart, the shopper can enter Checkout and review the order.
4. Checkout explains that sign-in is needed for delivery address and order placement, and provides a sign-in/register action.
5. Authentication uses the current backend-selected method. On success, local guest cart data is synced, account data is refreshed, and the shopper returns to Checkout.
6. A returning guest who has already completed onboarding opens Home directly. Session expiry or logout returns the shopper to guest browsing.

### Why this work matters

The previous flow treated authentication as an entry requirement for shopping. That creates friction before a customer has selected anything and breaks the buying journey when a guest reaches checkout. The commit changes the boundary: browsing and cart review are guest-capable, while delivery-address selection and order placement remain authenticated actions. Authentication is therefore a step inside the checkout journey, and the app must preserve the shopper's cart and intended destination while that step happens.

This is also a store-configuration concern. The customer app can be deployed for stores with different auth providers and methods, so a screen must not assume email OTP is always enabled. It asks the public-settings endpoint for current settings when auth screens open, then renders the supported method. If auth is unavailable, the customer sees an explicit state instead of a stale or unusable form.

### Broader product goal

The larger goal is to make the native mobile storefront feel as capable and predictable as the parent store and leading large-marketplace apps, using the materials and APIs already available to this app. Prioritize correct cart/order state, security, and reliable recovery before visual polish. Guests should be able to discover products, retain shopping intent, and understand checkout requirements; authenticated customers should be able to finish checkout, track orders, contact support, and retrieve valid documents without losing their place. Match parent-store configuration where the backend exposes it. Do not invent unsupported backend capabilities or claim parity that has not been checked on-device.

## Desired behavior and acceptance criteria

Use these criteria when continuing the work or reviewing a follow-up implementation:

- An unauthenticated first-time install sees onboarding. Completing onboarding leads to Home without an intervening login requirement.
- An unauthenticated returning install goes straight to Home, including when fetching remote settings fails.
- A guest can browse products, add/remove items, open the cart, and navigate from the cart to Checkout while retaining the guest cart.
- Checkout for a guest clearly presents the sign-in requirement for address/order actions. It must not expose payment/order processing as an available guest action.
- A signed-in customer's checkout continues to show address selection and the existing payment/order flow.
- Starting login or registration from Checkout carries the Checkout destination through every applicable screen, including OTP. Successful auth returns to Checkout and refreshes the signed-in cart, address list, and payment options.
- Auth screens do not expose a stale form while public settings are loading. A disabled or unsupported customer-auth configuration is communicated and submission is blocked.
- If a session expires or the customer logs out, account credentials are cleared and browsing resumes in guest mode. Local guest-cart contents should remain available.
- Login/registration behavior matches the server's current auth preference; unsupported or unavailable auth configurations must fail visibly and safely.

## Detailed flow walkthrough

### App launch and onboarding

`main.dart` makes the initial-route decision from local storage before `runApp`: `isLogin` or `isIntroViewed` selects BottomBar, and otherwise Onboarding. The splash controller repeats the returning-user/returning-guest decision after startup work and uses the same rule in its error path. Intro and onboarding completion both mark onboarding complete and route to BottomBar. This makes the local onboarding flag the durable signal that a guest has already entered the store.

### Guest cart and checkout entry

The cart checkout tap branches on `AuthDetails.isUserLogin()`. Signed-in users keep the existing address-list behavior. Guests open Checkout directly. The Checkout address widget reacts to `AuthDetails.loggedIn`: guests see a sign-in card; authenticated users see the existing address UI. The order button similarly reacts to login state and cart emptiness. `processOrder()` checks auth again before any order work as a defense in depth guard.

### Checkout authentication and return

`openLoginForCheckout()` chooses `Routes.MOBILELOGIN` when `isOtpLogin` is enabled, otherwise `Routes.LOGIN`, and attaches `redirectRoute: Routes.CHECKOUT`. Login reads optional `redirectRoute`/`redirectArgs` from `Get.arguments`. Its OTP navigation includes these fields. The registration screen receives the same arguments from Login; OTP registration and mobile login OTP also preserve them. On OTP success, `_navigateAfterLogin()` removes OTP/login/mobile-login/register pages from the route stack, then opens the requested route if it is not already current. With no redirect destination, the fallback is BottomBar.

After `AuthDetails.loggedIn` becomes true, the existing Checkout controller listens for the transition. It makes sure an `AddressListController` exists, attaches address listeners, refreshes addresses, reloads the selected address, fetches the latest cart from the server, and fetches payment options again. OTP completion separately syncs the local guest cart to the server, fetches the cart, and refreshes the wishlist if its service is registered.

### Auth method resolution and form states

Login and registration invoke `AuthSettingsHelper.refreshFromBackend()` during controller initialization. That helper bypasses cache for `public-settings`, applies the response through `AppConfig`, writes the normalized `auth_preference`, and then evaluates availability. Controllers expose `authSettingsReady` and `customerAuthAvailable`; the views use them for loading, disabled/unavailable, and normal form states. The controllers also check these flags before accepting submit actions.

The selected method controls whether the customer supplies email OTP, mobile OTP, or email plus password. Registration branches by method: email OTP creates/starts registration and navigates to OTP; mobile OTP registers with the phone payload then asks the login endpoint to send an OTP; password registration sends name, email, and password, then navigates to Login. Redirect arguments accompany the OTP or Login transition where applicable.

### Expired session and logout

On expiration, `SessionService` captures the user ID for push unsubscribe, clears local auth session data, unsubscribes in the background, sets a guest-mode notice, and routes to BottomBar only if the current route is not already there. Logout follows the same guest-first destination. The goal is to remove authenticated state without turning a transient session event into a forced login wall.

## Changes made

### 1. Guest-first startup and session behavior

- `lib/main.dart` now chooses BottomBar/Home as the initial route for an authenticated user **or** a user whose onboarding flag is already set. First-time unauthenticated users still see onboarding.
- The post-launch session validation path no longer redirects an expired session to a login route. `SessionService` clears local session state and displays a guest-mode notice while leaving the shopper in the app (routing to BottomBar if needed).
- `BottombarController.logout()` clears the local session, unsubscribes push notifications in the background, and routes to BottomBar so a signed-out customer can continue browsing.
- Intro and onboarding completion now both route to BottomBar instead of selecting a login screen.
- The splash fallback applies the same returning-guest rule when the public settings request fails.

**Reason:** persisted onboarding status distinguishes a returning guest from a first-time visitor. Persisted login status continues to support existing signed-in users, but no longer determines whether someone can enter the storefront.

### 2. Cart-to-checkout access for guests

- The cart's checkout action now opens Checkout for guests instead of showing the previous sign-in bottom sheet.
- Checkout's address section renders a guest sign-in card with a clear explanation that sign-in is needed to choose a delivery address and place the order.
- The checkout action is labeled `Sign In to Place Order` for guests and `Pay Now` for signed-in users. Empty-cart behavior remains separate.
- `processOrder()` has a controller-side auth guard as well, so order processing cannot proceed for a guest even if called without the view's button flow.

**Reason:** guests should be able to inspect their order and understand the next required step before account creation/sign-in. The controller guard prevents the UI condition from being the only protection around order processing.

### 3. Preserve the caller's route through authentication

- Checkout opens the configured login route with `redirectRoute: Routes.CHECKOUT`.
- Login stores optional `redirectRoute` and `redirectArgs`, passes them through to OTP, and the registration link also carries the incoming arguments.
- Registration passes redirect data through to the OTP flow (and the sign-in transition from registration retains incoming arguments).
- OTP success now returns to the requested route when one was supplied; otherwise it retains the previous behavior of returning to BottomBar.
- `cart_auth_bottom_sheet.dart` also accepts optional redirect information and passes it to Login, preserving compatibility for callers that still use the sheet.

**Reason:** routing to Home after login would discard the intent that caused the customer to authenticate. The optional arguments allow non-checkout callers to retain their own destination too.

### 4. Refresh and apply backend authentication settings

- `AuthSettingsHelper.refreshFromBackend()` requests `public-settings` without cache, applies the returned settings through `AppConfig`, persists the normalized `auth_preference`, and reports whether customer auth is available based on supported method and provider/customer-auth readiness flags.
- Login and registration refresh settings when their controllers initialize. Their views show a loading indicator while the settings load, and a message when customer authentication is unavailable. Submission is guarded while settings are loading or unavailable.
- Login email validation trims input and is now attached to the email field.
- Auth preference fallback behavior was adjusted: explicit auth method is preferred; legacy flags are used when the method is absent, with mobile OTP and password considered before email OTP. The email OTP flag now defaults to disabled when absent.

**Reason:** settings may change server-side after app installation. Reading a cached preference can render a method the store has since disabled, so the auth forms force a fresh public-settings request before allowing submission.

### 5. Registration supports the selected method

- The registration controller and view now include mobile and password inputs in addition to name/email, and dynamically select the relevant fields from the resolved auth method.
- Mobile OTP registration validates a 10-digit number, calls the registration endpoint, then requests the login OTP using the mobile/country-code payload.
- Email OTP uses the registration endpoint and advances to OTP verification.
- Email/password registration includes a password (minimum six characters), creates the account, then routes to Login with a success message.
- Name validation now requires at least three characters and permits only ASCII letters and spaces. Existing terms checkbox state and controller cleanup remain handled by the controller.
- `RegisterProvider` adds a generic `registerCustomer(payload)` method and a `requestLoginOtp(payload)` helper while retaining the existing email OTP method.

**Reason:** registration must use the same store-level auth choice as login, and phone/password registration require different request payloads and subsequent screen flows.

### 6. Post-login data hydration

- OTP success still syncs the local guest cart to the server and fetches the latest cart.
- If the wishlist service is registered, OTP success fetches the account wishlist too.
- Checkout observes the logged-in state. After sign-in it ensures an address controller is available, refreshes addresses, reloads the selected address and cart, and refreshes payment options.

**Reason:** checkout may have been initialized as a guest, before the account's server-backed cart and addresses were available. Refreshing after login makes the same Checkout screen usable with the authenticated account state.

### 7. Small UI and diagnostic-file changes

- The trending product card's `View Product` label is wrapped in `Flexible` with one-line ellipsis handling to avoid overflow in narrow layouts.
- `error.txt` and `log.txt` have large portions of diagnostic output removed/reduced. They remain tracked files; this is log cleanup rather than application behavior.

## Auth parity investigation: mobile versus parent storefront (2026-12-01)

### User-visible goal

The mobile Login screen must use the same customer authentication method that the parent storefront actually renders for the same store. The admin offers one selected method at a time:

| Saved method | Expected customer login |
| --- | --- |
| `mobile_otp` | Phone number + OTP |
| `email_otp` | Email + OTP |
| `email_password` | Email + password |

The setting must stay dynamic. Do not hardcode Email + OTP or Email + Password to make one screenshot match; stores can select any of the three methods.

### Investigation evidence

- The user-provided `error.txt` records `GET https://foduu-electro.foduu.store/api/public-settings` returning HTTP 200 and the app resolving the method to `otp`. The mobile screen consequently showed Email + OTP.
- A read-only query of the backend's primary MongoDB showed the store `foduu-electro.foduu.store` has website ID `6ae338853500ddd171f4eaf8`. Its `store_settings` row for `auth_preference` had `auth_method: "email_password"`, `email_password: true`, `email_otp: false`, `mobile_otp: false`, and `updated_at: 2026-12-01T05:46:07.916Z`. `is_enabled` on that row was false; the inspected storefront and public-settings code still consume the `value` object.
- The live storefront root HTML contained `customerLoginForm`, an email identifier field, and `loginPassword`. This corresponds to Email + Password and agrees with the saved database value.
- Thus the app did not merely render the wrong widget for a correct setting: its public-settings request supplied an older auth method than the current website setting.

#### How to interpret the two diagnostic files

- `log.txt` is an older sample of the public-settings response and shows `mobile_otp` with WhatsApp Cloud API. It explains the earlier Phone + OTP screenshot, but it is not evidence of the current saved preference.
- The later `error.txt` capture shows repeated successful public-settings requests (`200`) and the app's diagnostic `resolved ... otp`. The word `otp` in this diagnostic is the app's normalized internal name for `email_otp`; it does not mean mobile OTP.
- The screenshot paired with that capture shows an email field and Send OTP, which is consistent with the app's `otp` result. The parent storefront screenshot shows email plus password.
- The read-only database snapshot taken after that mismatch showed the current saved setting was `email_password`. This distinguishes a stale/wrong settings payload from a Flutter widget rendering bug. The app renders the method it resolves; it was resolving an old server-cached value.

The screenshots changed over the conversation because the store setting was changed over time. Always compare an app log, database value, and storefront capture from the same approximate time. Do not use the older `log.txt` phone response to infer the current setting.

### End-to-end settings contract

There are three separate operations that all need to agree:

1. **Admin save:** the owner settings handler accepts exactly `email_otp`, `email_password`, or `mobile_otp`. It writes `auth_method`, mutually exclusive boolean flags, and the chosen `provider` to the store's `auth_preference` setting.
2. **Public API:** the mobile app calls `GET /api/public-settings`. The endpoint returns the `website_settings` object prepared by frontend settings middleware, including `storeSettings.auth_preference`. `BasicProvider.getRequest(useCache: false)` only bypasses the mobile app's local response cache. It does not force backend `CacheHelper` to skip Redis.
3. **Parent storefront render:** storefront context loads the store setting and derives `auth_input_type` plus `auth_validation_type`. The login markup then chooses email versus mobile and OTP versus password. For the captured storefront, the rendered login modal had an email input and password input.

Expected method matrix:

| `auth_method` | Identifier field | Validation field/action | Login request branch |
| --- | --- | --- | --- |
| `mobile_otp` | Phone (`mobile`, `country_code`) | OTP; send code | Backend selects SMS/WhatsApp delivery using saved provider |
| `email_otp` | Email | OTP; send code | Backend sends email OTP |
| `email_password` | Email | Password; sign in | Backend checks the saved password |

The public API call and storefront page use the same underlying store setting, but they travel through different middleware/cache contexts. A difference in their rendered method therefore points to stale or incorrectly scoped settings, not a reason to hardcode one method in Flutter.

### Backend cache diagnosis

Backend source inspection found a likely cache-key defect explaining the stale API response:

1. `apiKeyCheckContext` calls `checkApiToken()` and assigns its return value to `request.website`.
2. `checkApiToken()` returns boolean `true` after validating the key; it does not return the website object.
3. `CacheHelper.getContext()` treats any truthy `request.website` as an owner website and reads `request.website.domain_name`. For boolean `true`, that domain is missing, so `website_settings` can be cached under the shared key `owner:undefined:website_settings`.
4. The admin save path sets a real website object and invalidates domain-specific owner/customer keys. That does not reliably invalidate the undefined-domain key.

This defect is in the backend repository, which was available to this agent for read-only inspection only. No backend files or database values were modified.

#### Request/cache path in more detail

For an API request, domain context first resolves `currentWebsite` from the `Host` (`foduu-electro.foduu.store`) and sets `websiteId`. The API-key middleware verifies the key against that website ID. Its handler then assigns the boolean result of `checkApiToken()` to `request.website`. Later, `frontendSettingContext` asks `CacheHelper.remember("website_settings", ...)` for the store settings.

`CacheHelper.getContext()` checks whether `request.website` is truthy before checking `currentWebsite`. Because boolean `true` is truthy, it selects owner context and reads `request.website.domain_name`, which evaluates to no domain. The generated cache key is therefore effectively `owner:undefined:website_settings`, shared by API requests instead of scoped to `foduu-electro.foduu.store`.

The owner admin save path is different: `upsertSetting()` replaces `request.website` with the real website document (including domain), persists the setting, and calls `CacheHelper.forget("website_settings", request)`. That invalidates domain-specific owner and customer keys, but cannot infer and delete the malformed `owner:undefined:website_settings` entry. Thus:

- the database can hold the new `email_password` selection;
- the storefront can render it from its customer-domain settings context;
- public-settings can still return an older cached `email_otp` value;
- turning off the mobile client's own cache does not repair the server Redis entry.

The diagnosis is strongly supported by the code path and observed values. The stale Redis key itself was not inspected directly, and the backend patch was not deployed because access was read-only.

### Mobile workaround currently implemented

`lib/app/modules/auth/auth_settings_helper.dart` now:

- Requests `public-settings` without using the app's local API cache and applies the response through `AppConfig`.
- Fetches the store root HTML and inspects the rendered `customerLoginForm` as a customer would see it.
- Resolves the input from the rendered input's `name` (`mobile` or email) and resolves password versus OTP from the presence of `loginPassword`/password input.
- Prefers the rendered storefront mode over a conflicting public-settings response, then persists the resolved method and mutually exclusive flags under `auth_preference` for existing storage readers.
- Shows the auth-unavailable state when the page contains `Customer Logins Disabled`. If the storefront HTML cannot be fetched or parsed, it falls back to the public-settings method.

Mode detection details:

- It requests `https://<configured store domain>/` with an 8/10-second bounded HTTP timeout (currently 10 seconds).
- It searches the rendered page for `id="customerLoginForm"`, takes that form's markup, and detects `name="mobile"` for phone mode.
- Otherwise, an input with `id="loginPassword"` or `name="password"` means email/password; an email identifier without a password means email OTP.
- It maps the detected mode back to canonical API/storage values (`mobile_otp`, `email_otp`, `email_password`) and updates all three booleans so older storage-based readers see one consistent selection.
- Login and registration use the returned `AuthPreferenceRefreshResult` directly for the current screen, rather than relying solely on a later read from GetStorage. The storage value is still updated for compatibility with other code.

The storefront root HTML was checked read-only and contained this exact form shape for the captured password configuration: `customerLoginForm`, email `name`, and `loginPassword`. This confirms the parser against the current page. Other themes may have different form IDs; if so, add a specific supported selector only after inspecting that theme's rendered markup. Do not silently guess a mode when a page is fetched successfully but has an unrecognized form.

Login and registration already call this helper before allowing the user to submit. The login controller logs the selected mode (`storefront/public-settings`) to make future mismatches easier to diagnose.

This is a client-side compatibility bridge, not the ideal permanent architecture. It downloads and parses the storefront HTML when an auth screen refreshes settings, so it depends on the current form IDs/markup and adds a network request (up to a 10-second timeout). Keep the parser narrow and remove it after the backend cache identity is fixed and verified.

The bridge currently downloads a relatively large homepage document (the inspected response was about 962 KB). That is additional latency and data usage each time the auth settings refreshes. Consider a proper, tenant-scoped, uncached or versioned settings endpoint as the permanent solution. Do not optimize away the comparison until the API/cache defect has been fixed; doing so would reintroduce the reported mismatch.

### Recommended permanent backend correction

In the backend, do not use a boolean as `request.website`. Preserve the resolved `currentWebsite` object after API-key validation, or leave the owner-only property unset for customer API requests. In `CacheHelper.getContext()`, consider `request.website` an owner context only when it is a website object with a non-empty `domain_name`; otherwise use `currentWebsite` and its domain. Clear the old `owner:undefined:website_settings` Redis entry after deployment so an already-cached stale value cannot survive until TTL expiry. Then confirm admin saves invalidate the exact settings cache key used by both the storefront and public-settings endpoint.

Suggested backend regression checks after the owner grants write access:

1. Save each of the three auth methods in admin.
2. Read the Mongo `store_settings` row and confirm `auth_method`, flags, and provider match the selection.
3. Request `/api/public-settings` with the store's API key and confirm `storeSettings.auth_preference` matches the database.
4. Load the storefront with a cold cache and confirm the rendered field/action matches.
5. Save a different method and repeat without waiting for Redis TTL; both the storefront and API must reflect it immediately.
6. Repeat on a second website to confirm settings are tenant-scoped and no method leaks across domains.
7. After the fix, remove the mobile HTML parsing workaround only after both sources agree across all methods and stores.

### Build and follow-up

- `flutter build apk --debug` completed successfully on 2026-12-01 and produced `build/app/outputs/flutter-apk/app-debug.apk`.
- The APK was built after the storefront-mode fallback was added. It was not installed on a device, so the rendered login screen was not runtime-confirmed in this session.
- `error.txt` in the workspace is an earlier capture from before the final storefront fallback; it still shows the stale API method `otp` and does not contain the new storefront resolution result.
- Backend remains read-only; the permanent cache correction above has not been applied.

## Main files to inspect

| Area | Files |
| --- | --- |
| Startup, onboarding, guest session | `lib/main.dart`, `lib/app/modules/splashscreen/controller/splash_screen_controller.dart`, `lib/app/modules/intro/controllers/intro_controller.dart`, `lib/app/modules/onboarding/controllers/onboarding_controller.dart`, `lib/app/data/services/session_service.dart`, `lib/app/modules/bottomar/controllers/bottombar_controller.dart` |
| Auth settings and login | `lib/app/modules/auth/auth_settings_helper.dart`, `lib/app/modules/auth/login/controllers/login_controller.dart`, `lib/app/modules/auth/login/views/login_view.dart` |
| Registration | `lib/app/modules/auth/register/controllers/register_controller.dart`, `lib/app/modules/auth/register/provider/register_provider.dart`, `lib/app/modules/auth/register/views/register_view.dart` |
| OTP and return navigation | `lib/app/modules/auth/otp/controller.dart/otp_controller.dart`, `lib/components/cart_auth_bottom_sheet.dart` |
| Cart and checkout | `lib/app/modules/cart/views/cart_view.dart`, `lib/app/modules/checkout/controllers/checkout_controllers.dart`, `lib/app/modules/checkout/views/checkout_views.dart` |
| Product card and log files | `lib/components/home_component/home_products.dart`, `log.txt`, `error.txt` |

## Important implementation assumptions and areas to verify

The commit establishes the flow, but backend and navigation behavior should be checked before extending it:

1. **Registration API contracts:** Confirm the exact payload and response for email OTP, mobile registration, mobile login OTP, and email/password registration. In particular, verify whether a successful password registration should route to Login or can return an authenticated session directly.
2. **Authentication setting semantics:** Verify `customer_auth_allowed`, `provider_ready`, `auth_preference.auth_method`, and legacy boolean values against real public-settings responses. Current UI treats a missing/unsupported method as unavailable after refresh.
3. **Phone validation and country codes:** Registration currently accepts exactly 10 digits and defaults the dialing code to India (`91`); confirm this matches the stores and supported regions. The UI uses `IntlPhoneField`, whose normalized number/country code should be checked against backend expectations.
4. **Redirect stack behavior:** Exercise checkout sign-in for every login mode, registration, OTP, and back-navigation path. `_navigateAfterLogin()` unwinds auth routes and opens the requested route; verify it preserves a single Checkout instance and any required route arguments.
5. **Checkout reactive listeners:** `_attachAddressListeners()` can be called during initial load and again after login. Check for duplicate `ever` workers and dispose them if needed. Also verify `AddressListController.refreshAddresses()` and `CartService.fetchCart()` behave correctly for guest-to-user transitions.
6. **Guest cart merge behavior:** Validate duplicate products, quantities, unavailable items, and server merge failures during `syncLocalCartToServer()`. Ensure a failure does not make the cart disappear or falsely imply that it synced.
7. **Auth preference defaults:** The changed fallback ordering/default can alter legacy stores whose settings omit fields. Test all supported combinations and confirm expected method precedence.
8. **Name validation:** The ASCII-only name pattern rejects accented and non-Latin names. Consider using a more inclusive validation rule if the customer base requires it.
9. **Session expiry routing:** Confirm that an expired session clears all credentials/account-only state while retaining local guest cart data, and that the notice appears once without disrupting the active route.
10. **Diagnostics:** The log text files were reduced substantially. If they are expected to contain runtime logs in the repository, confirm whether they should be tracked or ignored separately.

## Suggested next steps for a follow-up agent

1. With backend write access, correct the API request website context/cache identity and clear `owner:undefined:website_settings`.
2. Verify admin save → database row → `/api/public-settings` → storefront render for all three auth methods and at least two tenant domains.
3. Install the debug APK and verify the mobile screen follows the storefront for email OTP, email/password, and mobile OTP. Capture the new `Login auth settings resolved from storefront/public-settings` message from `error.txt`.
4. Once API and storefront settings agree after admin changes, remove the homepage HTML parser and consume a correctly tenant-scoped API setting only.
5. Walk the shopper journey end-to-end: fresh install, returning guest, guest cart, checkout sign-in, registration, OTP completion, address selection, and order placement.
6. Review route stack handling and GetX worker lifetimes for duplicate listeners or stale controllers.
7. Add focused automated coverage for auth-method selection, guest route selection, redirect preservation, and guest cart synchronization where the project's existing test setup supports it.
8. Review the ASCII name rule and ten-digit mobile assumption against supported locales.

## Verification status

The guest-checkout flow described above was not runtime-verified in this session. For the auth parity follow-up, `flutter build apk --debug` succeeded and `git diff --check` passed, but the APK was not installed and the screen was not verified on-device. The backend cache diagnosis is based on read-only source inspection plus the current database value and app log evidence; no backend fix has been deployed. A follow-up agent should first apply the backend cache correction with appropriate write access, then validate all three auth methods on both storefront and mobile and remove the HTML parsing bridge once the API consistently returns the current setting.

---

## Conversation continuation: implementation record (2026-12-02)

This section supplements the original guest-checkout handoff. It records the work discussed and implemented in the later part of the conversation. It is not a claim that the full app, all parent-store parity, or backend behavior has passed end-to-end verification.

### Additional work completed

#### 1. Support tickets and replies

The support section was hardened for retry and partial-failure behavior:

- Ticket lists retain existing data when refresh fails, represent load failure separately from an empty result, and provide retry/stale-data feedback.
- Ticket create/close flows check for a usable response. Close actions update the intended ticket, guard repeat taps, and are hidden where the ticket is closed/resolved or the API says replies are unavailable.
- Ticket detail/reply loading has explicit failure/retry handling. Replies are not enabled until ticket details load; failed sends preserve the draft and send state reacts to typing.
- Attachment URL normalization prefers resolved URLs, upgrades same-store HTTP links to HTTPS, and rejects other insecure HTTP links.

Primary files: `lib/app/modules/support_ticket/controllers/support_ticket_controller.dart`, `lib/app/modules/support_ticket/views/support_ticket_view.dart`, `lib/app/modules/support_ticket_details/controllers/support_ticket_details_controller.dart`, `lib/app/modules/support_ticket_details/views/support_ticket_details_view.dart`, and `lib/app/modules/support_ticket_details/widgets/chat_attachment_widget.dart`.

Runtime contract for ticket API response shapes, upload limits, attachment authorization, and close semantics remains to be verified against backend/API behavior.

#### 2. Wishlist and saved products

- Wishlist remove actions in both list and grid views now use a common optimistic client flow, prevent duplicate removal for the same item, and restore the removed item if the API write fails.
- Add/remove responses that contain a success message instead of a canonical list trigger a refresh so the UI can reconcile with server state.
- Existing guest behavior remains a sign-in prompt; this work did not add a guest-persistent wishlist.

Primary files: `lib/core/services/wishlistService.dart`, `lib/app/modules/wishlist/controllers/wishlist_controller.dart`, and `lib/app/modules/wishlist/views/wishlist_view.dart`.

The backend's exact add/remove response contract and live failure behavior were not runtime-tested.

#### 3. Notifications

- Replaced a hardcoded sample notification screen with a feed sourced from persisted local push notifications.
- The feed groups items by day, distinguishes unread notifications, supports marking one/all as read, and has an empty state and pull-to-refresh backed by local storage.
- Failed notification sync attempts remain pending instead of being incorrectly marked synced after a retry threshold; read-state changes request a sync.

Primary files: `lib/app/modules/notification/controller/notification_controller.dart`, `lib/app/modules/notification/views/notification_view.dart`, `lib/services/local_storage_notification_service.dart`, and `lib/services/notification_sync_service.dart`.

No verified server-side notification-history API was found in the mobile code. The screen therefore shows locally received/persisted notifications; it does not promise cross-device history. Sync endpoint semantics and retry lifecycle remain unverified.

#### 4. Recently viewed products

- Added `RecentlyViewedService`, a device-local history capped at 20 entries and deduplicated by product ID. It stores only identifiers and limited display metadata needed for the carousel, not the full product payload.
- Successful product-detail loads record a view. The search browse screen shows a clearable, horizontally scrolling carousel whose cards reopen the product through the existing route.
- This is independent of the optional backend `recently_viewed` filter because that filter was not verified as a customer history API.

Primary files: `lib/services/recently_viewed_service.dart`, `lib/main.dart`, `lib/app/modules/product/controllers/product_controller.dart`, and `lib/app/modules/search/views/search_view.dart`.

Persistence, image mapping, accessibility, text scaling, and product navigation have static/code review only; device UX has not been confirmed.

#### 5. Product detail, cart feedback, and reviews

- Product add-to-cart now checks for usable product/variant IDs, selected variant availability, and quantity against available stock. It distinguishes guest local-cart success from account server-write success and shows the add confirmation only after the action is considered successful.
- Guest/account mode is captured before awaiting the cart write, avoiding an auth-expiry race that could misclassify an account write as a guest success. Explicit failure statuses do not show the success sheet.
- Product review submission is awaited, guarded against duplicate submissions, and keeps the draft open after failure. A successful submit requests fresh product reviews; loading accepts list and common nested-list response shapes.
- Product pages display up to five available reviews. Guests receive a sign-in prompt before review submission.

Primary files: `lib/app/modules/product/controllers/product_controller.dart` and `lib/app/modules/product/views/product_view.dart`.

Review permissions, exact API payloads, whether reviews require a verified purchase, aggregation/rating updates, and all response shapes remain backend/runtime assumptions. Do not claim these until verified.

#### 6. Invoice download: root cause and client correction

The app log originally showed a 404 for the mobile request built as `/api/public/orders/exporttopdf/{orderId}`. The order detail API itself returned 200, and the screenshot showed the order as paid. The latest diagnostic identified a JSON 404 for that incorrect path, so this was not a PDF file-write/open failure.

Read-only backend source inspection verified:

- Customer route registration in backend `src/controllers/api/OrderController.ts` defines `GET /order/:id/invoice` (under the `/api` prefix).
- `downloadInvoice()` requires an authenticated customer and calls `findOwnedOrder()`, which scopes the lookup to customer ID, website ID, and non-deleted order.
- On success, backend responds with `Content-Type: application/pdf` and an attachment filename.
- The POS PDF route is a separate staff/owner flow and is not the customer mobile route.

The mobile client was corrected to call `order/{encodedOrderId}/invoice`, producing `/api/order/{id}/invoice` from the configured API base. Backend files/data were not changed.

The client also now prevents duplicate download taps, has bounded connect/receive timeouts, validates the `%PDF-` signature before saving, reports status-specific errors, and logs sanitized request failure metadata without the order ID or response body. Full order/review response debug prints were removed from the order-detail controller.

Primary files: `lib/app/modules/Profie/orders/orders_details/controller/orderdetails_controller.dart` and `lib/app/modules/Profie/orders/orders_details/view/orderdetails_view.dart`.

**Important:** the route correction matches the backend source, but an actual app-to-backend download after the correction has not yet been performed. Verify an owned paid order on-device, including file opening and retry/error handling. Current user logs/screenshots contain customer personal data; redact them before sharing. Do not inspect or copy environment secrets into this handoff.

### Verification performed for continuation work

- Focused `dart analyze` runs were performed on the touched feature files; the final invoice-file checks reported no errors or warnings. Some unrelated analyzer infos (Flutter deprecations/style notices) may remain.
- `git diff --check` passed after the invoice route change and during the other feature checks.
- No device installation, E2E execution, full application build, backend mutation, or deployment was performed for these continuation changes.
- Prior sections were often checked independently; do not treat focused analyzer success as a whole-app release gate.

### Current repository/working-tree guidance

- The current Git `HEAD` at handoff update is `ac60f76d` (`Improved checkout, cart recovery, orders, authentication, browsing, notifications, and support flows.`).
- The invoice route correction is in the local working tree and has not been committed by this agent.
- At the time this addendum was written, other user working-tree edits were present in `error.txt`, `log.txt`, `android/build/reports/problems/problems-report.html`, `lib/app/modules/Profie/orders/orders_details/view/orderdetails_view.dart`, and the about/contact/home UI files. Preserve these edits; do not reset, clean, or overwrite them while continuing.
- The repository log files include unredacted personal/contact/address data and verbose catalog payloads. Avoid adding more sensitive payload logging, and do not paste these logs into public reports.

### Recommended continuation order

1. Run the app against the verified customer invoice route and confirm an authorized paid order downloads a valid PDF; confirm another account cannot retrieve it. If it fails, capture status/content type and a redacted server message, not the PDF or authorization header.
2. Run focused guest checkout/authentication journeys on a device: fresh install, returning guest, guest cart, sign-in/register through each configured auth method, OTP redirect, cart merge, address/payment refresh, and session expiry.
3. Validate cart merge behavior on duplicate lines, partial server failures, unavailable items, and retry. Preserve the local cart until the server confirms sync.
4. Exercise support ticket create/list/detail/reply/close and attachments against API response variants and network failures; check duplicate taps and draft preservation.
5. Check wishlist mutation reconciliation, notification local persistence/sync, recently viewed restart behavior, and review authorization on small phones, narrow heights, keyboard-open screens, and enlarged text.
6. Review remaining privacy logging and accessibility: keyboard/semantics/focus, text scaling, contrast, and touch targets. The current work has not completed WCAG 2.2 AA or MASVS/ASVS review.
7. Before release, run the full test/build/device matrix, verify configuration parity against the parent storefront, and define staged rollout/rollback. No release should be inferred from static analysis alone.

### Explicitly unverified or backend-dependent

- Storefront HTML parsing remains a temporary auth-parity bridge. Do not remove it until admin settings, API response, and rendered storefront forms agree reliably after the backend cache correction.
- Auth and registration payload semantics, OTP provider readiness, phone-country assumptions, redirect stack behavior, duplicate address listeners, and logout/session-expiry state still need device/API verification.
- Customer wishlist persistence for guests, server notification history, cross-device recently viewed, review purchase eligibility, and invoice generation policies were not established by the client source alone.
- Do not access payment card data or log it. Payment SDK scope, gateway tokenization, and PCI responsibilities require a separate review; this conversation did not audit them.
