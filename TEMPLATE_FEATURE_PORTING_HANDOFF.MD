# Template Feature Porting Handoff

**Prepared:** 2026-11-26

**Reassessed:** 2026-12-14
**Purpose:** Compare the current workspace template with the separate `_2` reference template, then improve the current workspace without replacing its website identity with the reference site's identity. The original comparison below is historical where it conflicts with the reassessment dated 2026-12-14.

## Current implementation pass source correction (2026-12-29)

The historical reassessment above does not match every file in the checked-out workspace. A direct source scan of `lib/**/*.dart` found 225 Dart files in the current target and 339 in `_2`; the earlier 376/336 counts are not current. The target's `lib/constants/constants.dart` currently defaults to `jewel-ecomm.foduu.store`, while this document identifies Daksh as the target. `main.dart` applies a runtime domain override only for web query parameters; the mobile default is therefore not the Daksh domain described here. Keep this mismatch visible and reconcile the correct target domain and matching access key before any target-site runtime acceptance.

The target's active checkout route currently binds `CheckOutView` and `CheckOutController` from `checkout_controller.dart`, and that controller posts both COD and online order creation through `order/create`. The alternate `checkout_controllers.dart` file was not imported by any active route or binding, and no `checkout/place-order` or CSRF implementation was present in the target `lib` at the start of this pass. Historical notes about a Daksh `201` response do not prove the contract for the current configured domain. Do not switch the active order route until the target website identity and contract are reconciled.

The same scan found no target `ai` module, standalone `coupon` module, or `ProductPagination` helper under `lib`; the current cart controller does contain coupon application. Treat older references to those modules/helpers as historical unless a matching implementation is found elsewhere in the repository.

Likewise, the target did not have route middleware or `AuthNavigation` in its source at the start of this pass, despite the older completion ledger saying protected routes and destination restoration were implemented.

### Implemented during the 2026-12-29 pass

- Added customer-session checks, route middleware, and `AuthNavigation`; protected address, order, review, support, delete-account, wishlist, and order-success routes. Login/register OTP handoffs preserve the intended route, arguments, and query parameters. A guest-cart sync failure returns the customer to the cart with the unresolved lines retained.
- Replaced guest-cart batch clearing with persisted per-line quantity plans, fresh server baselines, exact target-quantity confirmation, retry reconciliation, and logout snapshot/restore. The cart shows pending guest lines with retry and discard actions. Client state cannot prove whether another device independently changed the same SKU; strict cross-device idempotency remains a backend requirement.
- Hardened product-detail availability and variant quantity limits, guarded duplicate add actions, normalized product review loading/submission, and added local rating filters using the target's existing review endpoint. Remote review pagination was not added because the Daksh pagination contract is absent from current source and the configured target domain is unresolved.
- Hardened dynamic CMS parsing against malformed metadata and mixed map keys, added stale-response guards to search browse/pagination, and added FAQ response normalization, retained data on failures, and a retry state.
- Removed sensitive address/profile/order/payment payloads, FCM tokens, payment IDs, gateway callbacks, and authorization headers from logs in touched active and legacy paths. Removed the unreferenced duplicate `checkout_controllers.dart`; the routed singular controller remains active.
- Added focused test files: `test/auth_route_guard_test.dart`, `test/cart_service_sync_test.dart`, `test/product_purchase_availability_test.dart`, and `test/widget_registry_test.dart`.

**Validation:** targeted Dart analysis for the changed source and tests reported zero errors; `git diff --check` passed. The Flutter test runner could not start because its SDK update script was denied write access to `/Users/flutterdev/Developer/flutter/bin/cache/engine.stamp` and `engine.realm`. No live API writes, orders, payments, or target-site sandbox checks were performed.

**Still blocked on target identity/API confirmation:** current mobile default domain is `jewel-ecomm.foduu.store`, not the Daksh domain in this handoff. The current active controller sends COD and online order creation to `order/create`, and the source has no active `checkout/place-order` plus CSRF implementation. Do not treat historical Daksh responses as acceptance for the currently configured site. Resolve the domain/access-key pair and verify the target cash and online contracts before changing checkout behavior or claiming release acceptance. Password reset, exact payment confirmation/webhook/refund behavior, server-side auth ownership, and cross-device cart idempotency also remain backend or sandbox gates.

## 1. The two projects and the rule that governs this work

| Role for the next work                  | Project                                                           | Default website domain observed in `lib/core/config/app_config.dart` |
| --------------------------------------- | ----------------------------------------------------------------- | -------------------------------------------------------------------- |
| Template to improve (current workspace) | `/Users/flutterdev/Desktop/fastify-public-mobile-app-templates`   | `daksh-store.foduu.store`                                            |
| Senior/reference template               | `/Users/flutterdev/Desktop/fastify-public-mobile-app-templates_2` | `foduu-electro.foduu.store`                                          |

These projects serve **different websites**. The `_2` project is now the reference; the current workspace is the target to improve. The reference is a source of implementation patterns and feature behavior. It is not a source of the current target's brand, copy, CMS data, credentials, theme, payment configuration, or unverified backend contract. The domains above are source defaults, not proof of every runtime deployment; both apps support runtime/build-time configuration.

The porting goal is:

> Identify the reusable capability that makes the reference feature work, then implement that capability using the current workspace app's routes, services, API contract, CMS configuration, and visual design.

Do not copy a screen or controller wholesale just because it works against the other website. First trace its route, binding, controller, provider, request/response shape, state updates, and success/error navigation. Verify every API assumption against the **current workspace website**.

### Reassessment status (2026-12-14)

The role reversal was requested by the user. The earlier sections and activity log were written for the opposite direction and must not be treated as current authority where they conflict with this section. A read-only source review found 376 Dart files across 37 top-level app modules in the current `lib`, and 336 Dart files across 30 modules in `_2/lib`. Both apps use GetX-style routing, `BasicProvider`, and the Foduu Studio layout system, and their literal `BasicProvider(...)` inventories overlap substantially. This is a source inventory, not proof that all listed paths are active or that both sites accept identical payloads.

Checkout review found and corrected a target-contract regression. Commit `6024b9ab` had replaced the current app's verified Daksh cash route with the reference-style `order/create` payload and removed CSRF bootstrap. The current routed `CheckOutController` now sends Daksh cash orders through `checkout/place-order` with CSRF headers, while online gateway orders use `order/create`; `_2` uses its `order/create` API flow. Earlier notes record an HTTP `201` from Daksh's website route. The restored code has not yet had a new runtime checkout run, so its current acceptance status remains unverified.

Other verified comparison points: `_2` has a larger guest-checkout and pending-payment recovery flow, plus route auth middleware and `AuthNavigation`; the current target has its own `product_pagination` helper, AI chat, standalone coupons, help/support, and multiple profile/order generations. `_2` has a `category_index_service`, typed CMS section models, and more dedicated FAQ/content components. These are candidate behaviors and architectural differences, not automatic port recommendations. Preserve each site's CMS content, design, and policy.

## 2. Earlier work and findings (historical snapshot)

The earlier work covered search, checkout/payment, order success/details, and CMS-driven screens. The role labels used at that time were reversed. The code observations below may still describe the current workspace (which defaults to the Daksh domain), but any claim about a reference/target relationship is superseded by the 2026-12-14 reassessment. Checkout was subsequently changed to match the reference and has now been restored to the target-specific cash route based on source history and prior server evidence.

### Search and product discovery

The target search implementation is a three-state flow in `lib/app/modules/search/controllers/search_controller.dart`:

1. **Browse:** CMS search layout and pre-hydrated product content.
2. **Autocomplete:** debounced predictive products, categories, and blog results, with local content fallback.
3. **Submitted results:** CMS-aware entity tabs and server-backed results.

