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
