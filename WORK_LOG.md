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
- Whoever picks up Part 3 next: don't re-enable mappls_gl in
  pubspec.yaml until this is resolved and fresh config files are
  in place.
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