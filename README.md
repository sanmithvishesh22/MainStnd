# MainStnd

**A local-first motorcycle ownership and maintenance companion for Android.**

MainStnd helps riders keep one accurate, offline-capable record of their
motorcycle: scheduled services, warranty coverage, documents, fuel economy,
and recorded rides. Data lives in a local SQLite database and synchronises to
Firebase when a connection is available, so the app stays usable on the road
and in service-centre basements where there is no signal.

![MainStnd home dashboard](docs/screenshots/home-dashboard.png)

---

## Table of contents

- [Problem statement](#problem-statement)
- [Key features](#key-features)
- [Screenshots](#screenshots)
- [Technology stack](#technology-stack)
- [System architecture](#system-architecture)
- [Database architecture](#database-architecture)
- [Authentication and synchronisation](#authentication-and-synchronisation)
- [Project structure](#project-structure)
- [Getting started](#getting-started)
- [Configuration](#configuration)
- [Testing](#testing)
- [Future enhancements](#future-enhancements)
- [Academic project information](#academic-project-information)

---

## Problem statement

Motorcycle owners in India typically track servicing, warranty papers,
insurance, pollution certificates, and fuel costs across paper booklets,
WhatsApp messages, and memory. The consequences are practical:

- Service intervals are missed because the owner's manual is buried in a
  drawer, and warranty coverage quietly lapses.
- Fuel economy is estimated rather than measured, hiding sudden efficiency
  drops that signal a mechanical problem.
- Documents expire without warning, and the owner finds out at a traffic stop.
- Records are locked inside whichever app or notebook was used, with no
  reliable backup when the phone is replaced.

MainStnd addresses this with a single, structured record per motorcycle. It
uses a curated vehicle catalogue to resolve the bike to its real service
schedule and warranty terms, instead of asking the rider to type generic
intervals. It computes reminders from actual odometer and date data, measures
fuel economy from consecutive fill-ups, and keeps everything available
offline.

---

## Key features

### Authentication and account
- Email/password sign-up, sign-in, and password reset.
- Google Sign-In.
- Email verification and a one-time username step.
- Owner-scoped data; sign-out is guarded so unsynced local work is not lost.

### Motorcycle garage
- Add a motorcycle by brand, model, variant, year, and engine displacement.
- Catalogue-backed autocomplete and deterministic vehicle resolution against
  the seeded Firestore vehicle catalogue.
- Multiple motorcycles, an active/default bike, and a sold-bike lifecycle that
  preserves history.
- Odometer tracking with a rolling-digit dashboard display.

### Maintenance and warranty
- Vehicle-specific service schedule loaded from reference data.
- Service logging (scheduled service or repair) with items, costs, and
  odometer.
- Reminder calculation by both distance and time, with up-to-date / due-soon /
  overdue states.
- Warranty coverage verdict from the brand's warranty rules, purchase date,
  and odometer.
- Cost-tier guidance and recorded-cost summaries.
- Document storage for insurance, PUC, and registration, with expiry reminders
  for insurance and PUC.

### Fuel tracking
- Fill-up entry with litres, cost, odometer, full/partial tank, and date.
- On-device receipt and odometer OCR using ML Kit, with manual correction.
- Mileage computed from consecutive fill-ups (partial fills supported).
- Rolling-period fuel summary: 1 month, 3 months, 6 months, 1 year, all time.
- Odometer reconciliation after a fill-up.
- Monthly and all-time fuel summary cards.

### Ride recording
- Background GPS recording through an Android foreground service.
- Five-second position sampling, durable local track storage, and recovery of
  interrupted rides.
- Finalised ride history with distance, duration, and recorded-point count,
  scoped to the selected motorcycle. Route coordinates are stored; map
  rendering is not part of the current build.

### Reminders and offline behaviour
- Local notifications for service, insurance, PUC, and warranty coverage.
- Rebooting the device does not lose scheduled reminders.
- Local-first reads and writes through Drift; network failures never block a
  save.
- Device restore: reference data, bikes, and history are pulled back on a new
  device, with watermarks, conflict handling, and idempotent outbound writes.

---

## Screenshots

| Home dashboard | Vehicle details |
|---|---|
| ![Home dashboard](docs/screenshots/home-dashboard.png) | ![Vehicle details](docs/screenshots/vehicle-details.png) |

| Fuel tracking | Rides |
|---|---|
| ![Fuel tracking](docs/screenshots/fuel-tracking.png) | ![Rides](docs/screenshots/rides.png) |

---

## Technology stack

| Layer | Technology |
|---|---|
| Application | Flutter (Dart 3.12), Material 3 |
| State management | Riverpod |
| Local database | Drift (SQLite), schema version 17 |
| Authentication | Firebase Auth (email/password, Google Sign-In) |
| Cloud data | Cloud Firestore |
| Backend | Cloudflare Workers, TypeScript |
| Backend tests | Vitest, Firebase Emulator Suite |
| OCR | Google ML Kit Text Recognition (on-device) |
| Ride tracking | `geolocator`, `flutter_foreground_task` |
| Notifications | `flutter_local_notifications`, `timezone` |
| Images and documents | `image_picker` |

---

## System architecture

MainStnd uses a feature-first Flutter architecture with a shared `core/` layer.
Each feature is split into `domain/`, `data/`, and `presentation/`.

```mermaid
flowchart TD
    UI[Flutter UI<br/>Material 3] --> RP[Riverpod providers]
    RP --> REPO[Feature repositories]
    REPO --> DB[(Drift / SQLite<br/>local source of truth)]
    REPO --> Q[Sync queue]
    Q --> BW[Backend sync writer]
    BW --> W[Cloudflare Worker<br/>POST /sync/write]
    W --> FS[(Cloud Firestore)]
    FS --> HY[Reference-data hydrator]
    FS --> PULL[Pull coordinators]
    HY --> DB
    PULL --> DB
    AUTH[Firebase Auth] --> RP
    AUTH --> BW
```

Key architectural decisions:

- **Offline-first.** Drift is the read source for the UI. A save is complete
  when it is written locally; delivery to Firestore is a separate, retryable
  step.
- **Firestore is not a cache.** Firestore's own offline persistence is
  explicitly disabled so there is exactly one authoritative local copy and one
  visible write queue.
- **Feature boundaries.** Features communicate through `core/` and
  composition-root wiring rather than importing each other directly.
- **Pure domain logic.** Mileage, reminders, warranty status, and vehicle
  resolution are pure Dart, with injected clocks where determinism matters,
  and are unit-tested without Flutter or Firebase.

---

## Database architecture

### Local database (Drift)

Schema version 17. The main tables are:

| Area | Tables |
|---|---|
| Reference catalogue | `Vehicles`, `ServiceIntervalRules`, `WarrantyRules` |
| Rider data | `RiderMetrics`, `FillUps`, `ServiceRecords`, `RiderDocuments`, `Rides`, `RidePoints` |
| Reminders | `ReminderSettings`, `ReminderScheduled`, `ReminderDeliveries` |
| Synchronisation | `SyncWatermarks`, `SyncConflicts`, `SyncQueueEntries` |
| Capture fallback | `UnresolvedBikeCaptures` |

Every rider-owned record that participates in sync carries local sync metadata
(`pendingSync`, `updatedAt`, `authoritativeUpdatedAt`, `retryCount`). Rider
tables are single-rider by invariant; ownership is carried by the document
path and by the per-owner tables (`RiderMetrics`, reminder tables). The schema
is defined in `lib/core/database/app_database.dart`; generated Drift code lives
in `app_database.g.dart` and should never be edited by hand.

### Firestore layout

```text
vehicles/{vehicleId}                  # reference catalogue (read-only)
serviceIntervalRules/{vehicleId}      # per-vehicle service schedule
warrantyRules/{brand}                 # brand warranty terms
users/{uid}
  ├── bikes/{bikeId}
  │     ├── fillUps/{fillUpId}
  │     ├── serviceRecords/{recordId}
  │     ├── documents/{documentId}
  │     └── rides/{rideId}
  └── riderMetrics/{metricId}
syncOps/{idempotencyKey}              # Worker-owned replay record
```

Security rules live in `firestore.rules`. Reference collections are
read-only to clients; rider-owned records are restricted to their owner. The
rules validate field shapes, required fields, and immutable identifiers.

A fuller treatment is in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md),
[`docs/DATABASE.md`](docs/DATABASE.md), and [`docs/SECURITY.md`](docs/SECURITY.md).

---

## Authentication and synchronisation

**Authentication.** Firebase Auth owns sessions. The rest of the app depends
on a small `AuthUser` domain type rather than Firebase types, so the UI layer
never imports `firebase_auth`. Google Sign-In is initialised explicitly at
startup. Email verification gates the signed-in experience, and the username
screen completes the profile.

**Outbound sync.** User writes are committed to Drift first and enqueued in
`SyncQueueEntries`. A processor reconstructs the entity and sends a signed
envelope to the Cloudflare Worker:

```text
POST /sync/write
Authorization: Bearer <Firebase ID token>
{
  entityType, entityId, parentPath, operation,
  payload, idempotencyKey
}
```

The Worker verifies the Firebase ID token against Google's JWKS, validates the
envelope, stamps `updatedAt` server-side, and commits the document together
with an idempotency record in one Firestore transaction. Replaying the same key
with the same payload returns the stored result; reusing a key for a different
operation returns `409`. Retries use exponential backoff (30 seconds up to 30
minutes), and terminal failures are recorded rather than retried forever.

**Inbound sync.** Reference data is hydrated using a `lastVerified` watermark.
Rider history is pulled per bike into Drift using the same repository models as
local writes, with last-write-wins resolution and conflict preservation in
`SyncConflicts`. Fresh-device restore runs in a fixed order: reference data,
then bikes, then per-bike history.

**Secrets.** The Firebase ID token stays in memory and is sent only as a
Bearer header, with redirects disabled. Service-account credentials are never
committed.

---

## Project structure

```text
MainStnd/
├── android/                    # Android host, foreground service, notifications
├── ios/                        # iOS scaffold (not the supported target)
├── assets/images/              # Launcher and sign-in artwork
├── lib/
│   ├── core/
│   │   ├── bikes/              # Bike repository seam
│   │   ├── database/           # Drift schema and generated code
│   │   ├── firebase/           # Firebase initialisation
│   │   ├── firestore/          # Timestamp conversion
│   │   ├── sync/               # Queue, pull/push, idempotency, rate limiting
│   │   └── theme/              # App theme
│   ├── features/
│   │   ├── auth/               # Sign-in, sign-up, verification, profile
│   │   ├── fuel/               # Fill-ups, mileage, OCR, fuel summaries
│   │   ├── maintenance/        # Bikes, service records, documents, warranty
│   │   ├── reminders/          # Local notification scheduling
│   │   └── rides/              # Ride recording and history
│   ├── firebase_options.dart   # FlutterFire platform configuration
│   ├── home_dashboard_screen.dart
│   └── main.dart               # Composition root
├── test/                       # 90 Dart test suites
├── firestore.rules             # Firestore security rules
├── firestore.indexes.json      # Firestore indexes
├── firestore-seed/             # Admin-SDK seed and inspection tooling
├── sync-worker/                # Cloudflare Worker and its tests
├── docs/                       # Architecture, database, and screenshots
├── analysis_options.yaml
└── pubspec.yaml
```

---

## Getting started

### Prerequisites

- Flutter `stable` with Dart `3.12.2` or newer.
- Android SDK Platform 36 and matching build-tools.
- JDK 17 or newer.
- Node.js 20 or newer (for the Worker and Firestore tooling).
- A Firebase project, or access to the existing `mainstnd` project.

### 1. Install dependencies

```bash
flutter pub get
```

### 2. Generate the Drift database code

The generated `app_database.g.dart` is committed, but regenerate it after any
schema change:

```bash
dart run build_runner build --delete-conflicting-outputs
```

### 3. Firebase configuration

Android Firebase configuration is committed:

- `android/app/google-services.json`
- `lib/firebase_options.dart` (Android entry)
- `.firebaserc` and `firebase.json`

For your own Firebase project, run:

```bash
flutterfire configure --project=<your-project-id>
```

iOS uses a separate `mainstnd-dev` project and is **not** the supported target;
`GoogleService-Info.plist` is intentionally not committed.

### 4. Run the application

```bash
flutter run
```

Build a release APK:

```bash
flutter build apk --release
```

### Android build toolchain

The Android build is pinned to a known-good toolchain. Bump these only after
validating `flutter build apk --debug` against the full Firebase dependency
set:

| Component | Version | Location |
|---|---|---|
| Android Gradle Plugin | `8.9.2` | `android/settings.gradle.kts` |
| Gradle | `8.11.1` | `android/gradle/wrapper/gradle-wrapper.properties` |
| Kotlin | `2.3.20` | `android/settings.gradle.kts` |
| `minSdk` | `24` | `android/app/build.gradle.kts` |
| `compileSdk` / `targetSdk` | Flutter defaults (currently 36) | `android/app/build.gradle.kts` |

Core-library desugaring is enabled because ML Kit and the notification stack
require it. `android/local.properties` is machine-local and untracked.

---

## Configuration

| Setting | Where | Notes |
|---|---|---|
| Firebase project | `.firebaserc`, `firebase.json`, `lib/firebase_options.dart` | Android targets `mainstnd` |
| Firestore rules | `firestore.rules` | Deploy with `firebase deploy --only firestore:rules` |
| Firestore indexes | `firestore.indexes.json` | Deploy with `firebase deploy --only firestore:indexes` |
| Sync Worker project | `sync-worker/wrangler.jsonc` | `PROJECT_ID=mainstnd` |
| Worker local secrets | `sync-worker/.dev.vars` | Copy from `.dev.vars.example`; gitignored |
| Worker endpoint | `lib/core/sync/backend_sync_writer.dart` | `t301SyncEndpoint` |
| Seed service account | `firestore-seed/service-account-key.json` | Admin SDK key; gitignored, never commit |
| Android API key restrictions | Google Cloud Console | Restrict the committed client key to the app package and signing SHA-1 |

### Firestore rules and seed data

```bash
# Deploy rules and indexes
firebase deploy --only firestore:rules,firestore:indexes

# Seed reference data (requires service-account-key.json)
cd firestore-seed
npm install
npm run seed
```

### Sync Worker

```bash
cd sync-worker
npm install
cp .dev.vars.example .dev.vars   # fill in local values
npm run typecheck
npm test
npx wrangler dev                 # local Worker
npx wrangler deploy              # deploy to Cloudflare
```

---

## Testing

### Flutter

```bash
flutter analyze
flutter test
```

The suite covers domain logic, repositories, sync behaviour, widget
interaction, and security-rule regression scenarios. At the time of writing it
contains 90 test suites and 1,311 passing tests.

### Cloudflare Worker

```bash
cd sync-worker
npm test
npm run typecheck
```

### Firestore security rules

The rules tests use the Firebase Emulator Suite on `127.0.0.1:8080`:

```bash
firebase emulators:exec --only firestore "npx vitest run test/firestore_rules.test.js"
```

### Repository hygiene

```bash
git diff --check
```

---

## Future enhancements

These are deliberately listed as **not implemented**:

- iOS support unified onto the production Firebase project.
- Phone-number (OTP) sign-in.
- A map view for recorded ride routes (the current screen shows ride metadata
  and confirms a track was recorded, but does not draw the route).
- Shareable service history export (PDF/CSV).
- Multi-device conflict resolution UI on top of the existing conflict store.
- Widgets or quick actions for logging a fill-up.

---

## Academic project information

**MainStnd** is a final-year B.Tech project by **Sanmith Vishesh**.

- GitHub: [@sanmithvishesh22](https://github.com/sanmithvishesh22)
- Application ID: `com.rgclabs.mainstnd`
- Version: `1.0.1+2`

The project was built to explore a realistic offline-first mobile
architecture: a local SQLite source of truth, a durable outbound sync queue, a
server-side write boundary with verified idempotency, and domain logic that is
testable without a device or network.

### Attribution

- Vehicle service schedules and warranty terms are derived from manufacturer
  owner's manuals and dealer documentation; seeded records carry their source
  citations.
- Flutter, Firebase, Drift, Riverpod, Google ML Kit, and Cloudflare Workers are
  used under their respective open-source or commercial licences.
- App icon and visual identity are original work for this project.
