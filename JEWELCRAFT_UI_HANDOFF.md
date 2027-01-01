# JewelCraft Mobile App: UI Parity Handoff

| | |
|---|---|
| **Status as of** | 1 January 2027, 18:03 IST |
| **Repository** | `fastify-public-mobile-app-templates` (Flutter, GetX) |
| **Branch** | `foduu_ecommerce`, last commit `f739e2e4` |
| **Commit state** | Nothing from this work is committed |
| **Phase** | Home screen implemented, partly verified |

## 1. Objective

Make the mobile app look and feel like the new storefront design.

| Reference | URL | Role |
|---|---|---|
| Design reference | https://yomystore.site/jewel-ecom/ | Static HTML from the web frontend developer. **This is the target look.** |
| Current live website | https://jewel-ecomm.foduu.store/ | Parent site, which has some issues |
| Home API | `GET https://jewel-ecomm.foduu.store/api/mobile-app/home` | Server-driven layout the app renders |

Design language: deep plum `#4f3267`, dark plum text `#2a1735`, gold `#c9a227`, Cormorant Garamond headings, Jost body, Great Vibes script accents.

### Decisions already made
1. **Colours** come from the admin panel. Fonts and the gold accent live in the app.
2. **Home screen first.** Other screens follow after review.
3. **Render only what the API sends.** Do not hardcode the "Since 1987" story banner or the "Jewels That Inspire" lookbook.
4. The template should stay reusable for other stores.

## 2. Architecture in brief

- The Home screen is built from `sections[]` returned by the API.
- `lib/core/foduuStudio/register_default_widgets.dart` maps each section `type` to a widget.
- `lib/core/foduuStudio/foduu_studio_layout_mixin.dart` fetches and builds the layout.
- Widgets live in `lib/components/studio_widget/`.
- Theme: `lib/constants/dynamic_theme.dart`. At launch the colours come from `public-settings` → `storeSettings.app_theme_color` (`lib/main.dart`). The `theme_color` in the Home response is applied only through the web socket update path.
- Requests need the `access-key` header (`lib/app/data/basic_provider.dart`, key configured in `lib/core/config/app_config.dart`).

## 3. Work completed

| Area | Change | File |
|---|---|---|
| Fonts and accent | Lato replaced by Jost and Cormorant Garamond; `AppAccents.gold` and `AppAccents.script()` added | `lib/constants/dynamic_theme.dart` |
| Bottom bar | Hardcoded `Lato` removed from labels | `lib/app/modules/bottomar/views/bottombar_view.dart` |
| Section headers | Centred serif title and "View all"; new `StudioEyebrow`; `"_"` treated as empty | `studio_common_widgets.dart` |
| Rich text | Short plain text renders as a small uppercase label | `studio_rich_text_component.dart` |
| Trust badges | Variant picked from data: headings only → ticker; has `footer` → review carousel; otherwise → grid. `view` and `no_of_columns` are now ignored | `studio_trust_badges.dart` |
| Hero slider | Label, serif title with script word, description, real buttons parsed from the HTML in `link` | `studio_slider.dart` |
| Categories | New `overlay` cards: horizontal = tall cards, vertical = full-width banners; placeholder when no image | `studio_category.dart` |
| Products | New card (badge, heart, serif name); grid honours `count`; Shop and Search grid use the same card | `product_grid_card.dart`, `studio_products.dart` |
| Image addresses | `<24-hex website id>.foduu.store` hosts (404) are rewritten to the store domain | `lib/constants/helper_functions.dart` |
| Test data | Saved Home response | `test/fixtures/home_sections.json` |
| Tests | Builds every section in light and dark | `test/home_sections_test.dart` |
| Preview launcher | Shows the proposed design from the saved data | `tool/preview_home.dart` |

Widget files without a path are in `lib/components/studio_widget/`.

Behaviour changes to be aware of:
- Product cards show a "SALE" badge instead of the "x% off" figure.
- Hero slide text is always white; the `dark_background` flag is ignored.
- Hero buttons such as "Explore Bridal" open the Shop tab **without applying the filter**.

## 4. Verification status

| Item | State |
|---|---|
| `flutter analyze` | No errors (warnings and infos remain) |
| Home, widget registry and resilience tests | Passed |
| Full `flutter test` | **3 failures:** `auth_route_guard_test` (setup), `cart_service_sync_test` (one case), `widget_test` (default counter test). Not checked whether they failed before this work |
| Seen on iPhone 18 Pro simulator | Ticker, hero slider, trust badges, Occasion cards (before the image fix), Kevatch Promise, reviews |
| **Not yet seen** | First two category sections, product grid, dark mode, image fix, bottom bar in the preview, small screens, large text |
| Live Home data with the new design | Not seen. The app was signed out on the Login screen |
| Android | Not run |