The controller uses request sequence tokens to prevent old search, autocomplete, or pagination responses from overwriting newer state. It supports recent-search persistence, brands, sorting, product pagination, category/blog results, empty/error states, and CMS-controlled entity visibility. `ProductService` builds query parameters, and the target keeps its own search screen rather than copying the senior website's look.

Related files:

- `lib/app/modules/search/controllers/search_controller.dart`
- `lib/app/modules/search/services/product_service.dart`
- `lib/app/modules/search/views/search_view.dart`
- `lib/app/modules/search/views/filter_view.dart`
- `lib/app/data/category_filter_service.dart`

### Checkout, payment methods, and order creation

The target checkout flow is in `lib/app/modules/checkout/controllers/checkout_controllers.dart` and the active route binds `CheckOutController` to `CheckoutViews`.

The work recorded in `PAYMENT_CASH_FLOW_SUMMARY.md` includes:

- Explicit payment-method loading state and a completed empty state, so an empty methods response does not leave a permanent shimmer.
- Parsing payment configuration wrappers and normalizing `cash`/`cod` aliases.
- Refreshing the server cart before checkout, resolving the selected address ID from live address state, and guarding repeated submission.
- Cash orders use `POST /checkout/place-order`, omit populated cart objects, and bootstrap CSRF for the website route. Commit `6024b9ab` replaced this with a reference-matching `order/create` request; the target-specific route is restored. Online gateway orders continue using `order/create`.
- Order success navigation only after an order response, with COD prepayment and online gateway completion handled as separate flows.
- Order success accepts internal order IDs and human order numbers, refreshes order details, and preserves cash-order status.
- The duplicate `OrderSuccessController` type lookup in the shared bottom button was corrected to use the active order-response controller.

**Historical checkout hardening notes (not confirmed against the active source path):**

- The CSRF bootstrap now forwards the complete cookie set from the same response, not only `_csrf`, because deployments can bind the CSRF secret to a session cookie too.
- CSRF meta tag parsing accepts either order of `name` and `content` attributes.
- Checkout logs now identify the safe request phase, elapsed time, endpoint path, response shape, and HTTP status when available. They avoid logging address IDs, CSRF values, auth tokens, or payment secrets.
- Failures preserve API error messages where available. If the order POST times out or its result is uncertain, the message tells the customer to check Orders before retrying.
- At the time of the earlier note, the changed checkout controller reportedly passed targeted Dart analysis and `git diff --check`; no payment/order test was run. This is historical validation, not validation of the current checkout source or contract.

The current workspace defaults to `daksh-store.foduu.store`; `_2` defaults to `foduu-electro.foduu.store`. The active Daksh `CheckOutController` uses `checkout/place-order` for cash and `order/create` for online gateway orders. The `_2` checkout uses `order/create`. Daksh's earlier notes record a `201` and CSRF behavior for its website route. The restored route is source- and historically server-supported, but still needs a safe runtime acceptance run after restoration.

Related files:

- `lib/app/modules/checkout/controllers/checkout_controllers.dart`
- `lib/app/modules/checkout/views/checkout_views.dart`
- `lib/app/data/basic_provider.dart`
- `lib/app/modules/orderResponse/controllers/ordersucess_controller.dart`
- `lib/app/modules/orderResponse/views/ordersucess_view.dart`
- `lib/components/buttons/bottombutton.dart`
- `PAYMENT_CASH_FLOW_SUMMARY.md`

### Latest iOS checkout log: evidence and limits

The pasted run was from the earlier checkout investigation and should be treated as historical evidence:

- The iOS build completed.
- The target's `/api/payment-methods`, cart, and customer-address requests returned `200`.
- A saved address was selected and the app prepared a cash order request.
- The pasted output did **not** contain a checkout POST response or HTTP status. It later showed Studio Socket.IO `502` errors and `Lost connection to device`.

That log does not establish whether CSRF initialization stalled, the POST was rejected, the server created an order but the app lost the response, or the debug device disconnected for another reason. The Socket.IO errors are not evidence by themselves that checkout failed. A separate earlier run recorded Daksh `/checkout/place-order` returning `201`. The current code has been restored to that route, but the old response is not a new acceptance result for the restored code.

The earlier notes state that no live order was submitted during the later hardening work. Do not treat its diagnostics as proof about the restored code. Any acceptance run must use a safe target-site test setup; if a POST result is uncertain, check Orders before retrying to avoid duplicate orders.

### Order and checkout behavior

The order-success flow in `lib/app/modules/orderResponse/` accepts the immediate order response, uses the internal database ID to request details, and handles cash copy/status separately from card or wallet payment status. It retains the order number for display and supports image resolution in order cards/details.

The flow should be evaluated as one transaction path:

`cart refresh → address validation → payment selection → server order creation → gateway confirmation if applicable → cart refresh → order details`

Do not show success merely because a payment SDK returned a local callback; use the target backend's confirmation response and order status.

### CMS, content, account, and shared reliability

The target already has website-specific CMS-backed implementations for home, blog, about, contact, FAQ/support, and related sections. It should keep the Daksh store's CMS content and its established design system. Generic behaviors can be compared to the reference, but senior-site editorial text and visuals must not be copied.

The broader work reviewed or carried across target modules includes:

- Category tree parsing/hydration for category, material, and style filters, with depth/batch bounds and duplicate prevention.
- Address resolution and checkout selection using live target address data rather than a hard-coded address ID.
- Wishlist and notification behavior in the target app's existing routes and service conventions.
- API resilience in `BasicProvider`: bounded retries for transient GET failures, coalesced in-flight GETs, cache fallback for eligible reads, and no automatic retries for writes.
- Session expiry cleanup and cache clearing through the target session service.
- Order product image resolution shared by order lists/details.
- FAQ search added to the target help screen, covering FAQ questions, answers, and nested details while preserving target styling.

These are target-side features and patterns to verify during future work; do not infer that every screen has received a fresh live-server acceptance test.

### Password recovery status

The target's forgot-password screen now validates the email, requests an OTP using the existing `auth/resend-otp` endpoint, and opens the OTP route in forgot-password context. Forgot-password OTP verification no longer follows the normal login path, so it cannot silently authenticate the user.

The final password update remains **blocked by the target backend contract**. The codebase documents only authenticated password change (`public/customer/change/password`), which requires the current password. No unauthenticated reset endpoint or reset-token contract was found. The app does not fake a successful reset. Claude must not guess an endpoint or reuse login OTP as password-reset authorization.

## 3. Current completion ledger

| Area                         | Current state                                                | Evidence / next action                                                                                                                                             |
| ---------------------------- | ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Target CMS/home presentation | Implemented for the Daksh site                               | Existing `HOME_AND_PARENT_WEB_IMPLEMENTATION_SUMMARY.md`; preserve brand/CMS data.                                                                                 |
| Search behavior              | Strong target-side behavior present                          | Inspect the complete request/UI path before proposing further parity work.                                                                                         |
| Current checkout contract    | Target-specific cash route restored; runtime recheck pending | Cash uses `checkout/place-order` with CSRF; online gateway orders use `order/create`. Previous Daksh runtime notes recorded `201`; rerun safely after restoration. |
| Online gateways              | Existing target integrations remain separate from COD        | Verify each only in the target site's sandbox/configuration.                                                                                                       |
| Order details/success        | Implemented in target route/controller                       | Reconfirm after a successful target order; earlier captured details request returned `200`.                                                                        |
| FAQ search                   | Implemented in target support screen                         | Static analysis previously reported no errors in the touched files.                                                                                                |
| Password recovery            | Partially wired; final update unavailable                    | Backend team must provide reset endpoint, token/OTP semantics, payload, and success response.                                                                      |
| Full runtime acceptance      | Not complete                                                 | Do not claim all planned work is verified until target-site flows are exercised.                                                                                   |

