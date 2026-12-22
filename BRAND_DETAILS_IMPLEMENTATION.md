# Brand Details Mobile Implementation

## Purpose

This document records the Brand Details work completed in the mobile application, the existing backend behavior that informed it, known limits, and the next steps for review. All implementation changes described here are mobile-side. The backend was accessed read-only and was not changed.

## Requirements captured from this chat

- Handle the new backend section identified by `id: "brands"` in the Flutter app, using its existing `content_json` rather than a hardcoded Popular Brands source.
- Cover all three backend brand modes: `all_brands`, `random_brands`, and `specific_brands`.
- Respect both infinite-scroll settings for each mode, as well as the CMS view mode, list orientation, configured item count, heading, and optional subheading.
- When a shopper chooses a brand, show products filtered by that brand and keep the brand filter active while product pages continue loading.
- Investigate the existing product-filter API and use it from the mobile app. Do not create or write backend routes or data. The backend access provided for this work was read-only.
- Match the parent storefront’s mobile presentation. The user-provided reference shows compact outlined brand-name pills for a horizontal Popular Brands row. The first mobile rendering used oversized cards, which the user flagged as visually poor; horizontal mode was then changed to compact chips.

## Context and backend findings

- The mobile layout response now includes a section with `type: "brands"` and an `id` such as `brands`. The local `log.txt` example has `heading: "Popular Brands"`, `brand_type: "all_brands"`, `view: "list"`, `list_view_type: "horizontal"`, `infinite_scroll: true`, and `no_of_items: "1"`. Its initial brand array contains CapturePro.
- The CMS section accepts the brand selection modes `all_brands`, `random_brands`, and `specific_brands`, plus list/grid and horizontal/vertical presentation settings.
- The mobile layout endpoint prepares the section's initial brand array. For All, the backend limits/sorts the initial set; for Random, it samples the initial set; for Specific, it resolves the selected IDs and returns those selected brands.
- The existing `GET /brands` endpoint supports page/count pagination. It returns paginated brand data and metadata. Its ordering is by creation date, and it does not expose a random-selection parameter.
- The existing product endpoint already supports brand filtering and product pagination. The Search brand tap uses the app's current product search/filter flow; no new product endpoint was introduced.
- Brand Details' backend section logic does not itself provide a continuation cursor for its infinite-scroll setting. The mobile app therefore uses the existing `/brands` pages for All/Random continuation and the complete selected array for Specific continuation.
- In the app, product searches go through `BasicProvider('products')` and `ProductService.buildQueryParams`. Brand filters serialize as `brand` values from `FilterModel.brands`; result-page requests reuse that filter model. The backend product pipeline resolves these brand slugs and returns the standard paginated product result.

## Mobile changes

### CMS registration and rendering

- Added `BrandHome` in `lib/components/home_component/home_brands.dart` and registered the `brands` section in `lib/core/foduuStudio/register_default_widgets.dart`.
- The widget reads the section heading/subheading, brand mode, `view`, `list_view_type`, item count, and infinite-scroll setting from `content_json`.
- Grid mode renders brand tiles. Vertical list mode renders brand rows. Horizontal list mode now renders compact, single-line pill chips with the same restrained border treatment as the provided parent-store screenshot. This replaced the overly large horizontal logo cards that made the brand name wrap and consumed too much vertical space.
- Missing brand logo data no longer affects the compact horizontal-chip presentation, because the horizontal mode is text-first. Grid and vertical modes can still show a logo or a store icon fallback.

### Brand selection and pagination

- All and Random start continuation from page one of the existing `/brands` endpoint, then deduplicate against CMS-provided brands. This matters because the CMS initial list can be sorted or sampled differently from `/brands`.
- Specific mode reveals the complete `brands` array from the CMS response in configured-size chunks.
- Horizontal infinite-scroll mode prefetches while its content is too short to scroll, stopping once the row can scroll or pagination ends. This handles configurations such as `no_of_items: "1"`, where waiting for a swipe would otherwise prevent pagination from ever starting.
- Brand taps in Search apply the existing product brand filter. Brand taps from the general registered widget use the existing shop navigation with the brand identifier.
- The Search filter sheet loads brands on demand and follows `/brands` pagination so its brand options are not limited to the first API page. Concurrent requests share one in-flight load.

The current mode behavior is:

| Brand mode | Infinite scroll off | Infinite scroll on |
| --- | --- | --- |
| All | Show the CMS-provided set up to the configured item count. | Keep the CMS set, then continue through `/brands` pages, deduplicating and alphabetically sorting the brands currently loaded. |
| Random | Show the CMS-provided random set up to the configured item count. | Keep the CMS sample, then fetch regular `/brands` pages and shuffle each page locally. This is incremental, but not a globally random sample of all remaining brands. |
| Specific | Show up to the configured item count from the selected brand array. | Reveal further selected brands from the same CMS array in configured-size chunks; no extra API request is needed for these selected entries. |

