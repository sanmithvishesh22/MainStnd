# MainStnd — Work Log

Plain running log of who worked on what, when, and what state it was
left in. This exists because the project runs on one shared machine —
it substitutes for the context people on separate machines would get
for free just by seeing each other work.

**Format:** newest entries at the top. One entry per session, even if
short. Note any Firebase console changes explicitly — those are global
and won't show up in a git diff.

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
- Move to warranty-void alerts or the UCN/coupon tracker, following
  the same pattern established here (domain models + pure calculator
  + repository + providers + unit tests + debug-screen verification
  before considering it done).
- Whoever picks up Part 3 (flow/ride-fuel-maps) should know their
  branch now has an updated gps_spike_android.dart (commit 42209df)
  they may not have seen yet.