## 4. Recommended process for the next template port

Use one feature slice at a time. Each slice should end with a reviewable change and evidence.

### Phase 0 — Establish the corrected baseline

- Use the role table in Section 1: current workspace is the **target to improve**; `_2` is the **reference**.
- Record each app's source-default domain, app/package identifiers, API URL derivation, payment configuration source, and CMS ownership. Do not copy or repeat access-key values in the handoff.
- Inventory both `lib` trees and read route tables, bindings, providers, project summaries, and relevant dependency configuration.
- Record existing working-tree changes before editing; do not revert or reformat unrelated user files.
- Identify the active route/binding/controller in **both** apps. Both trees contain legacy or similarly named modules, and `_2` also has at least one route mapping that differs from the current app; do not infer active behavior from filenames.
- Keep the current site's cash route and the reference site's API order contract separate; inspect the relevant request fields before changing either.

### Phase 1 — Build a feature evidence matrix

For each requested capability, compare both apps and record:

1. User entry point and route.
2. Binding/controller ownership and state transitions.
3. Provider/service and exact endpoint used by each app.
4. Request fields and types, headers, auth, CSRF/session behavior.
5. Success, failure, empty, loading, cancellation, and retry behavior.
6. Downstream navigation and data refresh.
7. Site-specific theme, copy, CMS fields, asset URLs, and payment settings.

Label every finding **verified from code**, **verified by runtime/server response**, **inferred**, or **unknown**. Do not turn an inference into a contract.

### Phase 2 — Separate reusable behavior from website identity

- Port state handling, validation, race protection, pagination, error handling, and response normalization where they solve the same problem.
- Keep the target's brand colors, layout, copy, CMS content, route names, asset conventions, payment keys, and backend endpoint contracts.
- If the same feature uses different APIs in the two sites, write an adapter for the target contract rather than importing the reference request verbatim.
- Never embed production secrets or log bearer tokens, CSRF values, full customer addresses, card data, or unredacted provider responses.

### Phase 3 — Prioritize and implement narrow vertical slices

Recommended review order (the user chooses the first implementation slice):

1. **Baseline/contract reconciliation:** active routes, duplicate controllers, auth gates, and preservation of the target-specific checkout contract.
2. **Commerce transaction:** cart refresh, address and payment-method state, coupon/shipping totals, duplicate-submit protection, order creation, gateway confirmation, cart refresh, and order-detail loading.
3. **Auth/account policy:** sign-in/OTP/recovery, protected routes, destination restoration after login, and whether this site allows guest checkout.
4. **Catalog and discovery:** search, category/shop filters, sorting, pagination, stale-response handling, and empty/error states. Preserve the current app's existing pagination helper where it fits.
5. **Post-purchase/support:** order list/details, wishlist, notifications, reviews, tickets and FAQ behavior.
6. **CMS/editorial:** typed or normalized content handling, form sections, and responsive rendering while preserving current-site content, component choices, copy, and design.

Do not assume the reference is superior in every area: the current app has reusable pagination and reliability work; `_2` has guest-checkout recovery and auth-navigation patterns. Confirm the specific user-visible gap before proposing a port.

Keep each slice small enough to inspect. Do not mix a visual redesign with a transaction-contract change unless the user specifically requests both.

### Phase 4 — Validate by risk

- Run formatting and static analysis on changed files.
- Add/update focused unit or widget tests when authorized and suitable; cover response-shape variants, stale request races, duplicate taps, and success/failure transitions.
- For checkout, first validate request construction without charging a real instrument. Use a target-site sandbox/test account and inspect server logs.
- Verify the complete target-specific flow: one order created, no duplicate on retry, correct payment state, cart state refreshed, and order details loaded by internal order ID.
- Record which checks were run and which were not. A compile success is not evidence of a successful backend transaction.

### Phase 5 — Review and handoff

- Summarize changed files and behavior, the evidence supporting the API contract, validation results, and remaining backend dependencies.
- Update the relevant implementation summary so future work does not repeat investigations.
- Ask the user to review the concrete result at the agreed section boundary before starting a new feature slice.

## 5. Ready-to-use instruction for the next reviewer

```text
Compare the target Flutter template at
/Users/flutterdev/Desktop/fastify-public-mobile-app-templates
with the senior/reference template at
/Users/flutterdev/Desktop/fastify-public-mobile-app-templates_2.

They serve different websites. Use `_2` only to identify reusable behavior and
engineering patterns. Preserve the current workspace website's own routes,
API contract, access-key source, payment configuration, CMS data, branding,
copy, and visual design. Do not copy credentials or assume that an endpoint
working on the reference website is valid on the target website.

Read TEMPLATE_FEATURE_PORTING_HANDOFF.md and the current workspace's relevant
implementation summaries first. Note that older sections were written for the
opposite project roles. Trace both apps' active route -> binding ->
controller/service -> API provider -> response -> UI/navigation. Both repos
contain legacy or similarly named modules, so confirm which controller is
actually routed before editing. Reconcile the current checkout source
(`checkout/place-order` for cash, `order/create` for online gateway orders). Do
not replace the target cash route with the reference route merely to align the
templates. The restored code needs a safe runtime acceptance run before the
checkout is called verified.

For each feature, create an evidence-based matrix: reference behavior, current
target behavior, concrete gap, each site's API/settings assumptions, proposed
target-side change, and validation plan. Mark claims as code-verified,
runtime/server-verified, inferred, or unknown. Keep user data and secrets out of
logs. Make changes only in the current workspace project.

First report the detailed findings and staged plan for review. Wait for the
user's direction on which slice to implement. Do not redesign the target website
while a feature slice is under review. For checkout, do not place a live order or
charge a real payment method; inspect current target request/response and server
evidence in a safe environment. Never report a backend-dependent flow as
complete until the target backend confirms it.
```

## 6. Source notes

- `PAYMENT_CASH_FLOW_SUMMARY.md` records the Daksh cash-checkout investigation, including `/checkout/place-order` evidence, a prior CSRF failure/resolution, and order-success handling. Source history showed that a later change replaced that route with the reference-style API request; the target-specific cash route has now been restored. Re-run the flow safely to verify the restored implementation.
- `HOME_AND_PARENT_WEB_IMPLEMENTATION_SUMMARY.md` records target-specific CMS/home presentation work. Its website examples belong to the target site and must not be copied into another template's branding.
- The latest iOS console text was supplied in chat as an attachment. It showed a prepared cash-order payload but no checkout HTTP result before the device connection was lost.
- The earlier CSRF cookie forwarding and phase diagnostics were not confirmed by a later runtime checkout in the recorded notes. No live request was made during the 2026-12-14 source comparison.

## 7. Expanded activity log and engineering decisions

This section records why the comparison changed direction during the conversation. It is meant to prevent the next engineer from repeating earlier shallow comparisons or treating the reference app as a package to copy.

### Current code comparison update (2026-12-14)

This update supersedes the old role labels and checkout comparison above wherever they conflict.

