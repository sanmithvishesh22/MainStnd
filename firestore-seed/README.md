# MainStnd — Firestore Seed Script (v2, seed data matches Schema v1.1)

Populates `vehicles`, `serviceIntervalRules`, `warrantyRules` using
the Firebase Admin SDK. `costBenchmarks` is intentionally NOT seeded —
that collection was removed from the schema.

## ⚠️ This is example data, not verified fact

Every vehicle's `verificationStatus` is set to `needs_review`. This is
placeholder data (KTM 390 Duke, Bajaj Pulsar NS200) matching the
schema shape correctly, but not independently verified against real
owner's manuals. Replace it with a verified dataset matching the Firestore
schema, copy the resulting JSON into `seed-data/`, and re-run this script.

## Setup

1. Firebase console → **Project settings → Service accounts** →
   **Generate new private key**
2. Save as `service-account-key.json` in this folder (gitignored)
3. `npm install`

## Run

```bash
npm run seed
```

Safe to re-run — overwrites existing documents by fixed ID rather than
duplicating.

## Inspecting stored fill-ups

`tools/inspect_fillups.js` is a read-only inspector for the `fillUps`
collection group. It reports what is actually stored so data assumptions can be
checked against reality. It writes nothing. Run it from this directory so the
Admin SDK dependency and service-account key resolve correctly:

```bash
node tools/inspect_fillups.js
```

## Why this rewrite was necessary

The previous version of this script wrote a flat schema
(`brand`/`model`/`intervalKm` directly on `serviceIntervalRules`
keyed by `{brand}_{model}`) that no longer matches the deployed
`firestore.rules` or the real app schema. It also seeded
`costBenchmarks`, which was removed from the design.

**Key correctness details this version handles:**
- `vehicles` and `serviceIntervalRules` — the document ID (`vehicleId`)
  is NOT duplicated as a field inside the document, per schema v1.0
- `warrantyRules` — `brand` DOES stay as a real field inside the
  document (the schema explicitly lists it as
  "Brand name / document identity"), only the generic `id` key used
  for the Firestore doc path gets stripped
- `serviceIntervalRules` correctly nests `serviceSchedule[]` →
  `maintenanceItems[]`
- `warrantyRules` correctly nests `conditions[]`
- Both include a proper `source` object with citation fields

This was verified with a local simulation of the id-stripping logic:
`vehicles`/`serviceIntervalRules` have no `id`/`vehicleId` field leaking into
the document, and `warrantyRules` correctly retains `brand`.
