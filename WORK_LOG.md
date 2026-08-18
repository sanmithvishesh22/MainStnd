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
- Send the v2.1 template to the teammate for the real dataset pass.
- Once real data comes back: run convert_template_v2.py, seed
  Firestore, then start Module 3 app logic (reminders, warranty
  alerts, UCN tracker, cost-tier display).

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