| Review area               | Current target (`fastify-public-mobile-app-templates`)                                                                                                                 | Reference (`fastify-public-mobile-app-templates_2`)                                                        | Assessment                                                                                                                                                                                                   |
| ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Source-default site       | `daksh-store.foduu.store`                                                                                                                                              | `foduu-electro.foduu.store`                                                                                | Separate site configuration; runtime/build-time values may override these defaults.                                                                                                                          |
| Home brand label/settings | Now uses configured `appName`; splash hydrates `AppConfig` from `public-settings`                                                                                      | Keep reference brand/CMS identity site-owned                                                               | The current header previously hard-coded `Kharido` while account screens identify Daksh Store. It now uses the configured store name; the full public-settings response is no longer printed during startup. |
| Code footprint            | 37 top-level app modules; 376 Dart files                                                                                                                               | 30 top-level app modules; 336 Dart files                                                                   | Inventory only; file count is not a quality score.                                                                                                                                                           |
| Shared architecture       | GetX route/binding/controller patterns, `BasicProvider`, Foduu Studio layout engine                                                                                    | Same broad patterns                                                                                        | Trace active routes and bindings because both repos contain legacy/alternate modules.                                                                                                                        |
| API call inventory        | 88 distinct literal `BasicProvider(...)` paths found by source scan                                                                                                    | 81 paths found; substantial overlap                                                                        | The scan includes legacy/commented calls and does not prove server support. Shared path strings do not prove identical payload contracts.                                                                    |
| Search/catalog            | Search states for browse, autocomplete, and results; product/category/blog results, filters, pagination guards; shared `product_pagination` helper                     | Similar search capability; has `category_index_service` and its own pagination logic                       | No specific user-facing search gap has yet been established. Compare filter keys, response metadata, stale-response behavior, and UI entry points before changing it.                                        |
| Checkout                  | Cash uses `checkout/place-order` with CSRF; online orders use `order/create`; includes payment config, address resolution, gateway handling, and out-of-stock recovery | Uses `order/create`; includes guest registration/address collection and pending-payment retry/resume logic | Contracts differ by payment path and site. Daksh's prior `201` is historical evidence; the restored code still needs runtime revalidation.                                                                   |

**Follow-up recheck (2026-12-14/15):** The active target created an online order before opening the payment gateway, but discarded the order response when payment was cancelled or failed. A second tap could therefore create a second order. The target now keeps the pending order and payment details in the active checkout controller, retries payment against that same order, and clears pending state after the gateway flow returns successfully. Cart refresh runs after payment state is cleared and cannot turn a completed payment into a retryable failure. The checkout action changes to “Retry Payment” while that state exists. This is in-memory recovery for the current controller lifetime; persistent recovery after app termination needs a target-supported pending-order lookup and is not claimed here. The payment retry path still requires a target sandbox runtime check. Verify server-side confirmation semantics for every configured gateway, especially PayPal, before treating the payment as fully reconciled.
| Checkout diagnostics | Logs request phase/status/shape without raw address, payment-method, or order payloads | Review before copying any reference logging behavior | Target-side source review found and removed logs that could expose saved addresses, payment configuration, and order/customer data. |
| Auth/account | Has profile and profile-legacy trees, plus inline auth checks in some views; no equivalent shared `AuthNavigation` helper found in the scanned current `lib` | Has `AuthNavigation` and `RequireCustomerAuthMiddleware` on selected protected routes | Potential reusable route-protection pattern; confirm current guest/account policy and route behavior before adapting it. |
| App-specific modules | AI chat (`ai/chat`), coupons, help/support, success, and multiple order/profile generations | Dedicated `Profie` tree; no matching AI-chat module or standalone coupons module | Keep or remove only based on current product requirements, not parity counts. |
| CMS/content | 15 active section registrations; CMS form service; current-side home/about implementation notes and palette | 15 active section registrations, typed editorial section models, dedicated FAQ components, and site-specific electronics campaign selectors | The active registry counts are equal; the reference has more site-specific rendering selectors and typed content components. Preserve each site's content and component identity. The reference contains product/copy-specific selectors (e.g. iPad, camera, EOS, iPhone, smartwatch). |
| Route anomaly to check | `ORDER_PRODUCTS` maps to `OrderProductsView`/`OrderProductsBinding` | `ORDER_PRODUCTS` appears to map to `OrderdetailView`/`OrderdetailBinding` | A reference-side wiring anomaly: verify intended behavior before borrowing route setup. |

The source scan did not call either website, run a build, or validate end-to-end flows. Treat these as **code-verified** observations only. API acceptance, runtime route resolution, current checkout behavior on the server, and store policy for guest checkout remain **unknown** until separately verified.

### A. Project identity and scope corrections

The earlier conversation repeatedly clarified that the senior project and target project belong to different websites. The user has now explicitly reversed which local directory is target versus reference. Use the role table in Section 1 for all new work. That changes the meaning of “port”:

- **Carry over:** reliable state transitions, race protection, pagination, validation, error handling, and useful flow sequencing.
- **Re-evaluate per target:** API paths, request payloads, auth/CSRF, payment gateway settings, order status semantics, address schemas, CMS data shapes, and delivery/coupon rules.
- **Keep target-owned:** page composition, typography, colors, imagery, copy, CMS sections, route naming, and the target website's account/payment behavior.

The user also called out that the search module's strength should be reviewed directly, not dismissed because an entry point or route was unclear. Route registration, real navigation entry points, and controller capability are separate questions. The current source has search route declarations; future reviews should check the actual running app's entry point as well as the module implementation.

The user later emphasized order checkout and order details, asking that accuracy be compared as a transaction flow. This is why checkout is documented by endpoint, payload, status handling, and downstream order lookup—not merely by whether the payment screen renders.

### B. Search: what “strong search” means in this target

The target's search is more than a text field plus a product query:

| Behavior              | Implementation detail                                                                                                                           |
| --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| Browse before typing  | Search CMS layout can pre-hydrate products. The visible search bar is owned by the page, so the duplicate CMS search section is excluded.       |
| Predictive typing     | A short debounce requests autocomplete across product, category, and blog entities.                                                             |
| Local fallback        | Pre-hydrated content can still produce suggestions when the remote autocomplete is empty or unavailable.                                        |
| Submitted results     | A separate results state loads configured entity types and displays only tabs allowed by CMS layout.                                            |
| Stale-response safety | Search, autocomplete, and pagination sequence tokens invalidate outdated in-flight responses when the query or mode changes.                    |
| Recent searches       | Entries are de-duplicated, capped, persisted, removable, and clearable.                                                                         |
| Product controls      | Brand filtering and relevance/price/newest sort options are added to the product query.                                                         |
| Pagination            | The controller loads more products near the scroll end, tracks `hasNextPage`, blocks duplicate loads, and exposes a retryable pagination error. |
| Non-product entities  | Categories are searched from the target API; blogs are loaded/matched through the target blog model and cache path.                             |
| Failure UX            | Search and pagination expose separate error state instead of leaving results in a permanent loading state.                                      |

The supporting shared helper is `lib/services/product_pagination.dart`; the shop and category-search flows also use pagination metadata. Search filter state is represented in `lib/app/modules/search/models/filter_model.dart`. A new template should reuse these concepts only after checking its own API's filter keys and pagination response shape.

### C. Checkout: differences found between the two apps

For the current direction, the target is the workspace at `/Users/flutterdev/Desktop/fastify-public-mobile-app-templates` and the reference is `_2`. The active target checkout is `CheckOutController` in `lib/app/modules/checkout/controllers/checkout_controllers.dart`, bound to `CheckoutViews`. There is also an alternate `CheckoutController` under `lib/app/modules/checkout/controller/`; do not treat it as active without route/binding evidence.

**Current source evidence:** the active target controller calls `BasicProvider('checkout/place-order', baseUrl: url)` for cash and `BasicProvider('order/create')` for online gateway orders. It obtains CSRF headers for the website route and omits populated cart items. The reference controller in `_2` uses `order/create`. Compare fields, types, preconditions, payment state, and response handling; route differences reflect site/payment contracts and should not be normalized for code similarity.

