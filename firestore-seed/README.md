# MainStnd — Firestore Seed Script (v2, seed data matches Schema v1.1)

Populates `vehicles`, `serviceIntervalRules`, `warrantyRules` using
the Firebase Admin SDK. `costBenchmarks` is intentionally NOT seeded —
that collection was removed from the schema.

## ⚠️ This is example data, not verified fact

Every vehicle's `verificationStatus` is set to `needs_review`. This is
placeholder data (KTM 390 Duke, Bajaj Pulsar NS200) matching the
schema shape correctly, but not independently verified against real
owner's manuals. Replace with your teammate's real dataset via the v2
data handoff kit as soon as it's ready:
`mainstnd-module3-data-template-v2.xlsx` → `convert_template_v2.py` →
copy the output JSON into `seed-data/` → re-run this script.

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

This was verified with a local simulation of the id-stripping logic
before being handed off — confirmed `vehicles`/`serviceIntervalRules`
have no `id`/`vehicleId` field leaking into the document, and
`warrantyRules` correctly retains `brand`.