For `view: "grid"`, the configured count is derived from `rows × columns` when those values are present; otherwise the widget uses the backend list endpoint's default count of 10. For list view, the widget reads `no_of_items` (with `count` and `number_of_items` fallbacks), also defaulting to 10 when missing or invalid.

### Search integration

- Removed the old hardcoded Popular Brands row from Search and replaced it with the CMS section.
- In the zero-query Search browse layout, the registered CMS widget renders the section. In the autocomplete/empty-suggestion state, Search reads the same section's `content_json` and renders the CMS brand widget directly.
- A brand tap in Search passes the brand slug into the existing `fetchProductsByBrand` flow. The controller updates `FilterModel.brands`, switches to product results, and requests page one. Its normal next-page request builds parameters from the same active filter.
- Search discovery hydrates its initial local brand list from the CMS section. The separate complete list for the filter sheet is fetched only when the filter is opened.
- The Search CMS widget uses a stable key so normal Search rebuilds do not reset the brand scroll/pagination state.
- Horizontal brand pagination now starts near the end of a genuinely scrollable row. When more brands may exist but the row does not overflow, a trailing chevron lets the shopper request them instead of triggering an automatic fetch and showing a detached spinner.
- Horizontal loading feedback is attached to the chip row as a trailing loading chip. Scroll chevrons appear only when the row has off-screen content or another page may be available; a left cue appears after the shopper moves away from the start.
- Switching between browse, autocomplete, and results uses a short fade/slide transition. Choosing a brand carries its display name into a compact brand header with a clear-filter action.
- A single product result for a selected brand uses the wider horizontal product card. The end-of-results marker is compact and sits closer to the result content.

### Existing Search changes preserved

The Search files also contain refinements outside Brand Details. They were preserved while integrating the CMS brand section:

- Search result/category/blog images use a shared network-image helper with bounded image-cache sizing and placeholder/error fallbacks.
- Category thumbnails are clipped to their circular presentation, and result thumbnails have explicit dimensions.
- Search uses its own search bar and excludes the duplicate CMS search block; it also omits spacer blocks in the Search layout.
- The existing filter sheet and product-result behavior remain the entry points for filter choices and filtered product results.

## Known limits and decisions

- The backend `/brands` endpoint has no Random continuation mode. The initial Random set is backend-sampled; subsequent pages come from the regular paginated endpoint and are shuffled locally per page. That avoids adding or assuming a backend API, but it is not equivalent to globally random sampling across all remaining brands.
- The live parent storefront URL could not be loaded by the available browser tool. The horizontal chip styling follows the user-provided parent-store screenshot.
- Backend writes were neither made nor required. Credentials are intentionally not recorded here.

## Verification completed

- Formatted the changed Dart files with the Dart formatter.
- Ran `git diff --check` on the Search and Brand Details changes; it reported no whitespace errors.
- Did not run tests or a build during this work.

## Files involved

- `lib/components/home_component/home_brands.dart` — Brand Details rendering, modes, tap behavior, and brand pagination.
- `lib/core/foduuStudio/register_default_widgets.dart` — CMS registry entry for `brands`.
- `lib/app/modules/search/views/search_view.dart` — CMS Popular Brands rendering, Search brand tap callback, and lazy filter-list load.
- `lib/app/modules/search/controllers/search_controller.dart` — CMS brand hydration, full paginated filter-brand loading, and existing product-filter flow integration.
- `log.txt` — captured layout example used to check the `brands` section configuration and sample item count.

## Next steps

1. Review the horizontal chip row on a device/emulator against the supplied storefront screenshot. Check small screens, long brand names, one-brand sections, chip spacing, and heading/See all alignment.
2. Exercise each CMS combination: All, Random, and Specific; horizontal and vertical list; grid; infinite scroll on/off; one-item and multi-item counts; and empty or missing logo data.
3. Verify horizontal prefetch behavior when one item does not overflow, and verify that it stops when `/brands` has no next page. Confirm vertical/grid continuation and Specific local chunking too.
4. Tap a brand in Search and inspect the outgoing `/products` request: it should carry the brand slug. Load another product page and confirm the filter remains applied. Open the filter sheet and confirm it can consume all `/brands` pages.
5. Decide whether Random continuation can use regular `/brands` pages with local shuffling, or whether a future backend change should expose a random continuation contract. No backend write or route change is part of the current mobile work.
6. After visual and behavior review, run the project's normal analyzer/build and relevant tests in the intended Flutter environment.
