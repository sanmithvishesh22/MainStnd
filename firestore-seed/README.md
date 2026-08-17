# MainStnd — Firestore Seed Script

Populates `serviceIntervalRules`, `warrantyRules`, and `costBenchmarks`
using the Firebase Admin SDK. These collections are locked to
`allow write: if false` for clients in `firestore.rules` — this script
is the legitimate way around that, the same mechanism a real admin
tool or Cloud Function would use later.

## ⚠️ Before you run this

The data in `seed-data/*.json` is **placeholder/example data**, not
verified fact. Every entry has a `sourceNote` or `disclaimerNote` field
saying so. Specifically:

- `serviceIntervalRules.json` — intervals are plausible guesses, not
  pulled from actual owner's manuals
- `warrantyRules.json` — the Bajaj 120-day figure came from our spec
  discussion, not confirmed against current Bajaj documentation;
  other brands have `paidServiceWindowDays: null` because the real
  figure is unknown, not guessed
- `costBenchmarks.json` — these match the bands from the original
  project spec, so they're at least intentional, but still worth a
  sanity check against current service pricing before launch

**This matters because of the warranty-void alert liability risk we
flagged early on** (risk register item 7) — if a user skips a service
because the app told them they had more time than they actually did,
that's a real support/trust problem. Do not ship this placeholder data
to production users. Treat this script as infrastructure — proof the
pipeline works — not as your final dataset.

## Setup

1. Firebase console → **Project settings → Service accounts** →
   **Generate new private key**. This downloads a JSON file.
2. Rename/move it to `service-account-key.json` in this folder.
   (It's gitignored — never commit it, it grants full admin access
   to your Firebase project.)
3. `npm install`

## Run

```bash
npm run seed
```

Safe to re-run — it overwrites existing documents by fixed ID rather
than creating duplicates, so once you update `seed-data/*.json` with
real verified numbers, re-running pushes the corrections.

## Updating the data later

Edit the JSON files in `seed-data/`, update the `lastVerified` /
`lastReviewed` date, replace the placeholder `sourceNote` with a real
one (e.g. "Bajaj Pulsar NS200 owner's manual, 2025 edition, page 42"),
then re-run `npm run seed`.