The backend returned 403 on `/api/mobile-app/*` earlier in the day. It returned 200 again by about 17:50.

## 5. Concurrent work: read before editing

Auth screens (login, register, OTP, forgot password), `lib/app/modules/auth/widgets/` and `lib/app/routes/app_pages.dart` were being edited by **another session** during this work. It appears to follow a separate plan:

`~/.gemini/antigravity/brain/3b1b2287-dca1-4a36-aca1-b3f794d8338f/register_screen_and_transition_plan.md`

Do not edit those files without confirming that work is finished. Many other files also had uncommitted changes before this work started. Never revert, stash or discard them.

## 6. Remaining work

### P0: Finish and verify Home
- [ ] Run the preview and check every item in "Not yet seen".
- [ ] Confirm the Occasion cards now load their images.
- [ ] Sign in and check the real app with live data.
- [ ] Check whether the 3 failing tests also fail without these changes (use a separate worktree or copy; do not stash).
- [ ] Review the diff, then commit in logical pieces once approved.

### P1: Admin panel (owner: store admin or backend team)

| Setting | Value |
|---|---|
| Light theme | `primary #4f3267`, `onPrimary #ffffff`, `secondary #2a1735`, `onSecondary #ffffff`, `background`/`surface #ffffff`, `onBackground`/`onSurface #2a1735` |
| Dark theme | `primary #c9b3d9`, `onPrimary #2a1735`, `secondary #2a1735`, `onSecondary #f8f5fb`, `background`/`surface #150c1b`, `onBackground`/`onSurface #f8f5fb` |
| Slider | `height: 400` |
| All 3 category sections | `layout: overlay` |
| "Crafted for Every Chapter", "Shop by Occasion" | `list_view_type: vertical` |
| Products | `view: grid`, `columns: 2`, `count: 8` |
| Optional | Add a `search` section at the top of Home |

Content fixes:
- [ ] Upload images for categories that have none in "Shop by Category" and "Crafted for Every Chapter" (5 of 6 were missing in each in the saved response).
- [ ] Re-upload `2027/01/01/Refresh-f0fbd667.svg` and `2027/01/01/badge-check-e03393be.svg` (404 when checked).
- [ ] Rename the 4th badge of the second group to "Certified Diamonds" (it repeats "Free Insured Shipping").
- [ ] Replace "testing product" entries.
- [ ] Fix `download_url` values that point to the website-id subdomain.

### P2: Other screens
The reference site's other pages have **not been analysed yet**. Suggested order:
1. Product details
2. Shop and category listing
3. Cart and checkout
4. Wishlist, profile, orders

### P3: Polish
- [ ] Make hero buttons apply their filter (`?collection=`, `?filter=`, `?max=`).
- [ ] Story and lookbook banners, once the backend sends them as sections.
- [ ] Decide whether to bundle the fonts (they are downloaded at runtime by `google_fonts`).
- [ ] Decide whether to show the discount percentage on product cards again.

## 7. How to run

```bash
# Real app (live API)
flutter run

# Proposed design from saved data (iOS simulator only)
flutter run -t tool/preview_home.dart --dart-define=ROOT=$PWD
#   --dart-define=DARK=true     dark mode
#   --dart-define=SCROLL=900    start further down the page

# Checks
flutter analyze
flutter test
```

The preview replaces the installed app on the simulator and shares its storage. Run `flutter run` afterwards to restore the real app.

## 8. Working rules

- `graphify-out/` holds a code graph. Use `~/.local/bin/graphify def|callers|outline|query` before searching source, and `~/.local/bin/graphify update .` after code changes (see `CLAUDE.md`).
- `log.txt` (repo root) holds the original API response.
- Check callers before changing shared widgets.
- Do not put passwords or keys in documents, prompts or commits. Server access was not used in this work.

## 9. Ready-to-use prompt

Copy this into a new Claude session opened in the repository:

```text
Read JEWELCRAFT_UI_HANDOFF.md and CLAUDE.md first.

Goal: make the app match https://yomystore.site/jewel-ecom/.

Do P0 from section 6: verify the Home screen on the iOS simulator in light and
dark mode, compare each section with the reference site, and fix what differs.

Rules:
- Do not touch the auth screens or app_pages.dart unless I confirm that work is done.
- Do not revert or stash existing uncommitted changes, and do not commit until I ask.
- Render only what the API sends; colours come from the admin theme.
- Tell me clearly what you verified on screen and what you did not.

When P0 is done, show me screenshots and a short plan for the Product details
screen before writing code.
```
