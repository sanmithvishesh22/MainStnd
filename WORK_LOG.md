# MainStnd — Work Log

Plain running log of who worked on what, when, and what state it was
left in. This exists because the project runs on one shared machine —
it substitutes for the context people on separate machines would get
for free just by seeing each other work.

> **Corrected 28 August 2026: it does not run on one shared machine.**
> Sanmith and the teammate each work on their own laptop with their own
> clone. The log matters *more* for that reason, not less — and it is why
> `Phases.md` 0h requires `core.hooksPath` to be set once per clone.

**This is the single active work log for the project** (`Rules.md` Section 7:
one file at the repo root, newest first). `DOC/WORK_LOG-reconciled.md` is a
**frozen historical reconciliation copy** as of 28 August 2026 — read it for
pre-closure wording, never write to it.

**Format:** newest entries at the top. One entry per session, even if
short. Note any Firebase console changes explicitly — those are global
and won't show up in a git diff. **The `Branch:` line in the template
below is historical — the project is single-trunk since Phase 0, so it
is always `main` (see `Rules.md`).**

---

## Template for new entries

```
## YYYY-MM-DD — [Name] — [Part N or "general"]

**Branch:** flow/...
**Did:**
- ...

**Left in this state:**
- ...

**Firebase console changes made (if any):**
- ...

**Next person should:**
- ...
```

---

## 2026-10-19 — Sanmith (with OpenCode) — Bike detail Fuel tab: rolling-period filter (uncommitted, unpushed)

**Branch:** main

**Did:**
- The bike detail screen's **Fuel tab** is no longer a placeholder: it
  shows the bike's fill-ups over a selectable rolling period --
  `1 Month` (default), `3 Months`, `6 Months`, `1 Year`, `All Time` --
  with a dropdown on the tab and the existing Fuel summary card above the
  rows. The tab opens on `1 Month` every time, and leaving and coming
  back to it starts over on `1 Month` (no filter storage anywhere).
- New `lib/features/fuel/domain/fuel_period.dart`: the period enum with
  its option and heading labels, the calendar arithmetic
  (`subtractCalendarMonths` / `subtractCalendarYears`), the cutoffs, the
  filter (`fillUpsInPeriod`) and the totals (`fuelTotals`). Cutoffs are
  CALENDAR arithmetic, not day counts: 31 March minus one month is
  28 (or 29) February, 29 February minus one year is 28 February, and
  the time of day is preserved. A limited window is [cutoff, now]: the
  cutoff instant is in, anything strictly older is out, future-dated
  records are out. `now` is injected everywhere, so the tests are
  deterministic.
- Ordering is explicit and shared: event timestamp descending with id
  descending as the tie-break -- the same order
  `FillUpRepository.readByBikeNewestFirst` returns, so the list is
  newest-first for every filter.
- Reuse, not duplication: the tab renders the SAME `MonthSummaryCard`
  the dashboard and the Fill-up History screen use (it gained an
  optional `periodLabel` so the heading can read `LAST MONTH` /
  `LAST 3 MONTHS` / `LAST 6 MONTHS` / `LAST YEAR` / `ALL TIME` instead
  of the calendar-month heading; the default heading is unchanged), the
  SAME row widget (`_HistoryRow` is now the shared `FillUpHistoryRow`),
  the SAME repository read, and the SAME aggregation (`monthFuelSummary`
  now delegates to the shared `fuelTotals`). One card, one aggregation,
  one ordering, one row design.
- Architecture: the maintenance feature must not import the fuel feature
  (Rules.md Section 8), so the tab arrives through a new
  `fuelTabBuilder` seam -- the same shape as the T-401 `ridesTabBuilder`
  -- wired in the composition root (`main.dart`) and threaded through
  `HomeDashboardScreen` and `BikeListScreen`. Without a builder the tab
  keeps its truthful placeholder.
- The dashboard Fuel Summary card and the Fill-up History screen are
  UNCHANGED: they stay on the current CALENDAR month. Only the bike
  detail Fuel tab filters on a rolling window.
- Tests: new `fuel_period_test.dart` (18 unit tests: 31 March ->
  February, leap years, year-boundary subtraction, time of day
  preserved, per-period cutoffs, the cutoff instant included, future
  records excluded, All Time, newest-first with the id tie-break,
  order-independence, totals) and `fuel_tab_test.dart` (9 widget tests:
  opens on 1 Month with the rolling month only, summary totals match the
  rows, all five dropdown options, 3 Months and All Time widen the
  window and the totals, newest-first for every filter, the empty
  period shows the empty state and zero totals, a record that arrives
  later is filtered and ordered correctly, leaving and reopening
  restarts on 1 Month). Three seam tests in the bike detail screen test
  file (injected content, placeholder without a builder, the other tabs
  untouched). Full `flutter test` **1261/1261 passed** (1231 + 30
  new); `flutter analyze` clean.

**Left in this state:**
- Uncommitted, unpushed per instructions. Mine: `fuel_period.dart` (new),
  `fuel_tab.dart` (new), `fill_up_history_screen.dart` (shared totals,
  shared comparator, `MonthSummaryCard.periodLabel`, the row promoted to
  `FillUpHistoryRow`), `bike_detail_screen.dart` (the seam),
  `bike_list_screen.dart` and `home_dashboard_screen.dart` (the seam
  plumbing), `main.dart` (the wiring), the two new test files, the bike
  detail test file, plus this entry. Pre-existing uncommitted work in
  the same files preserved. No Firestore/rules/config changes, no sync
  or persistence changes, no app version change.

**Firebase console changes made this session:**
- None.

**Next person should:**
- Review, commit, and push normally.
- Confirm on-device: the Fuel tab opens on 1 Month, the dropdown
  switches the window and the totals together, and the dashboard card
  and Fill-up History still show the calendar month.

## 2026-10-19 — Sanmith (with OpenCode) — Fill-up History scoped to the current calendar month (uncommitted, unpushed)

**Branch:** main

**Did:**
- Fill-up History now shows ONLY the current calendar month. The screen
  already read the whole per-bike history
  (`FillUpRepository.readByBikeNewestFirst`) and already computed the
  summary card from `thisMonthFillUps`, but the ROWS were rendered from
  the unfiltered list — so the card said "this month" while the list
  showed everything. The rows now come from the same filtered collection
  as the card, so litres and cost can never disagree with the rows.
- `thisMonthFillUps` rewritten to use explicit calendar boundaries:
  `monthStart` (first instant of the month, inclusive) to
  `nextMonthStart` (first instant of the next month, exclusive), in local
  time. `DateTime` normalizes month 12 → 13, so December rolls into
  January of the next year and January into February of the same year
  with no special case. Not a rolling window: 25 Sep is excluded on
  19 Oct even though it is inside 30 days.
- Ordering is explicit now: event timestamp descending with id
  descending as the tie-break for equal timestamps — the same
  deterministic order the per-bike query uses, so the list keeps it no
  matter how the input was assembled. The screen computes ONE `now` and
  passes it to both the filter and the totals, so a midnight rollover
  cannot split the card from the rows.
- UI untouched: app bar, backdrop, summary card, empty states, fill-up
  rows, pump icon, and FAB are all exactly as they were. The
  "No fill-ups this month yet." empty state already existed and now
  becomes reachable. Navigation is unchanged — the dashboard card still
  opens Fill-up History for the displayed bike, and the dashboard's own
  card already used the same `monthFuelSummary`, so the two agree.
- Tests: new `fill_up_history_month_filter_test.dart` (16 tests: unit
  group with an explicit `now` for the calendar window — previous/next
  month, previous year, not-a-rolling-window, start-inclusive and
  next-month-exclusive boundaries, December→January and January→
  February year rolls, newest-first with the id tie-break, summary
  totals; widget group for the screen — other months' rows hidden,
  newest-first order, totals matching the filtered rows, the month
  empty state, the no-records empty state, and a record added later in
  the month showing on the next open). Seeds in the three existing
  fuel/dashboard test files were moved to the running month (they were
  pinned to Sep/Oct 2026 and silently fell out of the month window);
  the dashboard test keeps its September seeds for the "summary starts
  at zero" case and gained a current-month seeder for the history
  navigation cases. Full `flutter test` **1231/1231 passed** (1215 + 16
  new); `flutter analyze` clean.

**Left in this state:**
- Uncommitted, unpushed per instructions. Mine:
  `fill_up_history_screen.dart` (filter, sort, row source),
  `fill_up_history_month_filter_test.dart` (new), the three fuel test
  files and `home_dashboard_screen_test.dart` (seed dates only), plus
  this entry. Pre-existing uncommitted work in the same files (the
  newest-first query switch, the `FuelPumpFillIcon` refactor) preserved.
  No Firestore/rules/Firebase-config changes, no sync or odometer
  changes.

**Firebase console changes made this session:**
- None.

**Next person should:**
- Review, commit, and push normally.
- Confirm on-device: the history list matches the dashboard's month
  card, and that a month rollover empties the list and the card
  together.

## 2026-10-19 — Sanmith (with OpenCode) — Combined "Service & Warranty" tab (uncommitted, unpushed)

**Branch:** main

**Did:**
- Merged the bike detail screen's separate **Service** and **Warranty**
  tabs into one **Service & Warranty** tab. `DefaultTabController` length
  5 → 4; the strip is now `Service & Warranty | Document | Rides | Fuel`,
  and the `TabBarView` children were re-ordered to match (the old
  `Warranty` entry was the truthless "Coming soon" placeholder — the real
  warranty UI is the `_WarrantySection` that already lived inside the
  service tab, so that placeholder is gone, not relocated).
- `_ServiceTab` → `_ServiceAndWarrantyTab`. No business logic moved or
  rewritten: the reminder chain (`nextServiceReminderProvider`), the
  purchase-date row, the service history, the cost tier, and the warranty
  provider chain all keep their own providers and their own callbacks. The
  only structural change is a shared `_SectionTitle` heading widget
  (same 16/w700/white style the screen already used) so the combined tab
  reads as four headed sections — **Service**, **Warranty**, **Costs**,
  **Service history** — instead of one undifferentiated block.
- Tab bar fit: `labelPadding` horizontal 16 → 12 so the longer label
  still fits the strip on a narrow phone (~350 dp of labels in total at
  14/w600 with the app's Roboto). The label is never truncated, and the
  strip stays scrollable as before. Colors, typography, the amber
  indicator and the spacing are otherwise untouched.
- Tests: 5 new widget tests in `bike_detail_screen_test.dart` (tab
  labels and count, the old `Service`/`Warranty` tab labels are gone,
  both sections present inside the combined tab, Document/Rides/Fuel
  still open their own content, the label renders in full with no
  ellipsis, the strip fits without horizontal scrolling). The test
  helper now also overrides `documentsStreamProvider` so the Document
  tab is deterministic offline. Full `flutter test` **1215/1215 passed**;
  `flutter analyze` clean.

**Left in this state:**
- Uncommitted, unpushed per instructions. Mine:
  `bike_detail_screen.dart` (tabs, tab content, section headings) and
  `bike_detail_screen_test.dart`, plus this entry. Pre-existing uncommitted
  work in both files (the service-classification display and its tests)
  preserved. No Firestore/rules/Firebase-config changes.

**Firebase console changes made this session:**
- None.

**Next person should:**
- Review, commit, and push normally.
- Confirm on-device: the combined tab label is fully visible on a narrow
  phone, and that the warranty block still reads as its own section.

## 2026-10-10 — Sanmith (with OpenCode) — Catalog-driven Year dropdown (uncommitted, unpushed)

**Branch:** main

**Did:**
- Replaced the typed Year field with a read-only catalog dropdown reusing
  the Brand/Model/Variant inline list (same width/position/styling, year
  strings only). New `VehiclesRepository.
  productionYearsForBrandModelVariant`: expands each matching record's
  `[productionFrom, productionTo ?? currentYear]` inclusively, combines
  records into a sorted/deduped list, and contributes nothing for
  unusable bounds (end before start, future/past-floor start) -- the
  resolver's safe-failure policy, so suggestions can never disagree with
  resolution. `currentYear` is a parameter read dynamically, never
  hardcoded. Year stays blank (no auto-select); Brand/Model/Variant
  changes clear it and regenerate; incomplete selection or empty ranges
  show guidance, never invented years. `_resolve` untouched, so T-104
  eligibility/ambiguity checks apply unchanged. Schema note:
  `productionFrom` is NOT NULL (hydrator fails fast on missing), so the
  "missing lower bound" edge is a corrupt-value case, covered by the
  bounds check.
- Tests: 5 repository unit tests (closed/open/current-year-start ranges,
  overlapping+disjoint combine, invalid bounds, variant scoping) + 6 new
  widget tests (blank start, no-selection guidance, closed+open combine,
  variant change clears, invalid-range guidance, dropdown-selected year
  resolves); two older tests now pick the year from the list. Full
  `flutter test` **1072/1072 passed** (1063 + 9 new); `flutter analyze`
  clean. Debug note: the first variant-change test failure was correct
  list behavior (committed `Standard` filters the reopened list) -- the
  test now clears the field first, as a user would.

**Left in this state:**
- Uncommitted, unpushed per instructions. Mine: `vehicles_repository.dart`
  (year query), `add_bike_screen.dart` (year field + state), both
  repository/autocomplete test files, plus this entry. Pre-existing
  `data-handoff/` work preserved. No Firestore/seed/workbook writes, no
  resolver changes.

**Firebase console changes made this session:**
- None.

**Next person should:**
- Review, commit, and push normally.
- Confirm on-device: year lists per variant, guidance states, Identify.

## 2026-10-10 — Sanmith (with OpenCode) — Add Bike Year starts blank (uncommitted, unpushed)

**Branch:** main

**Did:**
- Removed the current-year autofill (`_year.text = ...` in `initState`);
  Year opens empty. One-line change plus a comment: empty/unparseable
  input still parses to `-1`, which the unchanged T-104 checks reject as
  a data integrity failure -- no silent substitution, no validation
  change. Brand/Model/Variant/Displacement behavior untouched.
- Tests: new `year` group in `add_bike_autocomplete_test.dart` (starts
  blank, manually entered year resolves, empty year keeps existing
  validation); two existing resolution tests now enter the year
  explicitly; one stale `(year is prefilled)` comment corrected. Full
  `flutter test` **1063/1063 passed** (1060 + 3 new); `flutter analyze`
  clean.

**Left in this state:**
- Uncommitted, unpushed per instructions. Mine: `add_bike_screen.dart`
  (initState only), the two screen test files, plus this entry.
  Pre-existing `data-handoff/` work preserved. No Firestore writes.

**Firebase console changes made this session:**
- None.

**Next person should:**
- Review, commit, and push normally.

## 2026-10-10 — Sanmith (with OpenCode) — Catalog-backed autocomplete, all four Stage 1 fields (uncommitted, unpushed)

**Branch:** main

**Did:**
- **Add Bike Stage 1 now suggests from the hydrated catalog.** Brand/Model/
  Variant open inline suggestion lists directly below their fields (same
  column = same width, name-only rows, empty-query shows all, typing
  filters, tap commits canonical spelling and closes, tap-outside/focus
  change dismisses without clearing text, guidance rows when the parent is
  unselected, no-results state, capped scrollable height).
- **Repository gained four discovery reads** on the same `vehicles` table
  (no second source of truth): `distinctBrands`, `modelsForBrand`,
  `variantsForBrandModel` (Standard-first, case/space duplicates collapse
  deterministically, genuine variants all listed), and
  `displacementsForBrandModelVariant`. Dedup rule: contract-fixed spelling
  wins for the standard group (`Standard`), else most-frequent raw
  spelling, ties lexicographically smallest.
- **Variant→displacement autofill:** selecting a variant fills the field
  only when its records agree on exactly one displacement (whole values as
  `249`, fractional as stored), with an `Auto-filled from the catalog.`
  caption; conflicts/unknowns fill nothing; manual edits convert it to a
  user value; a checked `I don't know` is never overridden; Brand/Model
  changes clear Model/Variant/displacement (stale auto values can never
  survive). Discovery filtering is normalized-substring (e.g. `v stro` →
  `V-Strom SX`) and assists only -- the T-104 resolver is untouched and
  remains the sole authority at Identify time.
- **Tests:** 4 repository unit tests + 27 widget tests
  (`add_bike_autocomplete_test.dart`, real in-memory catalog + real T-104
  service) covering every §9 bullet except keyboard-visibility (no
  meaningful widget assertion; inline layout keeps lists inside the scroll
  view). Full `flutter test` **1060/1060 passed** (1029 + 31 new);
  `flutter analyze` clean.
- Debug note: an early failure traced to the dropdown correctly showing
  the stored `standard` casing -- fixed by pinning the standard group to
  the contract `Standard` spelling rather than changing seeds.

**Left in this state:**
- Uncommitted, unpushed per instructions. Mine (on top of the still-
  uncommitted T-104 amendment): `vehicles_repository.dart`,
  `add_bike_screen.dart`, `vehicles_repository_test.dart`,
  `add_bike_autocomplete_test.dart` (new), plus this entry. Pre-existing
  `data-handoff/` work preserved. No Firestore/seed/workbook writes.
- Limitation: none structural -- variant↔displacement associates directly
  through per-record `engineDisplacement`, so no invented relationship.

**Firebase console changes made this session:**
- None.

**Next person should:**
- Review, commit, and push normally (suggest keeping the T-104 amendment
  and this feature as separate commits).
- Confirm on-device: tap each empty field, filter, select, and Identify.

## 2026-10-10 — Sanmith (with OpenCode) — T-104 amendment: punctuation-insensitive model matching (uncommitted, unpushed)

**Branch:** main

**Did:**
- **Amended the T-104 model rule.** Riders naturally omit/add/move punctuation
  (`vstrom sx`, `v strom sx`) while catalog spellings stay
  manufacturer-canonical (`V-Strom SX`, `GSX-R1000`), so matching now reduces
  both sides to lowercase `[a-z0-9]` tokens split on every non-alphanumeric
  run, compared as an exact multiset in any order (sorted-token key plus the
  existing partition check). No edit distance, no substring, no aliases;
  brand/variant keep whole-string comparison; all year/variant/displacement
  filters untouched. Normalization is matching-only -- stored/displayed
  spellings, document IDs, and service-rule links are unchanged. The closed
  result type gains no `ambiguous` status: normalization collisions surface
  as `dataIntegrityFailure` through the existing Section 8
  indistinguishable-candidates rule. Note: `DOC/` (Rules.md, decision
  register) is absent from this checkout, so the amendment is recorded in the
  resolver/repository header comments, the test matrix, and this entry,
  following the `e4a961e` precedent.
- **Implemented in `sameModelName`** (single point; shared by
  `VehiclesRepository.candidatesFor` and the resolver `_filter`, so both
  stages stay consistent). A model with no alphanumeric content matches
  nothing, closing an empty-key collision.
- **Tests:** flipped the locked dash cases (`R-15`↔`r15`, `Duke-390`↔`duke390`
  now match); new `MODEL PUNCTUATION` group (10 tests: the exact V-Strom
  reproduction, spacing/repunctuation variants, GSX-R1000, case/whitespace,
  all-punctuation matches-nothing, non-matches incl. `GSX-R750`/`R 51`/`1R5`,
  collision→dataIntegrityFailure, tie-break preserved, year/variant/
  displacement filters); repository passthrough test proving the canonical
  `V-Strom SX` spelling survives the read.
- **Validation:** targeted resolver + repository files green; `test/features/
  maintenance/` 290 green; full `flutter test` **1029/1029 passed** (baseline
  1018 + 11 new); `flutter analyze` clean.

**Left in this state:**
- Uncommitted, unpushed per instructions. Changed files (mine only):
  `lib/features/maintenance/domain/vehicle_resolver.dart`,
  `lib/features/maintenance/data/vehicles_repository.dart`,
  `test/features/maintenance/domain/vehicle_resolver_test.dart`,
  `test/features/maintenance/data/vehicles_repository_test.dart`, plus this
  log entry. Pre-existing uncommitted `data-handoff/` work untouched. No
  Firestore, seed, or workbook changes.
- **Remaining limitation:** hyphenated catalog models (`GSX-8R`, `GSX-R1000`,
  `GSX-S1000`, …) now resolve on natural input, but on-device (Windows)
  confirmation is still owed. Adjacent spotted defect, not acted on:
  `suzuki_burgman_street_ex` stores `model: "Burgman Street "` (trailing
  space) in Firestore.

**Firebase console changes made this session:**
- None. Two single-document reads (`vehicles/suzuki_vstrom_sx`,
  `serviceIntervalRules/suzuki_vstrom_sx`) plus a brand query; no writes.

**Next person should:**
- Review the 4 changed files + this entry, then commit and push normally.
- Confirm Identify Bike on-device with `vstrom sx` / `v strom sx` → expect
  `suzuki_vstrom_sx` resolved.

## 2026-09-15 — Sanmith (with Claude) — Phase 2 CLOSED (documentation closeout, no code)

**Branch:** main

> **Closure entry.** Phase 2 — fuel logging and the sync engine — is closed this session against
> `Phases.md` v2.24 / `Tickets.md` v1.22. No application, test, Gradle, `.vscode`, rule, hook, or
> version file was modified in this pass; the only repo file touched is this log. Previous
> entries below are preserved verbatim — including the 2026-09-14 entry's "Phase 2 is NOT
> closed" line, which was true when written (the Fill-up UI had not landed) and is superseded
> by this entry, not edited.

**Did:**
- **Closed Phase 2 in the planning documents.** `DOC/Phases.md` v2.23 → v2.24 (closure banner,
  seven exit boxes ticked, closure marker, teammate fuel-screens dependency marked satisfied by
  `67de682`); `DOC/Tickets.md` v1.21 → v1.22 (Phase 2 header marker + dated DONE notes for the
  T-110 Phase 2 half and T-201–T-207); `DOC/decisions/T-201-outbound-sync-decisions.md` v1.2 →
  v1.3 (**D9 amended and re-locked**: caller-side UUID minting at the UI boundary accepted —
  the landed `67de682` UI mints `Uuid().v4()` per confirmed fill-up; the invariant — local v4,
  once, unchanged as PK/document ID/queue entity_id — holds and every canonical T-201 AC holds;
  D1–D8 untouched); `DOC/decisions/T-206-fuel-ocr-decisions.md` v1.1 → v1.2 (closure annotation,
  no decision text recovered or added; cancellation still out of scope); `DOC/INDEX.md` (version
  table, T-201/T-206/D3b rows, nineteenth archive-log entry — including correcting the stale
  "D3b not yet built" wording). `Architecture.md` deliberately untouched again.
- **Archive-first discipline honoured.** Five byte-identical snapshots verified with `cmp`
  before any live line changed: `archive/Phases-v2.23.md`, `archive/Tickets-v1.21.md`,
  `archive/T-201-outbound-sync-decisions-v1.2.md`,
  `archive/T-206-fuel-ocr-decisions-v1.1.md`, `archive/INDEX-pre-2026-09-15-phase2-closure.md`
  (88 files in `archive/`).
- **Recorded the validation this closure rests on.** `flutter test` **389/389** (382 + 7 Fill-up
  widget tests); `flutter analyze` reports **No issues found** (the four
  `prefer_initializing_formals` infos fixed in `75d7dc7` — no waiver carried); Firestore rules
  tests **60/60**; architecture hook exit 0; `git diff --check` clean. Clean-install physical
  acceptance, vivo 1920, 15 Sep 2026: manual 5000 km / 10.5 L with explicit "Confirm fill-up",
  offline 5100 km / 11 L, refusal "1 fillup and 2 pending uploads" with nothing cleared, sync,
  clean sign-out; fresh fill-up previously in console with server-side `syncedAt`; riderMetrics
  with `fillUpsLogged`/`syncedAt`/`updatedAt` likewise; clear-receipt OCR prefill/editability
  and poor-receipt no-fabrication physically validated; offline ML Kit byte-identical.
- **Recorded the literal-device exceptions honestly (none marked performed):** mileage dialog
  not viewed on device; literal three-offline-fill-ups Check not run (one online + one
  offline); app-restart legs not repeated; combined poor-receipt-to-UI physical run not
  repeated; second-rider isolation, reference-data-after-sign-out, midway-failure, and
  permission-denied device scenarios not repeated (automated/code-covered). Gradle CLI
  verifies clean (`./gradlew help` BUILD SUCCESSFUL); the IDE Gradle init-script error was
  IDE/tooling state, not a repo defect — no Gradle file changed.

**Left in this state:**
- Phase 2 is CLOSED on paper as of this entry. Repo HEAD `75d7dc7`; working tree carries only
  this log's own modifications (the 2026-09-14 retrospective entry was already uncommitted
  before this pass and is preserved untouched below).
- `DOC/` is not version-controlled; its archive copies are the only undo path and were taken
  first per the index rule.

**Firebase console changes made (if any):**
- None in this pass. (T-204 owned-zone rules deployed earlier; acceptance observations above
  were made against them.)

**Next person should:**
- Commit the planning-document closeout and this log entry together, then open Phase 3 per
  `Phases.md` (depends on Phase 2; teammate maintenance screens).

---

## 2026-09-14 — Sanmith (with Claude) — Phase 2 documentation closeout — retrospective records (no code)

**Branch:** main

> **Retrospective entry.** Added 14 September 2026 during the Phase 2 documentation closeout. This
> session wrote no production code; it reconciles the work log with commits that landed without their
> own session entries. Every statement below is drawn only from the named commit, its
> `git show --stat`, the current test files, and the Phase 2 exit audit run at `0dfb84b`.