**Historical documentation/runtime evidence:** the older Daksh notes describe this sequence for cash orders:

1. `/api/payment-methods` returns configuration; the UI must distinguish loading from a completed empty result.
2. The cart and selected target-site address are refreshed/resolved.
3. COD/cash is normalized for display while using the site's website checkout contract.
4. The app initializes CSRF state, sends the cash order, and waits for an authoritative response.
5. The app refreshes the cart and loads order details by database order ID.

This target-specific route and payload are present in the current source again. The previous source commit changed COD to the reference-style `order/create` flow; review of that commit and the earlier Daksh server response supported restoring the website route for cash. The restored implementation still requires a safe runtime recheck. Do not merge request fields or route assumptions merely to make the forms look similar.

The earlier target API-order attempt reportedly exposed a cart serialization problem: a populated product variant map reached the backend as `"[object Object]"` where the mobile API expected a variant ID. Treat that as historical runtime evidence to re-check against the currently routed request and payload. Do not assume the website checkout route is currently active.

### D. Checkout: interpretation of the latest error log

The supplied run contains several messages that look alarming but belong to different subsystems:

| Log message                                                                                            | Current interpretation                                                                                                   | Checkout evidence?                                |
| ------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------- |
| iOS build succeeds                                                                                     | App compiles and launches.                                                                                               | No.                                               |
| Splash image preload reports `MediaQuery` access during `initState`                                    | Startup-widget lifecycle issue; should be tracked separately if still present.                                           | No.                                               |
| `/api/public/customer/profile` returns `404`, followed by `/api/auth/customer/profile` returning `200` | One profile endpoint is missing, but the fallback profile route succeeds.                                                | Not the reported order POST.                      |
| `/api/payment-methods`, cart, and addresses return `200`                                               | Checkout setup data is available.                                                                                        | Yes, prerequisites appear to load.                |
| Order payload is printed with address ID and `primary_method: cash`                                    | The app reached order-request preparation.                                                                               | Yes, but this does not prove a POST completed.    |
| No checkout response/status follows in the pasted excerpt                                              | The checkout result is unknown. It may be during CSRF bootstrap, POST, response handling, or device/debug disconnection. | This is the key missing evidence.                 |
| Firebase/APNs token messages                                                                           | Notification registration is not ready in the simulator.                                                                 | No.                                               |
| `studio.foduu.store` Socket.IO `502`/ping timeout                                                      | Studio live-layout socket had a transport problem.                                                                       | Not evidence that the store checkout POST failed. |
| `Lost connection to device`                                                                            | Flutter's debug connection ended. It does not state whether the server created an order.                                 | Inconclusive.                                     |

The current controller logs safe request phases and endpoint path without printing the order form. The CSRF bootstrap logs its HTTP status and elapsed time. Keep customer and payment secrets out of diagnostics. Because a timed-out POST can still create an order on the server, check order history before retrying.

### E. API and session reliability work

Both current and reference `BasicProvider` implementations contain read/write reliability behavior that should be understood before changing a request:

- GET requests retry transient transport/server failures with bounded backoff; ordinary 4xx responses are not retried.
- Concurrent identical GETs can share an in-flight request.
- Eligible public/catalog GETs can use cache and fall back to stored data during transient outages.
- Writes are not blindly retried because a repeated POST can create duplicate orders or other side effects.
- API errors are converted into typed exceptions; session expiry cleanup is centralized instead of being independently implemented in each screen.

The current provider also accepts extra headers on write requests. Preserve existing provider behavior where applicable; do not create a second retry/cache/logout layer in a feature controller.

`lib/services/api_cache.dart`, `lib/app/data/services/session_service.dart`, and `lib/app/controllers/api_exception_handle_controller.dart` are part of that flow. New code should use these paths rather than adding a second cache, retry loop, or logout path inside one controller.

### F. Catalog, filters, and pagination

The target has a `CategoryFilterService` that reads category types and nested category trees. It handles API wrapper shapes, resolves ID-only child references in bounded batches, limits recursion depth and total hydrated nodes, de-duplicates IDs, and creates readable breadcrumbs. This is useful reusable behavior; endpoint names and category types still belong to each store.

The current target has a shared `ProductPagination` helper used by discovery surfaces such as shop, search, and category search. The reference has its own pagination logic and a `CategoryIndexService`. Compare how each reads server metadata and prevents duplicate load-more requests. Preserve the current target server's `hasNextPage`/page values rather than assuming the reference's page size or response envelope.

### G. Order history and detail images

The target contains both a newer order-history flow (`lib/app/modules/ordre_history/`) and a legacy profile order flow (`lib/app/modules/profile_legacy/orders/`). The shared `OrderProductImageResolver` and `OrderProductImage` widget are used across order cards and detail views so populated product data, nested images, and fallback states are handled consistently.

The implementation paths called out during the comparison include:

- `lib/services/order_product_image_resolver.dart`
- `lib/components/order_product_image.dart`
- `lib/app/modules/ordre_history/view/order_history_view.dart`
- `lib/app/modules/ordre_history/order_detils/view/order_details_view.dart`
- `lib/app/modules/profile_legacy/orders/view/order_view.dart`
- `lib/app/modules/profile_legacy/orders/order_products/view/order_view.dart`
- `lib/app/modules/profile_legacy/orders/orders_details/view/orderdetails_view.dart`

The two history surfaces should not be assumed interchangeable. Before changing one, confirm which profile route is exposed and whether it shares a controller/model with the other.

### H. Address and region behavior

Address selection is part of checkout correctness, not just account UI. The active checkout resolves an ID from the current selected address and validates it before order creation. Address form/list controllers and the region picker use target responses for country/state/region options; do not restore fixed address IDs or copy a senior store's region data.

Relevant paths include `lib/app/modules/address/controllers/`, `lib/app/modules/address/views/`, `lib/app/modules/address/widgets/region_picker_sheet.dart`, and `lib/app/data/category_filter_service.dart` for the related tree-hydration pattern.

### I. CMS and site-owned presentation

The target's CMS renderer is a major part of the app's identity. Work documented in `HOME_AND_PARENT_WEB_IMPLEMENTATION_SUMMARY.md` includes:

- Dynamic CMS section parsing/registration and fallback handling for missing or differently shaped content.
- Target-specific “parent web” layouts for products, banners, categories, trust badges, rich text, partner logos, and other home sections.
- Target theme contrast handling, clean image placeholders, price formatting, and responsive card sizing.
- Home-only spacing and scroll clearance so CMS-authored sections compose as one feed.
- Target-specific bottom navigation ordering and selected-state behavior.

Additional reusable CMS components in the target include a schema-driven form builder (`lib/components/studio_widget/cms_form_builder_section.dart` and `lib/app/data/services/cms_form_service.dart`) and countdown rendering (`lib/components/studio_widget/cms_countdown_section.dart`). Preserve the target's CMS field names and content. A visually similar reference widget may receive different `content_json`.

### J. Support and account-adjacent screens

- The target's help/support controller fetches FAQ data from `frontend/faq`, normalizes supported wrapper shapes, and now filters parent and nested FAQ questions/answers locally. Search text is cleared/disposed with controller lifecycle; target styles remain intact.
- The target contact experience includes a website/CMS view and an API-backed contact controller path. There is also a legacy profile contact controller with placeholder behavior; trace the active route before assuming that legacy controller handles the current contact screen.
- About and blog sections are target-site content surfaces. Search, category selection, detail navigation, and CMS content can be compared as behaviors; never port senior article copy or brand assets.
- Wishlist and notification modules use their own route/service wiring. Notification registration can have iOS/APNs lifecycle messages independent of the UI list or checkout.

