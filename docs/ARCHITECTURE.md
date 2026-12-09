# Architecture

This document describes how MainStnd is structured and why. It is a guide for
anyone reading or extending the code, not a design proposal.

## Design goals

1. **The app works without a network.** A rider can log a fill-up, record a
   ride, or read service history while offline. Network availability affects
   only delivery, never the local experience.
2. **There is exactly one local source of truth.** The UI reads from Drift.
   Firestore is the shared destination, not a second read cache.
3. **Feature boundaries are explicit.** Shared behaviour lives in `core/`;
   features do not reach into each other's internals.
4. **Domain rules are testable in isolation.** Calculations are pure Dart,
   with clocks and side effects injected at the edges.
5. **Failures stay visible.** A rejected write is recorded and surfaced; it is
   never silently dropped.

## Layers

```text
presentation/   widgets, screens, Riverpod providers
      │
data/           repositories, pull/push coordinators, platform adapters
      │
domain/         models, calculations, result types (pure Dart)
      │
core/           database, sync, theme, shared repositories
```

### `lib/core/`

Shared infrastructure used by more than one feature:

- `core/database/` — the Drift schema, generated code, and the database
  provider. All rider-owned tables live here.
- `core/sync/` — the outbound queue processor, backend writer, pull
  coordination primitives, watermarks, idempotency, failure classification,
  and a defense-in-depth rate limiter for automatic operations.
- `core/bikes/` — the bike repository used by fuel and rides without either
  feature importing maintenance.
- `core/firebase/` — Firebase initialisation and the deliberate disabling of
  Firestore's client cache.
- `core/firestore/` — timestamp conversion shared by models.

### `lib/features/<feature>/`

Each feature follows the same split:

```text
auth/
  data/           AuthRepository, UserProfileRepository
  domain/         AuthUser, validation, failure types, sign-out guard
  presentation/   screens, widgets, providers

fuel/
  data/           FillUpRepository, pull coordinator, OCR recognizer, restore
  domain/         FillUp, mileage calculator, fuel periods, OCR parsing
  presentation/   fuel tab, fill-up entry, history, providers

maintenance/
  data/           vehicles, service records, documents, warranty, resolution
  domain/         vehicle resolver, reminder calculator, warranty status, costs
  presentation/   dashboard-adjacent bike screens and providers

reminders/
  data/           scheduler, notification port, settings, boot entry
  domain/         desired reminders and stable ID strategy
  presentation/   settings screen

rides/
  data/           ride recorder, repository, task handler, battery exemption
  domain/         ride models and distance computation
  presentation/   recording panel, history, providers
```

## Composition root

`lib/main.dart` is the composition root. Cross-feature wiring is applied there
through Riverpod overrides, not by importing one feature from another. Examples:

- The sync queue processor is given the backend writer.
- A committed fill-up updates the bike's odometer through the bike repository.
- The bike detail screen receives Fuel and Rides tabs through builder seams.
- The dashboard receives ride-control wiring through a builder seam.

This keeps feature packages independently testable and prevents import cycles.

## Local-first write path

```text
User action
   │
   ▼
Repository ──► Drift insert/update (transactional)
   │                 │
   │                 └──► UI observes the local row immediately
   ▼
SyncQueueEntries row (entity type, id, operation, payload, retry state)
   │
   ▼
SyncQueueProcessor (single flight per owner)
   │
   ▼
BackendSyncWriter ──► POST /sync/write ──► Cloudflare Worker ──► Firestore
   │
   ├── success: mark delivered, clear queue row
   ├── retryable: keep pending, bump retry count, exponential backoff
   └── terminal: mark failed with a typed failure code
```

Properties:

- Writes use set semantics at the destination, so a retry is safe.
- The Worker owns `updatedAt`; the client never claims server time.
- Idempotency keys identify a logical operation, and the Worker stores a
  fingerprint of the operation plus payload.
- Backoff doubles from 30 seconds and caps at 30 minutes.
- Automatic pulls and reminder reconciliation pass through a rate limiter so
  abnormal repetition cannot become a read storm. Realtime listeners and
  user-initiated writes are never gated.

## Read and restore path

Reference data (`vehicles`, `serviceIntervalRules`, `warrantyRules`) is
hydrated into Drift on first launch and refreshed using each document's
`lastVerified` watermark. The comparison is inclusive (`>=`) so same-day edits
are not skipped; writes are upserts.

Rider history is pulled per bike into Drift through coordinators that reuse the
same repositories as local writes. A fresh device restores in a fixed order:

1. Reference catalogue.
2. Bike list discovered from Firestore.
3. Per-bike fill-ups, service records, documents, and rides in sorted order.

Interrupted restore resumes from persisted watermarks. Conflicting versions are
preserved in `SyncConflicts` rather than overwritten silently.

## Security boundary

- Firebase Auth issues the ID token.
- The token is held in memory only, sent as a Bearer header, and never logged
  or persisted by application code.
- HTTP redirects are disabled on the sync request.
- The Worker verifies the token signature, issuer, audience, expiry, and
  subject using Google's JWKS before touching Firestore.
- Firestore rules enforce owner scoping and field validation for every
  rider-owned collection. Reference collections are read-only to clients.

## Notifications

Reminder reconciliation compares desired reminders with currently scheduled
ones: cancel stale, schedule missing, replace moved, leave unchanged. Stable
IDs make the operation idempotent. Past-due reminders fire once and are
remembered in a deliveries table. Sign-out cancels the user's schedules before
local rows are removed. A boot receiver re-registers the headless entry point.

## Testing strategy

- Pure domain tests for mileage, reminders, warranty status, resolution, fuel
  periods, and OCR parsing.
- Repository tests against an in-memory Drift database.
- Sync tests with injected writer, token, clock, and HTTP seams.
- Widget tests for screens, forms, and navigation.
- Worker tests with Vitest and a fake Firestore, including replay and conflict
  cases.
- Firestore rules tests against the emulator.

## Known boundaries

- Android is the supported target. The iOS scaffold is present but not
  configured against the production Firebase project.
- Ride routes are stored as raw GPS points; there is no map SDK integration.
- The seed catalogue marks records as `needs_review` until verified against
  manufacturer documentation.
