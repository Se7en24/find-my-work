# Slice 3 app side: handoff note (Mobile App Builder)

Status: built and verified on the local stack. The seeker Jobs tab runs on the real `nearby_jobs`, filters and the thin-supply rule, and there is a job detail screen on `get_job` with a disabled Apply button. Nothing was committed (the main session verifies and commits).

## What is built

**Data layer (`mobile/lib/data/feed/`)**
- `feed_models.dart`: `FeedJob` (the 24 keys of `nearby_jobs`, allow-list parser), `JobDetail` (the 28 keys of `get_job`), `FeedFilters`, `FeedQuery`, `FeedCursor`, `FeedConfig` (from `get_public_config().limits.feed`, with the plan's defaults while it loads), `FeedCategory`.
- `feed_api.dart` (interface) and `supabase_feed.dart` (real implementation: `nearby_jobs`, `get_job`, `set_seeker_area`, a select of `categories`). The app sends an area id and a distance only; no coordinates exist in the query type.
- `feed_cache.dart`: `FeedCache` interface, `FileFeedCache` (file in the app's private cache folder, `Directory.systemTemp`), `NoFeedCache` (default). Holds the allow-listed keys only, without `sort_dist_m`, without coordinates; one entry per area, distance and filter set (6 at most); keyed by user; cleared at log out.
- `api_error.dart` gains the stable codes `JOB_NOT_FOUND`, `SEEKER_PROFILE_REQUIRED`, `AREA_REQUIRED`, `INVALID_LIMIT`, `INVALID_CURSOR`, `INVALID_DATE_RANGE`, `INVALID_FILTER`. `PublicConfig` now carries `feed`.

**State (`mobile/lib/app/feed_providers.dart`)**: `feedApiProvider`, `feedFiltersProvider` (shared by the chips and the sheet, reset when the user changes), `FeedController` (first page, paging by the four cursor values, pull to refresh, thin supply, cache rules, slow timer, back-online), `jobDetailProvider`, `FeedRules` (pure: IST day ranges, query building, dropping started cards). `feedCacheProvider` lives in `session.dart` so log out can clear it. New providers do not auto-retry (a hidden retry loop would repeat calls).

**Screens**
- `features/seeker/jobs_screen.dart`: K02 feed. Header, "Near {area}" with Change area, one chip row (Today, Tomorrow, Next 7 days, Work type, Within km, Filters n), count line only when every job is on screen, day headers, "Same-day work for you" rescue group, cards, "Farther away" section, footers (loading more, error with Retry, "Load more jobs", end marker), banners (saved list offline, failed refresh with Retry, back online), skeleton with the 8 s slow line, T1 to T5 empty states, no-area state, no-profile state (opens the setup), a live-region result announcement and a "Refresh jobs" screen reader action.
- `features/seeker/filter_sheet.dart` (+ `feed/feed_parts.dart` for chips, banners, status blocks, skeleton): K04 filter sheet per 2.18.3 (apply on "Show jobs", close discards, Clear all stays open, pick a date within 60 days, categories from the table, "At least" only after a pay type, distance chips from config plus the profile distance as one extra selected chip). The header with Close is pinned. At large text the two buttons stack.
- `features/seeker/job_detail_screen.dart` and `job_place_map.dart`: K05. Opens with the card fields, loads the rest under them. Exact job: one point; approximate job: a circle of the server radius around the published centre, no pin; tiles failing: "Map not available."; lock rows; places and the standby sentence; Good to know; About; Employer block; sticky bar with "Applying opens soon." and a disabled Apply that sends nothing. "No longer available" is one screen for every cause.
- `widgets/job_card.dart` rewritten for `FeedJob` (ticket notch kept), `widgets/job_text.dart` (distance and place text shared by card and detail), `FmwFilterChip` gains semantic label and hint, `FmwSheetBody` gains an optional pinned close button, `EmptyState` gains an optional second button.
- Change area: `AreaPickerScreen(changeMode: true)` at `/area/change` (current area chosen, Save off until another is chosen, saves through `set_seeker_area`, failure keeps the old area with the shared message). Also used for the "no area" state.
- `Routes.jobDetail` (`/jobs/:id`, outside the tab shell so Back returns to the same place in the feed) and `Routes.areaChange`.

**Deleted**: the mock jobs (`Job`, `PayPeriod`, `MyJob`, `MyJobState`, `MockData.jobs`, `MockData.myJobs`, `FeedFilter`, `feedProvider`, `myJobsProvider`), the mock feed filter chips, the gallery job cards. The My Jobs tab now shows its empty state until slice 4. Alerts and the applicant card keep their placeholder data (slices 4 and 5); the alert titles no longer name a job.

## Tests (all in `mobile/test/`)
`feed_data_test.dart` (parsers, allow-list, config, IST days, query shape, filters, file cache), `supabase_feed_test.dart` (the real `SupabaseFeed` against a local HTTP server that plays PostgREST: request bodies, error mapping), `feed_screen_test.dart` and `feed_states_test.dart` (UX 2.18.10 states 1 to 19 and 25), `filter_sheet_test.dart` (20 to 24), `job_detail_test.dart` (26 to 32), `no_mock_jobs_test.dart` (S3-90, S3-71, no printing in the feed files). Fakes: `FakeFeedApi`, `MemoryFeedCache`, `testFeedJob`, `feedNow` in `test/support/`; `pumpApp` takes `feed`, `feedCache`, `now`.

## Not built, or different from the plan
- Map is a still map (no panning), so it never fights the page scroll; the plan allowed panning.
- "Show more / Show less" after 8 lines of the description is not built (the description shows in full).
- The empty-state drawing W09 is the existing placeholder ticket shape, not the half-open shutter drawing (whimsy assets do not exist yet).
- No "Verified" tag (G30), no report or block, no Apply (slice 4), no restricted or paused data (S6): the greyed card variant exists and is tested with a hook only.
- The T4 empty state (a chosen distance with nothing in range) has no emulator screenshot: the demo data has no worker with an empty 5 km circle and no other filter. It is covered by widget tests.
- Screen reader focus return to "Change area" after the sheet or picker is not done (the snackbar announces the result).
- Auto refresh when the app returns after 5 minutes (UX 2.18.2) is not built.
- The 2 s phone-side first page budget (S3-64) and the 200 percent scrolling frame time (S3-65) were not measured.
- Time shown on cards is the worker-facing IST wall time for every phone time zone.

## Known issues and notes
- Verified on the emulator (emulator-5554, local stack, demo set, test phone +919999900011): feed, filter sheet, thin supply, detail exact and approximate with real map tiles, no-match state, change area (read back from the database), offline with and without a saved list, 200 percent text. Screenshots are in `docs/screens/slice3/`. The last device run is after the final code change (the "under 0.1 km" text and the area row at large text); the screenshot files 01 to 17 and 19 were taken on earlier builds of the same screens, before those two small fixes.
- A job within 100 m of the worker's area reads "under 0.1 km" instead of "0.0 km".
- Demo and seed jobs have no `area_id` (backend note e), so their cards show the distance without an area name ("0.9 km"). Jobs posted with a place that has an area show "0.9 km, Kottayam".
- The category filter chip row keeps all chips in one scrolling row; at 360 dp the Within and Filters chips are off screen until the row is swiped (by design: "last chip partly visible").
- `Directory.systemTemp` is the app cache folder on Android and iOS; the system may clear it at any time, which only costs one skeleton.
- A session change while an imperative route is on the stack makes go_router rebuild that route; the area picker therefore pops first and updates the session after (found by a widget test).
- `FmwSheetBody.dart` had mixed line endings; it was normalised to LF (the index already is LF).