### K. Password recovery: precise boundary

The senior and target projects both contain incomplete recovery behavior. The available `auth/resend-otp` and `auth/verify-otp` paths establish that an OTP can be requested and verified, but they do not establish a password-reset capability. In the target's previous flow, forgot-password verification could pass through login/session success logic. That was separated so an OTP accepted during recovery does not create an authenticated session.

The target's current app now does the safe, known part: validate email → request OTP → verify in forgot-password context → tell the user recovery cannot finish until the backend supports it. The only documented password update endpoint requires the old password. The remaining work belongs to the backend/API contract and should specify:

1. Which endpoint starts recovery and how it avoids account enumeration.
2. Whether OTP or a signed reset token authorizes the operation, its expiry, and attempt limits.
3. Exact request fields and response/error shapes.
4. Password policy, token invalidation, and session behavior after reset.
5. Target-site server support and a safe acceptance test.

Do not remove the current honest failure state until that contract exists and is implemented end to end.

## 8. What Claude should report at each review boundary

For each feature slice, return a small table like this before claiming parity:

| Question                             | Evidence to report                                                       |
| ------------------------------------ | ------------------------------------------------------------------------ |
| What does the reference actually do? | File/route path and success/error state sequence.                        |
| What does the target currently do?   | Active target route/binding/controller and API path.                     |
| What is the concrete gap?            | User-visible or data-integrity behavior, not “the files look different.” |
| Is the contract confirmed?           | Source/server/runtime evidence, or label the assumption unknown.         |
| What changed?                        | Target files and why they fit the target website.                        |
| What was checked?                    | Formatter/analyzer/build/tests/runtime; list only what actually ran.     |
| What remains?                        | Backend dependency, live test, or unresolved behavior.                   |

This makes it possible for the user to approve a real feature slice rather than a vague promise to “port everything.”

## 9. Full parity and quality roadmap (rechecked 2026-12-15)

### 9.1 Scope and evidence boundary

The target currently has 376 Dart files across 37 module directories; `_2` has 336 files across 30 directories. These counts are inventory signals only. They do not measure feature completeness, quality, or whether a module is reachable. The target also has capabilities that are absent as named modules in `_2` (AI, standalone coupons, FAQ/help, and parallel/legacy account and order surfaces). Preserve these unless a separate product decision retires them.

The comparison below is based on source inventory, route declarations, and targeted reads of checkout, routing, auth, CMS, and catalog infrastructure. Every proposed port still requires tracing the precise target route and API contract. **Reference implementation is not proof of target-site policy or backend support.** In particular, the target's guest cart does not imply that Daksh permits guest checkout.

### 9.2 Verified capability comparison and disposition

| Capability                        | Senior/reference evidence                                                                                                                                        | Current target evidence                                                                                                                                                                                                 | Plan / priority                                                                                                                                                                                                                           |
| --------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Authenticated route protection    | `_2/lib/app/routes/middleware/require_customer_auth_middleware.dart`, route middleware in `app_pages.dart`, and `AuthNavigation` preserve protected destinations | Target now guards address, order, order-product, support-ticket, and review routes; active login/register UI returns through OTP with route arguments and query parameters                                              | **Implemented in target code; API-side authorization and runtime deep-link acceptance remain unverified.** Browsing and cart remain public.                                                                                               |
| Guest shopping and checkout       | `_2` checkout has guest registration settings, email/mobile-OTP flows, guest address collection, terms acceptance, and cart merge/reconciliation                 | Target stores guest carts locally, reliably prompts sign-in for checkout, and preserves/reconciles local lines; target guest-order/address API policy is unknown                                                        | **Sign-in gate implemented. Guest checkout remains policy/backend blocked.** Do not enable guest order creation until Daksh defines identity, address, terms, and cart-conversion contracts.                                              |
| Pending payment recovery          | `_2` has pending-order recovery and can route to retry or order details                                                                                          | Target keeps pending payment state in memory and stores a customer-scoped order reference for restart reconciliation through `GET order/{id}`; automatic gateway retry after process death is intentionally unavailable | **Client recovery implemented; server contract remains unverified.** Backend must define authoritative per-gateway status, retry setup, idempotency, webhook authority, and refund/void behavior.                                         |
| Checkout endpoint contracts       | `_2` uses its `order/create` contract                                                                                                                            | Target uses `checkout/place-order` plus CSRF for cash and `order/create` for online methods                                                                                                                             | **P0 contract validation.** Keep these contracts distinct. Verify one order, totals, address, coupon, payment state, and order-detail lookup in Daksh sandbox.                                                                            |
| Payment completion and refunds    | `_2` has gateway-specific completion paths                                                                                                                       | Target routes gateway returns through server payment confirmation and then checks `GET order/{id}` for a recognized paid state, including PayPal                                                                        | **Client flow hardened; contract acceptance and refunds remain backend/sandbox work.** Do not mark payment paid from a client callback alone.                                                                                             |
| Typed CMS/region/form parsing     | `_2` has dedicated section models, `RegionModel`, and `FormSchemaModel`/`FormApiService`                                                                         | Target has dynamic section registration/normalization and `CmsFormService`; target uses target-specific region/category parsing                                                                                         | **P2 selective adoption.** Compare malformed/unknown content handling, required fields, validation, cache versioning, and fallback behavior. Add models only where they improve safety without dropping current CMS widget compatibility. |
| Category lookup/index             | `_2` has `CategoryIndexService`                                                                                                                                  | Target has `CategoryFilterService` with nested tree hydration, batching, depth/node limits, deduplication, and breadcrumbs                                                                                              | **P2 assess, not replace.** Benchmark target call counts and lookup latency; add an index/cache only if a user-visible lookup gap is demonstrated. Retain target category semantics.                                                      |
| Catalog/search/pagination         | Both have search, shop/category, filters, and product discovery; target has shared `ProductPagination` and request race guards                                   | Target has reusable pagination and richer target-side search/local content fallbacks                                                                                                                                    | **P1 parity audit, retain target strengths.** Compare filters, sort, stock/variant selection, stale responses, deep links, empty/offline/error states, and analytics. Do not port `_2` pagination wholesale.                              |
| Cart and cross-session state      | `_2` has guest cart reconciliation in the checkout path                                                                                                          | Target reconciles guest lines against the server with a persisted customer-scoped plan, exact quantity confirmation, retry/review, and logout restore                                                                   | **Client recovery implemented.** Server idempotency is still needed to distinguish same-line updates from another device with certainty.                                                                                                  |
| Orders, returns, and support      | Both have orders, tickets, ticket details, and reviews; target has multiple generations plus shared image resolution                                             | Active target `/orders`, `/order_detail`, `/orderproducts` routes use `profile_legacy/orders`; support/reviews use dedicated modules and guards. Some newer order/profile surfaces are not routed                       | **Active paths mapped; eligibility/ownership and cancel/return backend behavior remain unknown.** No second order UI was ported.                                                                                                          |
| Account/profile                   | `_2` groups profile/order functions in `Profie`; target has `profile` plus `profile_legacy`                                                                      | Target bottom bar currently embeds `profile_legacy/profile`; a separate newer profile route is commented out. Session cleanup preserves guest cart and clears account-specific caches/state                             | **Active route mapped.** Delete-account server completion and profile-update contract still need sandbox/backend validation; avoid consolidating screens without a product/design decision.                                               |
| Website-specific product features | Target-only named modules include AI, coupons, and FAQ/help; target also has its own CMS/home and brand identity                                                 | `_2` does not have equivalent top-level modules for all of these                                                                                                                                                        | **Preserve and QA.** These are not parity deficits. Verify availability, guest policy, pricing/coupon rules, support escalation, and target content.                                                                                      |

