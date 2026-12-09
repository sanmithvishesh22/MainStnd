# Database architecture

MainStnd has two persistence layers with distinct jobs:

- **Drift/SQLite** — the authoritative local store and the only read source for
  the UI.
- **Cloud Firestore** — the shared, multi-device destination for reference data
  and rider-owned records.

The Drift schema is defined in `lib/core/database/app_database.dart`
(schema version 17). Generated code in `app_database.g.dart` is produced by
`build_runner` and must not be edited manually.

## Local schema

### Reference catalogue

These three tables mirror the read-only Firestore reference collections.

| Table | Primary key | Purpose |
|---|---|---|
| `Vehicles` | `vehicleId` | Canonical vehicle identity: brand, model, variant, category, displacement, generation, market, verification status, source citation, `lastVerified` |
| `ServiceIntervalRules` | `vehicleId` | Cost tier, ordered service schedule, maintenance items, source citation |
| `WarrantyRules` | `brandId` | Warranty period (months/km), paid-service window, conditions, disclaimer, source citation |

`ServiceIntervalRules.serviceSchedule` and `WarrantyRules.conditions` are JSON
columns because both are nested arrays. `source` is a JSON object holding
provenance fields.

### Rider-owned data

Synced rider records (`FillUps`, `ServiceRecords`, `RiderDocuments`, `Rides`)
carry sync metadata (`pendingSync`, `updatedAt`, `authoritativeUpdatedAt`,
`retryCount`). Rider tables are single-rider by invariant; `ownerUid` lives on
the per-owner tables and on `SyncQueueEntries`, while Firestore ownership comes
from the document path.

| Table | Purpose |
|---|---|
| `RiderMetrics` | Denormalised counters used by the dashboard (`fillUpsLogged`, `servicesLogged`, `ridesLogged`) |
| `FillUps` | Fuel entries: date/timestamp, litres, odometer, full-tank and odometer-reset flags, cost, OCR confidence and raw text, photo URLs, correction metadata |
| `ServiceRecords` | Service or repair entries: type, odometer, date, cost, service number, maintenance items, workshop, notes |
| `RiderDocuments` | Insurance, PUC, and registration documents with issue/expiry dates, number, issuer, claim number, and photos |
| `Rides` | Ride session: bike, status (`recording`/`interrupted`/`finalized`), start/end, distance, denormalised point count, optional track blob |
| `RidePoints` | Raw GPS points keyed by `(rideId, sequence)`: coordinates, accuracy, altitude, provider timestamp, observation time |
| `UnresolvedBikeCaptures` | Local-only record of a legitimate rider selection that the catalogue cannot resolve; never synced |
| `ReminderSettings` | Per-owner toggles and lead times for service, insurance, PUC, and warranty coverage |
| `ReminderScheduled` | Snapshot of what the notification plugin currently has scheduled, so reconciliation is idempotent |
| `ReminderDeliveries` | Fire-once memory for reminders that were already delivered while past due |
| `SyncWatermarks` | Per-scope pull cursor (`lastTsMillis`, `lastDocId`, legacy flag) |
| `SyncConflicts` | Preserved losing version when last-write-wins discards a remote or local update |
| `SyncQueueEntries` | Durable outbound queue: entity, parent path, operation, retry count, terminal failure code, timestamps |

### Identity and ordering

- Rider-owned IDs are locally generated UUID v4 values and become the
  Firestore document IDs.
- `RidePoints` identity is `(rideId, sequence)`, where `sequence` is assigned
  by the repository in acquisition order. Ordering never depends on device
  timestamps.
- Reference data uses stable catalogue IDs (`vehicleId`, `brandId`) so repeated
  hydration is an upsert rather than a duplicate insert.

### Transactions and write barrier

Rider writes run through repository methods that keep parent and child rows
consistent (for example, a ride and its points). A rider write mutex prevents
interleaving writes during account transitions. Sign-out uses a dirty-state
guard so pending local work is not silently discarded.

## Firestore schema

```text
vehicles/{vehicleId}
  brand, model, variant, category, engineDisplacement, fuelType,
  emissionStandard, buildType, generation, productionFrom, productionTo,
  market, status, verificationStatus, source, lastVerified

serviceIntervalRules/{vehicleId}
  costTier, serviceSchedule[], source, lastVerified

warrantyRules/{brand}
  brand, warrantyPeriodMonths, warrantyPeriodKm,
  paidServiceWindowDays, conditions[], disclaimerNote, source, lastVerified

users/{uid}
  ├── bikes/{bikeId}
  ├── riderMetrics/{metricId}
  └── bikes/{bikeId}/fillUps/{fillUpId}
      bikes/{bikeId}/serviceRecords/{recordId}
      bikes/{bikeId}/documents/{documentId}
      bikes/{bikeId}/rides/{rideId}

syncOps/{idempotencyKey}
  Worker-owned replay record: logical operation identity, payload fingerprint,
  stored result
```

### Reference data rules

`firestore.rules` makes `vehicles`, `serviceIntervalRules`, and `warrantyRules`
readable to any authenticated user and writable by no client. They are
maintained through the seed tooling with the Admin SDK.

### Rider data rules

- All reads and writes require `request.auth.uid == userId`.
- Creates validate the exact allowed field set, required fields, types, and
  ranges.
- Identifiers that anchor history (`vehicleId`, `bikeId`, timestamps) are
  immutable after creation.
- Bikes are never physically deleted; selling changes `status` so history is
  preserved.
- `riderMetrics` is a narrow, owner-owned document with fixed counter fields.

### Indexes

`firestore.indexes.json` contains the composite indexes required by pull
queries. Keep it in sync with any new query shape.

## Serialisation and timestamps

- Firestore timestamps are converted in `lib/core/firestore/timestamps.dart`.
- Sync payloads use UTC and RFC 3339 formatting with an explicit `Z`.
- A legacy repair path corrects older offset-less timestamps on startup; it is
  idempotent and best-effort.
- The Worker stamps `updatedAt` server-side. Client-supplied server timestamps
  are not trusted.

## Seeding

`firestore-seed/` writes the reference collections with the Firebase Admin SDK.
Records are marked with a `verificationStatus` and a `source` object; the
shipped examples are placeholders until verified against manufacturer
documentation.

## Migration policy

- Schema changes require a Drift migration and a regenerated `app_database.g.dart`.
- Never edit generated Drift code by hand.
- Pull watermarks and queued entries must survive migrations; a migration that
  drops either breaks offline delivery or causes duplicate reads.