**Did:**
- **T-202 — mileage from full tank to full tank — implemented in `9b88dd5`** ("Implement T-202
  mileage calculation and odometer reset", 9 September 2026; 11 files, +1317/−688). Added the pure
  `lib/features/fuel/domain/mileage_calculator.dart` (full-tank-to-full-tank intervals; partials
  stored but excluded; the first full yields no figure; a reset breaks the series), the
  `odometerWasReset` flag and schema v5, write-time decreasing-odometer rejection in
  `FillUpRepository.create`, and tests (`mileage_calculator_test.dart` plus the odometer-validation
  group in `fill_up_repository_test.dart`). No dedicated work-log entry existed before this record.
- **T-203 — make a rejected sync visible — implemented in `d5434c9`** ("Implement T-203 terminal sync
  failures", 10 September 2026; 12 files, +907/−42). Added `sync_failure.dart` (typed
  `SyncFailureCode`; permission-denied/invalid-argument permanent, everything else retryable),
  `firestore_sync_writer.dart` (Firebase edge: 10 s deadline + typed-failure translation),
  `sync_queue_repository.dart` (`failedCount` over terminal 'failed' rows), the terminal/retryable
  state machine in `sync_queue_processor.dart`, and schema v6 (`failure_code`). Tests:
  `firestore_sync_writer_test.dart`, `sync_failure_test.dart`, `sync_queue_repository_test.dart`, and
  an extended `sync_queue_processor_test.dart`. No dedicated work-log entry existed before this
  record.
- **T-206 — receipt OCR parser correction — implemented in `8244ad9`** ("Fix T-206 receipt OCR decimal
  precision and explicit rate extraction", 14 September 2026; 5 files, +90/−9). `extractNumber` now
  absorbs a space OCR inserts after the decimal separator (`00554. 45` → `554.45`), and the receipt
  parser reads an explicitly labelled rate (`Rate (Rs/L)`, `Price/L`, …) into `pricePerLitre` while
  still excluding a bare `Total Price` (new `_receiptPricePerLitreLabels`, the pump list minus bare
  `price`). Validated on a real Android device: a clear receipt yielded litres 5.0 / pricePerLitre
  110.89 / cost 554.45 / date 2026-09-07; a poor receipt yielded the date only, with no fabrication
  and no error. This is the parser correction referenced by the T-206 register v1.1; the T-206 entry
  below predates it.
- **T-201 D10 / G7 — rider_metrics terminality — implemented in `0dfb84b`** ("Preserve terminal
  rider_metrics failures during T-201 coalescing", 14 September 2026; 2 files, +161/−2). The
  `rider_metrics` coalescing delete in `FillUpRepository.create` is now scoped to
  `syncStatus == 'pending'`, so a terminal 'failed' entry survives with its `failureCode`, remains
  counted by `failedCount`, and is never auto-retried; new metric state still enqueues its own pending
  entry. Covered by the `T-201 D10 …` regression group in `fill_up_repository_test.dart`. Locked as
  **T-201 D10** in `DOC/decisions/T-201-outbound-sync-decisions.md` v1.2.
- **Reconciled the stale T-207 finding** in the 2026-09-12 entry below: its claim that coalescing
  clears a terminally failed `rider_metrics` entry is now **SUPERSEDED** by T-201 D10 / `0dfb84b`.

**Left in this state:**
- Documentation-only. No source, test, `firestore.rules`, `pubspec`, schema, generated file or
  dependency changed. The repo diff for this pass is this `WORK_LOG.md` entry alone; `DOC/` lives
  outside the repository.
- **Phase 2 is NOT closed.** The exit test is UI- and device-gated on the teammate-owned Fill-up
  screens, which are absent; T-201 device acceptance remains pending.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Add the Phase 2 closure marker to `Tickets.md` and tick `Phases.md` only after the teammate's
  Fill-up UI exists and the device exit test passes.

---

## 2026-09-13 — Sanmith (with Claude) — T-201 outbound sync — implementation validated; physical Android acceptance pending

**Branch:** main

**Did:**
- **Completed T-201 outbound sync through automated validation.** The final acceptance surface —
  server-write timestamp, per-`ownerUid` single-flight, and the three foreground drain triggers —
  is implemented and its full decision set **D1–D8 is satisfied** (the authoritative T-201 decision
  register in `DOC/` is unchanged; no new register was created here).
- **D1** `serverStampedWriter` adds `syncedAt: FieldValue.serverTimestamp()` at the Firestore edge
  only, coexisting with `FillUp.timestamp`/`updatedAt` and reinterpreting neither. **D2** `fill_up`
  is the acceptance surface; `rider_metrics` receives `syncedAt` incidentally. **D3** the sentinel
  lives solely in `firestore_sync_writer.dart` — `SyncQueueProcessor` stays Firebase-free and
  `FillUp.toFirestore()` sentinel-free. **D4** three foreground triggers (debounced local-write,
  `AppLifecycleState.resumed`, ~30 s poll) in the new `SyncDrainCoordinator`; no new dependency, no
  background execution, timers cancelled on stop/dispose. **D5** one in-flight `Future` per
  `ownerUid`, same-owner callers join, no `runRiderWrite` around network I/O. **D6** the uid is
  captured by the drain callback, the processor never reads auth, and sign-out stops the coordinator
  before the wipe. **D7** per-entry writes, no batching. **D8** server timestamp only — no local
  `syncedAt` column/readback/ordering (that remains T-313).
- **Wired the production local-write debounce trigger.** `FillUpRepository` now takes an optional
  plain `void Function()? onSyncEnqueued` (no Riverpod/Flutter dependency); `create()` awaits
  `runRiderWrite` and invokes it exactly once **after** the atomic commit, outside the mutex and
  transaction — so a rejected odometer reading or a transaction failure never fires it.
  `fuel_providers.dart` supplies `ref.read(syncTriggerProvider).requestDrain`, giving exactly one
  production integration point into the coordinator that `main.dart` owns for the signed-in session.
- **Automated validation, run on the Mac (the Linux side has no Flutter toolchain and claimed
  nothing green):** `flutter analyze` — **0 errors, 4 informational `prefer_initializing_formals`**
  only (the coordinator's public named params backing private fields — an accepted API shape);
  **fuel tests 123/123**; **core/sync tests 54/54**; **full suite 373/373**; `git diff --check` —
  **clean**.
- Added six focused `FillUpRepository` callback tests (success → one drain; two queue entries →
  still one drain; odometer rejection → zero; transaction failure → zero; optional no-callback
  construction still commits; atomic row + counter + queue behaviour unchanged). No existing test
  weakened — all three modified test files are pure additions.

**Left in this state:**
- **T-201 implementation is validated, but NOT device-accepted.** The physical Android acceptance —
  a real on-device fill-up reaching Firestore with a server `syncedAt`, the resume/poll/debounce
  triggers observed live, and sign-out safety on hardware — has **not** been run. Treat this as
  *implementation validated / physical acceptance pending*, **not** device-level closure. No
  Firestore or device evidence exists yet.
- Bundled with the ten audited T-201 files in the `Complete T-201 outbound sync` commit; nothing
  pushed.
- `firestore.rules` unchanged and still not deployed; schema unchanged (`schemaVersion` 6); no
  dependency, generated-code, `Phases.md`, or `Tickets.md` changes in this pass.

**Firebase console changes made (if any):**
- None. Nothing deployed; no rules, indexes, or console settings touched.

**Next person should:**
- Run the physical Android acceptance for T-201 on a real device and capture the Firestore
  evidence, then record device-level closure — T-201 is not fully accepted until that on-device pass
  is green.

---

## 2026-09-12 — Sanmith (with Claude) — T-207 CLOSED — Fill-up counter synced to the rider-owned metrics document

**Branch:** main

**Did:**
- **Audited T-207** ("Sync the existing fill-up counter to the rider-owned Firestore metrics
  document") at HEAD `69537da` and found the **production implementation already delivered by the
  existing T-201 / T-203 / T-204 architecture**. Every acceptance criterion is met by merged code:
  the atomic counter increment inside the single `runRiderWrite` / `db.transaction` in
  `FillUpRepository.create()`, the coalescing `rider_metrics` queue entry, payload reconstruction
  and the `set()` push to `users/{uid}/riderMetrics/{uid}` in `SyncQueueProcessor` (all T-201
  Slice 3), the typed retry/terminal failure semantics (T-203), and the matching `riderMetrics`
  security rule (T-204). **No production code was written for T-207** — deliberately: a later
  ticket whose objective is already satisfied by merged work is closed by proving the behaviour,
  not by re-plumbing it.
- **Closed the remaining delta test-only:** 4 files changed, **+76 / −4**, all under `test/`. The
  audit named exactly five behaviours that T-207 asserts but which no existing test proved.
- **(1) Restart persistence** — `test/core/database/app_database_test.dart` (+28): new T-207
  section with *the fill-up counter survives a close/reopen cycle*, reusing the file's existing
  temp-file `openDatabase()` restart pattern — write `fillUpsLogged: 3`, close, open a second
  `AppDatabase` over the same file, read the row back. Proves the counter is genuinely local-first
  and not memory-resident.
- **(2) Account-wipe coverage** — `test/core/database/rider_write_barrier_test.dart` (+9): the
  existing *clearRiderData clears all rider-owned tables* test now seeds a `riderMetrics` row and
  asserts the table is empty after the wipe, so the D3b account transition is proven to take the
  counter with it. Needed `import 'package:drift/drift.dart' show Value;` — `Value` is not
  reachable through `package:drift/native.dart`.
- **(3) Queue coalescing** — `test/features/fuel/data/fill_up_repository_test.dart` (+20/−1):
  three `create()` calls now assert **exactly one** `rider_metrics` queue entry alongside the three
  `fill_up` entries, with exact `ownerUid` / `entityId` / `entityType` / `operation` /
  `syncStatus`. Proves the delete-then-insert coalescing (latest counter snapshot wins), which the
  previous `metrics.single` assertion never covered.
- **(4) Exact destination path** — `test/core/sync/sync_queue_processor_test.dart`: the metrics
  write call is now selected by **payload shape** (`data.containsKey('fillUpsLogged')`, a key the
  `fill_up` payload never carries), so the path itself becomes the assertion —
  `users/uid-1/riderMetrics/uid-1` exactly, not a `path.contains(...)` substring check.
- **(5) Permanent failure preserves the local counter** — same file (+23/−3 including (4)): the
  permission-denied test now asserts the `rider_metrics` entry specifically went terminal with
  `SyncFailureCode.permissionDenied` **and** that the local `riderMetrics` row survives with
  `fillUpsLogged == 1`. The pre-existing `for (final e in entries)` loop would have passed
  vacuously if the metrics entry had vanished.
- **Authoritative validation on the Mac** (nothing was claimed green from the Linux side, which has
  no Flutter toolchain): `flutter analyze` — **No issues found!** (ran in 3.4s); focused T-207
  suite (`app_database_test.dart`, `rider_write_barrier_test.dart`, `fill_up_repository_test.dart`,
  `sync_queue_processor_test.dart`) — **+58: All tests passed!**; full `flutter test` — **+334: All
  tests passed!**, including the expected `Reference refresh skipped, keeping local cache:
  Exception: network unavailable` log line from `reference_data_hydrator_test.dart`, whose test
  passes; `git diff --check` — **clean**.
- **Scope confirmed clean:** no `lib/` changes, no architecture changes, no `firestore.rules`
  changes, no generated code touched (`app_database.g.dart` unchanged, no `build_runner` run), no
  schema change (`schemaVersion` stays 6), no dependency changes, no `DOC/` changes, and no
  unrelated files. No locked T-201 / T-203 / T-204 decision was reopened.
- **Three architecture findings named in the audit and deliberately NOT changed:** (a) the
  repository's unconditional delete-then-insert also clears a *terminally failed* `rider_metrics`
  entry, resurrecting its sync and resetting `retryCount` / backoff — a local deviation from T-203
  terminality, coherent here because metrics is an idempotent `set()` of a monotonic counter;
  **SUPERSEDED 14 September 2026 by T-201 D10 / `0dfb84b` (documentation closeout): this finding no
  longer holds** — the coalescing delete is now scoped to `'pending'`, so a terminally failed entry
  survives with its `failureCode`, stays counted by `failedCount`, and is never auto-retried;
  (b) `SyncQueueProcessor` runs outside `runRiderWrite`, so a concurrent `create()` can orphan an
  in-flight entry's success-delete — safe, it converges on the next pass; (c) sign-out's dirty
  check covers unresolved captures only, so an unsynced counter is discarded by `clearRiderData` —
  a pre-existing T-201 Slice 2 gap already documented in `sign_out_guard.dart`.

**Left in this state:**
- **T-207 is CLOSED.** The four test files and this work-log entry are uncommitted, ready for a
  dedicated T-207 closeout commit; nothing pushed.
- `firestore.rules` unchanged since T-204 (`c36c9f0`) and still **not deployed** to Firebase.
- The T-206 implementation commit `69537da` still has no work-log closeout entry of its own — left
  untouched here, since this session was T-207 only.

**Firebase console changes made (if any):**
- None. Nothing was deployed; no rules, indexes or console settings were touched.

**Next person should:**
- Commit the four T-207 test files as the dedicated T-207 closeout commit.
- Write the missing T-206 work-log entry for `69537da`, then pick up the next open ticket in
  `Tickets.md`.

---

## 2026-09-12 — Sanmith (with Claude) — T-206 IMPLEMENTED / DEFERRED — NOT CLOSED — On-device receipt OCR layer (form and device validation deferred)

**Branch:** main

**Did:**
- **Implemented T-206** ("On-device receipt OCR") in **`69537da`** as a deliberately **decoupled
  on-device OCR / recognition layer**. The real fill-up form is teammate-owned and does not exist in
  this repository, so the layer was built behind an engine-agnostic `FuelTextRecognizer` port rather
  than blocking on the form or inventing a placeholder screen. `data/mlkit_text_recognizer.dart` is
  the only file that touches Google ML Kit; everything else is pure Dart and testable without a
  device.
- **Receipt parsing** (`_parseReceipt`): litres, cost and date, with litres taking precedence over
  cost on the same line so "Total Litres 32.5" is a volume and not an amount.
- **Pump-meter parsing** (`_parsePump`): price/L, cost and volume, resolved by per-line label
  precedence (most specific first) so "PRICE PER LITRE 100" becomes a rate and never a volume.
- **Odometer / gauge parsing** (`_parseOdometer`): odometer reading from either "ODO 12450" or
  "12450 km", plus a coarse fuel-gauge read (percentages snapped to 0/25/50/75/100, fractions and
  F/E markers mapped directly — no false precision). Tank-full is a **hint only**; the rider
  confirms `isFullTank`.
- **Structured suggestions**: `FieldSuggestion<T>` carries value, nullable confidence, the source
  photo type and an auto-correction flag; `FuelOcrSuggestions` aggregates the fields, the raw text
  per photo type, and non-blocking `OcrWarning`s, with a `FuelOcrSuggestions.empty` for the
  nothing-recognized case.
- **Confidence handling**: one gate, `kOcrConfidenceThreshold = 0.70` via `isConfidenceEligible`, and
  an unknown confidence is admitted **as unknown** rather than as certainty.
- **Normalization** (`ocr_normalization.dart`, pure): comma-vs-dot decimals, thousands separators,
  unit stripping, OCR character correction, day-first date parsing with invalid dates rejected
  (never invented), and impossible-value gates for litres, cost, price/L and odometer.
- **Candidate selection** (`_better`): when one photo offers several readings for the same field the
  strongest wins — higher reported confidence first, then the more specific label.
- **Cross-photo consistency** (`fuel_ocr_analysis.dart`): `mergeAndCheck` merges per-photo
  suggestions highest-confidence-first and **warns** on cross-photo disagreement beyond 2% and on
  pump-math mismatch — advisory only, it never rewrites a recognized value and never blocks a save.
  `resolveFillUpDate` picks OCR date > photo metadata > none, flagging a future date but still
  returning it. `computeCorrections` records what the rider actually changed for the existing
  `wasManuallyCorrected` / `correctedFields` model fields.
- **Retry / replacement**: `FuelOcrService.processPhoto` is stateless per call, so retrying after a
  failure re-runs recognition and replacing a photo re-parses it for the new type (both proven by
  the service tests). A recognition failure degrades to `FuelOcrSuggestions.empty` — manual entry,
  never an error state.
- **No OCR-to-DB direct write**: the OCR layer has **no database, Firestore or repository
  dependency** and returns suggestions only. The sole `lib/` wiring added is two read-only Riverpod
  providers (`fuelTextRecognizerProvider`, `fuelOcrServiceProvider`), appended without touching the
  three existing fuel providers.
- **Validation — previously observed during implementation, NOT re-executed in this closeout task**:
  `flutter analyze` — **No issues found**; OCR-focused tests — **61/61 passed**;
  `flutter build apk --debug` — **successful**. The read-only audit that preceded this entry ran
  nothing (the Linux side has no Flutter toolchain), so these three results are recorded as the
  authoritative Mac results observed when `69537da` was built, not as fresh runs.
- **Corrective pass carried in the same commit** — three earlier hazards fixed and each pinned by a
  named test group: **(a)** a nullable ML Kit confidence is no longer fabricated as `1.0` — the
  adapter passes `line.confidence` straight through and `confidence` stays `double?` end to end, so
  an unscored line is never read as 100% certain (group *unreported confidence is never fabricated*);
  **(b)** pump self-consistency is **per photo and source-gated** — the volume × price/L vs total
  check runs over a single pump photo's own readings, never over merged values, so a receipt's
  litres can never be paired with a pump's price/L to "discover" a mismatch neither photo shows
  (group *pump self-consistency uses one pump photo only*); **(c)** multiple candidates for one
  field are resolved by **confidence and label context rather than first-match**, replacing the old
  `??=` / `== null` guards that let a weak or vaguely-labelled early line lock a field just by
  appearing first (group *multiple candidates for one field*).
- **Scope of `69537da`** — 15 files, **+1722 / −1** (the single deletion is the replaced `minSdk`
  line): **8 production files** (the recognizer port, the ML Kit adapter, the suggestion contract,
  normalization, parser, analysis, service, and the purely additive `fuel_providers.dart`),
  **4 OCR test files** under `test/features/fuel/domain/ocr/`, the **ML Kit dependency**
  (`google_mlkit_text_recognition ^0.13.0`, locking 0.13.1 plus transitive
  `google_mlkit_commons 0.8.1` — nothing else), and **`minSdk` pinned explicitly to 24** in
  `android/app/build.gradle.kts` instead of inheriting the Flutter default, exactly as
  `Phases.md` requires.
- **No collateral changes:** no T-201 / T-202 / T-203 / T-204 / T-205 production code touched (the
  commit contains no `core/database`, `core/sync`, `mileage`, `fill_up_repository` or
  `app_database` path), no `firestore.rules` change, no schema change, and no generated code
  regenerated.

**Left in this state:**
- **T-206 is IMPLEMENTED as a decoupled OCR layer but NOT CLOSED.** Form-dependent and
  device-dependent acceptance remains deferred to the end-of-Phase-2 validation / integration gate.
  The ticket's four acceptance criteria are **not** claimed as fully satisfied.
- **Deferred, and the reason T-206 stays open:**
  - **Real fill-up form integration** — the teammate-owned form does not exist in the repository, so
    `mergeAndCheck`, `resolveFillUpDate` and `computeCorrections` currently have no production
    caller and `fuelOcrServiceProvider` is wired but unconsumed.
  - **AC1b** — OCR values pre-filling the form with every field editable before saving: unverifiable
    without the form.
  - **AC2b** — the explicit rider confirmation gate before a value is written: unverifiable without
    the form (the layer cannot write at all, which is necessary but not the same thing).
  - **AC3b** — falling back to the manual form with no error state: the service-level degradation to
    empty is proven, the form-level fallback is not.
  - **AC4b** — physical verification with device networking disabled: **not performed**. The
    no-network guarantee currently rests on static and dependency evidence only.
  - **The ticket's physical Check** — photographing two real receipts, one clear and one poor: needs
    both a device and the form.
  - **Photo capture / storage / retention / deletion lifecycle** — entirely form-side; the service
    accepts an `imagePath` string and the commit adds no camera, picker or storage dependency.
  - **Cancellation behaviour** — no implementation and no test exists anywhere in the fuel feature;
    this is a genuine gap, not merely untested.
  - **Device-only exercise of `MlKitTextRecognizer`** — no unit test by design (platform channel).
  - **Writing OCR correction metadata into the final record** — `ocrConfidence`,
    `wasManuallyCorrected`, `correctedFields` and the `*OcrRawText` / `*PhotoUrl` fields already
    exist on `FillUp` and were not modified, but nothing populates them until the real form does.
- **Documentation gap:** the implementation cites decision IDs `D206-*` throughout, but **no D206
  decision register exists in `DOC/decisions/`** (which holds only the D3b, T-104 and T-108
  registers) and `INDEX.md` lists none. This entry deliberately does **not** invent or reconstruct
  that register; it requires later documentation reconciliation before T-206 can be audited against
  its own decisions.
- `Tickets.md` and `Phases.md` are untouched — the Phase 2 OCR checklist item remains unchecked,
  which is correct while T-206 is open.

**Firebase console changes made (if any):**
- None. T-206 is entirely on-device; nothing was deployed and no console setting was touched.

**Next person should:**
- Leave T-206 open. When the teammate's fill-up form lands, integrate the existing
  `fuelOcrServiceProvider` behind it and close out AC1b / AC2b / AC3b plus the photo lifecycle and
  cancellation behaviour.
- Run the physical Android checks at the end-of-Phase-2 gate: OCR with networking disabled (AC4b)
  and the two-real-receipt Check.
- Reconcile the `D206-*` references into a proper `DOC/decisions/` register.

---

## 2026-09-11 — Sanmith (with Claude) — T-205 CLOSED — Rules regression tests for the owned-record zone

**Branch:** main

**Did:**
- **Closed T-205 in `46b9032`** ("Add Firestore rules regression tests for the owned-record zone"),
  1 file changed, **test-only**: `test/firestore_rules.test.js` (+65). `firestore.rules`,
  `package.json` and `firebase.json` are unchanged by the implementation, and there are no `DOC/`
  changes.
- **Added the `T-205 owned-zone regression` describe block** with 4 focused tests: *denies another
  rider creating a bike under the owner path*; *denies another rider creating a fill-up under the
  owner path*; *allows a rider an unconstrained query over their own collection path*; *denies a
  broad cross-rider query over another rider collection path*.
- **Broad-query coverage (locked decision D-T205-2):** proves both halves — an authenticated
  rider's unconstrained query over their **own** collection path succeeds and returns data, while a
  broad/unconstrained query across **another rider's** path is rejected whole (the rules refuse the
  query, they do not silently filter it). The security model is path ownership; **no
  `collectionGroup` rules were added** and `firestore.rules` was not weakened.
- **Authoritative validation:** `firebase emulators:exec --only firestore "npx vitest run
  test/firestore_rules.test.js"` — **60/60 passed**, 1 test file passed, 12 describe blocks,
  emulator started and shut down cleanly.
- **Deliberate rules-loosening regression experiment:** temporarily weakened **only** the Bikes
  rule to `allow read, delete: if true;` and reran the exact authoritative command — **4 failed,
  56 passed, 60 total**. The four failures were exactly (1) *User ownership > denies another user
  access to the bike*, (2) *User ownership > denies unauthenticated access to the bike*, (3)
  *Delete behavior > denies another user from deleting the bike*, and (4) *T-205 owned-zone
  regression > denies a broad cross-rider query over another rider collection path*. This
  demonstrates the regression suite detects the deliberate security-rule weakening.
- **Restoration:** restored `firestore.rules` exactly to HEAD (`git restore firestore.rules`),
  reran the same authoritative command — **60/60 passed**. Working tree clean; `git diff --check`
  clean; `git diff HEAD -- firestore.rules` empty.

**Left in this state:**
- `main` at the T-205 implementation commit `46b9032` plus this work-log closeout commit; tree
  clean, ahead of `origin/main` — nothing pushed.
- The regression experiment was validation-only and fully reverted — `firestore.rules` is
  byte-for-byte the T-204 (`c36c9f0`) version, still **not deployed** to Firebase.

**Firebase console changes made (if any):**
- None. No rule was deployed; the deliberate weakening was local and reverted.

**Next person should:**
- Deploy `firestore.rules` when ready, and pick up the next open ticket in `Tickets.md`.

---

## 2026-09-11 — Sanmith (with Claude) — T-204 CLOSED — riderMetrics Firestore security rules

**Branch:** main

**Did:**
- **Closed T-204 in `c36c9f0`** ("Add rider metrics Firestore rules"), 2 files changed,
  141 insertions, 0 deletions: `firestore.rules` (+17) and `test/firestore_rules.test.js` (+124).
- **Added the `riderMetrics` owned-record rule** at `users/{userId}/riderMetrics/{metricId}`,
  nested directly under `match /users/{userId}` as a sibling of the `bikes` rule (the synced path
  is `users/{uid}/riderMetrics/{uid}`). **Owner-scoped read and delete:** `allow read, delete: if
  isOwner(userId)`. **Create and update:** `allow create, update: if isOwner(userId)` AND
  `request.resource.data.fillUpsLogged is number` AND `fillUpsLogged >= 0` AND
  `request.resource.data.updatedAt is timestamp`. Both create and update are allowed because the
  sync processor writes with `set()`.
- **No `metricId == userId` invariant** — cross-rider isolation is provided entirely by
  `isOwner(userId)` (locked decision D-T204-2). No `hasOnly` (only the `bikes` rule uses one).
- **Documents rule deferred to T-311** (locked decision D-T204-1) — no documents-collection rule
  was added, and the default-deny catch-all was left unchanged.
- **10 new focused riderMetrics tests** appended to the existing suite
  (`test/firestore_rules.test.js`), exercising the real path
  `users/{OWNER_UID}/riderMetrics/{OWNER_UID}`: owner create, update, read and delete; another
  rider cannot read; another rider cannot write under the owner path; unauthenticated denied;
  negative `fillUpsLogged` rejected; wrong-type `fillUpsLogged` rejected; wrong-type `updatedAt`
  rejected.
- **Validation:** `firebase emulators:exec --only firestore "npx vitest run
  test/firestore_rules.test.js"` — **56/56 passed** (46 pre-existing + 10 new), exit code 0. The
  full suite ran, so the existing bikes/rides/fillUps/serviceRecords/server-authoritative coverage
  did not regress.

**Left in this state:**
- `main` at `c36c9f0`, tree clean, ahead of `origin/main` — nothing pushed.
- riderMetrics sync writes (`users/{uid}/riderMetrics/{uid}`) now have a matching rule; documents
  rules remain deferred to **T-311**.
- The rule is committed to `firestore.rules` in the repo but **not deployed** to Firebase.

**Firebase console changes made (if any):**
- None. No rule was deployed; the change lives in `firestore.rules` in the repo only.

**Next person should:**
- Deploy `firestore.rules` when ready, and pick up the next open ticket in `Tickets.md` (T-205
  formalizes re-running the rules-regression suite on any `firestore.rules` change).

---

## 2026-09-09 — Sanmith (with Claude) — T-201 Slice 3: FillUp persistence, sync processor, counter

**Branch:** main

**Did:**
- **Implemented T-201 Slice 3.** Covers FillUp persistence, atomic counter update, outbound sync
  queue processor, and focused automated tests.
- **Schema v4 migration** (`app_database.dart`): Added `RiderMetrics` table (`ownerUid` PK,
  `fillUpsLogged` integer default 0, `updatedAt` dateTime). Bumped `schemaVersion` to 4. Added
  `if (from < 4) { await m.createTable(riderMetrics); }` migration step. Added
  `delete(riderMetrics).go()` to `clearRiderData()` so account wipes clear the counter.
- **`app_database.g.dart` (manual):** No `build_runner` available in the VM. Manually added
  `$RiderMetricsTable`, `RiderMetricsRow`, `RiderMetricsCompanion`,
  `$$RiderMetricsTableTableManager` and supporting filter/ordering/annotation composers.
  Added `riderMetrics` accessor to `_$AppDatabase` and to `$AppDatabaseManager`.
- **`lib/features/fuel/data/fill_up_repository.dart` (new):** `FillUpRepository.create()` —
  all four writes inside a single `runRiderWrite` / `db.transaction` so they are atomic.
  (1) Inserts FillUp row (bikeId NOT stored — D-S3-1/A). (2) Enqueues `fill_up` sync entry
  with `parentPath = users/{ownerUid}/bikes/{bikeId}`. (3) Upserts `RiderMetrics` incrementing
  `fillUpsLogged` (D-S3-2/A). (4) Deletes any existing pending `rider_metrics` queue entry
  then inserts a fresh one (avoids accumulating stale low-count entries on the autoincrement PK).
- **`lib/core/sync/sync_queue_processor.dart` (new):** `SyncQueueProcessor(db, SyncWriter)` —
  injectable `SyncWriter = Future<void> Function(String path, Map<String, dynamic> data)` typedef
  for testability. `processPending(ownerUid)` queries all pending+failed entries for the owner,
  skips those within the exponential backoff window (`30 * 2^(retryCount-1)` seconds, capped at
  30 min), reconstructs the payload from the entity row (`fill_up` → FillUp columns;
  `rider_metrics` → RiderMetrics row), pushes via `SyncWriter` to
  `{parentPath}/{subCollection}/{entityId}` (D-S3-3/B: `timestamp` is the event DateTime,
  passed through unchanged). On success: clears `pendingSync` on the FillUp row, deletes the
  queue entry. On failure: marks `syncStatus = 'failed'`, increments `retryCount`, sets
  `errorReason` and `lastAttemptedAt`.
- **`lib/features/fuel/presentation/providers/fuel_providers.dart` (new):** Riverpod providers
  for `FillUpRepository`, `SyncWriter` (production Firestore `set()`), and `SyncQueueProcessor`.
- **`test/features/fuel/data/fill_up_repository_test.dart` (new):** 7 tests — inserts row;
  enqueues fill_up entry with correct parentPath; counter 0→1; counter increments to 3;
  enqueues rider_metrics entry; bikeId not present on FillUp row or schema;
  counter and fill_up row are committed atomically (transaction rollback).
- **`test/core/sync/sync_queue_processor_test.dart` (new):** 7 tests — pushes both entity types
  and clears queue; clears pendingSync on success; marks failed on push failure; skips entry
  within backoff window; ignores entries from other owners; fill_up Firestore path structure;
  rider_metrics payload contains fillUpsLogged.

**Left in this state:**
- All Slice 3 files written and committed (see commit below).
- `app_database.g.dart` manually edited — next run of `build_runner` would regenerate and
  overwrite; the manually-added `RiderMetrics` section must be preserved or regeneration
  enabled before that run.
- T-201 Slice 4 (mark-pushed / FillUp read path) and any later slices are not yet started.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Run the new tests (`flutter test test/features/fuel/ test/core/sync/sync_queue_processor_test.dart`)
  to confirm green before proceeding.
- Pick up T-201 Slice 4 or whatever Tickets.md names as the next open ticket.

---

## 2026-09-09 — Sanmith (with Claude) — T-201 Slice 2: D3b write barrier, account-transition safety

**Branch:** main

**Did:**
- **Implemented T-201 Slice 2: D3b write barrier and account-transition safety.** This slice is
  complete. T-201 as a whole is not yet complete — push processing, sync worker, and later slices
  remain.
- **Added `_RiderWriteMutex` private class** to `lib/core/database/app_database.dart`. Hand-rolled
  FIFO non-reentrant async mutex using a Completer-chain (`_tail = completer.future`, not
  `_tail = next`). The completer is always completed in `finally`, so exceptions from an action
  never poison subsequent queue entries. No external synchronization dependency — `dart:async` only.
- **Added `runRiderWrite<T>(Future<T> Function() action)` to `AppDatabase`** — the sole public
  acquisition entry point (D3b point 9). Delegates to `_riderWriteMutex.protect`. Serializes all
  callers in arrival order, propagates the callback result, propagates exceptions unchanged, and
  releases the mutex on both success and exception. Does not open a Drift transaction itself.
- **Added `clearRiderData()` to `AppDatabase`** — non-acquiring lower-level worker (D3b point 4).
  Wraps a single Drift `transaction()` that atomically deletes all three rider-owned tables:
  `unresolvedBikeCaptures`, `fillUps`, `syncQueueEntries`. Reference tables (`vehicles`,
  `serviceIntervalRules`, `warrantyRules`) are not touched. Must only be called inside a
  `runRiderWrite` callback.
- **Protected existing unresolved-capture writes in `VehicleResolutionService`.** Both
  `_captures.create(...)` (in `resolveAndCapture`) and `_captures.markResolved(...)` (in `retry`)
  are now wrapped in `_db.runRiderWrite(...)`. Acquisition occurs above the repository layer; the
  repository methods themselves do not call `runRiderWrite` — no nested acquisition risk.
  Added `required AppDatabase db` constructor parameter; wired via `maintenance_providers.dart`
  (`db: ref.watch(appDatabaseProvider)`).
- **Replaced sign-out implementation in `main.dart` with D3b account-transition critical section.**
  The old `SignOutGuard(hasUnresolvedCapture:, signOut:)` instantiation is replaced by a single
  `db.runRiderWrite(() async { ... })` block containing: dirty check
  (`captures.hasUnresolved()`) → abort if dirty (set refusal, return) → `db.clearRiderData()` →
  `auth.signOut()`. The mutex is held until `signOut()` completes or throws. `sign_out_guard.dart`
  import retained — `SignOutGuard.refusalMessage` constant is still used.
- **Added `import 'core/database/database_provider.dart'`** to `main.dart`.
- **Added 10 focused D3b tests** (`test/core/database/rider_write_barrier_test.dart`). Tests cover:
  `runRiderWrite` returns callback result; FIFO serialization (Completer gate, no timing);
  second caller blocked until first releases; exception releases mutex so next write proceeds;
  `clearRiderData` wipes all rider-owned tables; `clearRiderData` preserves reference tables;
  dirty account transition refuses, does not wipe, does not sign out; clean transition wipes,
  preserves reference tables, calls signOut exactly once; signOut failure propagates, data stays
  wiped, mutex released; interleave prevention (rider write cannot begin between dirty check and
  wipe). All concurrency proofs use Completers — no sleep or timing-based synchronization.

**Verification:**
- Focused rider-write barrier tests: **10/10 passed**
- `vehicle_resolution_service_test.dart`: **11/11 passed**
- `flutter analyze`: **no issues**
- Full `flutter test`: **211/211 passed**
- `git diff --check`: **clean** (no whitespace errors)
- Final implementation diff audit: **CLEAN**. Six files changed: five tracked modified +
  `test/core/database/rider_write_barrier_test.dart` (new, untracked).

**Locked D3b contract honoured (all 10 points):**
- Single AppDatabase-owned mutex, `runRiderWrite` sole public acquisition entry point (D3b points 1–3).
- `clearRiderData` is non-acquiring; assumes caller holds mutex (D3b point 4).
- Account-transition executes as a single `runRiderWrite` acquisition (D3b point 5).
- Hand-rolled, no external synchronization dependency, private to `AppDatabase` (D3b points 6–7).
- Completer-chain (`_tail = completer.future`) — not a `synchronized` package (D3b point 8).
- No nested acquisition in any call path (D3b point 9).
- `runRiderWrite` itself does not open a Drift transaction (D3b point 10).

**Schema unchanged:**
- `schemaVersion` remains 3. No table definitions modified. `app_database.g.dart` untouched.
  No `build_runner` run required.

**Out of scope for this slice (deferred):**
- FillUp repository write integration.
- Sync queue processor and push worker.
- Retry/backoff, server timestamp, Firestore push.
- Mileage calculation (T-202).
- OCR integration (T-206).
- T-110 Phase 2 device gate (blocked on sync queue).
- Cloud Storage.

**Left in this state:**
- T-201 Slice 2 COMPLETE. T-201 as a whole is NOT complete.
- Working tree: six files dirty (five tracked modified + one untracked new test file) + this
  WORK_LOG entry + Slice 1 WORK_LOG entry. Uncommitted.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Commit T-201 Slices 1 and 2 together (or as separate commits): the six Slice 2 source/test
  files, the five Slice 1 source/schema files, and both WORK_LOG entries.
- Begin T-201 Slice 3 (FillUp repository write integration, sync queue processor).
---

## 2026-09-09 — Sanmith (with Claude) — T-201 Slice 1: Drift database and sync-foundation schema

**Branch:** main

**Did:**
- **Implemented T-201 Slice 1: Drift database and sync-foundation schema.** This slice is complete.
  The next slice (push processing, write-barrier/mutex, account-transition wipe/sign-out) is NOT
  started here. T-201 as a whole is not yet complete.
- **Added `uuid: ^4.5.1` dependency** (resolved: uuid 4.6.0). Required by D2 — locally generated
  UUID v4 as the FillUp primary key and stable Firestore document ID for idempotent retries.
- **Added `FillUps` Drift table** (schema v3). Columns: `id` (UUID v4 text PK), `timestamp`,
  `litres`, `odometerKm`, `isFullTank` (default false), `costInr` (nullable), `ocrConfidence`
  (nullable), `wasManuallyCorrected` (default false), `correctedFields` (JSON list, default `[]`),
  `odometerPhotoUrl` (nullable), `pumpMeterPhotoUrl` (nullable), `odometerOcrRawText` (nullable),
  `pumpMeterOcrRawText` (nullable), `pendingSync` (default true), `updatedAt`, `retryCount`
  (default 0). **No `ownerUid`/`userId` column** (D3a: rider-owned entity tables carry no ownerUid).
  **No `payload` column** (D1: entity reconstruction, not payload snapshots).
- **Added `SyncQueueEntries` Drift table** (schema v3). Columns: `id` (autoincrement int PK),
  `ownerUid` (NOT NULL — immutable, captured at creation), `entityType`, `entityId`, `parentPath`,
  `operation`, `syncStatus`, `retryCount` (default 0), `errorReason` (nullable), `createdAt`,
  `lastAttemptedAt` (nullable). ownerUid is NOT NULL by schema — an INSERT without it throws a
  constraint failure. **No `payload` column** (D1 entity reconstruction). ownerUid lives here, not
  on FillUps (D3a).
- **Bumped `schemaVersion` 2 → 3** and added guarded migration step `if (from < 3)` that creates
  `fillUps` and `syncQueueEntries`. The existing `if (from < 2)` step is untouched. v1→v3 and
  v2→v3 paths both work correctly.
- **Regenerated `app_database.g.dart`** via `dart run build_runner build --delete-conflicting-outputs`
  on host Mac. Not hand-edited.
- **Added 10 focused T-201 Slice 1 database tests** (`test/core/database/app_database_test.dart`).
  Tests cover: schema version is 3, new tables created on fresh open, FillUp insert/read-back with
  exact field values, UUID persistence across close/reopen, `litres` column name (not `liters`),
  no `owner_uid`/`user_id` on fill_ups (D3a), no `payload` on fill_ups (D1), ownerUid NOT NULL
  constraint enforced, queue entityId references FillUp UUID and ownerUid is persisted, no `payload`
  on sync_queue_entries (D1), v2→v3 migration preserves existing data, v1→v3 migration adds all
  three incremental tables.
- **Fixed one stale assertion in an existing migration test.** The v1→current migration test
  asserted `user_version == 2`; with schemaVersion now 3, a v1 upgrade runs both `if (from < 2)`
  and `if (from < 3)` and lands at version 3. Assertion corrected from 2 to 3; comment updated
  accordingly. The two existing v1-simulation tests that DROP `unresolved_bike_captures` before
  setting `PRAGMA user_version = 1` were also updated to additionally DROP `fill_ups` and
  `sync_queue_entries` (which now exist in a fresh-open v3 database before the manual version
  rollback).

**Verification:**
- Focused database tests: **17/17 passed** (7 pre-existing + 10 new T-201 Slice 1 tests)
- `flutter analyze`: **no issues**
- Full `flutter test`: **201/201 passed**
- `git diff --check`: **clean** (no whitespace errors)
- Final diff audit: **CLEAN**. Exactly five expected files changed: `pubspec.yaml`, `pubspec.lock`,
  `lib/core/database/app_database.dart`, `lib/core/database/app_database.g.dart`,
  `test/core/database/app_database_test.dart`. No untracked files.

**Locked architectural constraints honoured:**
- FillUps carries no `ownerUid` or `userId` column (D3a).
- SyncQueueEntries owns the immutable NOT NULL `ownerUid` (D3a).
- No `payload` column on either table (D1: entity reconstruction, not payload snapshots).
- UUID v4 is locally generated and stable — the immutable PK and the Firestore document ID for
  idempotent retries (D2).
- D3b mutex/`runRiderWrite` contract is LOCKED but NOT implemented in this slice. No mutex
  scaffolding was added. No existing UnresolvedCaptureRepository callers were wrapped.

**Out of scope for this slice (deferred):**
- Push processing / sync worker.
- D3b write-barrier mutex and `runRiderWrite` implementation.
- Account-transition dirty-state check, `clearRiderData`, wipe, and sign-out changes.
- Mileage calculation.
- OCR integration.
- T-110 Phase 2 device gate (blocked on sync queue).

**Left in this state:**
- T-201 Slice 1 COMPLETE. T-201 as a whole is NOT complete (push processing, write barrier, etc.
  remain for later slices).
- Working tree: five files dirty (see above) + this WORK_LOG entry. Uncommitted.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Commit T-201 Slice 1 (the five source/test files + this WORK_LOG entry).
- Begin T-201 Slice 2 against the locked D3b contract in
  `DOC/decisions/D3b-write-barrier-decisions.md`.

---

## 2026-09-08 — Sanmith (with Claude) — Phase 2 Broad Audit completed (read-only, items 53–57)

**Branch:** main

**Did:**
- **Completed Phase 2 Broad Audit (items 53–57).** READ-ONLY. No source files, tests, dependencies,
  Firestore rules, DOC files, or generated files were modified. No implementation was performed.
  No commit was created.
- **Audit verdict: READY WITH CONDITIONS.**
  T-201 remains READY. No blocker exists before T-201 implementation.
  All findings are documentation discrepancies, expected follow-ups, or later-ticket responsibilities.
- **Audit items completed:**
  - 53 — Phase 2 documentation read (Tickets.md T-201–T-207, Phases.md exit test, Architecture.md, PRD.md)
  - 54 — Fuel code + sync foundation audit (FillUp model, Firestore rules, no data/presentation layer)
  - 55 — T-110 / Firestore rules / timestamps audit
  - 56 — Mileage / OCR / T-207 / UI audit
  - 57 — Static verification + final verdict
- **T-201 through T-207 remain unimplemented and OPEN.**
- **T-110 Phase 2 remains deferred** (blocked on T-201 sync queue).

**Follow-ups and documentation discrepancies identified (not fixed):**
1. `Architecture.md` §4 still uses the old Firestore-generated-ID wording; D2's UUID v4 supersedes it.
2. `Architecture.md` §9 folder structure is stale.
3. T-204 prompt says "first rules work in the project" — owned-record rules are already deployed;
   T-204's remaining obligation is the metrics document path for T-207.
4. T-201 must use the D3a ownership model: rider-owned Drift entity tables do NOT gain ownerUid;
   `SyncQueueEntries` carries the immutable ownerUid.
5. D2 should be described as locally generated/stable UUID v4, not deterministic from entity contents.
6. T-201 must define `updatedAt` versus `syncedAt`/server-timestamp semantics during implementation.
7. T-206's minSdk requirement (ML Kit needs ≥ SDK 23; current build.gradle.kts delegates to Flutter
   default ≈ 21) needs verification when T-206 opens.
8. T-205's "34 tests" wording needs verification against `test/firestore_rules.test.js` when T-205 opens.

**Left in this state:**
- Phase 2 Broad Audit CLOSED. Verdict: READY WITH CONDITIONS.
- T-201 READY. Implementation has not begun.
- Working tree: only WORK_LOG.md dirtied (this entry + D3b entry below, both uncommitted).

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Begin T-201 implementation against the locked D3b contract in
  `DOC/decisions/D3b-write-barrier-decisions.md`.

---

## 2026-09-08 — Sanmith (with Claude) — D3b write-barrier contract locked (documentation only)

**Branch:** main

**Did:**
- **Locked the D3b Step 7 write-barrier contract.** The project owner reviewed and accepted §9 A–H
  of the D3b Step 7 — *Mutex API & Critical-Section Boundary* — report exactly as written, and the
  contract is now locked pending implementation.
- **Created the standalone D3b write-barrier decision register:**
  `DOC/decisions/D3b-write-barrier-decisions.md` (v1.0, written against `main` at
  `e472a39d30dc40fd1c52384a9f1167da6ab299c0`, working tree clean). The register records §9 A–H
  (current mutation map, critical-section boundary, transaction boundary, `AppDatabase` API
  contract, `clearRiderData` contract, read classification, re-entrancy hazards, and the final
  invariant) verbatim as the auditable contract for T-201 and all later rider-owned writes.
- **Contract is now documented for T-201.** T-201's ticket text does not mention the mutex or
  account-transition barrier; this register is the authoritative concurrency contract so the build
  can be checked against it clause by clause.
- **T-201 is scheduled to begin implementation on 2026-09-09.**
- **Documentation only. No implementation was performed.** No source file, Dart code, test,
  dependency, generated file, or unrelated document was written or changed.

**DOC changes (outside git, archive-first):**
- `DOC/decisions/D3b-write-barrier-decisions.md` — new file (v1.0); a new document needs no archive.
- `DOC/INDEX.md` updated (added D3b register row; archive count: 75).
- Archive created: `INDEX-pre-2026-09-08-d3b-write-barrier.md` (sha256 `b422f803…`, 24722 bytes).
  Verified byte-identical before editing.

**Left in this state:**
- D3b write-barrier contract LOCKED. Register written and indexed.
- Working tree clean (WORK_LOG.md dirtied by this entry; not committed — documentation closeout
  does not warrant a standalone commit).
- T-201 ready to begin implementation on 2026-09-09.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Begin T-201 implementation against the locked D3b contract in
  `DOC/decisions/D3b-write-barrier-decisions.md`.

---

## 2026-09-08 — Sanmith (with Claude) — Phase 1 CLOSED (Add Bike flow + formal closure)

**Branch:** main

**Did:**
- **Formally closed Phase 1.** The corrected v2.22 exit criterion is satisfied by the accepted
  evidence. HEAD before closeout: `4c9ae0944f5d646a8ade5e2ad0f285ed743faf6a` (== origin/main).
- **Committed the Add Bike implementation** — the last Phase 1 code change. Files:
  - New: `bike_repository.dart` (Bike model + BikeRepository, replacing BikeSummary),
    `add_bike_screen.dart` (two-stage flow backed by T-104 resolver), `bike_list_screen.dart`,
    `bike_detail_screen.dart` (4-tab: Service, Warranty/Rides/Fuel as "Coming soon" placeholders),
    `bike_repository_test.dart`.
  - Modified: `main.dart` (composition-root wiring), `user_profile_repository.dart`
    (`updateDefaultBikeId`), `auth_providers.dart`, `vehicles_repository.dart` (`findById` +
    `displayName`), `maintenance_providers.dart` (BikeSummary→Bike rename, `bikesStreamProvider`,
    `vehicleDisplayNameProvider`), `maintenance_debug_screen.dart`, `firestore_rules.test.js`
    (+139 lines, bike collection rules).
  - Deleted: `bike_summary.dart` (intentional retirement — replaced by `bike_repository.dart`).
- **Add Bike contract:** `.doc()` for ID generation, `.set()` for write, payload is exactly
  `{vehicleId, currentOdometer, registrationNumber, createdAt}`. No `purchaseDate` fabricated,
  no `photoUrl` fabricated. `defaultBikeId` updated after successful creation; bike is NOT deleted
  if the default-update fails. Multiple bikes supported. T-104 resolver is the authoritative
  resolution path — no manual `bikeId` entry in rider UI.
- **T-108 remains DEFERRED** — not completed, not cut, not a Phase 1 blocker. Its ticket, acceptance
  criteria and Check are intact.
- **T-113 remains UNSCHEDULED.**
- **No Phase 3 work started.** No T-108 implementation. No T-113 implementation.

**Corrected v2.22 exit criterion (the criterion Phase 1 closed against):**
> Airplane mode, app freshly launched: a previously resolved bike remains available from
> local/offline state, its catalog identity and locally hydrated reference data remain available
> without network, and the Phase 1 sign-out guard refuses sign-out while an unresolved-vehicle
> capture exists. The pre-commit hook's allowlist is empty. Unscoped `dart analyze` reports no
> issues and `flutter test` passes.

**Evidence — kept distinct:**
- **Static (accepted verification, not re-run during the closeout commit):**
  `flutter analyze` PASS (clean), `flutter test` PASS (189 tests), Firestore rules PASS (46/46),
  `pre-commit` PASS (exit 0, `ALLOWLIST == set()`), `git diff --check` PASS (clean).
  The flutter/firebase gates were run during the accepted verification pass; the closeout
  environment has no Flutter/Firebase toolchain, so they were not freshly re-executed.
  `git diff --check` and the empty-allowlist hook were mechanically re-confirmed during closeout.
- **Android device:**
  Previously resolved bike remains available offline after fresh airplane-mode launch. Catalog
  identity and locally hydrated reference data remain available without network. All four
  bike-detail sections reachable. Warranty/Rides/Fuel show "Coming soon" (expected placeholders,
  not a Phase 1 failure). Service shows "No upcoming service found" (expected — Add Bike
  intentionally does not collect `purchaseDate`).
- **Sign-out guard:**
  T-104 sign-out-refusal logic covered by automated test (part of the 189 passing tests).
  **A live unresolved-capture sign-out demonstration was NOT performed at closeout because no
  suitable current capture was available. It is not claimed to have been performed.**
- **Documentation correction:**
  The v2.22 exit-criterion correction (the "real service intervals and warranty window" output
  clause relocated to Phase 3) is what made the phase closable against a criterion its own
  tickets deliver. That correction was documentation-only and already applied before this entry.

**DOC changes (outside git, archive-first):**
- `Phases.md` v2.22 → v2.23 (Phase 1 CLOSED, v2.23 banner, closure paragraph under Phase 1 header).
- `Tickets.md` v1.20 → v1.21 (v1.21 banner, Phase 1 closure marker under header).
- `INDEX.md` updated (version table: Phases v2.23, Tickets v1.21; archive count: 74).
- Archives created: `Phases-v2.22.md` (sha256 `64d22021…`), `Tickets-v1.20.md` (sha256
  `1fc975d6…`), `INDEX-pre-2026-09-08-phase1-closure.md` (sha256 `4ac462f7…`). All verified
  byte-identical before editing.

**Left in this state:**
- Phase 1 CLOSED. Phase 2 not started.
- Working tree clean after commit+push.
- T-108 deferred (live ticket, acceptance criteria intact).
- T-113 unscheduled.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Begin Phase 2 planning if ready.
- T-108 may be attempted in a final window if sufficient time remains.

---

## 2026-09-07 — Sanmith (with Claude) — Phase 1 (T-108 DEFERRED — scope decision, documentation only)

**Branch:** main

**Did:**
- **Removed T-108 (phone/OTP sign-in) from Phase 1's completion scope.** It is **deferred, not
  completed and not cut**, and the ticket is **not deleted**. T-108 was Phase 1's last open bullet
  and therefore its last completion blocker.
- **Documentation only. No source file was modified.** `git status` on `lib/`, `test/`,
  `android/`, `pubspec.yaml` and `firestore.rules`: nothing changed. HEAD unchanged at `5cd9834`.
- **Phone/OTP sign-in is NOT implemented and nothing is claimed to be.** No phone or OTP widget
  exists in `lib/`. `sendPhoneOtp()` and `verifyPhoneOtp()` have existed in `auth_repository.dart`
  since T-102 and still have **zero callers** — that is not implementation of this ticket.
- **Why deferred, two independent reasons.**
  1. The ticket's own gate is still unmet: the free-tier daily SMS verification cap has not been
     confirmed in the Firebase console. `Security_and_Access.md` Section 8 requires that before
     this is built, and it anticipated this outcome — "phone sign-in is not a launch feature on the
     current plan and that is a decision to take now, not in October." **This deferral is that
     decision.**
  2. The Option B escape route could not be locked. Four read-only design gates on 7 September
     evaluated Twilio Verify + an external Node backend minting a Firebase custom token +
     `signInWithCustomToken()`. The design analysis completed, but two load-bearing facts need
     current official **Render** and **Twilio** documentation that is unreachable from the working
     environment (`cowork-egress-blocked` on `render.com`, `docs.render.com` and `www.twilio.com`;
     web search returns a provider-side `403`). The hosting shape and the OTP-verification
     lifecycle are therefore unverified. A locked contract resting on recall was refused.
- **Nothing was built or provisioned.** No backend. No Render service. No Twilio account. **No SMS
  sent.** No dependency installed. No Cloud Function. No Firebase user created by this work.
- **Documents changed, all archive-first**, each archive copy proved byte-identical with `cmp` and
  sha256 **before** the first live line changed:
  - `DOC/Phases.md` v2.20 → **v2.21** (archive `Phases-v2.20.md`, sha256 `9ef3b9b0…`, 98459 bytes).
    Phase 1 T-108 bullet struck in place and restated as deferred; the v2.3 scope paragraph at
    :295 gained a superseding note; one new decision-log row.
  - `DOC/Tickets.md` v1.18 → **v1.19** (archive `Tickets-v1.18.md`, sha256 `996a080e…`,
    221432 bytes). Insert-only. T-108's Gate, Prompt, **all four acceptance criteria**, Check and
    "If cut" note are **unchanged**; a deferral note was appended below them.
  - `DOC/INDEX.md` (archive `INDEX-pre-2026-09-07-t108-deferral.md`, sha256 `5bdaff29…`,
    19114 bytes). Version table, `decisions/` table row, archive log and count 65 → 68.
  - **New:** `DOC/decisions/T-108-phone-otp-deferral.md` v1.0 — the D1–D15 register for the
    designed-but-unlocked architecture, so the analysis is not re-derived. It documents an
    **unbuilt** contract.
- **Deliberately NOT changed:** `Security_and_Access.md` Section 8. It gates *building* T-108, not
  *completing* Phase 1, so it fires only if the ticket is attempted — which is exactly the deferred
  posture, and it needs no correction. `Rules.md` Section 1's "no billed backend, no paid APIs"
  also stands unamended: no amendment is needed while T-108 stays deferred, and if it is ever
  attempted, that section's own escalation clause is the hook and must be recorded first.
  `Architecture.md` and `PRD.md` untouched.
- **No other ticket's status or implementation changed.** T-101, T-104, T-106, T-107, T-109,
  T-110 (Phase 1 half), T-111 and T-112 all remain exactly as recorded before this pass. Ticket
  tally unchanged at 45 live.

**Left in this state:**
- **Phase 1 is still not complete, but for one reason only now:** the exit test's **behavioural**
  half — airplane mode, a resolved bike showing real service intervals and a warranty window with
  no network at any point — has **not been run**. The static half passes (`dart analyze` clean,
  `flutter test` green at 159 source tests). T-108 is no longer part of that blocker.
- T-108 is a live, deferred should-have ticket. It may be attempted in the final window **after
  all other Phase 1 work is complete**, if sufficient time remains before 10 October. The demo
  does not need it: T-107 (Google) is the rehearsed path and T-109 (email/password) is a second
  working method.
- One copy fix still owed under T-108 whenever it is picked up: the `too-many-requests` message in
  `auth_failure.dart:29-33` does not name an alternative sign-in method, which acceptance
  criterion 4 requires.

**Firebase console changes made (if any):**
- **None.** No setting was changed, no user was created, no quota was altered. Firebase remains on
  the Spark plan.

**Next person should:**
- **Run Phase 1's behavioural exit test** — it is now the only thing standing between this phase
  and closure. Airplane mode, fresh launch, a resolved bike showing real intervals and a warranty
  window with no network.
- Do **not** start T-108. If it is ever picked up, read `DOC/decisions/T-108-phone-otp-deferral.md`
  first, then confirm the SMS cap in the console, then get official Twilio Verify documentation —
  the Twilio lifecycle question may make the design **simpler** rather than merely confirming it.
- Note `DOC/` is outside git, so its only undo path is `archive/`. This pass's three copies are
  named in `INDEX.md`.

---

## 2026-09-07 — Sanmith (with Claude) — Phase 1 (T-109 DONE — email/password sign-in, sign-up, password reset on Android)

**Branch:** main

**Did:**
- **T-109 closed — email/password sign-in verified on Android.** Two files changed:
  `lib/features/auth/data/auth_repository.dart` (11 insertions) and `lib/main.dart`
  (53 insertions / 4 deletions). Total: 2 files, 64 insertions, 4 deletions.
  - `sendPasswordResetEmail()` added to `AuthRepository` (11 lines): wraps
    `_firebaseAuth.sendPasswordResetEmail()`, catches `FirebaseAuthException`, throws
    `AuthFailure`. Same pattern as every other method in the class.
  - `_signUp()` method added to `_TempDebugSignInFormState`: calls `signUpWithEmail()`, same
    `_busy`/`_error` pattern as the existing `_signIn()`.
  - `_resetPassword()` method added: validates email non-empty, calls `sendPasswordResetEmail()`,
    sets success message "Password reset email sent."
  - `OutlinedButton` labelled `[TEMP] Create account` and `TextButton` labelled
    `[TEMP] Reset password` added, both respecting `_busy`.
  - `Padding` → `SingleChildScrollView` in the form's `build()` to eliminate RenderFlex overflow
    (39 pixels on vivo 1920) caused by the two additional buttons.
  - Doc comment reworded to reflect the expanded wiring (3 lines replaced).
  - No new import, no new abstraction, no new provider, no Firebase configuration change, no
    Android Gradle change, no `google-services.json` change, no `pubspec.yaml` change, no schema
    change, no Firestore rules change.
- **Quality gates all passed.**
  - `dart analyze lib/main.dart lib/features/auth/data/auth_repository.dart`: no issues.
  - Focused `sign_out_guard_test.dart`: 9/9 passed.
  - Full `flutter test`: +167 reporter events, all passed (source test count unchanged at 159 —
    no test files modified).
  - `git diff --check`: exit 0.
- **No T-108/T-113 work was introduced.** T-108 remains BLOCKED (console SMS quota gate unmet).

**Device acceptance PASS — physical Android device, serial `8bc34741`, vivo 1920, Android 12.**
1. Layout: no RenderFlex overflow after `SingleChildScrollView` fix; all controls reachable.
2. Account creation: UID `imi8q7h5WdVUFPgtAGNBhzoTgtd2` created. Firestore `/users/{uid}` profile
   appeared after force-stop and relaunch (see observation below).
3. Email/password sign-in: same UID returned.
4. Password reset: "Password reset email sent." displayed.
5A. Existing email + wrong password: "Incorrect email or password." (generic — intentional).
5B. Non-existent email + any password: same generic message (intentional).
6. Existing Google email (`sanmithvishesh220704@gmail.com`) + Create account:
   "An account already exists with this email."

**Acceptance-criteria clarification — generic invalid-credential message.**
The literal T-109 criterion says "Wrong password and unknown account produce different messages."
Locked decision: they intentionally produce the same message ("Incorrect email or password.") to
prevent email/account enumeration. `AuthFailure.fromFirebaseCode` maps `user-not-found`,
`wrong-password` and `invalid-credential` to one generic code, consistent with Firebase's own
email enumeration protection. `AuthFailure.fromFirebaseCode()` was **not modified**.

**Firestore profile bootstrap observation.**
Immediately after `signUpWithEmail()`, the Firestore document `/users/imi8q7h5WdVUFPgtAGNBhzoTgtd2`
was absent. After force-stop and relaunch, the pre-existing `userProfileBootstrapProvider` retried
and the profile appeared with the expected fields. The exact first-attempt failure mechanism was
not proven. This is **not a T-109 implementation defect**: `signUpWithEmail` only creates the Auth
account; profile creation is handled by the pre-existing auth-state bootstrap path, which works for
Google (T-107 user has the document) and succeeded for email on retry. No T-109 code change was
required.

**Firebase console changes made (if any):**
- A new email/password user was created during device acceptance (UID above).
- **No Firebase setting was changed.**

**Left in this state:**
- T-109 committed in `72bc8b0` ("Close T-109 — email/password sign-in, sign-up, password reset
  on Android") and pushed to origin/main.
- HEAD = origin/main = `72bc8b0bc18fe883abfaa3563402f16d9eb82844`. 0 ahead / 0 behind.

**DOC closeout (outside git):**
- `Tickets.md` v1.17 → v1.18. T-109 DONE block appended after the Check.
- `Phases.md` v2.19 → v2.20. Combined T-108/T-109 bullet split: T-109 `[x]`, T-108 `[ ]` BLOCKED.
- `INDEX.md` updated: table cells v1.18 / v2.20, archive paragraph, count 62 → 65.
- Archives taken before editing: `Tickets-v1.17.md` (sha256 `6890e6da…`, 215130 bytes),
  `Phases-v2.19.md` (sha256 `375396fa…`, 95878 bytes),
  `INDEX-pre-2026-09-07-t109-closure.md` (sha256 `8d05f8b6…`, 17601 bytes).
  All three `cmp` clean against the pre-edit live file.

**Next person should:**
- Backfill complete — commit SHA `72bc8b0` recorded in this entry.
- T-108 remains blocked on the console SMS quota gate.
- Phase 1 exit test behavioural half has not been run.

---
## 2026-09-07 — Sanmith (with Claude) — Phase 1 (T-107 DONE — Google sign-in end to end on Android)

**Branch:** main

**Did:**
- **T-107 closed — Google sign-in verified end to end on Android.** One file changed:
  `lib/main.dart`, 25 insertions / 3 deletions (the 3 deletions are a doc-comment reword).
  - `_signInWithGoogle()` method added to the existing `_TempDebugSignInForm`, calling
    `ref.read(authRepositoryProvider).signInWithGoogle()` — the already-implemented repository
    method, which was **not modified**.
  - `OutlinedButton` labelled `[TEMP] Sign in with Google` added below the existing email button,
    respecting the same `_busy`/`_error` pattern.
  - No new import, no new abstraction, no new provider, no Firebase configuration change, no
    Android Gradle change, no `google-services.json` change, no `pubspec.yaml` change.
- **Quality gates all passed.**
  - `dart analyze lib/main.dart`: no issues.
  - Focused `sign_out_guard_test.dart`: 9/9 passed.
  - Full `flutter test`: +167 reporter events, all passed (this is the expanded reporter's event
    total, not a source test count). Source test count unchanged at 159 — no test files modified.
  - `git diff --check`: exit 0.
- **No T-108/T-109/T-113 work was introduced.**

**Device acceptance PASS — physical Android device, serial `8bc34741`, vivo 1920, Android 12.**
- Google sign-in completed via the `[TEMP] Sign in with Google` button.
- Firebase Console showed the Google-authenticated user: provider Google, signed-in date
  7 Sep 2026, UID `UXnGogbd01O3mB2l3b8RfEOmOuz1`.
- App displayed "Signed in as UXnGogbd01O3mB2l3b8RfEOmOuz1" and the Sign out button.
- App-side `FirebaseAuth` logcat: `Notifying auth state listeners about user
  (UXnGogbd01O3mB2l3b8RfEOmOuz1)` — UID matches the Console.
- **Cancellation:** Google account chooser dismissed; app showed "Google sign-in cancelled." and
  remained on the signed-out TEMP sign-in screen. No error state, no partial account.
- **Airplane-mode persistence:** successful Google sign-in → airplane mode → process kill → relaunch
  → app opened signed in. Airplane-mode icon visible in screenshot.
- **Unrelated logcat observations (not T-107 failures):** GoogleApiManager / Phenotype API
  DEVELOPER_ERROR, Firestore transaction MissingPluginException, OpenGLRenderer jank/skipped-frame.
  Not investigated, not fixed under this ticket.

**Firebase console changes made (if any):**
- Google sign-in provider was already enabled before T-107.
- A Google-authenticated user was created during device acceptance (UID above).
- **One-account-per-email: not independently confirmed; no setting change made.** The Console
  Authentication → Settings → User actions screen showed Enable create, Enable delete, and Email
  enumeration protection; it did not establish the one-account-per-email setting.
- **No Firebase setting was changed.**

**Left in this state:**
- T-107 committed in `8c8e392` ("Close T-107 — Google sign-in end to end on Android") and pushed
  to origin/main. HEAD = origin/main = `8c8e39200b5fcf44b603a186cadc9680df25af3c`. 0 ahead / 0 behind.
- Working tree clean after commit.

**DOC closeout (outside git):**
- `Tickets.md` v1.16 → v1.17. T-107 DONE block appended after the Check.
- `Phases.md` v2.18 → v2.19. New T-107 bullet added to Phase 1 and ticked.
- `INDEX.md` updated: table cells v1.17 / v2.19, archive paragraph, count 59 → 62.
- Archives taken before editing: `Tickets-v1.16.md` (sha256 `764e93ae…`, 210025 bytes),
  `Phases-v2.18.md` (sha256 `a62d29bb…`, 93681 bytes),
  `INDEX-pre-2026-09-07-t107-closure.md` (sha256 `97e619e8…`, 16268 bytes).
  All three `cmp` clean against the pre-edit live file.

**Next person should:**
- Backfill complete — commit SHA `8c8e392` recorded in this entry.
- Confirm the one-account-per-email console setting independently, or record the gap as accepted.

---
## 2026-09-06 — Sanmith (with Claude) — Phase 1 (T-110 Phase 1 half DONE — sign-out guard, device acceptance PASS)

**Branch:** main

**Did:**
- **T-110 Phase 1 half implemented and device-tested.** Five files, committed in `7779847`
  ("Close T-110 Phase 1 half — sign-out guard with device acceptance"):
  - `lib/features/auth/domain/sign_out_guard.dart` (new, 56 lines) — the policy object. Imports
    nothing; both collaborators arrive as function types, so `auth` asks `maintenance` a question
    without any cross-feature import, exactly as T-111 joined the uid via a family key.
  - `lib/features/maintenance/data/unresolved_capture_repository.dart` (+23) — `hasUnresolved()`
    predicate: `WHERE status = 'unresolved' LIMIT 1` existence check. Read-only.
  - `lib/main.dart` (+63/−4) — `_SignedInHome` converted from `StatelessWidget` to
    `ConsumerStatefulWidget`; wires the guard via the composition root, the one file the
    pre-commit hook exempts. Temp-debug sign-out button + red refusal text.
  - `test/features/auth/domain/sign_out_guard_test.dart` (new, 174 lines) — 9 tests: 5 closure-based
    (refusal + `signOutCalls == 0`, success + exactly once, ordering, throwing propagation,
    message non-empty), 4 real-DB (real capture refuses and survives, empty signs out, reference
    data survives success, reference data survives refusal).
  - `test/features/maintenance/data/unresolved_capture_repository_test.dart` (+51) — 5 tests in
    `group('hasUnresolved')`: empty, unresolved, resolved, mixed, asking-does-not-change.
- **`AuthRepository.signOut()` unchanged — not one line.** Passed as a tear-off. No schema change,
  no `schemaVersion` bump, no `build_runner` run, no Firestore rules change, no seed-data change.
- **Quality gates all passed.**
  - `dart analyze` unscoped: clean, no issues, exit 0.
  - Focused T-110 tests: 25/25.
  - Full `flutter test`: green, `+167` reporter events (this is the expanded reporter's event total,
    not a source test count).
  - Source test count: HEAD 145 → working tree 159, **+14** (9 guard + 5 repository predicate).
  - `git diff --check`: exit 0.
- **The T-104 vehicle resolver contract is untouched.** `git diff HEAD -- lib/features/maintenance/domain/`
  is empty. `hasUnresolved()` reads the existing `status` column; nothing in the resolver's inputs,
  outputs or acceptance criteria changed.
- **No T-107/T-108/T-109/T-113 work was introduced.**

**Device acceptance PASS — physical Android device, two parts.**

*Part A — refusal.*
- Unresolved capture created via the maintenance debug screen: KTM / 390 Duke / Standard / year 2023 /
  displacement blank ("I don't know"). Year 2023 is uncovered because the catalog's only 390 Duke
  record (`ktm_390_duke_399`) starts in 2024.
- Sign-out attempted: the screen did not switch to signed-out; the red refusal text appeared
  matching `SignOutGuard.refusalMessage` verbatim; `Signed in as <uid>` remained displayed.
- Capture tile re-checked: `#1 unresolved`, `vehicleId: — (none, as required)`, no `resolvedAt`,
  all original fields unchanged.

*Part B — resolution and sign-out.*
- A live Firestore acceptance-data record was added at `/vehicles/ktm_390_duke_373` (KTM / 390 Duke /
  Standard / 373.2 cc / productionFrom 2017 / productionTo 2023 / lastVerified 2026-09-06 / status
  discontinued / generation "373cc Generation"). Pre/post verification script confirmed:
  existing `/vehicles/ktm_390_duke_399` unchanged (brand KTM, model 390 Duke,
  engineDisplacement 398.63, productionFrom 2024, productionTo null, lastVerified 2026-08-16 — all
  six spot-checked fields OK), total vehicles 3, script result PASS.
- App process killed and relaunched so `referenceDataRefreshProvider` fetched the new record
  (it is a `FutureProvider` that runs once per process; the hydrator's `>=` watermark query against
  `lastVerified: "2026-09-06"` satisfied `>= "2026-08-16"`).
- On the maintenance debug screen, Retry on capture `#1` resolved to `ktm_390_duke_373`.
  Capture remained `#1`; no duplicate capture was created.
- Sign-out then succeeded and the app reached the signed-out TEMP-DEBUG screen.

**One-off mutation script `firestore-seed/t110-add-373.js` (119 lines) was deleted during closeout.**
It was a temporary acceptance-data tool; the document it wrote is already in live Firestore.
`firestore-seed/seed-data/vehicles.json` and `firestore-seed/seed.js` were **not changed** — the
373cc record is acceptance data, not a source-code catalog change.

**No warranty data was verified — there is still no warranty rule model or read path (T-306/T-308).**

**Left in this state:**
- Five T-110 files in the working tree, nothing staged, nothing committed.
- `DOC/Tickets.md` → v1.16 (T-110 Phase 1 half closure appended).
- `DOC/Phases.md` → v2.18 (T-110 Phase 1 checkbox ticked).
- `DOC/INDEX.md` updated (version cells, archive paragraph, count 56 → 59).
- Three archive copies taken and hash-verified before edits: `Tickets-v1.15.md`, `Phases-v2.17.md`,
  `INDEX-pre-2026-09-06-t110-closure.md`.
- Committed in `7779847`. Push is next.

**Firebase console changes made:**
- One document added: `/vehicles/ktm_390_duke_373` (acceptance data for device testing).
- No document edited or deleted. No rules deployed. No auth config changed.

**Next person should:**
- Commit T-110 (five source files), push, and record the SHA in `Tickets.md` and `WORK_LOG.md`.
- T-107 (Google sign-in) is the remaining must-have in Phase 1.
- Phase 1's exit test behavioural half has not been run.

---
## 2026-09-06 — Sanmith (with Claude) — Phase 1 (T-112 CLOSED — reference-rule provenance carried through to the model, service-interval rule only)

**Branch:** main

**Did:**
- **Closed T-112 in `63794f5`** ("Carry reference-rule provenance through to the model (T-112)"),
  6 files changed, 168 insertions, 11 deletions: `service_interval_rule.dart`,
  `service_interval_rules_repository.dart`, `maintenance_failure.dart` (a stale line citation only),
  `service_interval_rule_test.dart`, `reminder_calculator_test.dart` and
  `service_interval_rules_repository_test.dart`. **`dart analyze` unscoped — no issues.**
  `flutter test` — **153 passing**, up from 144; the nine new cases are this ticket's.
- **Scope ruled 6 September: service-interval rule only, and T-112 closes on that.** **There is no
  warranty rule model anywhere in `lib/`** — only the `warrantyRules` table and its rules-zone entry
  — so warranty provenance has nothing to be carried into, and building the model here would be
  doing T-306's and T-308's work under this ticket's number. **The warranty half is recorded as a
  deliberate no-op. No warranty provenance was implemented and none is claimed.** The table's own
  `source` and `lastVerified` columns are already NOT NULL, so the provenance is waiting for the
  model whenever T-306 builds it.
- **Why the diff was this small: T-101 had already done the schema half.** `source` and
  `lastVerified` have been NOT NULL columns on all three reference tables since T-101, and
  `app_database.dart:100-102` says why in as many words — added early *specifically* to avoid a
  migration inside T-112's week. So **no schema change, `schemaVersion` still 2, no `onUpgrade`
  step, no `build_runner` run, nothing under `lib/core/` touched.**
- **The bug was one map literal.** The repository read the row, which carried both values all along,
  and handed `fromMap` a two-key map. Six inserted lines at
  `service_interval_rules_repository.dart:43-48` are the entire fix; everything else in the diff is
  the typed guards and their tests.
- **NOT NULL is what made the guards necessary rather than redundant.** A NOT NULL column refuses
  `null` and refuses nothing else, so `''`, `'   '`, `{}` and a wrong type all reach the parser
  intact. `fromMap` now rejects each with `MalformedReferenceDataFailure`, immediately after the
  `costTier` guard and by the same rule. **`source` stays a raw `Map<String, dynamic>` on purpose**:
  `sourcePages` is a string list on the two rule collections where `sourcePage` is a number on
  vehicles — the same asymmetry that stopped T-101 sharing a table — so a typed value object would
  have to model that divergence for a reader that does not exist yet.
- **Validation order is asserted, not assumed.** One test proves a document wrong in *two* places
  reports `costTier` and not the second field, because the failure names one field.
- **Every criterion discharged mechanically rather than by reading the diff.** C1 by grepping
  **every** `ServiceIntervalRule` construction and `fromMap` call site across `lib` and `test` — 14
  sites, all supplying both fields, none still handing over a two-key map — plus the end-to-end
  repository test. C3 by grepping for `?` on the field types and `.nullable()` on the columns. C4 by
  grepping `confidence|staleness|unverified` across `lib` and `test`, which surfaced one unrelated
  pre-existing hit, `ocrConfidence` in the **fuel** feature — **named rather than hidden**. C5 by
  grepping both changed source files for `cloud_firestore`, `http` and `FirebaseFirestore`.
- **The pre-commit hook gated the work twice** — once run directly against the populated index (six
  `M ` entries, exit 0), and once by `core.hooksPath` on the commit itself.
- **Three limitations recorded in the ticket rather than left looking unmet.** (1) The ticket's
  **Check cannot be executed as written**: removing the date from seed data never reaches `fromMap`,
  because the hydrator casts `row['lastVerified'] as String`
  (`reference_data_hydrator.dart:163`, `:185`), so an absent value throws a **`TypeError` — an
  `Error`, not an `Exception`** — escaping the deliberate `on Exception` at `:112`. That is
  **T-113's** case by name, and T-113 is **unscheduled**. Recorded as a ticket boundary, not a T-112
  defect: the *blank* and *wrong-type* forms are fully covered here, only the
  *absent-at-hydration* form belongs one layer earlier. (2) **Criterion 2's "vehicle identifier" is
  not applicable to warranty rules** — they are keyed by `brandId` (`app_database.dart:145`) while
  `MalformedReferenceDataFailure` requires a `vehicleId`, so the wording could not be met for that
  half even with a model; recorded as the reason, and met exactly as written for the
  service-interval rule. (3) **Provenance is carried but cannot be shown in Phase 1** —
  `ServiceReminder` (`reminder_calculator.dart:23-43`) does not carry the rule and the only screen
  reads the reminder alone, so the display surface is **T-304's** and the teammate's. Nothing
  displayed provenance before this commit either.
- **DOC closeout, archive-first as always.** `Tickets.md` → **v1.15** (T-112 closure and the three
  limitations appended, tally unchanged at 45 live), `Phases.md` → **v2.17** (provenance bullet
  ticked, the v2.16 stale exit-test sentence struck in place, two change-log rows added),
  `INDEX.md` (version cells, archive provenance paragraph, count 53 → 56). The three archive
  copies — `Tickets-v1.14.md`, `Phases-v2.16.md`, `INDEX-pre-2026-09-06-t112-closure.md` — were
  confirmed free **twice**, then proved byte-identical to their pre-edit files (`cmp` clean, sha256
  and byte count agreeing on both sides) **before a single live line changed**.

**Left in this state:**
- `main` at `63794f5`, tree clean apart from this documentation pass, **1 ahead of `origin/main`**.
  Nothing pushed.
- **Phase 1's exit test: the static half passes, the behavioural half is unrun.** Unscoped
  `dart analyze` reports **no issues** and `flutter test` is **153/153**. The behavioural half —
  airplane mode, freshly launched, a resolved bike showing real service intervals **and a warranty
  window** with no network at any point — has not been run, and the warranty half of it has no read
  path in any ticket. **Phase 1 is not complete.**
- **Phase 1's remaining work:** the Phase 1 half of T-110 (sign-out button plus the narrow refusal
  while an unresolved capture exists), then T-107. T-108 and T-109 are the first to cut if the
  window tightens. **The window closes 7 September 2026** — tomorrow.
- **T-113 is unscheduled** while naming the same two fields as must-have T-112, and it owns the
  absent/null-at-hydration case that T-112's Check unknowingly asked for.
- `Phases.md` **T-107 still has no bullet** in Phase 1; carried forward again, deliberately not
  fixed by this edit.
- **This pass's `Phases.md` edit is not insert-only and says so** — ticking a checkbox changes a
  line, and the stale exit-test sentence was struck in place. `Tickets.md` was insert-only.
  `INDEX.md` never is: a version bump overwrites two table cells and the archive-count sentence.

**Firebase console changes made:** none. The console was not opened. No Firestore rule was
deployed, edited or re-deployed, no document seeded or changed, and no dependency added.

**Next person should:**
- Decide whether to push — `63794f5` is local.
- Start the Phase 1 half of T-110: the sign-out button plus the refusal while T-104's unresolved
  capture is present. One predicate and one message, not a queue.
- Then T-107, Google sign-in verified end to end on Android.

---
## 2026-09-05 — Sanmith — Phase 1 (post-T-111 disposition: the `prefer_initializing_formals` suppression, `31126a0`)

**Branch:** main

**Recorded 6 September 2026.** This commit had no work-log entry when it was made; the entry is
written here in its chronological place rather than folded into T-111's, because it is **a separate
disposition and was deliberately kept out of the T-111 implementation commit.**

**Did:**
- **`31126a0` — "Suppress invalid initializing formal lint".** One file,
  `lib/features/maintenance/data/vehicle_resolution_service.dart`, **1 insertion / 1 deletion**: a
  single file-local `// ignore_for_file: prefer_initializing_formals` on line 2.
- **It contains only the suppression.** No behavioural change, no other file, and the rule is **not**
  disabled project-wide and the exit test **not** reworded — both of which the 5 September ruling
  ruled out.
- **Why suppression was the only option.** The lint's suggested fix is illegal Dart here:
  `VehicleResolutionService` takes **named** parameters, and a named parameter may not begin with an
  underscore (`private_optional_parameter`), so `required this._vehicles` will not compile.
- **Effect: unscoped `dart analyze` reports no issues**, which is the analyzer half of Phase 1's exit
  test. The four `prefer_initializing_formals` infos at `vehicle_resolution_service.dart:45-48` were
  pre-existing to T-104 and blocked that gate.
- **`flutter test` remained 144/144** at this point — no test was added, changed or removed.
- **Kept separate from `586fa79` on purpose.** T-111 closed the `maintenance → auth` import and its
  allowlist entry; this touches an unrelated T-104 file for an unrelated reason. Ruled 5 September to
  be its own commit so the T-111 diff stays exactly what its acceptance criteria describe.

**Left in this state:** `main` at `31126a0`, analyzer clean, tests at 144, T-112 not yet begun.

**Firebase console changes made:** none.

---
## 2026-09-05 — Sanmith (with Claude) — Phase 1 (T-111 CLOSED — the maintenance→auth import and its hook allowlist entry, both removed)

**Branch:** main

**Did:**
- **Closed T-111 in `586fa79`** ("Remove the maintenance-to-auth import (T-111)"), 4 files changed,
  53 insertions, 46 deletions. Both halves in the one commit, which is the whole point of the
  ticket: an allowlist entry that outlives the import it excused is a hole in the check.
- **The import stopped existing rather than moving.** `bikeSummaryStreamProvider`,
  `serviceRecordsStreamProvider` and `nextServiceReminderProvider` are now keyed on
  `({String uid, String bikeId})` instead of reading the uid out of `auth_providers.dart`. Three
  provider families, not the two a reading of the ticket suggests — `nextServiceReminderProvider`
  composes the other two, so it takes the same key shape and passes it straight through. The
  signed-in uid now crosses from auth into maintenance in `main.dart`, the composition root, which
  `.githooks/pre-commit` exempts by design; `MaintenanceDebugScreen` takes it as a constructor
  argument. **Nothing was relocated into `core/` and no shared session provider was built** — the
  ticket ruled both out in advance, because such a provider would itself be deleted once the sync
  layer owns the identifier.
- **Both null-uid guards deleted with the import.** A caller without a uid has nothing to ask for,
  so no reachable case was left to handle.
- **`ALLOWLIST` is now `set()`** at `.githooks/pre-commit:22`, the dated `ADDED 2026-08-28` comment
  deleted alongside the entry per the ticket's second criterion as corrected in `Tickets.md`.
  Nothing else in the hook changed — no rule added, no marker list touched. Verified with
  `ast.parse` that the hook still compiles and that the value is an empty **`set`**, not an
  accidental empty dict.
- **Criterion 1 verified against the working tree, not the index.** A grep across all of
  `lib/features/maintenance/` for an import line naming auth returns zero matches. That is stronger
  than the hook's own result, because the hook reads staged blobs — an unstaged violation would
  escape it entirely.
- **Criterion 3 verified in both directions, with a disposable probe.** With the four files staged
  the hook was silent at exit 0. A throwaway `lib/features/maintenance/_t111_hook_probe.dart`
  importing `auth_providers.dart` twice — once relatively, once as `package:mainstnd/…` — was then
  staged, and the hook printed `pre-commit REFUSED this commit (Rules.md Section 8):` with one
  `(maintenance -> auth)` line per import, exit 1. **So both of the import forms criterion 1 names
  are actually caught**, not only the relative one. The probe was unstaged path-scoped — never a
  bare `git reset`, which would have dropped the four staged files — then deleted; the index
  returned to exactly the four files and the hook to exit 0. `core.hooksPath` is `.githooks`, so the
  commit itself was gated by a third run of the same check.
- **`flutter test` — 144 passing**, no test added or changed. No test referenced any of the three
  providers, and this change removes a branch rather than adding one, so the compiler and the hook
  are the behavioural check here.
- **DOC closeout, archive-first as always.** `Tickets.md` → **v1.14** (T-111 evidence paragraphs
  appended, tally unchanged at 45 live), `Phases.md` → **v2.16** (Phase 1 bullet ticked, change-log
  row added), `INDEX.md` (version cells, archive provenance, count 50 → 53). The three archive
  copies — `Tickets-v1.13.md`, `Phases-v2.15.md`, `INDEX-pre-2026-09-05-t111-closure.md` — were
  confirmed free rather than assumed free, then proved byte-identical to their pre-edit files
  (`cmp` clean, sha256 and byte count agreeing on both sides) **before a single live line changed**.

**Left in this state:**
- `main` at `586fa79`, tree clean, **4 ahead of `origin/main`** — `94addd6`, `572b45e`, `25d859e`
  and `586fa79` are all local. Nothing pushed.
- **Phase 1's exit test does not pass yet, and T-111 is not the reason.** Unscoped `dart analyze`
  reports **four `info` diagnostics, all `prefer_initializing_formals`**, at
  `lib/features/maintenance/data/vehicle_resolution_service.dart:45-48`. That is T-104's file and it
  is **not in this commit**, so they are pre-existing rather than caused by this work — but the exit
  test demands *no issues*, so they block it all the same. **The lint cannot be satisfied the way it
  suggests:** the constructor's parameters are named, and a named parameter may not begin with an
  underscore, so `required this._vehicles` will not compile. Ruled today — suppress the rule in that
  one file with `// ignore_for_file:`, in its own commit, rather than disabling it project-wide or
  rewording the exit test. **Not done.**
- **Phase 1's remaining work:** T-112 (provenance pass-through — ruled today to go on the
  service-interval and warranty rule models **only**, not on `VehicleCandidate`, since putting it on
  the candidate would reopen the T-104 contract locked yesterday), then the Phase 1 half of T-110
  (sign-out plus the narrow refusal), then T-107. T-108 and T-109 are the first to cut if the window
  tightens. The window closes **7 September 2026**.
- `INDEX.md` now records one thing the T-106 pass got wrong: that pass's blanket "every edit was
  insert-only" holds for `Tickets.md` and `Phases.md` but was never true of `INDEX.md`, whose version
  cells and archive count are overwritten every time. Narrowed in the new paragraph; the old one is
  left as written rather than rewritten.
- This pass's `Phases.md` edit is also **not** purely insert-only, and says so: ticking a checkbox
  changes a line. Two lines changed, both named in `INDEX.md`, no wording removed.

**Firebase console changes made:** none. The console was not opened.

**Next person should:**
- Decide whether to push — four commits are local.
- Take the `prefer_initializing_formals` suppression as its own commit if Phase 1's exit test is to
  pass as written: one `// ignore_for_file:` line in `vehicle_resolution_service.dart`.
- Then T-112, on the rule models only.

---
## 2026-09-05 — Sanmith (with Claude) — Phase 1 (T-106 CLOSED — reference-zone security rules, deployed-rule verification)

**Branch:** main

**Did:**
- **Closed T-106. All four acceptance criteria hold, criterion 4 included** — "the reference queries
  the app issues still succeed under the deployed rules", which is the one the emulator cannot reach
  and the one this session was about. The closure itself is documentation: no code, no rule, no test
  and no dependency changed in this entry's work.
- **Criteria 1–3 by the automated suite: 37/37 passing** against the emulator. That includes the
  three unauthenticated-read denials added in `572b45e` — one per reference collection, `vehicles`,
  `serviceIntervalRules` and `warrantyRules` — alongside the pre-existing signed-in-read allows and
  the client-write denials. Unauthenticated reads of all three are denied; authenticated reads are
  allowed.
- **Why criterion 4 needed something the suite cannot give.** The suite loads `firestore.rules` off
  disk into `initializeTestEnvironment`, so it proves the *file* and never the *deployed ruleset*,
  and the Admin SDK bypasses rules outright, so no `firestore-seed/` script can stand in for it
  either. Three separate pieces of evidence discharge it instead.
- **Deployed rules verified read-only.** The deployed ruleset was inspected in the Firebase console
  and matches the repository file for all three reference collections: read allowed only when
  `request.auth != null`, every client write denied. **Nothing was deployed, edited or re-deployed,
  and no Firestore document was seeded, changed or deleted** to reach that comparison.
- **Fresh-state device run on a vivo 1920 — the positive evidence.** After
  `adb shell pm clear com.rgclabs.mainstnd`: signed in successfully, reference hydration completed
  with no `Reference refresh skipped, keeping local cache:` line, and Maintenance Debug resolved
  `KTM` / `duke 390` / `Standard` / 2026 / "I don't know" to **`ktm_390_duke_399`**. The resolution
  is what proves the reads succeeded, not the silence: cleared data empties the local catalog, the
  resolver reads only local tables, and `lib/core/sync/reference_data_hydrator.dart` reaches its
  single write transaction **only after all three collection reads have returned**. So a resolution
  on a cleared install means all three deployed reads came back without throwing — including
  `warrantyRules`, which has no display path anywhere in `lib/` and could not otherwise be
  demonstrated. With no watermark in an empty table, the shape exercised was the **bare collection
  read**.
- **Retained-state second launch — the other query shape.** Without clearing app data: signed in,
  the incremental path ran (`where('lastVerified', isGreaterThanOrEqualTo: <local MAX>)`, one per
  collection), again no skip line, and the same **`ktm_390_duke_399`** resolution from an intact
  cache. **Stated as weaker in kind:** the rows already existed, so this launch proves the
  incremental queries did not throw and did not disturb the cache, where the first proves rows were
  newly written. An unchanged, still-resolving cache after a second launch is exactly what T-102's
  criterion 2 asks for.
- **Every one of those reads went to the server.** T-102 leaves `persistenceEnabled: false`
  (`lib/core/firebase/firestore_config.dart`, called from `main.dart:17`), so no read could be a
  Firestore cache hit posing as a rules-passing read.
- **No production application behaviour was changed for this verification.** No logging was added —
  T-102 forbids it in as many words — and no application code, rule, test or dependency was touched
  to produce any of the evidence above. Proving the refresh is actually invoked needed no
  instrumentation either: `ref.watch(referenceDataRefreshProvider)` at `main.dart:69` and
  `_SignedInHome` at `main.dart:76` sit in the same `.when(data:)` closure under the same
  `user != null` condition, so reaching the signed-in home screen is itself proof that line 69
  executed in that build pass.
- **Recorded the closure in `DOC/`, archive-first, three documents, insert-only.** `Tickets.md` →
  **v1.13** (new banner, plus a T-106 evidence note appended to the ticket block; title, module,
  priority, dependency, Prompt, acceptance criteria and Check all unchanged; tally unchanged at 45
  live). `Phases.md` → **v2.15** (one already-completed Phase 1 bullet for T-106, which no version of
  the plan had ever carried, plus banner and change-log row; no window moved, no bullet cut).
  `INDEX.md` (both version cells, a new archive-provenance paragraph, archive count **47 → 50**,
  the new figure checked against the directory rather than asserted). `diff` against each pre-edit
  archive copy reports appended lines and **zero deleted or changed lines** in all three files.

**Left in this state:**
- **HEAD before this entry: `572b45eff1b037f0d7a2f13e972d6451eeb03a3b`**, "Test unauthenticated
  reference reads (T-106)", working tree clean. That commit was **not** amended or rewritten. The
  closeout is a separate commit, and its only file is this log — `DOC/` is outside git, so the three
  document edits above are not committable and the archive copies are their only previous version.
- **`origin/main` is behind `main`.** `94addd6` (Firebase Dynamic Links audit) and `572b45e` (T-106
  tests) are local only; with the closeout commit that is three. **Nothing has been pushed.**
- Reference rules are live and correct in the deployed project: `firestore.rules` in the repo and the
  deployed ruleset agree on all three reference collections as of today.
- **Phase 1 is still open** with three bullets left in the 1–7 Sep window: provenance pass-through
  (T-112), the `maintenance → auth` import removal together with its hook allowlist entry (T-111),
  and the Phase 1 half of sign-out (T-110). The phase exit test is unchanged and has not been run.
- **Two unrelated observations from the same device log, recorded so that log is not later read as
  clean:** Google Play Services warnings, and a Firestore transaction `MissingPluginException`.
  Neither is a T-106 finding, neither was investigated, and **neither was fixed** — both are outside
  this ticket. Both launches resolved and neither printed the hydrator's failure line, so whatever
  that exception belongs to, it did not prevent reference hydration; that is the only claim made
  about it here.
- **No packet-level inspection of Firestore requests was performed**, and only **one** physical
  device was used. The evidence is the app's observable behaviour plus the absence of its single
  failure log line — nothing stronger is claimed in this entry or in `DOC/`.

**Firebase console changes made:** none. The console was **opened read-only** to compare the deployed
reference rules against the repository file. No ruleset was deployed or edited, no document was
written or deleted, and no project setting was changed.

**Next person should:**
- Push when ready — `main` is three commits ahead of `origin/main` and nothing is pushed yet.
- Take the next Phase 1 ticket in the recommended order: **T-111**, then T-112, then the Phase 1 half
  of T-110, then T-107. T-111 still needs a ruling between **(b)** rekeying the two provider families
  on a `({String uid, String bikeId})` record and passing `user.uid` down from `main.dart`, and
  **(c)** deleting the two Firestore-backed providers along with the debug screen's reminder panel.
- Know that **T-107 has no bullet in `Phases.md` Phase 1.** The gap is recorded in v2.15's banner and
  its change-log row and deliberately left unfixed, because this pass was scoped to T-106.

---
## 2026-09-05 — Sanmith (with Claude) — Phase 1 (Firebase Dynamic Links exposure audit — no exposure, no migration)

**Branch:** main

**Did:**
- **Audited the whole authentication implementation for any Firebase Dynamic Links dependency,
  read-only, and found none.** MainStnd has **zero Firebase Dynamic Links exposure.** Nothing was
  changed to reach that answer, and nothing needs changing because of it.
- **Dependencies.** `firebase_dynamic_links` is absent from both `pubspec.yaml` and `pubspec.lock`
  — not declared, and not present transitively either, which `pubspec.lock` settles because it is
  the complete resolved graph. Resolved versions: `firebase_core` 4.13.0, `firebase_auth` 6.5.7
  (`firebase_auth_platform_interface` 9.0.6, `firebase_auth_web` 6.2.6), `google_sign_in` 7.2.0
  (`google_sign_in_android` 7.2.16, `google_sign_in_ios` 6.3.0), `cloud_firestore` 6.8.0.
  **These are already on the post-migration Firebase Auth SDK line.**
- **No Dynamic Links APIs, no `page.link` or `app.goo.gl` domains, no `dynamicLinks` Firebase
  configuration.** A source-scoped grep over `lib/`, `test/`, `android/`, `ios/`, `data-handoff/`,
  `firestore-seed/` (excluding `node_modules/`), `pubspec.yaml`, `pubspec.lock`, `firebase.json`,
  `firestore.rules` and `firestore.indexes.json` returned no matches. `firebase.json` has exactly
  two top-level keys, `flutter` and `firestore`.
- **Android has no VIEW / deep-link / App Links intent filter.** `AndroidManifest.xml` carries
  exactly one intent-filter, `MAIN`/`LAUNCHER`; the debug and profile manifests hold only the
  `INTERNET` permission. There is no deep-link entry point at all, so the app could not consume a
  Dynamic-Links-style link even if one were sent to it. Related: there is no Firebase BoM and no
  explicit `firebase-auth` Gradle dependency — `android/app/build.gradle.kts` declares no
  `dependencies` block — so no Dynamic-Links-era native pin can be hiding in Gradle.
- **Email-link / passwordless authentication is not implemented.** No `sendSignInLinkToEmail`,
  `isSignInWithEmailLink`, `signInWithEmailLink` or `credentialWithLink` anywhere in `lib/`. This
  is the one Firebase Auth flow the shutdown actually broke, and this app does not have it.
- **`ActionCodeSettings`, `handleCodeInApp` and `dynamicLinkDomain` are absent.** Not one instance
  of `ActionCodeSettings` exists in the codebase, so no out-of-band email action can be configured
  to open inside the app — and that configuration was where the exposure lived.
- **Google Sign-In has no Dynamic Links dependency.** `google_sign_in` 7.2.0 on the v7 API
  (`initialize()`, `authenticate(scopeHint: ['email'])`, `GoogleAuthProvider.credential`); on
  Android it goes through the native account picker, not a link.
- **Phone authentication has no Dynamic Links dependency.** `verifyPhoneNumber` with all four
  callbacks plus `PhoneAuthProvider.credential`; SMS and reCAPTCHA / Play Integrity, not links.
- **Password reset and email verification are not currently implemented.**
  `sendPasswordResetEmail`, `sendEmailVerification` and `verifyBeforeUpdateEmail` do not exist
  anywhere. That is an **existing T-109 matter** — the ticket requires a password reset by email —
  **and it is not a Dynamic Links migration.** Built with no `ActionCodeSettings`, a reset uses
  Firebase's own hosted handler page, which never used Dynamic Links.

**Conclusion: Firebase Dynamic Links shutdown does not affect any current MainStnd authentication
flow. No migration is required.**

**Left in this state:**
- **No code, dependency or Firebase console change was required, and none was made.** No dependency
  was upgraded, no authentication was implemented, no migration was created.
- **Two limitations of this audit, both console-side and both deliberate.** The Firebase Console
  **Authentication → Templates action-URL setting was not inspected**, and the **Authorized domains
  list was not inspected**. Neither changes the code-side conclusion, because MainStnd has no
  in-app email-action or deep-link handling path: with no `ActionCodeSettings` and no VIEW
  intent-filter, the app cannot consume an in-app action link even if the console were configured
  to emit one.
- **No tests were required.** This was a read-only code and dependency audit — nothing executable
  changed, so there was nothing new to prove.
- **No files other than `WORK_LOG.md` changed.** No `DOC/` file was added or edited, no historical
  entry was rewritten, and HEAD stayed `524a54c` throughout.
- Unrelated authentication gaps already on record were left alone on purpose: T-107 still has no
  Google sign-in call site, and iOS still lacks the `REVERSED_CLIENT_ID` URL scheme. Neither is a
  Dynamic Links matter and neither was touched.

**Firebase console changes made:** none.

**Next person should:**
- **Commit this entry.** It is the only tracked change; nothing was committed or pushed as part of
  the documentation edit.
- Treat the Dynamic Links question as closed unless email-link sign-in is ever actually wanted. If
  it is, it needs the `linkDomain` parameter and a real App Links setup, and the manifest has no
  VIEW intent-filter to build on — that is new work, not migration.
- When T-109's password reset is built, send it with no `ActionCodeSettings` so it uses the hosted
  handler. If in-app handling is ever added, use `linkDomain`, never `dynamicLinkDomain`.

---
## 2026-09-05 — Sanmith (with Claude) — Phase 1 (T-104 carry-forward closed — catalog-read-error ruling + resolver decision register)

**Branch:** main

**Did:**
- **Ruled on the catalog read-error question the previous entry left open.** A failure to read
  the local catalog stays a **thrown** `MaintenanceFailure.unknown` and never becomes a
  `VehicleResolutionStatus`. No new business status. The reason is structural: the repository
  throws at `vehicles_repository.dart:67`, `VehicleResolutionService` has no `try`/`catch`
  anywhere, so `resolve` is never entered and no resolution object exists to mislabel — and the
  capture write sits behind a returned `unresolved`, so an infrastructure fault cannot create a
  capture either. Contract-violating catalog data and ambiguity remain returned
  `dataIntegrityFailure`; a genuine no-match remains returned `unresolved` plus one capture.
- **Created `DOC/decisions/T-104-vehicle-resolver-decisions.md` v1.0**, seventeen sections,
  naming commit `eb32346`. It carries the D1–D70 register, the ten-point model token-order rule,
  brand/variant whole-string normalization, displacement grouping and deduplication, variant
  fallback and canonical spelling, year applicability and production boundaries, the capture
  lifecycle and its CHECK invariant, the single tie-break, the six `dataIntegrityFailure` sites
  and the no-automatic-retry rule. **This is the home the previous entry said the model
  token-order rule still needed.**
- **Cross-checked every documented rule against the committed code**, citing the implementation
  line and the test that proves it; all cited line numbers were re-derived from the committed
  files and verified mechanically. No implementation was changed to match the document.
- **`DOC/INDEX.md` gained a `decisions/` section, archive copy first.**
  `archive/INDEX-pre-2026-09-05-decision-register.md`, path confirmed free, `cmp` clean, both
  sides sha256 `7dacaa7e…`, 8880 bytes. Archive count reconciled 46 → 47.

**Left in this state:**
- **No source or test file was changed.** `git status --short` empty before this entry, HEAD =
  `origin/main` = `eb32346`, ahead/behind `0 0`. Commit `eb32346` was not touched in any way.
- **Two follow-ups the ruling exposed, neither fixed here.** `MaintenanceFailure.unknown(Object
  error)` **discards** `error` — the factory stores only a code and a user-facing message, so a
  permission error, a corrupt database and a schema mismatch are indistinguishable in a log
  across four call sites (`service_records_repository.dart:57`, `:69`,
  `service_interval_rules_repository.dart:46`, `vehicles_repository.dart:67`). And the catch at
  `vehicles_repository.dart:66` has **no test**. Both are diagnosability gaps, not contract
  violations; they touch a shared T-102/T-103 type, so they belong in their own ticket.
- **D16–D22 and D33 could not be recovered** and are recorded as unassigned rather than settled.
  They are not to be invented or inferred later — only recovered from a real source, or left.
- `DOC/Architecture.md` §5 still calls the Vehicle Resolver "**Not yet implemented** — Phase 1",
  which `eb32346` contradicts. Flagged, not edited — out of scope for this pass.
- The T-104 entry below says `dataIntegrityFailure` "carries the reason". It does not:
  `VehicleResolution.dataIntegrityFailure` has only `status` and a null `vehicleId`, and the
  source says "Carries no diagnostics". Historical wording preserved as written; §17 of the
  register is the correction of record.
- `DOC/` is still outside version control, so the register has no revert path beyond its archive
  discipline.

**Firebase console changes made:** none

**Next person should:**
- Commit this work-log entry — it is the only tracked change this pass produced, and `DOC/` needs
  no commit while it stays outside git.
- Open the ticket for `MaintenanceFailure.unknown` dropping its cause, plus the missing test for
  the read-failure path.
- Rewrite `Architecture.md` §5 to point at the register, archive copy first.
- Pick up T-106; T-108 stays gated on the free tier's SMS cap.
- Leave the teammate hook discrepancy and the UI git duplication until after the 7 September data
  handover, as agreed.

---
## 2026-09-05 — Sanmith (with Claude) — Phase 1 (T-104 device-accepted — Vehicle Resolver + locked model token-order rule, uncommitted)

**Branch:** main

**Did:**
- **T-104 implemented, verified and device-accepted.** Status: **completed / acceptance-tested,
  ready for formal ticket closure.** The implementation is **not committed** — see *Left in this
  state*.
- **A deterministic local Vehicle Resolver over the Drift `vehicles` catalog.** Core identity is
  **Brand + Model + Variant + Year**. Model matching is case-insensitive and whitespace-trimmed,
  and model tokens are now accepted **in any order**. Proven on device: the input
  `KTM / duke 390 / blank variant / 2026 / blank displacement` resolved to `ktm_390_duke_399`.
- **The repository path had to change as well as the resolver, and that is the load-bearing part.**
  Model token-order matching now happens **after** the SQL narrowing, which is brand-only:
  `VehiclesRepository.candidatesFor` reads the brand's slice and matches the model in Dart. A
  resolver-only change would have turned every resolver test green while leaving the device path
  broken, because `duke 390` returned zero rows from SQLite and the resolver never saw `390 Duke`.
  Widening the query to the brand does not widen the answer — the Dart-side token match still
  rejects every other model, and a repository test pins that.
- **Everything else follows the locked D1–D70 decisions unchanged**: variant rules, production-year
  boundaries, displacement grouping and its tolerance, the unresolved capture lifecycle, and the
  closed result statuses. Brand and variant remain **whole-string** comparisons; only the model is
  compared by tokens.
- `dataIntegrityFailure` is **structured and side-effect free** — it carries the reason and writes
  nothing.
- **Unresolved captures preserve the rider's original selection verbatim and persist locally.**
- **No network is required for resolution itself.** Resolution reads the local SQLite catalog only.
  The device acceptance run reached that catalog through the **normal authenticated Firestore
  reference-data hydration path** — `firestore.rules` gates all three reference collections on
  `isAuthenticated()`, and `referenceDataRefreshProvider` runs once per launch inside the signed-in
  branch of `_AuthGate`. So a **clean install's first launch must be online and signed in** for
  hydration to populate the catalog; every resolution after that is local and offline-capable, which
  is what the offline `KTM 390 Duke` test demonstrates.

- **The model token-order rule, as locked and as implemented.**
  - `Duke 390` matches catalog `390 Duke`; `390 duke` also matches `Duke 390`.
  - `390 Adventure` matches catalog `Adventure 390`.
  - `Adventure390` does **not** match `Adventure 390` — token boundaries still carry meaning.
  - A **missing**, **extra** or **substituted** token does not match: `390 Duke` matches none of
    `Duke`, `390 Duke R`, `Duke 390 GT` or `390 Adventure`.
  - **Repeated tokens count as an extra token — multiset semantics**, so `390 390 Duke` does not
    match `390 Duke`. The locked rule's "same set of tokens" and its "no token may be removed" read
    differently on repeats; the stricter reading was taken deliberately, because a false match
    fabricates a `vehicleId` and an unresolved result does not.
  - No fuzzy distance matching, no substring matching, no alias table. The comparison is one pure
    helper in the maintenance domain — deterministic, side-effect free, no new dependency, and no
    Flutter import pulled into the domain layer.

- **Verification, all of it passing.**
  - Vehicle resolver targeted tests — **59/59 passed**.
  - Vehicles repository targeted tests — **6/6 passed**.
  - Full Flutter test suite — **144/144 passed**.
  - `dart analyze` — **0 errors, 0 warnings**, and the **4 pre-existing informational
    `prefer_initializing_formals` findings** in `vehicle_resolution_service.dart`, unchanged by this
    work.
  - `git diff --check` — clean.
  - The hydrator's offline log line
    `Reference refresh skipped, keeping local cache: Exception: network unavailable` was observed
    during the offline test and is the **expected degrade path, not a test failure** — the same line
    the T-102 and T-103 entries describe.

- **Device acceptance evidence, as actually observed.**
  - An unresolved **KTM Adventure 390** capture was written locally.
  - **Retry did not create a duplicate capture.**
  - **Two unresolved captures survived force-stop and reopen.**
  - **KTM 390 Duke resolved from the local catalog while offline.**
  - An invalid year — `000` — returned `dataIntegrityFailure` with **no capture written**.
  - An invalid displacement — `-5` — returned `dataIntegrityFailure` with **no capture written**.
  - **No fabricated `vehicleId` was produced for any unresolved input.**
  - The final token-order device test used **Brand `KTM`, Model `duke 390`, Variant blank, Year
    `2026`, Displacement blank** and produced **status `resolved`**, **`vehicleId`
    `ktm_390_duke_399`**, **capture written: no**, **displacement option `398.63 cc`**.

- **Scope held.** No Firebase or network dependency was introduced into the resolver or anywhere
  else in the maintenance domain. **No production Add Bike flow was created** — T-104 was exercised
  through the temporary maintenance debug screen, and the real UI stays with T-304. No unrelated
  cleanup, no dependency change, no repository-wide formatting, no code generation, and no DOC file
  was touched by this session's closeout.

**Left in this state:**
- **The T-104 implementation is uncommitted.** Untracked: `vehicle_resolver.dart`,
  `models/vehicle_candidate.dart`, `vehicles_repository.dart`, `vehicle_resolution_service.dart`,
  `unresolved_capture_repository.dart` and their four test files. Modified and tracked:
  `app_database.dart`, `app_database.g.dart`, `maintenance_providers.dart`,
  `maintenance_debug_screen.dart`, `app_database_test.dart`. Nothing is staged.
- **The branch itself is 0 ahead / 0 behind `origin/main`** — verified, not assumed. `git rev-parse
  HEAD` and `git rev-parse origin/main` both give `eb89bdebf37f2f3f463deb2f74e058dc082636d5`, and
  `git rev-list --left-right --count origin/main...HEAD` reports `0` behind and `0` ahead;
  `593ce96`, `e6a8cde` and `eb89bde` are all contained in `origin/main`. **What is unpushed is not a
  commit — it is the uncommitted T-104 working tree above**, which has to be committed before there
  is anything to push. Working-tree changes are not commits ahead of origin.
- `WORK_LOG.md` is modified — this entry, on top of the earlier uncommitted backfill. The insert is
  **insert-only**: no historical entry was deleted, reordered, reworded or reformatted.
- **T-104 is not yet closed in the documents.** `DOC/Phases.md` lines 432–433 are unticked and
  `Tickets.md` still carries T-104 as open. **No DOC file was modified during this task**, by
  instruction.
- **The model token-order rule is not written into any DOC file yet.** It lives only in the code, its
  tests and this entry, and it needs a home in `Rules.md` or the T-104 ticket text.
- **Doc contradictions found earlier and still open — none of them fixed here.** `Tickets.md` 590–591 and its
  acceptance criterion at 596 both describe an ambiguous result carrying both candidates, which
  contradicts the locked Sections 8/9 — criterion 2 is unpassable as written. `Tickets.md` 1620
  (T-315) says reminders are checked on the reference-data version check, contradicting Section 12.
  `INDEX.md` 17 says `Phases.md` v2.12 · 3 Sep against the live v2.13 · 4 Sep, ~~and 18 says 45
  live tickets against 46.~~ **Corrected 5 September 2026 — that second claim was false. The
  T-104 reconciliation audit confirmed `INDEX.md` and `Tickets.md` agree on 45 live tickets;
  `Tickets.md` states 45 live in three places. Line 18 was never stale, only line 17 was.**
- **One resolver question is deliberately unresolved:** a catalog *read error* throws
  `MaintenanceFailure.unknown` rather than returning `dataIntegrityFailure`. That needs a ruling
  before T-104 is formally closed.

**Firebase console changes made:** none

**Next person should:**
- Commit the T-104 source and tests, then this work-log entry, and push that commit — nothing else is
  outstanding to push, since `origin/main` already carries `eb89bde`.
- Close T-104 in `DOC/Tickets.md` and tick `DOC/Phases.md` 432–433, archive copy taken and verified
  first.
- Decide where the model token-order rule is documented, and fix the two `Tickets.md` contradictions
  and the ~~two stale `INDEX.md` lines~~ **one stale `INDEX.md` line — 17, per the correction
  above** while in there.
- Rule on the catalog-read-error question above.
- Pick up the next Phase 1 ticket — T-106 is next, with T-108 gated on the free tier's SMS cap.
- Leave the teammate hook discrepancy and the UI git duplication until after the 7 September data
  handover, as agreed.

---
## 2026-09-04 (afternoon) — Sanmith (with Claude) — Phase 1 (T-105 CLOSED — converter bug fixes committed, `Phases.md` to v2.13)

**Branch:** main

**Did:**
- **T-105 implemented, verified and committed.** `eb89bde` · "Fix reference-data converter
  validation and row handling (T-105)". The commit contains **exactly two files and nothing else** —
  `data-handoff/convert_template_v2.py` (modified) and `data-handoff/test_convert_template_v2.py`
  (added) — 535 insertions and 25 deletions.
- **Implementation scope, exactly as the D1–D4 decisions in the previous entry set it.**
  - Separator handling no longer silently truncates the sheet: a row below the separator carrying
    two or more populated cells is data, is processed, and fails the run loudly if malformed.
  - True Excel row numbers are preserved through the reader, so a reported row is the row the
    spreadsheet shows rather than a position derived after blank rows were filtered.
  - Numeric conversion is controlled — a non-numeric or fractional value in a whole-number column
    names the sheet, the row and the column instead of throwing a raw traceback.
  - Orphaned maintenance items are detected: an item whose `serviceNumber` has no matching
    `ServiceSchedule` row now fails with that row identified, where it was silently dropped with
    exit 0.
  - The cross-check compares the **document identifier** used for lookup rather than the display
    field, so a brand whose slug differs from its display text is actually tested.
  - A run producing zero output rows exits non-zero instead of writing three empty JSON arrays.
  - `costTier` is validated against the exact vocabulary — `economy`, `mid-range`, `premium` — and
    an invalid value is rejected, never normalised into a valid tier.

- **D3's broken-workbook Check was performed against a workbook generated into a temporary
  directory at run time — no binary `.xlsx` fixture was committed.** The converter runs as a
  subprocess with its working directory inside that temporary directory, so the exit code is the one
  an operator would see and no `output/` folder ever lands in the repository. The directory is
  removed afterwards and its removal is asserted.
- **Verification, all of it passing before the commit was made.** Targeted converter tests
  **10/10 passed**. The canonical workbook conversion passed, proved on a *filled* copy of the
  shipped template rather than the unfilled one. Every invalid `costTier` case was rejected with a
  non-zero exit and nothing written. The zero-output case failed non-zero as intended.
  `dart analyze` — **No issues found!** `git diff --check` — clean.
- **The committed artifact was then re-verified independently of the working tree.**
  `git archive HEAD data-handoff` was extracted into a temporary directory and the committed test
  file run from that clean checkout: **10/10 passed**. The commit is therefore self-contained and
  depends on nothing that is still uncommitted.
- **Nothing outside those two `data-handoff/` files was touched.** No Dart or application code, no
  Firestore call, no rules, schema, resolver, provider or repository change; no binary `.xlsx`
  fixture added; no generated artifact left behind. **`WORK_LOG.md` was deliberately excluded from
  the T-105 commit** — its modification is documentation work and remains uncommitted.
- **`Phases.md` closed T-105 and moved to v2.13.** The archive copy `archive/Phases-v2.12.md` was
  taken and proved byte-identical *before* the edit — `cmp` clean, both sides sha256
  `1eb3a57a349abef3…`, 74626 bytes. `Tickets.md` stays at **v1.11**, deliberately unchanged, and
  `INDEX.md` was not touched.
- **Deliberate follow-ups, recorded here rather than acted on.**
  - The dead `is_example_row` helper and the positional example-row guards remain untouched — both
    sit outside T-105's scope.
  - The two secondary messages an invalid `costTier` also produces are **pre-existing and were
    deliberately not changed**: a *blank* `costTier` produced byte-identical wording before T-105,
    on code this ticket never touched. A test assertion now pins the actionable message as the
    first error an operator reads, so it can never be buried beneath its own consequences.
  - The zero-output gate is **total-zero only** — a partially empty run still passes.
  - `output/` is still written relative to the converter's working directory.

**Left in this state:**
- **T-105 is closed.** **Phase 1 as a whole is not complete** — the Vehicle Resolver, provenance
  pass-through, the `maintenance → auth` import removal and sign-out all remain open, and the
  phase's own exit test is unchanged.
- `main` is **3 ahead of `origin/main`** (`593ce96`, `e6a8cde`, `eb89bde`) and **all three are still
  unpushed**. Nothing is staged.
- `WORK_LOG.md` is the only repo-tracked modified file, and this entry is insert-only on top of the
  pre-existing content: no historical entry was deleted, reordered or reworded. `git diff --check`
  exits 0.
- The outstanding DOC edits stay uncommitted and outside git: `Tickets.md` v1.11, `Phases.md` v2.13
  and the earlier `INDEX.md` refresh.
- **The `INDEX.md` discrepancy is a separate matter from T-105 and was deliberately not fixed here.**
  Its archive count and its `fill_up_test-BROKEN-pre-0c.dart` entry belong to the DOC integrity task
  that follows, not to this closeout.

**Firebase console changes made:** none. No Firestore read or write of any kind occurred this
session, and the project stays on Spark.

**Next person should:**
- Push `593ce96`, `e6a8cde` and `eb89bde`, then commit the outstanding work-log entries.
- Handle the `DOC/INDEX.md` integrity correction as its own task, archive copy first.
- Pick up the next Phase 1 ticket — T-104, the Vehicle Resolver, is the one the rest of the phase
  leans on.
- Decide F10 and F13, and the disposition of `DOC/MainStnd_Intro.pptx`, all still open.
- Leave the teammate hook discrepancy and the UI git duplication until after the 7 September data
  handover, as agreed.

---
## 2026-09-04 — Sanmith (with Claude) — DOC cleanup and INDEX refresh (documentation maintenance only, no T-105 implementation)

**Branch:** main

**Did:**
- **DOC maintenance only. T-105 implementation was not started, by intent.** This session executed
  the cleanup that yesterday's read-only audit had proposed, and nothing else. **The cleanup was
  performed only after that audit** — no file was removed on the strength of its name, its age or
  its absence from `INDEX.md`. Nothing was written to `lib/`, `test/`, `firestore-seed/`,
  `data-handoff/` or `seed-data/`, and no Firestore call of any kind was made. Inside `DOC/`, the
  only file edited was `INDEX.md`; `PRD.md`, `Architecture.md`, `Phases.md`, `Tickets.md`,
  `Rules.md`, `Security_and_Access.md`, `Canonical_File_Structure.md` and `WORK_LOG-reconciled.md`
  were not touched, and `Phases.md` and `Tickets.md` stay at **v2.12** and **v1.11**.
- **Exactly three files were deleted, and only these three.**
  - `DOC/.DS_Store` — macOS Finder metadata. No project content, zero references, regenerates on
    its own.
  - `DOC/archive/WORK_LOG-repo-backup-2026-08-28-pre-consolidation.md` — byte-identical to
    `WORK_LOG.md` at commit `ad777cf`. Redundant because the tracked repository history is the
    authoritative recovery mechanism for that file.
  - `DOC/archive/pre-commit-DUPLICATE-of-githooks.sh` — byte-identical to `.githooks/pre-commit` at
    commit `fbe03a06`. A redundant historical copy whose filename had also become misleading
    against the current hook.
- **The real filename is recorded here deliberately.** The approval list named the work-log backup
  `…-pre-condition.md`; the file on disk was `…-pre-consolidation.md`, and the filesystem was
  treated as authoritative. Both archive deletions were hash-matched against the audit's recorded
  values before removal.
- **Historical archives were not mass-deleted.** Redundancy against a *tracked* git blob was the
  only accepted evidence for deletion, and it applied to two files. `DOC/` remains outside version
  control, so every other archive copy is still the only copy of the version it holds and was left
  in place.
- **`INDEX.md` was archived before it was modified.** `DOC/INDEX.md` carries no version banner, so
  the pre-edit copy follows the existing descriptive pre-event convention already used for the
  unversioned DOC artefacts: `DOC/archive/INDEX-pre-2026-09-04-refresh.md`, sha256
  `b3cfa08c59773ea8955e7a2df6ce18bc55e597d9c4de84331d3713d740af2fc6`. The target was confirmed not
  to pre-exist, the copy was verified byte-identical to the pre-edit file, and only then was the
  live file edited. **`INDEX.md` remains unversioned — no version number was introduced.**
- **What the refresh corrected**, and nothing beyond it: the `Phases.md` row from v2.8 to
  **v2.12** and the `Tickets.md` row from v1.8 to **v1.11**; the stale claim about
  `WORK_LOG-reconciled.md`'s content having been carried forward, which the audit disproved; the
  archive log, so that **all 42 current archive files are represented — 42 of 42**, verified by
  iterating every filename in `archive/` against the index; the naming-convention wording, so it
  covers descriptive copies of the unversioned files as well as versioned ones; and the unique
  historical status of `fill_up_test-BROKEN-pre-0c.dart`. The two deleted files were retained in the
  log as dated cleanup notes rather than erased from the record.
- **Historical evidence preserved deliberately.**
  - `DOC/archive/fill_up_test-BROKEN-pre-0c.dart` — unique historical evidence, present in none of
    the 428 git objects examined. **It must not be deleted.**
  - `DOC/archive/Phases-v2.2-INVALID-see-banner.md` and
    `DOC/archive/Tickets-v1.2-INVALID-see-banner.md` — legitimate records of a hybrid state for
    which no clean archive copy exists. Their filenames correctly identify them as INVALID and were
    left exactly as they are.
  - All legitimate versioned archives, all remaining `WORK_LOG` reconciliation backups, and all
    three files in `reports/` — `Doc_Audit_2026-08-28.md`, `Phase_1_Readiness_2026-08-28.md` and
    `Teammate_Brief_2026-08-28.md`, each still load-bearing.
- **`DOC/MainStnd_Intro.pptx` remains a human-decision item.** Not moved, not renamed, not
  modified, not deleted, and not added to `INDEX.md`.
- **Final DOC state: 55 files** — 2 directories (`archive/` and `reports/`), 10 top-level files, 42
  archive files, 3 report files. The arithmetic is 57 − 3 deleted + 1 new INDEX archive = 55. The
  cleanup caused no source, test, seed or Firestore change.
**Left in this state:**
- **`WORK_LOG.md` is being modified now only because this task is documenting the completed
  cleanup.** The cleanup itself did not touch it: `git diff --numstat` read `222 0` both before and
  after the DOC work, and this entry is insert-only on top of that pre-existing content. No
  historical entry was deleted or rewritten.
- **Repo safety state unchanged by the cleanup.** `main` remains **2 ahead of `origin/main`**
  (`593ce96`, `e6a8cde`), both still unpushed; `git diff --check` exits 0; `WORK_LOG.md` is the only
  repo-tracked modified file. Nothing was staged, nothing was committed, nothing was pushed, and no
  source, test or seed file differs from HEAD.
- **No DOC file other than `INDEX.md` and its new archive copy was changed.** The DOC edits still
  outstanding and uncommitted are yesterday's `Tickets.md` v1.11 and `Phases.md` v2.12 plus today's
  `INDEX.md` refresh, and `DOC/` sits outside git either way.
- **Deliberate non-actions.** `Tickets.md`'s own "45 live" figure was left as it stands and the index
  still carries the count the document itself states — that number lives in `Tickets.md`, which was
  out of scope here. No unrelated cleanup was performed anywhere in `DOC/`.
- **T-105 implementation remains untouched and ready to begin.** The four decisions recorded in the
  previous entry stand as written and were not revisited this session.

**Firebase console changes made:** none. **No Firestore read or write of any kind occurred during
this cleanup session**, and no console change was made — the previous entry's `npm run seed` remains
the last live-data change, and the project stays on Spark.

**Next person should:**
- **Begin T-105 implementation.** The next step is the ticket, not more cleanup — `DOC/` is now in
  the state the audit recommended.
- Push `593ce96` and `e6a8cde`, then commit the outstanding DOC edits and the work-log entries.
- Decide the disposition of `DOC/MainStnd_Intro.pptx`, still the one DOC file awaiting a human
  decision.
- Decide F10 and F13, still open from the earlier entries.
- Leave the teammate hook discrepancy and the UI git duplication until after the 7 September data
  handover, as agreed.

---

## 2026-09-03 — Sanmith (with Claude) — Phase 1 (T-105 pre-work — readiness audit only, no implementation)

**Branch:** main

**Did:**
- **T-105 pre-work only. No implementation, by intent.** This session was a readiness gate:
  establish that the repository, the canonical documents and the tooling dependencies are ready
  for T-105, and stop there. **T-105 implementation begins tomorrow.** Nothing was written to
  `lib/`, `test/`, `firestore-seed/`, `data-handoff/` or any DOC file, and no Firestore call of
  any kind was made — the audit read the live workbook and schema through `openpyxl` and
  `zipfile` only.
- **Ticket-identity correction, recorded because it changed the shape of the audit.** The live
  ticket in `Tickets.md` v1.11 is **`T-105 · Reference-data converter: four bug fixes`** — module
  `tooling`, *Depends on* the Phase 0 gate, *Blocks* the teammate's dataset delivery. It touches
  **no Dart**. The vehicle-identity and resolver questions that framed the original request
  belong to **`T-104 · Vehicle Resolver, including the no-match path`**, which is a separate open
  Phase 1 ticket. **No T-104 work was performed or begun.** T-104's questions were answered
  read-only, as findings, and are recorded below as such.
- **Baseline verified before anything was read in anger.** `Phases.md` at **v2.12**, `Tickets.md`
  at **v1.11**, **T-102 remains closed**, and the uncommitted T-102 closure entry already at the
  top of this file was left byte-for-byte intact — verified by `git diff --numstat` reading
  `81 0` before this session's edit, i.e. insert-only with zero deletions. `main` is **2 ahead of
  `origin/main`** (`593ce96`, `e6a8cde`), `git diff --check` exits 0, and `WORK_LOG.md` was the
  only modified file on entry as well as on exit.
- **The converter is the only tracked Python implementation in the repository.**
  `data-handoff/convert_template_v2.py`, 467 lines. `data-handoff/` carries nothing untracked, so
  there is no second or partial converter to reconcile. No resolver exists anywhere in `lib/`
  either — relevant to T-104, not to this ticket.
- **Both canonical inputs are present and tracked**: the workbook
  `data-handoff/mainstnd-module3-data-template-v2.1.xlsx` (8 sheets) and the schema
  `data-handoff/MainStnd_Firestore_Schema_v1.1.docx`. The schema's Appendix A supplies every
  controlled vocabulary the converter needs.
- **Required-provenance enforcement already exists and needs nothing.** `Rules.md` Section 9's
  demand that "the converter must fail rather than default when provenance is absent" is
  discharged today: every asterisked source field is checked and errors on blank at lines
  114-149 and 276-282.
- **The identifier contract is clean end to end and was verified at every hop**, so T-105 must
  not disturb it: the converter emits `{"id": vid}` (`:110`, `:299`); `seed.js:46-54`
  destructures `const { id, ...fields }` so the identifier is never duplicated inside the
  document; the hydrator re-injects it as `{'id': doc.id, ...doc.data()}`
  (`reference_data_hydrator.dart:71`) and reads `row['id']` at `:127`, `:159`, `:173`. Schema §2
  and §9 are honoured deliberately at each hop.
- **The converter does not enforce the canonical `costTier` vocabulary.** `:128-133` accepts any
  non-blank string and `:300` passes it straight through. The canonical set is fixed in two
  places already — the workbook's `ControlledValues` sheet row 12 and schema Appendix A — as
  `economy`, `mid-range`, `premium`. Since T-103 landed in `593ce96`, an out-of-vocabulary value
  raises a typed failure at parse time **on the device**, which is precisely the class of failure
  that forced last night's re-seed. Nothing between the sheet and the device catches it today.
- **The post-separator blank-row stop is intentional and correct for the shipped workbook, and
  the ticket's literal fix would break it.** Every one of the six data sheets carries
  legend/instruction prose in **column A below the blank separator** — Vehicles rows 32-38,
  ServiceSchedule 42-45, MaintenanceItems 62-67, ServiceRulesSource 22-23, WarrantyRules 17-18,
  WarrantyConditions 32-33. The reader's own docstring at `:61-62` ("the buffer row before the
  legend notes") is accurate and the `break` at `:66-67` is load-bearing. Implementing the
  Prompt's "read to the end of the sheet and skip blanks instead" verbatim would feed
  `vehicleId = "vehicleId: YOU choose this — becomes the database document ID…"` into validation
  and fail a *legitimate* filled workbook with roughly seven bogus required-field errors per
  sheet. The defect to fix is the silent truncation, not the stop itself.
- **Error row numbers currently depend on that stop and must be made to carry the real Excel
  row.** Every message's row comes from `enumerate(read_sheet_rows(ws), start=2)`, which equals
  the true sheet row *only because* the reader halts at the first blank. Filtering blanks out of
  that list desynchronises the counter, which would break the acceptance criterion requiring
  sheet, row and column, and would silently shift the positional example-row guards at `:103`,
  `:186`, `:238`, `:269`, `:330`, `:351`.
- **The cross-check compares the display field instead of the document identifier.** `:435`
  builds `known_brands = {v["brand"] for v in vehicles}` — the raw `Royal Enfield` form — and
  `:437` compares `doc["brand"]`, while the document actually written is keyed
  `brand.lower().replace(" ", "_")` at `:382`, so a slug mismatch passes validation silently. The
  correct pattern already exists sixteen lines above: `:419` builds
  `known_vehicle_ids = {v["id"] for v in vehicles}` and `:427` compares `doc["id"]`.
- **Three further behaviours confirmed as genuinely defective**, each at a named line: an
  orphaned maintenance-item row whose service number has no schedule row is dropped and the run
  exits 0 (`:227`, `:261`), so it must fail non-zero with the row identified; unguarded `int()`
  casts at `:227`, `:259-261`, `:384` throw raw tracebacks and must instead report sheet, row and
  column; and a run producing zero output rows writes three empty JSON arrays and exits 0
  (`:450`, `:457`), which must itself become an error.
- **Test baseline recorded:** seven test files, six Dart and one JS, and **zero coverage of the
  converter**. No `requirements`/`pytest`/`pyproject` exists, and `Rules.md`'s testing section
  names only application code paths — so T-105 having no automated-test criterion is an absence,
  not a rules breach, unlike the gaps corrected for T-102 and T-103. `.githooks/pre-commit`
  inspects only `.dart` paths under `lib/` (lines 107, 111), so a T-105 commit is hook-silent:
  no gate, and equally no safety net.
- **Four decisions taken, and they are the agreed implementation direction for tomorrow.**
  - **D1 — separator/terminator.** Keep the legitimate separator behaviour rather than reading to
    the end of the sheet. Scan the remainder so that *real data* appearing after the separator is
    detected and raises an error instead of vanishing. Legend prose must not be treated as data.
    This fixes the silent truncation without breaking the shipped workbook.
  - **D2 — Excel row numbers.** The reader must preserve and propagate the true Excel row number
    with each row, rather than deriving it from `enumerate()` after rows have been filtered.
  - **D3 — broken-sheet fixture.** The Check's deliberately broken workbook is to be generated
    into a temporary directory at run time, **not** committed as a binary `.xlsx` fixture, which
    could be neither diffed nor reviewed.
  - **D4 — `costTier`.** Canonical vocabulary validation is **in scope for T-105**, accepting
    exactly `economy`, `mid-range`, `premium`. Values such as `mid`, `Mid-Range` or `Premium`
    must fail conversion.
- **Verdict: READY FOR T-105 IMPLEMENTATION.** The readiness audit is complete, no implementation
  was performed, and the four decisions above close the only questions that could not be deferred
  into implementation — D1 and D2 in particular, because they determine the shape of
  `read_sheet_rows` itself.

**Left in this state:**
- **Nothing was implemented and nothing was staged.** `WORK_LOG.md` is the only file this session
  touched, and this entry is insert-only. No source file, test, seed file, DOC file, `INDEX.md`,
  `Rules.md`, `Architecture.md`, `Phases.md` or `Tickets.md` was modified.
- **The T-102 closure bookkeeping is preserved exactly**: `Phases.md` stays at v2.12 with the
  reference-cache and persistence bullets ticked, `Tickets.md` stays at v1.11, and the T-102
  closure entry immediately below this one is unchanged. `main` remains **2 ahead of
  `origin/main`** (`593ce96`, `e6a8cde`), both still unpushed, and the two DOC edits plus both
  work-log entries remain uncommitted.
- **Deliberate non-actions, so tomorrow's scope does not creep.** No Vehicle Resolver work
  (T-104). No Dart changes. No Firestore changes. No seed changes. No schema changes. No
  unrelated converter cleanup. **In particular the positional example-row logic (`:103`, `:186`,
  `:238`, `:269`, `:330`, `:351`) and the dead `is_example_row` function at `:72` are follow-up
  findings only** — they are outside T-105's five acceptance criteria and must not be touched
  unless separately authorised.
- Two findings recorded as observations rather than work: the teammate has roughly 29 usable
  Vehicles rows (3 through 31) before the legend block at row 32, against a planned catalogue of
  about 30; and `bike_summary.dart:40` still casts `data['vehicleId'] as String` unguarded, which
  is T-104/T-113 territory.
- The `sourcePage` / `sourcePages` split was checked and is **not** a defect: singular scalar for
  `vehicles` in the sheet, the schema §2 source map and `seed-data/vehicles.json` alike; plural
  list for `serviceIntervalRules` and `warrantyRules`. Deliberate and consistent.

**Firebase console changes made:** none. No console change, and **no Firestore read or write of
any kind occurred this session** — the previous entry's `npm run seed` remains the last live-data
change, and the project stays on Spark.

**Next person should:**
- **Implement T-105 tomorrow against D1–D4 as written above**, and treat D1 as overriding the
  Prompt's literal "read to the end of the sheet and skip blanks instead" wording, since that
  wording fails a legitimate workbook.
- Leave a runnable check behind: the Check's broken workbook generated in a temp directory per D3,
  asserting four distinct readable errors and a non-zero exit.
- Push `593ce96` and `e6a8cde`, then commit the two DOC edits and both of today's work-log
  entries.
- Decide F10 and F13, still open from the previous entry.
- Leave the teammate hook discrepancy and the UI git duplication until after the 7 September data
  handover, as agreed.

---

## 2026-09-03 — Sanmith (with Claude) — Phase 1 (T-102 CLOSED — device Check discharged, docs to v1.11/v2.12)

**Branch:** main

**Did:**
- **T-102 is closed.** Its on-device Check was discharged end to end on the Vivo 1920
  (`8bc34741`, Android 12/FuntouchOS). No application code, test, seed file or Firestore
  document was written to obtain the evidence — every commit in T-102 already existed.
- **The blocker was the live dataset, not the code.** `serviceIntervalRules/bajaj_pulsar_ns200`
  still carried `costTier: "mid"` in Firestore while the repo's seed file has said `mid-range`
  since `314c666`. Re-seeded with `npm run seed` (2/2/2 documents), then verified read-only
  against project `mainstnd-dev` with `FIRESTORE_EMULATOR_HOST` unset.
- **`seed.js` was audited before it was run, not after.** It uses `batch.set()` with no
  `{merge: true}`, so each of the six documents is destructively replaced; it never deletes a
  document absent from the seed files, but any console-side edit by the teammate would be
  silently reverted. `inspect_fillups.js` is hardcoded to `collectionGroup('fillUps')` and cannot
  read the reference collections, which is why verification used a one-off `node -e` read.
- **The `>=` watermark proved itself in the field.** The re-seed did not move `lastVerified`
  (still `2026-08-17`), yet the next online launch re-read both rule documents and upserted the
  corrected value: pre-launch database pull `bajaj_pulsar_ns200|mid` at 22:54, post-launch
  `mid-range` at 22:57. Under `>` the fix would have been invisible without a date bump.
- **Offline behaviour is not what the ticket claimed.** `persistenceEnabled: false` disables
  Firestore's **disk** cache, not its in-memory one. Offline, `Query.get()` falls back to the
  empty memory cache and returns an **empty `QuerySnapshot` rather than throwing**, so the
  hydrator's `on Exception` catch and its `debugPrint` never execute on the device — the 309-line
  offline `flutter run` transcript contains no `Reference refresh skipped`. The degrade path is
  correct and dormant, not broken: the hydrate test's throwing-fetcher case prints that exact
  line, 4/4 green.
- **Genuine airplane mode was proved by ping, not by the flag.** `airplane_mode_on` lies on this
  ROM; `cmd connectivity airplane-mode enable` plus a failed device-side `ping 8.8.8.8`
  (`connect: Network is unreachable`) is the only ground truth. Restoring needed `svc wifi enable`
  and ~10 s, confirmed by 2/2 packets and 0% loss.
- **Drift preservation PASS.** Force-stop before each `run-as … cat` so the WAL checkpoints (no
  `-wal` file present afterwards). The offline pull was byte-identical to the online one:
  `vehicles=2`, `rules=2`, `warranty=2`, `bajaj_pulsar_ns200|mid-range|2026-08-17`.
- **`Tickets.md` → v1.11, archive-first.** Criterion 2's "three in total, all empty … downloads
  nothing" was unsatisfiable under the `>=` bound its own Prompt mandates; it now requires the
  second run to leave the local tables correct and unchanged in meaning, says re-downloading a
  boundary-date document is correct, and forbids narrowing the query or bumping `lastVerified` to
  satisfy the old wording. The Check was rewritten to the observed mechanism. A dated evidence
  note records that the offline run proves Drift preservation but is **not** an offline parsing
  witness, because `nextServiceReminderProvider` awaits the Firestore bike document before the
  Drift rule read — and that behaviour must not be changed to manufacture one.
- **`Phases.md` → v2.12**, ticking the reference-cache and persistence bullets that v2.11 had
  named as the two still pending. Archives: `Tickets-v1.10.md` already existed and was
  hash-verified byte-identical rather than overwritten; `Phases-v2.11.md` was taken tonight.

**Left in this state:**
- **T-102 closed; Phase 1 is not.** The Vehicle Resolver, the four converter bugs, provenance
  pass-through, the `maintenance → auth` import removal and sign-out are all still open, and the
  phase's exit test is unchanged.
- `main` is **2 ahead of `origin/main`** (`593ce96`, `e6a8cde`), both still unpushed. The two DOC
  edits and this entry are uncommitted; no source file, test or seed file was touched.
- The ticket text and the Phase 1 bullets now agree with the shipped code, which was the point of
  correcting them before ticking anything.
- **Deliberately not done tonight:** `INDEX.md` still records `Tickets.md` at v1.8 — three versions
  stale since 1 September — and its archive log stops at the 1 September entry; no decision-log row
  was added; T-102 criterion 4 still does not name `lib/firebase_options.dart` as an exemption
  alongside `lib/main.dart`. All three were offered and held back.
- T-113 (absent-or-null required reference field in the hydrator) is still unscheduled.
- The hydrator's known ceiling is unchanged and recorded in the source: a watermark cannot see a
  **deleted** document.

**Firebase console changes made:** none through the console — but **live Firestore data was
rewritten**, which a git diff cannot show. `npm run seed` against `mainstnd-dev` replaced six
documents (2 `vehicles`, 2 `serviceIntervalRules`, 2 `warrantyRules`). Only one value actually
changed — `bajaj_pulsar_ns200.costTier` from `mid` to `mid-range` — the other five documents were
rewritten with identical content. No `firestore.rules`, auth, billing or region change; the project
stays on Spark.

**Next person should:**
- Push `593ce96` and `e6a8cde`, then commit the two DOC edits and this entry.
- Start **T-105** — the only Phase 1 ticket that unblocks the teammate's UI work.
- Decide F10 and F13: Phase 1's "the allowlist is empty" exit condition is unsatisfiable until
  Phase 2, and its exit test wants a warranty window on screen while `lib/` has no warranty
  repository or model.
- Leave the teammate hook discrepancy and the UI git duplication until after the 7 September data
  handover, as agreed.

---

## 2026-09-03 — Sanmith (with Claude) — Phase 1 (T-103 closed; docs to v1.10/v2.10, then v2.11)

**Branch:** main

**Did:**
- **`Tickets.md` → v1.10, `Phases.md` → v2.10 before any code was written.** T-103's
  acceptance criteria and its Check were rewritten against the architecture T-102 actually
  shipped: after T-102 the repository reads local rows, so "a repository's blanket
  unknown-failure on malformed reference data" named a layer that no longer sees a document.
  The typed failure is raised where the rule is parsed. The malformed input is an **invalid
  `costTier` value** — `medium` or `Premium` — not an absent field. **T-113 was created** for
  the absent-or-null required-field case, which lives in the hydrator and is explicitly
  outside T-103. Criterion 2 no longer requires a network failure *type*, because T-102
  swallows and logs a refresh failure and its own test proves it. `archive/Tickets-v1.9.md`
  and `archive/Phases-v2.9.md` were taken before that edit.
- **T-103 implemented and committed — `593ce96`, four files, 223 insertions, 5 deletions.**
  `dart analyze` clean, `flutter test` 48 → 55, the two T-103 test files 9/9, `dart format`
  and `git diff --check` both clean.
  - `economy`, `mid-range` and `premium` parse unchanged.
  - `medium` and `Premium` each throw `MalformedReferenceDataFailure`, carrying `field`,
    `vehicleId` and `offendingValue` on typed members — the tests read those members rather
    than matching message text.
  - The rider-facing message carries none of it: not the offending value, not the field name,
    not the document id, and no `TypeError`/`Exception`/`subtype` text. A `debugPrint` capture
    proves the logged line contains the field, the value and the `vehicleId` in full.
- **The repository was not touched — a zero-line diff.** `on MaintenanceFailure { rethrow; }`
  already catches subtypes and sits one line above the flattening
  `catch (e) => MaintenanceFailure.unknown(e)`, so a subclass escapes unflattened by
  construction. The repository-path test inserts a `cost_tier = 'medium'` row and asserts the
  type survives `fetch`, which is the only place that can be shown end to end.
- **No sealed hierarchy, and no new `code` string used for discrimination.** Sealing
  `MaintenanceFailure` would have forced all five existing throw sites through new variants,
  two of them owner-tier, and broken the existing `.code` assertion the no-rules test makes.
- **`failures/` was deliberately not created.** The instruction named
  `domain/failures/maintenance_failure.dart`; that directory does not exist, and creating it
  would have moved the file and edited three importers, one of them the owner-tier
  `service_records_repository.dart`. The class stays in the existing
  `lib/features/maintenance/domain/maintenance_failure.dart`.
- **T-102's regression stayed green and untouched.** `reference_data_hydrator_test.dart` 4/4
  with `Reference refresh skipped, keeping local cache:` still printed, and the file
  byte-identical — a dead network still produces no failure value while a bad document
  produces a typed one, which is what keeps the two distinguishable.
- **T-103's Check was fully discharged without a device.** Every clause of it is
  parser-level, unlike T-102's airplane-mode relaunch. `Phases.md` → **v2.11**, ticking the
  Phase 1 typed-failure bullet; `archive/Phases-v2.10.md` and `archive/Tickets-v1.10.md`
  were taken and hash-verified before that edit.

**Left in this state:**
- **`593ce96` is local and has not been pushed.** `main` is one commit ahead of `origin/main`
  (`d33c617`); working tree otherwise clean.
- **T-102's on-device Check is still outstanding**, so T-102 is not closed and its two Phase 1
  bullets stay unticked.
- **T-113 remains separate and unscheduled.** A missing or null `costTier` at hydration is
  **not** closed by T-103 — the parser guard rejects a null rather than raising a `TypeError`,
  but the hydrator's absent-field path is untouched and still owns that case.
- **`Tickets.md` was deliberately left at v1.10.** The optional T-103 decision-log row was not
  added; the rationale is in the source comments and did not warrant a version bump.

**Firebase console changes made:** none.

**Next person should:**
- Push `593ce96`.
- Run T-102's on-device Check described in the entry below, then close T-102. **T-103 is
  complete — implementation, tests and Check are all done; do not re-implement it.**
- Leave T-113 unscheduled unless it is deliberately pulled into a phase.

---
## 2026-09-03 — Sanmith (with Claude) — Phase 1 (T-102 audited, then built and pushed)

**Branch:** main

**Did:**
- **T-102 audited read-only before any implementation** — 16 findings. Four were hard
  blockers; two of them dissolved the same day by the freshness decision below.
- **Reference-data freshness resolved: a `lastVerified` watermark, not a version
  document.** The canonical schema defines no version or meta path and `firestore.rules`
  denies unknown paths, so T-102's "the remote version is newer than the stored one" was
  unimplementable without amending canon. `lastVerified` *is* canonical provenance on all
  three reference collections, so freshness is `where('lastVerified', '>=', localMax)` per
  collection — three reads per launch, nothing new stored, **no rules change, no fourth
  Drift table**, and `schemaVersion` stays 1 so `app_database.dart`'s throwing `onUpgrade`
  is never reached.
  - `>=` and not `>`: `lastVerified` is a `YYYY-MM-DD` string, so `>` silently misses a
    document edited on the same day the device last refreshed — the normal case while the
    dataset is being built. `>=` re-reads that day's cohort; writes are idempotent upserts.
  - Known ceiling: a watermark cannot detect a **deleted** document. Accepted while the
    catalogue only grows before the demo.
- **Criterion 2 kept inside T-102** rather than split into its own ticket. The split had
  been provisionally agreed while the version check still implied a canon amendment, a
  rules change and a migration. It implies none of those, so T-102 closes at its written
  scope and no new ticket is filed.
- **`Tickets.md` → v1.9, `Phases.md` → v2.9.** Twelve anchored edits, applied by script
  with an assert per anchor so a mismatch would have written nothing. T-102's prompt
  rewritten for the watermark; criterion 1 names the watermark instead of "the version";
  criterion 2's read count corrected from one to one-per-collection; criterion 4 names the
  `lib/main.dart` exemption `Rules.md` Section 3 already grants; a sixth criterion requires
  the hydrate path be tested (`Architecture.md` Section 4, `Rules.md` Section 5); the Check
  now requires the three failed watermark queries degrade to the local cache with no
  user-visible error, instead of claiming an offline relaunch makes no network call at all.
  T-111 gains T-102 as a dependency. Phase 1's database bullet ticked, its reference bullet
  corrected. `archive/Tickets-v1.8.md` and `archive/Phases-v2.8.md` taken and
  hash-verified **before** editing.
- **`60e5bd2` amended to `65913bd` — commit message only.** Its final paragraph credited
  the pre-commit hook with exempting `main.dart` at line 128. The hook does not check
  Firebase import locations at all; line 128 is inside the cross-feature import loop. The
  citation is now `Rules.md` Section 3, and the paragraph says outright that **no hook
  enforces criterion 4** — it is verified by grep. `git diff 60e5bd2 HEAD` was empty, so
  the tree is byte-identical and only the message moved.
- **T-102 then implemented in full and pushed — six commits, `65913bd`..`1cc12e5`.**
  `dart analyze` clean and `flutter test` green at every one; 42 tests → 48. One commit per
  stage, in the audited order:
  - `7a99943` `core/database/database_provider.dart` — the single `AppDatabase.forApp()`
    caller, with `ref.onDispose(db.close)`. Two instances over one file is a locking problem
    rather than a performance one, so there is deliberately exactly one.
  - `b91f2bd` `core/sync/reference_data_hydrator.dart` + its test. **Hydrate and refresh are
    one function**: a fresh install has no watermark, `MAX(last_verified)` over an empty
    table returns one NULL row, so the query goes unbounded and reads everything. Two
    functions would have been free to diverge on the exact path `Rules.md` Section 5 calls
    the one most likely to be quietly broken. Fetches sit **outside** the Drift transaction
    so a network call never holds the write lock, and the catch is `on Exception` so a
    `FirebaseException` degrades to the cache while a `TypeError` from a bad cast still
    escapes rather than leaving the tables half-filled and looking healthy.
  - `471f18b` `main.dart` wires the refresh into `_AuthGate`'s `data:` callback when
    `user != null`. **Not** into `core/sync/`: the pre-commit hook makes any `core/` →
    `features/` import a hard error, so `core/` cannot watch auth state for itself and the
    composition root does the wiring — which is what `main.dart`'s exemption is for.
  - `b57949b` `ServiceIntervalRulesRepository` repointed Firestore → Drift, plus its
    first-ever test. It had none before because reading Firestore is not testable under
    `flutter test`; moving it to Drift is what made the typed no-rules failure verifiable at
    all, and an empty table is also the un-hydrated first-launch state. Reuses
    `ServiceIntervalRule.fromMap` rather than adding a `fromRow`, so the ascending sort and
    the nested `maintenanceItems` parsing cannot drift between two sources. **This is the
    commit where "every screen reads SQLite, no screen reads Firestore" became true for
    service interval rules.**
  - `f335d5b` `core/firebase/firestore_config.dart` turns Firestore's own cache off. It is
    enabled by default on Android, so the app had been running two caches over the same rows
    since T-101 landed. Sequenced last on purpose.
  - `1cc12e5` corrects `f335d5b`, whose message wrongly asserts canon names no folder for
    this. It had moved the file to `core/firestore/` on the strength of a grep for
    `core/firebase` that found nothing — but `Architecture.md`'s Section 9 tree lists `core/`
    children **indented without the `core/` prefix**, so line 367 reads
    `firebase/  initialisation and instance access` and that grep could not have matched
    whatever the tree said. **Search the bare child name.**
    `core/firestore/timestamps.dart` stays where it is: line 367's slot is initialisation and
    instance access, which a timestamp converter is not.
- **No new dependency for the hydrate test.** A `ReferenceFetcher` typedef is injected and
  the stub filters its fixture by `since` exactly as the real query does, so the watermark
  arithmetic and the NOT NULL column mapping are both covered without `fake_cloud_firestore`.

**Left in this state:**
- **Everything is pushed.** `main` == `origin/main` == `1cc12e5`, working tree clean.
- **T-102's code is complete; the ticket is not closed.** Its on-device Check has not been
  run — launch signed in with network so the tables fill, then airplane mode and relaunch:
  reference data still readable, and the three failed watermark queries producing no
  user-visible error. `Reference refresh skipped, keeping local cache:` in the log is that
  degradation working, not a fault.
- **Accepted regression, recorded so it is not rediscovered as a bug:** owner-tier reads
  still on Firestore — the `users/{uid}/bikes` summary stream and service records — no longer
  read offline now that Firestore's own cache is off. Phase 2 moves them to the local
  database. Until then they need a live connection, and if Phase 2 slips that is a demo-day
  risk on 10 Oct.
- Two Phase 1 contradictions found and deliberately **left open**:
  - Phase 1's "the allowlist is empty" exit condition is unsatisfiable as scoped.
    `maintenance_providers.dart:51` and `:70` need the uid for owner-tier reads that stay
    on Firestore until Phase 2, and T-111 forbids solving it with a shared session
    provider. `Architecture.md` pairs the fix with a `core/bikes/` move no ticket owns.
  - Phase 1's exit test wants a warranty window on screen, but no Phase 1 ticket builds a
    warranty repository or model, and T-306's proposed `vehicleId` key contradicts the
    canonical `warrantyRules/{brand}`.
- `app_database.dart:85` types `productionFrom` as integer against the canonical
  "number/date". Holds while the data is plain years — recorded so it is not rediscovered
  as a bug.
- `DOC/Canonical_File_Structure.md` lines 14 and 468 still name `ad777cf` as the `main`
  tip, which now predates the whole of T-101 and T-102. Needs archive-before-edit.

**Firebase console changes made:** none.

**Next person should:**
- Run T-102's on-device Check described above, then close the ticket.
- Then T-103, while `ServiceIntervalRulesRepository` is still fresh — it is the
  parse-failure ticket and that repository is the file it tests.
- Before trusting a refresh, know the watermark's two limits: it cannot see a **deleted**
  document at all, and because the compare is `>=` on a date-only string the current day's
  cohort is re-read on every launch. Both are deliberate; the upserts are idempotent.

---
## 2026-09-02 — Sanmith (with Claude) — Phase 1 (T-101 closed, Firebase boundary refactor)

**Branch:** main

**Did:**
- **T-101 closed — `c2f9bbe`, pushed.** `lib/core/database/app_database.dart` (184 lines),
  `app_database.g.dart` (generated, deliberately tracked so no codegen is needed after a
  pull), `test/core/database/app_database_test.dart` (3 tests), `pubspec.yaml` and
  `pubspec.lock`. Gates: unscoped `dart analyze` clean, `flutter test` 42 (was 39).
  **`lib/core/` exists for the first time.**
  - Nullability taken from the canonical schema, never from seed data —
    `vehicles.variant`, `warrantyRules.warrantyPeriodMonths` and
    `warrantyRules.paidServiceWindowDays` are nullable in the schema while both seeded rows
    populate them. Inferring from seed data would have rejected valid data on 7 Sep.
  - Document ID is the primary key, never duplicated as a field. `warrantyRules` keeps both
    `brandId` (slug `ktm`) and `brand` (display `KTM`) deliberately.
  - `costTier` is non-nullable with **no** CHECK constraint, so T-103's malformed fixture
    reaches the parse layer instead of being rejected by the database.
  - Provenance (`source`, `lastVerified`) landed in schema v1 rather than deferring to
    T-112, which needs them non-nullable and ships the same phase.
  - `onUpgrade` throws `StateError` — unreachable at v1 and loud on purpose.
  - `drift_flutter` chosen over `drift` + `sqlite3_flutter_libs` + `path_provider`: it
    wraps all three, so two direct packages replace four.
  - Test constraints worth knowing before touching that file: `package:drift/drift.dart`
    exports its own `isNull` and collides with matcher's, so it needs
    `import ... hide isNull;`. `AppDatabase.forApp()` cannot run under `flutter test`
    (path_provider has no plugin), which is why `AppDatabase` takes its executor.
- **Firebase boundary refactor — `60e5bd2`**, later amended to `65913bd`. T-102 criterion 4,
  landed separately because it is pure restructuring with no behaviour change, which makes
  the existing 42 tests the safety net. Five files moved off Firebase types:
  `fromFirestore(DocumentSnapshot)` became `fromMap(String id, Map<String, dynamic>)` on
  `FillUp`, `ServiceRecord` and `ServiceIntervalRule`; new `core/firestore/timestamps.dart`
  owns the single `is Timestamp` check and also accepts a `DateTime`, which is what lets
  those models later be fed from Drift; new `AuthUser` domain type leaves `AuthRepository`
  as the only file importing `firebase_auth`; `BikeSummaryRepository` moved the inline bike
  query out of `maintenance_providers.dart`. 17 files, test count held at 42.

**Left in this state:**
- `60e5bd2` committed but not pushed, and its message carried a misattributed pre-commit
  hook citation — corrected on 3 Sep.
- T-101's database has no caller in `lib/`.

**Firebase console changes made:** none.

**Next person should:**
- Audit T-102 against canon before implementing it — its version-document premise had not
  been checked against the canonical schema at this point.

---
## 2026-09-01 — Sanmith (with Claude) — general (three DOC decisions closed + costTier rename)

**Branch:** main

**Did:**
- **T-110 edit pass verified and closed.** `Phases.md` and `Tickets.md`
  checked with a word-level diff against their archive copies (line diffs
  are useless here — inserting `**` and `~~` rewraps lines). Zero words
  removed from either. Two rewrites had been applied *without* a strike,
  against the strike-in-place convention; both converted to proper strikes.
- **`Rules.md` §10.2 reviewed on its own expiry date** — 1 Sep, the day the
  Phase 1 window opened, so it did not lapse. Four of its five AI rules are
  now permanent; **"no code until explicitly asked" lifted** — implementation
  code is in scope, still delivered as text for me to paste and run. Section
  retitled in place; its "four rules" miscount corrected to five. → v2.5.
- **Phase 1's typed-failure bullet RESOLVED: stays in the 1–7 Sep window,
  fixture-only.** New justification: the reference-data deliverable is due
  in hand 7 Sep, the closing day, so Phase 1 *is* the phase that ingests it
  — and an error path can't be developed or demonstrated against data that
  arrives on the last day, so the hand-made bad fixture is needed either
  way. No window moved, no ticket added or cut, converter scope still the
  four listed bugs. → `Phases.md` v2.8.
- **`costTier` tier value renamed `mid` → `mid-range`** (commit `314c666`).
  Intended set is `economy | mid-range | premium`. Value rename only: no
  fourth tier, no meaning change, still a required `String` — no enum, no
  validation added. Six files: seed JSON, the model's doc comment, two test
  fixtures, `data-handoff/README.md`, and the two binaries — the canonical
  schema docx (5 spots, incl. the `costTierBenchmarks` map key) and the
  template xlsx (3 spots, incl. the column Y dropdown list). Binaries done
  with a one-shot Python script kept **outside** the repo at
  `~/MainStnd-local-only/rename_cost_tier.py`.
- **Two `costTier` facts corrected against source**, found by reading the
  seed file instead of a sibling document: the field is **per vehicle**, one
  document-level field on `serviceIntervalRules/{vehicleId}`, not per
  maintenance item; and the seeded values are **`premium` and `mid-range`**,
  not `premium`/`economy`. `economy` is defined but **not seeded**.
  → `Rules.md` v2.6 (§2 and §6), `Architecture.md` v2.3 (§8).
- **Retired a false bug.** Three documents implied a live missing-`costTier`
  defect across "all four seeded vehicles". There are two seeded vehicles,
  neither is missing the field, and nothing is owed by the teammate. Struck
  in place in all three; the typed-failure *rule* is untouched everywhere.

**Left in this state:**
- `dart analyze` clean, `reminder_calculator_test.dart` 12/12 passing,
  openpyxl still parses the rewritten template (all 8 sheets, `Y2:Y30`
  validation reads `"economy,mid-range,premium"`), both rewritten archives
  pass their CRC test. `.bak` files deleted.
- **`pubspec.yaml` + `pubspec.lock` are uncommitted** — a `url_launcher:
  ^6.3.2` addition, authorship unknown, deliberately left out of `314c666`.
  Whoever added it should commit or revert it.
- **Phase 1 has NOT been started.** The window is open; no Phase 1 ticket
  has been touched.
- DOC now at `PRD` v3.1, `Architecture` v2.3, `Phases` v2.8, `Tickets` v1.7,
  `Rules` v2.6, `Security_and_Access` v1.3, `Canonical_File_Structure` v1.4.
  Archive copies for this pass taken **before** the first edit and verified
  byte-identical afterwards: `Phases-v2.7.md`, `Rules-v2.5.md`,
  `Architecture-v2.2.md`.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- **Fix two documents still carrying the old `costTier` wording**, each
  needing its own archive copy first: `PRD.md`:380 says "Per-item cost tier
  … (economy / mid / premium)" — wrong on both counts — and `Tickets.md`:402
  still says "all four seeded vehicles".
- Leave `WORK_LOG.md`:939 (`KTM=premium, Bajaj=mid`) exactly as written. It
  is history and was correct when written.
- Carry-forward, unchanged: rotate the Mappls REST key in
  `~/MainStnd-local-only/mappls_routing_spike.dart:45`; read the free-tier
  daily SMS cap before T-108; put `DOC/` under version control; `Rules.md`
  §4 still lists `mappls_gl` though T-406 was deleted 27 Aug.
- Teammate: `git pull`, then `git config core.hooksPath .githooks` once.
**Amended later the same session, after the entry above was committed as
`7623f9c`:**

- **The first "Next person should" item above is DONE** — both documents are
  corrected, so ignore it. `PRD.md` → **v3.2**: the Section 8 row now reads
  "Per-vehicle cost tier shown as a label (`economy` / `mid-range` /
  `premium`)", struck in place, priority untouched, with a new Appendix A
  entry. `Tickets.md` → **v1.8**: the false premise struck inside **T-103**
  ("one generic error covering all four seeded vehicles") and inside
  **T-102** ("to make existing seed data parse"), plus two decision-log rows.
- **No ticket changed scope.** T-103 keeps its priority, dependency and all
  three acceptance criteria; T-102's non-nullable cost-tier rule is
  explicitly reaffirmed. The tickets lost their *evidence*, not their design
  — a blanket failure would still make a data problem and a network outage
  indistinguishable, and T-102's guard matters more now that the symptom it
  cited turns out never to have existed. Both are built against a
  deliberately malformed fixture, per `Phases.md` v2.8.
- Archive copies taken **before** the first edit and verified byte-identical
  afterwards: `PRD-v3.1.md` (this document's first archive copy since v3.0)
  and `Tickets-v1.7.md`. Word-level diff on both: **zero words removed.**
- `INDEX.md` updated. **All seven planning documents now agree** that
  `costTier` is one document-level field per vehicle, that the set is
  `economy | mid-range | premium`, that `economy` is defined but not seeded,
  and that no missing-`costTier` bug exists.
- Left deliberately: `Rules.md`:83, inside the historical v2.1 banner, still
  quotes the old phrase "a per-item `costTier`". It is an accurate quote of
  what Section 2 said at the time — annotating a banner's quotation would
  falsify the record.
- Nothing in the repository changed in this amendment; `DOC/` is outside git,
  so these edits appear in no commit.

## About this reconciliation — 2026-08-28

Four divergent copies of this file existed, one per branch, totalling
1,073 lines. Phase 0e merged them into this single log. Method: every
entry is preserved **verbatim** from whichever branch wrote it. Nothing
was reworded or summarised away. Only three things changed:

1. **Order.** Entries are now strictly newest-first across all
   branches, so same-day work from different branches sits together.
2. **The shared prefix was de-duplicated.** Lines 1-88 (header,
   template, the 16 Aug pre-log baseline) were byte-identical in all
   four copies and appear once.
3. **Contradictions are annotated in place, not resolved by deletion.**
   Where two entries disagree, both stay and a note marked
   RECONCILED 2026-08-28 says which one the repo state supports.

The four contradictions found, for the record:

- **Was git initialized on 16 or 17 August?** The 16 Aug Part 1 entry
  says it initialized git and made the first commit (`5ac2d7f`); the
  17 Aug Part 2 setup entry says it "confirmed git was already
  initialized" and that *it* created both flow branches. The repo
  supports the 16 Aug entry: `5ac2d7f` is the root commit and is the
  merge base of both feature branches. The 17 Aug entry was
  observing, not doing.
- **Does firestore.rules need a costTier/itemType allowlist?** The
  17 Aug design entry says yes; the 17 Aug corrections entry, written
  the same day, says no and shows why (`serviceIntervalRules` has a
  blanket `allow write: if false`, so there is no `hasOnly()` list to
  extend). The correction is right.
- **Was the Mappls credential rotated on 20 August?** The Part 2
  contamination entry closes with "rotate the Mappls credential —
  still outstanding"; the Part 3 entry from the same day says it was
  rotated. Both are true of different things and the Part 3 entry is
  later. But see the 28 Aug entry: a **second, different** Mappls
  credential — a REST API key hard-coded in the routing spike — was
  never rotated and is still live.
- **Was `*.a.olf` ever gitignored before 20 August?** The 19 Aug entry
  says it added `*.a.olf`, `*.a.conf` and `mappls-conf.txt` to
  `.gitignore`. The 20 Aug entry found that the `.olf` rule had been
  concatenated onto the `firestore-debug.log` line and so matched
  nothing. The 19 Aug entry's claim was sincere and wrong for a day.

**Known gap:** entries for 21-25 August are absent from all four
copies. Whether nothing happened or it went unlogged is not
recoverable from the repo.

---

## 2026-08-28 (evening) — Sanmith (with Claude) — general (Phase 0 closure gate passed)

**Branch:** `main` (single trunk)

**Did:**

- Ran the final **read-only** Phase 0 closure audit from the repo root. No file was modified,
  moved, staged, committed, pushed, reset, amended, stashed or rebased during it; every git
  command used `--no-optional-locks`.
- **Verified live, not from earlier reports:** `HEAD` == `origin/main` ==
  `ad777cfb3ce497b3d9a88797d974f89cfb3cf89a`; tree clean, index empty, no untracked
  non-ignored files; one local branch; `7b3f50d` still an ancestor and still identifiable as
  the Phase 0 boundary; all five `archive/*` tags present locally **and on origin**
  (`phase0-2026-08-27-main` = `6a37490`).
- **File completeness:** the union of the four archive tags minus `HEAD` is six paths — the
  three documented exceptions (`map_screen.dart`, `lib/spikes/gps_spike_android.dart`,
  `costBenchmarks.json`) plus three stale planning `.md` files deleted in the documented 0f
  commit `0b24c1f` and still recoverable from two tags. The condition holds; the exit test's
  exception list is one item short in wording only.
- **Hook:** present, `100755`, worktree blob identical to the committed blob, parses,
  `core.hooksPath` = `.githooks`, **zero** `Section 10.3` and **exactly three**
  `Rules.md Section 8` (lines 2/22/146), allowlist still the single `maintenance → auth`
  pair, no `__pycache__`. **Nine behaviours proven by importing the hook as a module and
  substituting `staged_paths`/`staged_blob`** — forbidden cross-feature import refused naming
  Section 8, allowlisted import warning then passing (X2), staged credential refused,
  `core → feature` refused, `feature → core` and `main.dart → feature` allowed, spike import
  warned, key-shaped literal refused. Nothing was staged to do this, deliberately.
- **Structure/security:** 111 tracked files; all nine deferred directories and `lib/spikes/`
  absent; no repo-root `archive/`; `bike_summary.dart` still at
  `lib/features/maintenance/data/` where `Architecture.md` decided it stays; no
  secret-shaped path in the committed tree; all five sensitive paths ignored; both Firebase
  client configs tracked deliberately; no Mappls/geolocator/foreground-task dependency and no
  `ACCESS_BACKGROUND_LOCATION` in the manifest.
- **Regression, actual results:** `dart analyze` **unscoped** clean (exit 0), `dart analyze
  lib/` clean, `flutter test` **39 passed**, Firestore rules **34 passed** via
  `firebase emulators:exec --only firestore`, `flutter build apk --debug` built. Tree still
  clean afterwards — only gitignored `build/` and `firestore-debug.log` were written. Nothing
  was altered to make any of it pass.
- **Verdict: PHASE 0 — READY TO CLOSE. No Phase 0 blockers found.** Then closed.
- **Closure-documentation pass, archive copies taken first** (`archive/Phases-v2.5.md`,
  `archive/Tickets-v1.5.md`, `archive/WORK_LOG-reconciled-pre-0h-deferral.md`): `Phases.md` 0h
  → **v2.6** and the T-001 activation note in `Tickets.md` → **v1.6** were amended to match the
  deferral decision below.

**Decision recorded — teammate hook installation is DEFERRED.**
`Phases.md` 0h and `Tickets.md` T-001 both required `core.hooksPath` **on both machines**. The
owner's decision at closure is that the teammate's installation is **intentionally excluded
from the Phase 0 closure gate** and is a carry-forward operational task. It does not hold
Phase 0 open and is **not** a reason to re-open it. The consequence, accepted openly: until he
runs `git pull` (for `e6402b0`) then `git config core.hooksPath .githooks`, the hook protects
only Sanmith's commits, and a cross-feature import or staged credential arriving through his
clone is the one symptom that produces — the signal to install it, not to reopen the phase.

**Left in this state:**

- `main` = `origin/main` = `ad777cf`, clean. **The closure-documentation pass produced no
  commit and none was possible** — `DOC/` is outside the git repository, and the repo itself
  needed no change.
- Doc versions after that pass: `Phases.md` **v2.6**, `Tickets.md` **v1.6**, `Rules.md` v2.3,
  `Security_and_Access.md` v1.3, `Canonical_File_Structure.md` v1.3, `PRD.md` v3.1,
  `Architecture.md` v2.2, `INDEX.md` matching.

**Firebase console changes made (if any):**

- None. The Firestore emulator was started and stopped by the rules-test run; no live project
  setting was touched.

**Next person should:**

- Treat Phase 0 as **CLOSED** and Phase 1 (1–7 Sep) as ready to start. **T-101 blocks
  everything; T-105 is the first thing to hand a coding tool** — it is the only ticket that
  unblocks the teammate.
- Settle the three decisions still owed before the window: the `Rules.md` §10.2 review (expires
  1 Sep), the typed-failure bullet whose `costTier` justification is void, and the **T-110
  split across Phase 1/2**.
- Carry forward: rotate the live Mappls REST key in `~/MainStnd-local-only/`; read the
  free-tier daily SMS cap before T-108; put `DOC/` under version control; delete the legacy
  `~/Documents/Projects/MainStnd/DOC/` after checking `Design.md`; add `MainStnd_Intro.pptx` to
  `INDEX.md`; fix the five small doc defects and the `costTier` "four seeded vehicles" example;
  `Rules.md` §8 still credits the hook with two checks it does not implement.

---

## 2026-08-28 — Sanmith (with Claude) — general (Phase 0 closed)

**Branch:** main

**Did:**

- **Ticked 0h and closed Phase 0.** `DOC/Phases.md` 0h went `[~]` back to `[x]` and the
  Phase 0 header now reads CLOSED, all eight steps. `DOC/Tickets.md` was brought into
  line. This supersedes the "not fully closed" statement in the entry below it, which was
  written earlier the same day.
- **Recorded how the tick was justified, because the two halves differ.** Sanmith's
  machine: verified by execution — hook installed, `core.hooksPath` confirmed
  `.githooks`, and both the refusal and the allowlist-reporting behaviours exercised
  after the X1/X2 fixes. **Teammate's clone: closed on Sanmith's instruction as project
  owner, not on output from that machine.** No `git config --get core.hooksPath` result
  has ever been seen from it.

**Left in this state:**

- **The teammate's clone is the one unevidenced item in Phase 0.** He works on his own
  laptop with his own clone. He has not run `git pull` (needed for `e6402b0`, which
  carries the X1/X2 hook fixes) or `git config core.hooksPath .githooks`. If he has not,
  his commits are unchecked — a cross-feature import or a staged credential file can
  enter the repository through his side in total silence, because an uninstalled hook
  produces no warning, no error and nothing in `git status`.
- ~~**Re-open `Phases.md` 0h if that symptom ever appears.** It is the only signal
  available.~~ **Superseded by the entry above, same day: the teammate's install is deferred
  by decision and excluded from the closure gate, so that symptom is an install trigger, not
  a Phase 0 reopen.** It is still the only signal available.
- **Anyone who re-clones must re-run `git config core.hooksPath .githooks`** — the
  setting lives in `.git/config`, which no clone or pull carries.
- Phase 1 has not been started.

**Firebase console changes made (if any):**

- None.

**Next person should:**

- Still get `git config --get core.hooksPath` from the teammate's clone when convenient,
  and note it here. The tick does not depend on it any more, but the hook's protection
  does.

---

## 2026-08-28 — Sanmith (with Claude) — general (Phase 0 hook fixes + doc reconciliation)

**Branch:** main
**Did:**
- **Fixed hook defect X1.** `.githooks/pre-commit` cited `Rules.md Section 10.3` in
  three places — the module docstring, the `ALLOWLIST` comment, and the refusal
  message a blocked developer actually reads. That section has never existed;
  enforcement is Section 8 and Section 10 stops at 10.2. All three now read
  `Rules.md Section 8`, verified zero remaining occurrences of `10.3`.
- **Fixed hook defect X2.** An allowlisted cross-feature import shared a bare
  `continue` with the two benign non-cases, so the one sanctioned exemption in the
  codebase was invisible — T-001 acceptance criterion 7 ("the hook prints that it
  skipped it") was unmet. The `ALLOWLIST` test now runs first and appends to
  `warnings` before continuing; `dst is None` and `dst == src` keep their silent exit
  deliberately, because they are not exemptions. **Allowlist contents unchanged,
  security policy unchanged, nothing about Phase 1 added to the hook.**
- **Both fixes verified by execution, not by reading.** A staged `auth -> maintenance`
  probe was refused with `pre-commit REFUSED this commit (Rules.md Section 8):` at
  exit 1; the probe was then removed leaving no staged or working-tree residue. A
  staged allowlisted import printed `warning: .../maintenance_providers.dart:4
  allowlisted cross-feature import (maintenance -> auth)` and exited 0 — run by
  invoking `.githooks/pre-commit` directly rather than committing, because an
  allowlisted import is *permitted* and a real commit would have committed the probe.
- **Reconciled two stale current-tip claims.** `DOC/Phases.md` and `DOC/Tickets.md`
  both stated `main` is at `7b3f50d`. It is not. `7b3f50d` **remains the Phase 0
  completion boundary** and every historical reference to it was left untouched;
  `efefa60` (relocation log) and `fb06e40` (removed the stale v2.0 half of
  `data-handoff/README.md`) advanced `main` afterwards **without reopening Phase 0
  implementation work**, and `fb06e40` is the current tip. `DOC/Canonical_File_Structure.md`
  keeps its acceptance criterion "`main` remains at the Phase 0 completion commit"
  verbatim, with a note added distinguishing those four shas and stating that the
  criterion means the boundary commit survived the move and is still reachable — not
  that `main` may never advance.
- **Corrected the 0h tick in `DOC/Phases.md` from `[x]` to `[~]`.** The requirement
  itself is unchanged — both machines. The tick was the error: a two-machine
  requirement satisfied on one machine should not render as fully verified.

**Left in this state:**
- **Phase 0 is closed on implementation but NOT fully closed, for exactly one
  reason:** 0h requires `core.hooksPath` set on **both** machines and only Sanmith's
  is done. Everything else in Phase 0 has been seen passing.
- **The teammate's hook installation is externally pending and was not marked
  complete.** It cannot be verified from this machine and no verification has been
  invented for it. It closes only when his clone reports
  `git config --get core.hooksPath` returning `.githooks`. Until then his commits are
  unchecked: cross-feature imports and credential filenames can enter the repository
  through his clone silently, which is the whole reason the both-machines wording
  exists.
- `DOC/` is still outside version control, so the three document edits above exist in
  one place only, with no revert path. Putting `DOC/` under version control is an
  open task and is now the largest unbacked asset in the project.
- **Found and deliberately not fixed:** `Rules.md` Section 8 credits the hook with
  two checks it does not implement — blocking Firebase imports outside `data/` and
  `core/`, and warning on a `lib/data/` import. That is a defect in `Rules.md`, not in
  the hook, and reconciling it was outside an X1/X2-scoped change.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Get the teammate to run `git config core.hooksPath .githooks` in his clone and paste
  back `git config --get core.hooksPath`. That single line is all that stands between
  Phase 0 and fully closed.
- Not start Phase 1 before that, and not treat this entry as Phase 1 work — the hook
  change is defect repair against a closed phase.

---

## 2026-08-28 — Sanmith (with Claude) — general (Phase 0 relocation)

**Branch:** main
**Did:**
- Relocated the repository from `~/Documents/Projects/MainStnd/MainStnd` to
  `~/Documents/MainStnd/MainStnd`, the canonical location defined in
  `DOC/Canonical_File_Structure.md` v1.1. Same-volume `mv` of the directory as an
  intact unit, so `.git`, `.githooks`, `.gitignore`, `node_modules/`, `build/` and
  every ignored local file travelled with it. Nothing inside the repository was
  created, deleted, renamed or reorganised.
- Verified from the new location: HEAD still `7b3f50d`, branch `main`, origin
  unchanged, 31 commits of history, 111 tracked files, working tree clean. All nine
  deliberately-absent directories and `lib/spikes/` still absent. `core.hooksPath`
  survived the move because it lives in `.git/config` with a relative value.
- Physically tested the pre-commit hook from the new location: staged a deliberate
  `fuel -> auth` cross-feature import, the hook refused it naming the correct file,
  line and direction, then removed the probe leaving no commit and no residue.
- Corrected the relocation authority to v1.1 first. Its Section 6 hard-coded a
  `lib/` tree that contradicted `Architecture.md` v2.2, and followed literally it
  would have moved five source files between architectural layers during a
  physical-only migration. Section 6 now defers to `Architecture.md` and draws no tree.

**Left in this state:**
- **No second copy of the repository exists.** It was moved, not copied, so the old
  path is gone. Rollback is one `mv` back; origin holds all 31 commits. The stale
  documentation directory at `~/Documents/Projects/MainStnd/DOC/` is untouched and
  still awaiting its separate cleanup decision.
- Two known hook bugs remain, both visible in the refusal output above: it cites
  "Rules.md Section 10.3", which does not exist — enforcement is Section 8 — and it
  skips its one allowlisted import silently, which T-001's seventh acceptance
  criterion forbids.

**Firebase console changes made:** none.

**Next person should:**
- Fix the two hook bugs in one commit before Phase 1 opens on 1 September.
- Repoint anything that referenced the old path: IDE project entries, shell aliases,
  Finder shortcuts. No tracked file referenced it — verified by `git grep`.

---

## 2026-08-28 — Sanmith (with Claude) — general (Phase 0: trunk consolidation)

**Branch:** main

**Did — Phase 0c/0d, the port:**
- Consolidated three divergent feature branches into `main`. It took
  **two** merges, not the three Phases.md assumed:
  `2eaa231` (flow/maintenance-logbook) and `4cca825`
  (flow/ride-fuel-maps).
- **`feature/map-routing` was not merged at all.** Its eight
  maintenance files are byte-identical blobs to
  flow/maintenance-logbook, it is *missing* the
  `maintenance_debug_screen.dart` that logbook has, and its only
  unique `lib/` file was `map_screen.dart` — a 26-line Mappls widget
  centred on Bangalore, i.e. exactly the in-app route preview that
  PRD v3.0 removed.
- Three files were deliberately **not** ported, all recoverable from
  the `archive/phase0-2026-08-27-*` tags: `map_screen.dart` (above);
  `lib/spikes/gps_spike_android.dart` plus the five dependencies it
  and the Mappls spike needed (`mappls_gl`, `http`, `geolocator`,
  `flutter_foreground_task`, `permission_handler`) and the
  AndroidManifest's seven permissions and foreground-service entry;
  and `firestore-seed/seed-data/costBenchmarks.json`, which `main`
  had already deleted in `281ce58`.
- The manifest and `flutter_foreground_task` **cannot be separated** —
  the manifest names
  `com.pravera.flutter_foreground_task.service.ForegroundService` by
  class. Chosen: drop both, because `ACCESS_BACKGROUND_LOCATION` is
  the most heavily scrutinised Play Store permission and ride
  recording is now the 30 Sep cut. Declaring it in the trunk for the
  feature least likely to ship was the wrong trade.
- `dart analyze lib/`: **No issues found!**
  `flutter build apk --debug`: **built clean.**

**Did — the finding that mattered most:**
- `.gitignore` had been used as a general "don't commit" reflex and it
  produced phantom imports. **`lib/firebase_options.dart` was ignored
  at `.gitignore:50`, imported by `lib/main.dart:4`, and existed in no
  commit on any branch or tag — so no fresh clone of this repository
  had ever been able to build,** and the four archive tags were not
  complete recovery points. The teammate, who owns all the UI, could
  not have built this repo.
- Fixed in `dfc95ad` by committing `lib/firebase_options.dart` and
  `android/app/google-services.json`. Firebase mobile API keys are
  public identifiers by Google's own documentation; the security
  boundary is `firestore.rules`. Both files were scanned first and
  carry no `private_key`, `client_secret` or `refresh_token`.
  **Verified by cloning to /tmp and building: clean APK in 22.6s — the
  first time a clone of this project has ever compiled.**
- `firestore-seed/service-account-key.json` stays ignored. It is the
  genuinely secret file: the Admin SDK bypasses every rule.
- `lib/spikes/mappls_routing_spike.dart` was the other phantom import
  (ignored at `.gitignore:77`, imported by the rides branch's
  `main.dart:8`). Backed up outside the repo to
  `~/MainStnd-local-only/` and deleted. **It holds a live, unrotated
  Mappls REST API key in plaintext at line 45.**

**Did — Phase 0f cleanup (`d1ab6bd`, `0b24c1f`):**
- Committed `test/features/fill_up_test.dart` and
  `firestore-seed/inspect_fillups.js`, both previously untracked.
- Deleted the dead `.gitignore` line for the removed spike; kept the
  six Mappls/credential patterns. `mappls-conf.txt` is matched bare,
  not path-anchored, which is what covers release builds.
- Deleted `mainstnd-part1/2/3-*.md` — superseded by Tickets.md v1.2,
  referenced by nothing, and still describing features v3.0 cut.
- `user_profile_repository.dart` cited `mainstnd-firestore-schema-v2.md`,
  which exists nowhere; repointed at
  `data-handoff/MainStnd_Firestore_Schema_v1.1.docx`.
- `firestore-seed/README.md` and `seed.js` claimed Schema v1.0 while
  the seed data has been v1.1 since `281ce58`.

**Also settled:** the canonical schema docx **can** be opened — it is
tracked at `data-handoff/MainStnd_Firestore_Schema_v1.1.docx` and
reached `main` with the port. An earlier note claiming it was
unavailable was checked against the wrong branches.

**Left in this state:**
- `main` at `0b24c1f`, working tree clean, analyze clean, APK builds
  from a fresh clone. **Not pushed** — `origin/main` is still
  `6a37490`.
- Phase 0 remaining: 0g (verify Cloud Storage on the Spark plan for
  `mainstnd-dev`), 0h (pre-commit hook), then the exit test.
- Two seed files in `firestore-seed/seed-data/` now cover **two**
  vehicles (KTM 390 Duke, Bajaj Pulsar NS200) with real manual
  citations. The four-brand versions in the archive tags were flat
  placeholder guesses; `281ce58` traded coverage for accuracy
  deliberately.

**Firebase console changes made:** none this session.

**Next person should:**
- **Rotate the Mappls REST API key** — it is in plaintext in the
  local-only backup and was never covered by the 20 Aug rotation,
  which handled the `.a.conf`/`.a.olf` SDK config files only.
- Run 0g: try to provision Cloud Storage on Spark for `mainstnd-dev`.
  If it cannot be provisioned, the photo model in
  Security_and_Access.md Section 4.3 changes.
- Install the 0h pre-commit hook, then re-run the Phase 0 exit test.
  The hook condition must be **seen** failing on a deliberately
  staged cross-feature import, not assumed.
- Fix Security_and_Access.md v1.1, which still says the schema docx
  cannot be opened.

---

## 2026-08-27 — Sanmith (with Claude) — general (PRD v3.0 scope reset)

**Branch:** none — planning docs only, outside the repo

**Did:**
- Reset scope in `PRD.md` v3.0 and propagated it through
  `Architecture.md` v2.1, `Phases.md`, and `Tickets.md` v1.2 (46 live
  tickets, tombstone convention for the cut ones). The MVP was split
  from the 10 Oct investor demo — they are no longer the same target.
- **Cut:** in-app route preview, community features, marketplace.
  **Added:** service reminders, vehicle documents, the handover
  report. **Demoted:** ride recording, now the 30 Sep cut line.
- `Architecture.md` v2.1 deleted `lib/data/`, because v3.0 removed the
  static in-app rupee cost table it existed for.
- Tagged all four branches `archive/phase0-2026-08-27-*` before any
  Phase 0 work touched them.

**Left in this state:** four of six planning docs applying v3.0.

**Firebase console changes made:** none.

---

## 2026-08-26 — Sanmith (with Claude) — general (two architecture decisions)

**Branch:** none — planning docs only

**Did:**
- **Data layer decided: Drift/SQLite is the source of truth, Firestore
  is sync and backup transport only.** Firestore's own offline
  persistence is disabled, so there is one offline story rather than
  two competing ones.
- **Ride logging decided: silent background recording, no live map
  view.** Maps are route preview plus handoff to an installed
  navigation app, **not** in-app turn-by-turn. (The route-preview half
  of this was cut a day later by v3.0.)

**Firebase console changes made:** none.

---

## 20 Aug 2026 — Mappls SDK Spike (Part 3, Task 1)

### Status: Blocked on Mappls support (credential not found in console)

### What's confirmed working
- New Mappls account created (previous account's app got stuck in a
  "Resource already exists" limbo after deletion — see 19 Aug entry).
- .a.olf/.a.conf config files downloaded and placed at
  android/app/com.rgclabs.mainstnd.a.olf / .a.conf
- Confirmed via source inspection (mappls_account_manager.dart in the
  installed mappls_gl 2.0.6 package): MapplsAccountManager only exposes
  setRegion/getRegion. No setMapSDKKey or equivalent exists in this
  version — earlier tutorials referencing it are outdated.
- MapplsMap widget initializes successfully with config files alone —
  no crash, Mappls logo renders, onMapCreated fires. Confirms config-file
  auth is sufficient for SDK init.

### What's blocked
- Map tiles fail to load: HTTP 401 across every tile source (maplabel,
  maplayout, asia, sea, world_ocean) — confirmed via device logcat during
  flutter run, not guessed.
- Routing REST API call (route.mappls.com/route/direction/route_adv/...)
  returns 401 "Invalid Token" — same root cause, not a separate bug.
- Searched entire console (auth.mappls.com) for a REST API Key / Map SDK
  Key / Client ID / Client Secret: Config Files tab (download only, no
  key strings), Allocations > SDKs (entitlements only), Allocations >
  APIs (entitlements only), Settings > Users, Settings > Organisation
  Profile. No credential displayed anywhere for this app.

### Conclusion
Config files (.a.olf/.a.conf) authenticate SDK initialization only.
Tile fetching and REST API calls need a separate credential that isn't
surfaced anywhere in this account's console UI. Filed a support ticket
[20 Aug 2026] describing the exact 401s and everywhere already checked.

### Not yet tested
- Whether this is account-tier-specific (free/individual org vs paid)
- iOS side of the Mappls SDK entirely untouched
- Whoever picks this up next: don't spend more time hunting the console
  UI for keys — every obvious tab has been checked. Wait for support
  response, or search Mappls community forum for others hitting the
  same 401-despite-valid-config-files issue.

### Ruled out (client-side causes eliminated)
- Config file placement/naming — correct
- SDK API usage — matches official docs (developer.mappls.com/documentation/sdk/android/) exactly
- Missing REST API Key / SDK Key — confirmed NONE is required per official docs
- Signing certificate SHA-256 mismatch — verified TWO ways: (1) debug
  keystore fingerprint via keytool, (2) actual built APK's signing cert
  via apksigner. Both match the dashboard-registered fingerprint exactly
  (6ACECC2145A619EBFF6F9378E684318A7033ED5DB53F42C1F6A2ABCB83D1163F).

### Conclusion
Every plausible client-side cause has been eliminated and verified with
direct evidence, not assumptions. This is a Mappls-side issue — either
account/app provisioning not yet fully propagated (new account, ~few
hours old), or a genuine backend problem. Nothing more to debug from
our end without support's input.

### Next steps
- Retry the exact same build in a few hours / next day — if it starts
  working with zero code changes, confirms a propagation delay
- Otherwise, wait for support ticket response


### Considered: switching to Google Maps
Evaluated as an alternative given the ongoing block. Ruled out for now:
- Google Maps Platform requires a mandatory billing account (credit card)
  to generate any API key, regardless of whether usage stays in the free
  tier — conflicts with the project's zero-budget constraint
- Free tier terms are ambiguous/contradictory across sources as of Aug 2026,
  would need direct verification before relying on it
- Routing/Directions API specifically is metered, not free
- Mappls was originally chosen for India-specific data quality — switching
  would reverse that call, not just swap a package
Decision: keep waiting on Mappls support rather than switch.
---

## 2026-08-20 — Sanmith — Mappls credential rotation + .gitignore bug fix

**Branch:** flow/ride-fuel-maps

**Did:**
- Rotated the Mappls SDK credential (regenerated via Mappls developer
  console) — closes out the exposure flagged earlier today when a
  Mappls config file was found committed on flow/maintenance-logbook
  (see that branch's WORK_LOG entry from earlier).
- Confirmed via Mappls' own docs (developer.mappls.com) that config
  files should be named <appId>.a.conf/<appId>.a.olf and placed
  directly in android/app/ — NOT renamed for "ease of identification"
  as had been done previously (android/app/com.rgclabs.mainstnd.a.conf).
  Placed the new files with their original downloaded names.
- Found and fixed a real .gitignore bug: line 69 was
  `firestore-debug.log*.a.olf` — two separate intended rules
  (firestore-debug.log and *.a.olf) that had been concatenated onto
  one line, likely from a missing newline during an earlier edit. As
  a glob, that pattern matched essentially nothing, meaning *.a.olf
  files were NEVER actually gitignored — only *.a.conf was. Split
  into two correct lines and verified via git status that new .olf
  files are now properly ignored.
- Deleted the old, now-rotated com.rgclabs.mainstnd.a.olf file, which
  had remained tracked in git despite the earlier "untrack exposed
  Mappls config" cleanup only having caught the .conf file, not this
  one — meaning old credential material was still sitting in tracked
  history even after that fix.
- Confirmed android/app/src/debug/assets/mappls-conf.txt (the other
  file flagged as exposed earlier) is not referenced anywhere in the
  codebase (grep across .dart/.gradle/.kt/.java came back empty) and
  no longer exists in this checkout — appears to have been genuinely
  unused/stray, already cleaned up.

**Left in this state:**
- Old Mappls credential is rotated/dead — even though it's still
  reachable in git history on flow/maintenance-logbook's old commits
  (258dbab etc.) until/unless that history is ever purged, it's no
  longer valid, so that exposure is neutralized.
- .gitignore now correctly excludes both *.a.conf and *.a.olf as
  separate rules.
- New credential files are on disk at android/app/ (unrenamed,
  app<appId> convention) but correctly untracked.

**Firebase console changes made (if any):**
- None — this was Mappls console, not Firebase.

**Next person should:**
- Nothing outstanding on this specific issue — fully closed out.
- Worth a quick glance at the rest of .gitignore for any other
  merged-line bugs from the same root cause (missing newline during
  a past edit) — only checked lines 65-72 here, didn't audit the
  whole file.


---

## 2026-08-20 — Sanmith — Part 2 (branch contamination recovery + reminders verified end-to-end)

**Branch:** flow/maintenance-logbook

**Did — branch contamination recovery (the important part):**
- Discovered flow/maintenance-logbook had two commits (d270682,
  258dbab) containing Part 3 work that didn't belong here: map
  feature scaffolding, GPS Reliability Spike code, and — critically —
  a Mappls SDK config/activation file (android/app/src/debug/assets/mappls-conf.txt,
  binary, account-linked credential) that had NOT been gitignored and
  was pushed to origin. The last commit's own message
  ("unclear origin, check before continuing this branch") suggests
  this was flagged before but not resolved.
- Verified before fixing: confirmed only this laptop had touched the
  branch (safe to rewrite history), confirmed map_screen.dart already
  had a safe home on feature/map-routing, confirmed the Mappls config
  was NOT tracked on flow/ride-fuel-maps (already cleaned up there per
  that branch's own "untrack exposed Mappls config" commit).
- Found gps_spike_android.dart in the contaminated commit had genuine
  new content not yet on flow/ride-fuel-maps (resolved package
  versions, added shared_preferences for ping log persistence) —
  saved that specifically and committed it properly onto
  flow/ride-fuel-maps (commit 42209df) before discarding anything.
- Reset flow/maintenance-logbook --hard back to 3dfe90d (our last
  clean Part 2 commit) and force-pushed. Confirmed branch tip and
  lib/main.dart are back to the correct pre-contamination state.

**Still needed, not git-related:** rotate/regenerate the Mappls
credential via their developer console — removing the file from the
branch tip doesn't erase it from GitHub's history/objects. Treat the
old credential as burned.

**Did — reminders verified end-to-end:**
- Built a TEMP-DEBUG-only screen (maintenance_debug_screen.dart) and
  minimal wiring in main.dart (temp email/password sign-in form, since
  no real login UI exists yet; a button to reach the debug screen) —
  all clearly marked as throwaway, not real Module 3 UI, per the
  project's role split (teammate owns real UI).
- Wrote firestore-seed/seed_test_bike.js — one-off ES-module script
  (matches this project's package.json "type": "module") to create a
  test users/{uid}/bikes/{bikeId} doc via Admin SDK, looked up by test
  user email.
- Seeded a real test bike (vehicleId: ktm_390_duke_399, currentOdometer:
  550, purchaseDate: 10 days ago) against the real seeded
  serviceIntervalRules/ktm_390_duke_399 placeholder data (1st Free
  Service: 500km/30 days).
- Ran the full app end-to-end: signed in, loaded the debug screen,
  confirmed the computed reminder exactly matched hand-calculated
  expectations — "1st Free Service", urgency: due, trigger: mileage,
  km remaining: -50, days remaining: 19, both maintenance items
  (engineOil replace, chainTension adjust) rendered correctly.
- This is the first time nextServiceReminderProvider's full chain
  (bike -> vehicleId -> serviceIntervalRules + serviceRecords ->
  calculator -> UI) has been verified against real Firestore data,
  not just synthetic unit-test data.

**Left in this state:**
- Reminders logic is now verified working end-to-end, not just unit
  tested in isolation.
- TEMP-DEBUG scaffolding (sign-in form, debug screen, switcher logic
  in main.dart) is still in place — intentionally, so the next person
  can re-verify or extend testing without re-wiring it. Delete once
  real login UI and real Module 3 UI exist.
- Mappls credential rotation still outstanding (see above) — not a
  Part 2 task per se, but flagging since it was discovered during
  Part 2 work.
- Two test bike documents now exist under the test user (from two
  seed script runs) — harmless, but noting so it's not confusing later.

**Firebase console changes made (if any):**
- Created one Firebase Auth test user (sanmithvishesh22@gmail.com) —
  not previously logged.
- Two test bike documents created via seed_test_bike.js (Admin SDK,
  not client writes).

**Next person should:**
- Rotate the Mappls credential — still outstanding.

> **RECONCILED 2026-08-28.** Superseded twice over. The SDK credential
> (`.a.conf`/`.a.olf`) *was* rotated the same day — see the Part 3
> rotation entry above, which is the later of the two. But a
> **different** Mappls credential, a REST API key hard-coded at line 45
> of `lib/spikes/mappls_routing_spike.dart`, was never covered by that
> rotation and is **still live**. The spike file was removed from the
> repo on 28 Aug and backed up to `~/MainStnd-local-only/`; the key
> itself still needs rotating.
- Move to warranty-void alerts or the UCN/coupon tracker, following
  the same pattern established here (domain models + pure calculator
  + repository + providers + unit tests + debug-screen verification
  before considering it done).
- Whoever picks up Part 3 (flow/ride-fuel-maps) should know their
  branch now has an updated gps_spike_android.dart (commit 42209df)
  they may not have seen yet.
---

## 19 Aug 2026 — Mappls key exposure + rotation

- Found android/app/src/debug/assets/mappls-conf.txt (Mappls license
  config, ~2080 bytes) committed and pushed to origin on commit
  3e481ed — auto-generated by mappls_gl's Gradle build step before
  we disabled that dependency. Confirmed it was tied to real
  com.rgclabs.mainstnd credentials.
- Deactivated the app in Mappls console to invalidate old
  credentials. Hit a Mappls bug: package name stays reserved after
  deletion, app doesn't reappear anywhere in console, re-registration
  fails with "Resource already exists." Filed a support ticket
  [date] — Task 1 (Mappls SDK spike) blocked until resolved.
- Added *.a.olf, *.a.conf, and mappls-conf.txt to .gitignore.

> **RECONCILED 2026-08-28.** This line is wrong, and the 20 Aug entry
> above found out why: `*.a.olf` was appended onto the existing
> `firestore-debug.log` line, producing `firestore-debug.log*.a.olf`,
> which matched nothing. The rule did not take effect until 20 Aug.

- Whoever picks up Part 3 next: don't re-enable mappls_gl in
  pubspec.yaml until this is resolved and fresh config files are
  in place.
---

## 19 Aug 2026 — GPS Reliability Spike (Part 3)

- Chose flutter_foreground_task over flutter_background_geolocation
(licensing cost) and Tracelet (too new/unproven) — see chat history
for full reasoning.
- Result: Vivo 1920 (FuntouchOS, Android 12) kills the foreground
service in ~3min under default settings; survives 2h39min+ with
autostart + high background power + app-lock + power-saving off
all enabled manually. Full writeup: [paste the earlier findings
block here, or reference where it lives].
- Not yet tested: Xiaomi, Oppo, iOS significant-location-change.

> **RECONCILED 2026-08-28.** The writeup this entry asks for is the
> next entry below — the two were separate copies of the same 19 Aug
> session on different branches. Both are kept because this shorter one
> carries the package decision (flutter_foreground_task over
> flutter_background_geolocation and Tracelet) that the longer writeup
> does not. Note that `flutter_foreground_task` was dropped from the
> trunk on 28 Aug along with the background-location permissions; the
> reasoning here still stands for whenever ride recording is picked
> back up.


## GPS Reliability Spike — Vivo 1920 (FuntouchOS, Android 12) — 19 Aug 2026

### Method
flutter_foreground_task (8.17.0) + geolocator (13.0.4), 15s repeat interval,
foreground service with persistent notification. Tested via `flutter run`,
detached (`d`) and cable disconnected for true standalone background
operation. Verified via notification content + `adb shell dumpsys activity
services`, not just visual notification presence.

### Result 1 — default OEM settings (no special permissions beyond
standard Android background-location grant)
Service killed within ~3 minutes of screen-off/inactivity. Whole app
process appears to have been killed, not just the service (auth session
was lost on reopen, requiring re-sign-in).

### Result 2 — with Vivo-specific settings enabled
After enabling all four of:
  - Settings → Battery → High background power consumption → ON
  - Settings → Permission management → Autostart → ON
  - App locked in Recent Apps (swipe-down/lock icon)
  - Battery Saver / Super power-saving / Sleep mode all OFF

Service survived 2h39min+ of continuous background operation (09:37 →
12:16, screen off, no cable, airplane mode). Survived an active "Smart
Engine — Heavy battery usage reminder" kill-prompt mid-session without
intervention. Confirmed via `dumpsys`: both ForegroundService and
GeolocatorLocationService alive with live ServiceRecords, process in
PROC_STATE_TOP. Ping cadence held steady at 15s throughout.

### Implication
The risk is real but *solvable on Vivo specifically* — provided the user
grants four non-default, hard-to-discover OS-level permissions that a
real user would never find unprompted. This pushes complexity from
"can we track reliably" to "can we get users to grant the right OEM
permissions" — likely needs an onboarding flow that detects OEM and
deep-links to the relevant settings screens, not just a single Android
permission dialog.

### Not yet tested
- Xiaomi, Oppo — task doc names these alongside Vivo; results won't
  necessarily generalize from this one device/OEM
- iOS significant-location-change tracking — different mechanism
  entirely, not started
- Accuracy in realistic outdoor/riding conditions — this test was
  indoor + airplane mode, both of which degrade GPS accuracy
  independent of the reliability question (accuracy did improve from
  ±95m to ±9m over the session, likely just from GPS fix convergence
  over time while stationary)
- Real motion (this was a stationary test — accel/motion-triggered
  detection for ride start/stop, per the hybrid speed+motion approach
  in the task doc, is untested)

---

## [18-08-2026]
- flow/maintenance-logbook: committed WIP on map feature scaffolding,
  main.dart, pubspec changes. Not finished — pick up here next time
  on this branch.

---

## 2026-08-18 — Sanmith — Part 2 (Module 3: dual-trigger reminders)

**Branch:** flow/maintenance-logbook

**Did:**
- Built the dual-trigger reminders feature end-to-end:
  domain models (ServiceIntervalRule, ServiceScheduleEntry,
  MaintenanceItem, ServiceRecord) matching schema v1.1, a pure
  ReminderCalculator (no Firebase dependency, fully unit tested — 12
  passing tests covering mileage-only/time-only/both/neither triggers,
  overdue escalation, and the nextDueEntry service-sequencing logic),
  repositories for serviceIntervalRules and serviceRecords following
  the AuthRepository pattern, and Riverpod providers wiring it
  together (nextServiceReminderProvider as the main entry point).
- `flutter analyze`: no issues. `flutter test` on the new suite: 12/12
  passing.
- Added `serviceDate` to ServiceRecord (not previously used/written
  anywhere) — required for the time-trigger half of the calculation.
  Confirmed firestore.rules doesn't restrict extra fields on
  serviceRecords (no hasOnly() there, unlike bikes), so this needed no
  rules change. Existing/old records without this field are handled
  gracefully (falls back to "now"), but any UI writing new service
  records needs to start populating it.
- Added a placeholder BikeSummary read-model (lib/features/maintenance/data/bike_summary.dart)
  since no canonical Bike model exists anywhere in the codebase yet —
  clearly flagged in its doc comment to be deleted and replaced once
  Part 1 defines the real one, to avoid two representations drifting
  apart.
- Also committed the three part task .md files
  (mainstnd-part1/2/3-*.md) which were previously untracked at the
  repo root.

**Key design assumption, flagged for review:** intervalKm/intervalDays
on serviceSchedule entries are treated as absolute thresholds from
vehicle purchase (km 0 / day 0), not deltas between consecutive
services — matches the schema doc's wording ("whichever trigger
occurs first") but wasn't explicitly confirmed against the real
dataset. Worth double-checking once real teammate data exists.

**Left in this state:**
- Reminders logic is real and tested, but nothing renders it yet — no
  UI screen consumes nextServiceReminderProvider.
- mainstnd-part1-contract.md still doesn't exist as an actual file
  (WORK_LOG previously claimed it did) — worked around this by reading
  auth_providers.dart directly instead. Still worth creating for real,
  per Part 1's own task list.
- Warranty-void alerts, UCN/coupon tracker, and cost-tier display
  (the other three Module 3 pieces) not yet started.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Build a UI screen consuming nextServiceReminderProvider, or move to
  the next Module 3 piece (warranty-void alerts, UCN tracker, or
  cost-tier display).
- Consider actually writing mainstnd-part1-contract.md for real.

---

## 2026-08-18 — Sanmith — Part 2 (data-handoff kit brought under version control)

**Branch:** flow/maintenance-logbook

**Did:**
- Discovered the Module 3 data-handoff kit (converter script, v2.1
  xlsx template, README) was living entirely outside git, in a
  sibling folder (mainstnd-data-handoff-v2/) next to the actual repo
  — never tracked, never pushed. Also found a separate, genuinely
  stale pre-v2 copy in ~/Downloads/mainstnd-data-handoff/ (no "_v2"
  suffix — an earlier generation).
- Moved mainstnd-data-handoff-v2/ into the repo as MainStnd/data-handoff/
  so it's finally version-controlled.
- Added the missing MainStnd_Firestore_Schema_v1.1.docx into the same
  folder — it hadn't been saved anywhere on disk before this.
- Deleted the stale ~/Downloads/mainstnd-data-handoff/ folder entirely.

**Left in this state:**
- data-handoff/ now contains: convert_template_v2.py (confirmed
  up-to-date, has costTier/itemType logic), mainstnd-module3-data-template-v2.1.xlsx,
  README.md, MainStnd_Firestore_Schema_v1.1.docx — all tracked in git
  for the first time.
- No more untracked/duplicate copies of any of these files anywhere
  on the machine.

**Firebase console changes made (if any):**
- None.

**Next person should:**
- Send data-handoff/mainstnd-module3-data-template-v2.1.xlsx to the
  teammate for the real dataset pass.
- Once real data comes back: run data-handoff/convert_template_v2.py,
  seed Firestore, then start Module 3 app logic.

---

## 2026-08-17 — Sanmith (with Claude) — corrections + missing data restored

**Branch:** main

**Corrections to the previous entry above:**
- firestore.rules does NOT need updating for costTier/itemType —
  verified directly against the deployed file: serviceIntervalRules
  has a blanket `allow write: if false`, no `hasOnly()` allowlist to
  add fields to. The earlier note about this was a mix-up with how
  the bikes collection's rules work.
- convert_template_v2.py's itemType validation was incomplete, not
  fully correct as previously logged: it checked presence/absence
  correctly but did NOT check that the value was valid for that row's
  specific action. Proved this with a live test
  (action: "adjust", itemType: "engineOil" passed silently) before
  fixing it — added REPLACE_ITEM_TYPES/ADJUST_ITEM_TYPES sets and
  validate membership against the correct one. Re-tested: bad
  combination now fails with a specific error, valid data still
  passes clean.

**Also did:**
- Discovered vehicles/serviceIntervalRules/warrantyRules were
  completely empty in production Firestore (only `users/test-user`
  existed) — cause unknown, doesn't appear to trace to anything done
  in a tracked session. Confirmed Firestore recovery (PITR) isn't
  viable — requires Blaze billing, which this project can't use.
- Rebuilt firestore-seed/seed-data/serviceIntervalRules.json with
  costTier + itemType fields added (KTM=premium, Bajaj=mid — still
  placeholder/needs_review data, not the real teammate dataset).
  seed.js itself needed no code changes — it's schema-agnostic,
  writes whatever fields exist in the JSON.
- Ran the updated seed script. Confirmed in the console: vehicles,
  serviceIntervalRules, warrantyRules all restored, costTier and
  itemType fields present and correct on serviceIntervalRules docs.

**Left in this state:**
- Firestore is back to having real (placeholder) reference data,
  seeded through a repeatable, git-tracked script rather than manual
  console entry — the same fragility that likely caused the original
  data loss.
- Real ₹ cost data (78 data points) still needed from teammate — not
  blocking anything downstream.
- Old v1.0 schema PDF and v2.0 xlsx/converter still present in the
  repo, not yet deleted — still an open cleanup item.

**Firebase console changes made:**
- Reseeded vehicles, serviceIntervalRules, warrantyRules via the
  updated seed script (Admin SDK, not client writes).

**Next person should:**
- Send the v2.1 template to the teammate for the real dataset pass.
- Once real data comes back: run convert_template_v2.py (now with the
  itemType-per-action fix), seed Firestore, then start Module 3 app
  logic.
- Clean up old v1.0/v2.0 schema files once v1.1 is confirmed final.
- firestore.rules and seed script both confirmed correct as of this
  entry — no outstanding work on either.
---

## 2026-08-17 — Sanmith — Part 2 (design + handoff kit build-out)

**Branch:** flow/maintenance-logbook

**Did:**
- Finalized the itemType taxonomy for cost-tier benchmarking: 26
  controlled values (18 replace + 8 adjust), scoped only to those two
  actions since that's what's actually itemized on a real job sheet.
- Produced `MainStnd_Firestore_Schema_v1.1.docx` — full merged schema
  doc (supersedes the v1.0 PDF), with costTier and itemType integrated
  into Section 4, new Section 4a explaining the design, and updated
  Appendix A. Flagged an open item: firestore.rules field-validation
  allowlist needs updating for the two new fields before this is
  deployed — not done yet.
- Updated `mainstnd-module3-data-template-v2.xlsx` -> v2.1: added
  costTier dropdown (Vehicles sheet) and itemType dropdown
  (MaintenanceItems sheet), matching existing sheet conventions
  (header/example/fillable styling, ControlledValues reference rows).
- Fixed a real bug during that work: the itemType dropdown didn't
  render at first because Excel's inline list validation has a
  255-character cap and the 26-value list was 318 characters. Fixed
  by moving the list into ControlledValues!D2:D27 and pointing the
  validation at that range instead of an inline string.
- Updated `convert_template_v2.py` to read costTier (Vehicles sheet,
  merged into serviceIntervalRules.json — not vehicles.json, since
  that's where it belongs per the schema) and itemType (MaintenanceItems
  sheet, required only when action is replace/adjust). Tested end-to-end
  against synthetic data: correct JSON shape, and all three new
  validation error paths (missing costTier, missing itemType on a
  replace row, stray itemType on an inspect row) fire correctly.

**Left in this state:**
- Schema doc, xlsx template, and converter script all updated and
  consistent with each other. Real ₹ cost data (78 data points) still
  needed from teammate — nothing downstream is blocked on it, since
  the pipeline handles null cost values fine.
- firestore.rules NOT yet updated for the two new fields — must happen
  before this schema change is actually deployed to Firestore.
- Old v1.0 schema PDF and v2.0 xlsx/converter still present in the
  repo alongside the new versions — not yet deleted, pending review.

**Firebase console changes made (if any):**
- None — nothing deployed yet, still in local design/tooling stage.

**Next person should:**
- Review the v1.1 schema doc and confirm before deleting the old PDF.
- Update firestore.rules to allowlist costTier/itemType.

> **RECONCILED 2026-08-28.** This item is void. The corrections entry
> from later the same day (above) proves it: `serviceIntervalRules` and
> `warrantyRules` carry a blanket `allow write: if false`, so there is
> no `hasOnly()` allowlist for the two new fields to be added to.
> Nothing was ever changed in `firestore.rules` for costTier/itemType,
> and nothing needs to be.
- Send the v2.1 template to the teammate for the real dataset pass.
- Once real data comes back: run convert_template_v2.py, seed
  Firestore, then start Module 3 app logic (reminders, warranty
  alerts, UCN tracker, cost-tier display).

---

## 2026-08-17 — Sanmith — Part 2 (setup)

**Branch:** flow/maintenance-logbook

**Did:**
- Confirmed git was already initialized on `main` and tracked to a
  GitHub `origin` — contradicts the "git not initialized" note in the
  2026-08-16 entry above and the complete reference doc's claim that
  git was "currently nonexistent." Flagging this: trust actual repo
  state going forward, not that doc.
- Created and pushed `flow/maintenance-logbook` and `flow/ride-fuel-maps`
  branches off `main`.
- Did NOT create a separate `flow/foundation-identity` branch — Part 1
  work already lives directly on `main`. Branch structure is now
  `main` (Part 1) + 2 part branches, not 3 siblings off one commit as
  originally planned.
- Verified `.gitignore` correctly excludes `firebase_options.dart`,
  `google-services.json`, `GoogleService-Info.plist`; confirmed via
  `git ls-files` that none were ever tracked. No secrets exposure, no
  cleanup needed.

> **RECONCILED 2026-08-28.** Two notes on this entry.
> (a) The git contradiction it flags resolves in favour of the 16 Aug
> entry: `5ac2d7f` is the root commit and the merge base of both
> feature branches, so git was initialized on 16 Aug. This entry
> observed the branches; it also created them, and the 16 Aug entry's
> claim to have created them is the wrong half.
> (b) "No cleanup needed" was wrong, and stayed wrong for eleven days.
> `firebase_options.dart` is *imported by* `lib/main.dart`, so ignoring
> it meant no fresh clone could build. Fixed 28 Aug in `dfc95ad`.
> The lesson is the one this entry itself states: trust repo state —
> and "is it tracked?" is only half the check, the other half is
> "does anything import it?"

**Left in this state:**
- Clean working tree, checked out on `flow/maintenance-logbook`,
  ready to start real Module 3/4 work.
- `costBenchmarks` data source decision (flagged in Part 2 task doc)
  still unresolved — needs to happen before any cost-benchmarking UI
  is built.

**Firebase console changes made (if any):**
- None this session.

**Next person should:**
- Resolve the `costBenchmarks` data source question before touching
  Module 3 cost-benchmarking UI.
- If picking up Part 1: still needs the iOS Google Sign-In URL scheme
  and an end-to-end sign-in test per the 2026-08-16 entry.

---

## 2026-08-16 — Sanmith — Part 1 (git setup)

**Branch:** main

**Did:**
- Initialized git (`git init`) — this project had no version control
  before this session, directly motivated by the earlier accidental
  deletion of `main.dart`/`firebase_options.dart`
- Fixed `.gitignore` before the first commit — added exclusions for
  `firebase_options.dart`, `google-services.json`,
  `GoogleService-Info.plist`, `service-account-key.json` (Firebase
  Admin SDK key — critical, grants full admin access),
  `node_modules/`, `.env`
- Found and deleted a stale root-level `google-services.json` (dated
  13 Aug, still had the old `com.example.mainstnd` bundle ID and
  different OAuth client config than the correct
  `android/app/google-services.json`) — was about to get committed
  before catching it in a dry run
- Deleted the redundant `firestore-rules-tests/` folder (duplicate of
  `test/firestore_rules.test.js`, decided earlier this session to keep
  only the vitest suite — this cleanup hadn't actually happened yet)
- First commit made: `5ac2d7f` — 89 files, no secrets included,
  verified via `git add -A -n` dry run before committing
- Set proper git identity (was auto-guessed from machine
  username/hostname)
- Created private GitHub repo, pushed `main`
- Created and pushed `flow/maintenance-logbook` (Part 2) and
  `flow/ride-fuel-maps` (Part 3) branches off clean `main`

**Decision made:** Part 1 work stays directly on `main` rather than
its own `flow/foundation-identity` branch — since Parts 2/3 need to
pull Part 1's real provider implementations (replacing their stubs)
from wherever Part 1 lands, keeping Part 1 on `main` means one less
merge hop. **Condition:** only commit to `main` when in a genuinely
clean/working state (`flutter analyze` clean, both platforms build) —
`main` is a shared dependency for the other two parts now, not just a
label for "finished work."

**Left in this state:**
- `main` is clean, pushed, and safe
- Two feature branches exist and are ready for Part 2/3 work to begin
- Interface contract (`mainstnd-part1-contract.md`) is in place —
  `authStateChangesProvider`, `currentUserProvider`,
  `userProfileBootstrapProvider` are real and usable now;
  `vehicleResolverProvider` is stubbed, not yet real

**Firebase console changes made this session:** none — this session
was git/repo hygiene only, no console changes

**Next person should:**
- If continuing Part 1: iOS Google Sign-In URL scheme, real sign-in
  test, Vehicle Resolver implementation, or seed script update — pick
  any, none block each other
- If starting Part 2 or 3: check out the relevant `flow/` branch,
  read that part's task file, build against the stub resolver where
  needed

---

## 2026-08-16 — Sanmith — general (pre-log baseline)

**Branch:** none yet — git not initialized as of this entry

**Did (this session, summarized):**
- Renamed bundle ID `com.example.mainstnd` → `com.rgclabs.mainstnd`
  end-to-end (Android + iOS), verified with real builds
- Finalized Firestore schema v1.0 (vehicles master catalog, normalized
  bike references, nested serviceSchedule/warranty conditions,
  costBenchmarks removed)
- Deployed `firestore.rules` matching v1.0 schema, verified with 34/34
  passing tests (`test/firestore_rules.test.js`)
- Manually seeded real (test) data into Firestore matching the nested
  v1.0 shape via console
- Finalized auth requirements spec: Phone/Google/Email for v1, Apple
  deferred (no paid Developer Program), client-side profile creation
  (Spark plan, no Cloud Functions)
- Built `AuthRepository`, `UserProfileRepository`, `AuthFailure`,
  Riverpod providers — `flutter analyze` clean, both platforms build
- Accidentally deleted `lib/main.dart` and `lib/firebase_options.dart`
  mid-session — recovered by regenerating `firebase_options.dart` via
  `flutterfire configure` and manually rebuilding `main.dart` with the
  auth wiring included. **No git existed, so this recovery was manual
  reconstruction, not a restore.**

**Left in this state:**
- `main.dart` currently has a placeholder `_AuthGate` screen, not real
  UI
- Google Sign-In iOS URL scheme **not yet added** — Google Sign-In
  will fail silently at runtime on iOS until this is done
  (`GoogleService-Info.plist` → `REVERSED_CLIENT_ID` → Xcode URL Types)
- No real sign-in has been tested end-to-end yet — only build/analyze
  success confirmed
- Seed script (`firestore-seed/seed.js` or wherever it currently
  lives) is still on the **old flat schema** — was not used for the
  real seeded data (that was manual console entry instead)

**Firebase console changes made this session:**
- Enabled Phone, Google, Email/Password sign-in providers
- Registered new Android + iOS apps under `com.rgclabs.mainstnd`
- Deleted old `com.example.mainstnd` app registrations and unused
  web/windows entries
- Deployed `firestore.rules` (multiple revisions — final version has
  field validation, `vehicleId` immutability, `hasOnly()` allowlisting)

**Next person should:**
- **Set up git immediately** — this is not optional, see the deletion
  incident above. First real task in Part 1.
- Add the iOS Google Sign-In URL scheme before attempting any real
  sign-in test
- Confirm which Firestore schema doc is actually canonical — multiple
  versions were produced this session (v1, v2, and a final v1.0 from
  the teammate) and it's not resolved which one file should be kept