### 9.3 Implementation sequence and exit gates

**Stage 0 — Freeze the baseline and map reachability (must precede broad ports)**

- Record clean/modified state and keep existing user edits intact.
- Extract a route inventory for both apps: route name, widget, binding, controller, middleware, entry points, arguments, and guest/auth policy.
- Mark each implementation `active`, `legacy`, `unreachable`, or `unknown`; resolve the target's duplicate checkout, cart, payment, profile, and order implementations.
- Build an API contract sheet for every commerce/auth route: method/path, headers, auth/CSRF, body fields/types, response envelope, side effects, timeout/idempotency behavior, and evidence source.
- **Exit:** no feature is labeled “missing” solely from a directory-name comparison; each critical flow has one confirmed active path.

**Stage 1 — Security and transaction integrity (highest risk)**

- Define public, guest, and authenticated route policies with product/backend owners. Add centralized target route guards only to confirmed private routes; preserve deep-link destination through login and restore it only after successful auth.
- Audit token/session lifecycle, logout/account switching, cache partitioning/clearing, OTP expiry/replay/rate limits, and permission checks at the API boundary.
- Complete the order state machine: `cart validated → order created → payment pending → payment confirmed/failed/unknown → order status loaded`. Model `unknown` separately from `failed`; a timeout or app interruption must trigger status lookup, not a fresh order/charge.
- For every gateway, document client result fields, server confirmation/status endpoint, idempotency key, webhook authority, retry safety, cancellation, delayed callback, and refund/void behavior. PayPal's current client-only completion is an unresolved contract gap.
- Keep COD/CSRF checkout separate from online API checkout. Verify totals/coupons/stock are server-authoritative and the backend prevents duplicate order/payment transitions.
- **Exit:** backend-supported status recovery is idempotent; sandbox scenarios prove exactly one order and one successful charge across duplicate taps, cancel, timeout, retry, and delayed callback.

**Stage 2 — Guest and account journey (policy-gated)**

- Decide the store policy: anonymous browse/cart, guest purchase, required account creation, allowed email/mobile auth modes, and terms/privacy acceptance.
- If guest checkout is allowed, port the behavior rather than screens: collect/validate contact and delivery data, create or link customer identity per backend rules, convert/merge cart once, restore checkout after OTP, and handle existing-account collision safely.
- If guest checkout is disallowed, keep a clear sign-in/register gate and preserve the guest cart and destination across auth without losing selected variants/coupons.
- Unify active profile/order routes after reachability mapping; verify delete-account confirmation and server completion, not just UI presence.
- **Exit:** guest/auth journey passes account-new, account-existing, OTP-expired, auth-cancelled, offline, and cart-merge cases with no cart loss or account leakage.

**Stage 3 — Catalog and merchandising parity**

- Compare product listing/detail, category tree, brands, variants, stock, filters, sorting, search autocomplete/results, recent searches, pagination, and deep links.
- Preserve target `ProductPagination` and category hydration unless evidence shows a gap. Adopt a category index only if target latency/request volume benefits and invalidation semantics are defined.
- Verify request cancellation/stale-response protection, pagination dedupe, filter reset, empty/loading/error/retry states, image fallback, and price/currency formatting.
- **Exit:** target-site API contract tests and representative UI states cover common, empty, malformed, and transient-failure responses; no stale request can overwrite current results.

**Stage 4 — CMS, forms, and content quality**

- Inventory target CMS widget registry, page slugs, schema versions, supported field types, unknown widget behavior, and local fallback behavior.
- Compare `_2` typed section/form models to target dynamic parsing. Port strict models only behind backward-compatible decoding or a migration path; unknown CMS sections must degrade safely rather than blank the page.
- Validate contact/support forms for dynamic required/choice fields, validation parity, submission errors, spam/rate limiting, and accessibility. Keep Daksh content, assets, colors, and copy.
- **Exit:** fixtures from real target CMS payloads render all supported sections; unknown/new fields do not crash; schema changes remain backward compatible.

**Stage 5 — Post-purchase, support, and target-only capability assurance**

- Verify order history/detail ownership, pagination, status updates, cancellation/return policies, reviews eligibility, ticket creation/detail, FAQ search, and notification deep links.
- Verify target-only AI, coupons, help/support, and guest discovery surfaces against target feature flags and APIs. Do not remove them to match `_2`.
- Audit accessibility, responsive layouts, localization/currency, analytics consent, and sensitive-data logging across the customer lifecycle.
- **Exit:** critical screens have loading/empty/error/offline states, actions reflect backend eligibility, and analytics/logging omit personal/payment secrets.

**Stage 6 — Release readiness and maintenance**

- Add tests with the feature owner: unit tests for parsers/state transitions; provider contract tests with mocked transport; widget tests for states and navigation; integration tests for critical purchase/auth journeys; sandbox end-to-end checks for external payment behavior.
- Run formatter, analyzer, full build for supported targets, dependency/security/license review, and platform-specific permission/configuration checks. Record baseline and new findings separately.
- Add observability for request correlation and transaction state using redacted identifiers; define alerting for payment/order mismatch, stuck pending orders, and repeated API failures.
- Maintain this roadmap as a living matrix with owner, priority, contract status, code status, test evidence, and release decision. A feature is `done` only when implementation, failure behavior, test evidence, and target-site acceptance are all recorded.

### 9.4 Prioritization rules

Use **P0** for payment/security/data-loss risk; **P1** for core customer journey and purchase conversion; **P2** for catalog/CMS scalability and reliability; **P3** for polish, optional growth features, and refactoring with no demonstrated customer risk. A reference-only feature becomes a candidate only after target product policy, backend support, user impact, and operating cost are known. Do not promise complete parity with the senior app: define a target-specific capability baseline and close the gaps that matter to Daksh customers.

### 9.5 Implementation progress from the user's “one go” authorization (2026-12-15)

The following target-side foundations are now implemented:

- Customer-only address, order, review, and support-ticket routes have a route middleware guard based on the local token/login state and expiry. The active login UI and registration path carry an approved intended route, arguments, and query parameters through OTP; successful authentication returns there. Guest sign-in links also return to cart, wishlist, coupons, or the account tab when those were the entry point. Checkout remains guest-browsable, but placing an order currently requires sign-in because no Daksh guest-order contract is established. The cart checkout sheet returns the user to checkout.
- A forgot-password OTP can no longer flow through the normal OTP login path and persist an authenticated session. The screen reports the known backend limitation honestly.
- Malformed stored token expiry values now fail closed for protected-route checks. Repeated login, registration, OTP verification/resend, and password-reset request submissions are blocked while their request is in flight.
- Guest-cart synchronization now fetches the server baseline, persists a customer-scoped per-line merge plan, sends only the remaining quantity delta to `/cart/manage`, and removes a local line only when the response confirms the exact target quantity. Ambiguous over-target quantities stay local for review; removed local lines no longer leave stale plans that block later syncs. Unconfirmed lines remain visible in a signed-in cart review panel with an explicit retry action. Logout/session cleanup preserves local cart lines and restores them to the guest cart. This is client-side recovery; simultaneous same-item updates from another device can still be indistinguishable from a completed merge, and server-supported idempotency is still needed for a strict guarantee.
- The active login controller is `CreateAccountController` inside the unified login/register view. Its OTP handoff now carries the approved destination through login and account creation; raw auth request logging was removed from this active path.
- Authentication and payment diagnostics no longer print raw login request bodies, OTP response/user records, payment IDs, gateway error payloads, PayPal callback maps, or full order responses. The legacy OTP/order files were included in the source scan even though the canonical OTP and routed order-detail implementations are active.
- Address and support-ticket follow-up audit fixed data-integrity defects: empty address responses now produce no selected index (rather than indexing an empty list), selection remains attached to the same saved address across refresh/removal, invalid/error-shaped address-list responses preserve the prior list, unauthenticated refresh clears private addresses and loading state, and address writes require a confirmed non-error response. Ticket detail/reply endpoints now interpolate and URL-encode IDs. Ticket attachment path resolution now uses the configured asset/API base URL instead of a literal `$url` string.
- The shared API provider and active address/profile/payment/support code no longer log authorization headers, request bodies, address records, password-change payloads, FCM tokens, payment signatures/IDs, or full server responses. An address form now reports success only after a non-null API response; malformed HTML/error responses are no longer guessed as successful writes. Dynamic form submission handles web/desktop platform labels, rejects invalid form slugs instead of silently submitting to `contact`, and limits displayed server messages.
- Category tree type values are URL-encoded before being used as path segments. Existing bounded category hydration and dynamic CMS normalization were retained; no unused reference-only category index or strict CMS model was added without a demonstrated target gap.
- Online payment success now requires a server order-status response with a recognized paid status, including PayPal. Following a failed/uncertain gateway flow, checkout checks `GET order/{id}` before any new gateway attempt; only an explicit failed/unpaid status unlocks a second confirmation tap. Pending/unknown/error states do not open another payment UI. A post-payment cart refresh cannot reclassify a server-confirmed payment as retryable.
- Nested `order`/`data` response envelopes are handled for order IDs, payment status, totals, and success navigation.

This remains **code implemented, not sandbox accepted**. Confirm the exact `order/{id}` response fields and gateway timing/status semantics for Daksh. A minimal order reference is persisted per signed-in customer and cleared on logout; gateway secrets and the full order response remain memory-only. After process restart, the app can reconcile the order and open order details, but cannot reconstruct a gateway retry unless the backend provides a safe retry/setup contract. Backend work is required for robust durable pending-order recovery, gateway-specific retry preparation, idempotency, authoritative webhook reconciliation, PayPal capture confirmation, refunds, and any unauthenticated password-reset token contract. Product/backend policy is required before guest checkout can be added. No live order or payment was submitted during this implementation pass.

### 9.6 Active route and target contract inventory

This is the current source-level map, not a claim that every server contract is runtime-accepted:

| Journey                   | Active target route and owner                                                                                                                                             | Source-visible API behavior                                                                                                                                                                                                        | Acceptance status                                                                                                                                                |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Login and OTP             | `/login` → `LoginView` → unified `CreateAccountView` / `CreateAccountController`; `/register` → `RegisterView` / `RegisterController`; `/otp` → canonical `OtpController` | `POST auth/login`, `POST auth/verify-otp`, and `POST auth/resend-otp`; active login forwards email and device details, adding password only when password mode is enabled                                                          | Source traced; endpoint success/error shape and OTP expiry/replay/rate limits need target API verification.                                                      |
| Forgot password           | `/forgetpassword` → forgot-password controller → OTP in recovery context                                                                                                  | Uses existing `auth/resend-otp` and `auth/verify-otp`; no unauthenticated password-update endpoint/reset-token contract was found                                                                                                  | Final password reset is backend blocked; no endpoint was guessed.                                                                                                |
| Cart                      | `/cart` and nested cart screens → `CartService`; local guest state persists under `local_cart`                                                                            | `GET cart`; signed-in changes use `cart/manage` and `cart/remove`; guest merge sends per-line product/variant IDs and quantity to `cart/manage?populate=*`                                                                         | Code path traced; exact response population and server idempotency need sandbox/backend confirmation.                                                            |
| Checkout                  | `/checkout`, `/payment`, and `/cart/payment` all reach `CheckOutController` through `CheckOutBinding`                                                                     | Cash uses `POST checkout/place-order` against the website base URL with CSRF cookie/token; online order creation uses `POST order/create`; payment confirmation uses `POST order/confirm-payment`; recovery reads `GET order/{id}` | Historical Daksh evidence exists for the website route; current code needs a safe runtime confirmation. Online/order/payment status contracts remain unverified. |
| Orders                    | `/orders`, `/order_detail`, `/orderproducts` bind order views/controllers under `profile_legacy/orders`                                                                   | List/detail use `order`; product review uses `reviews/product`; private routes have local-session middleware                                                                                                                       | Source path and route ownership mapped; server-side authorization, ownership, pagination, and status/action eligibility need runtime verification.               |
| Address, support, reviews | Address list/form, support-ticket list/detail, and `/my-reviews` use their current dedicated bindings and auth middleware                                                 | Address uses `customer/addresses`, `customer/addresses/add`, and `customer/addresses/{id}`; tickets use `customer/support-tickets/{id}` and `/{id}/replies`; reviews use `customer/reviews`                                        | Source paths and local selection/URL handling fixed; validation/error envelopes and server ownership checks need sandbox/API verification.                       |
| Profile                   | Bottom bar embeds `profile_legacy/profile`; newer `/profile` GetPage is commented. The active order routes also use the legacy tree.                                      | Profile data uses target auth/customer profile service; logout clears auth state and caches while preserving guest cart state                                                                                                      | Active UI mapped; duplicate generations remain in the tree and should not be deleted until all non-route entry points are checked.                               |
| Legacy checkout           | `lib/app/modules/checkout/view/CheckoutView` and singular `controller/CheckoutController` have no active `GetPage` route reference                                        | Contains a hard-coded address ID and a separate `order/create` path                                                                                                                                                                | Treat as unreachable legacy code; do not use it for target orders. Removal needs a separate dead-code/reference audit.                                           |

The route guard is a client navigation control only. The API must independently enforce customer identity and resource ownership. Runtime checks for cancellation/return eligibility, full order transitions, real gateway callbacks, CMS schema evolution, category lookup latency, and offline behavior remain outstanding; no backend or site policy was inferred from `_2`.

### 9.7 One-go implementation outcome and release gates

**Completed in the target source during this pass:** auth deep-link continuity through the active unified login/register/OTP flow; local route guards for confirmed customer-only pages; guest-cart recovery and logout preservation; pending order-reference recovery and server-status checks; address selection/empty-list handling; support-ticket ID and attachment URL resolution; API/form/path sanitization; and removal of sensitive request/response logging across the active and scanned legacy paths. Existing target search/pagination/category hydration and CMS widget compatibility were retained; no reference-only screen or target-site policy was invented.

**Still requires product/backend or sandbox evidence:** whether Daksh allows guest checkout; OTP replay/rate-limit policy; API-side resource ownership; idempotent guest-cart merge; the exact cash CSRF and online order/payment status envelopes; gateway/webhook/refund semantics (including delayed PayPal confirmation); delete-account completion; CMS schema/feature flags; and order cancellation/return eligibility. These are contract/release gates, not client-side assumptions to fill in.

**Validation in this pass:** formatted changed Dart files; full `dart analyze lib` reported zero errors, with 162 warnings and 986 informational notices across the source tree; `git diff --check` passed. The Flutter wrapper could not run because its SDK cache update hit a filesystem permission error, so the bundled Dart SDK was invoked directly. No tests, builds, live API writes, orders, or payments were run. Release acceptance is therefore still open.

The broader catalog/CMS/target-only audit and deduplication of legacy profile/order implementations remain follow-up items; their current target capabilities were preserved rather than replaced. Account deletion remains unexposed until the target's endpoint, reauthentication, retention, and deletion semantics are confirmed. A source-only implementation must not claim these release gates have passed.
