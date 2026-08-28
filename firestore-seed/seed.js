// MainStnd — Firestore seed script (v2, seed data matches Schema v1.1)
//
// Populates the server-authoritative reference collections using the
// Firebase Admin SDK, which bypasses firestore.rules — this is the
// legitimate way to write to collections your rules lock to
// `allow write: if false` for clients.
//
// Collections seeded: vehicles, serviceIntervalRules, warrantyRules.
// costBenchmarks is NOT seeded — that collection was removed from the
// schema entirely (see mainstnd-project-status-report.md).
//
// Setup:
//   1. Firebase console -> Project settings -> Service accounts
//      -> Generate new private key
//   2. Save the downloaded JSON as `service-account-key.json` in this
//      folder (it's gitignored — never commit it)
//   3. npm install
//
// Run:
//   npm run seed
//
// Safe to re-run: uses .set() with fixed document IDs, so re-running
// overwrites existing docs with the current seed-data content rather
// than creating duplicates.

import { readFileSync } from 'node:fs';
import { initializeApp, cert } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

const serviceAccount = JSON.parse(
  readFileSync('./service-account-key.json', 'utf8')
);

initializeApp({
  credential: cert(serviceAccount),
});

const db = getFirestore();

/**
 * Seeds a collection where the document's `id` field is ONLY the doc
 * ID and must NOT be duplicated as a field inside the document — per
 * schema v1.0, this applies to `vehicles` and `serviceIntervalRules`.
 * The document ID itself is the canonical identity.
 */
async function seedCollectionStrippingId(collectionName, dataFile) {
  const items = JSON.parse(readFileSync(dataFile, 'utf8'));
  const batch = db.batch();

  for (const item of items) {
    const { id, ...fields } = item;
    const ref = db.collection(collectionName).doc(id);
    batch.set(ref, fields);
  }

  await batch.commit();
  console.log(`  ${collectionName}: wrote ${items.length} documents (id not duplicated as a field)`);
}

/**
 * Seeds warrantyRules, where `brand` DOES stay as a real field inside
 * the document (schema v1.0 lists it explicitly: "Brand name /
 * document identity") — only the generic `id` key used for the doc
 * path gets stripped, not `brand` itself.
 */
async function seedWarrantyRules(dataFile) {
  const items = JSON.parse(readFileSync(dataFile, 'utf8'));
  const batch = db.batch();

  for (const item of items) {
    const { id, ...fields } = item;
    const ref = db.collection('warrantyRules').doc(id);
    batch.set(ref, fields); // fields still includes `brand` — intentional
  }

  await batch.commit();
  console.log(`  warrantyRules: wrote ${items.length} documents (brand kept as a field)`);
}

async function main() {
  console.log('Seeding MainStnd reference collections (schema v1.1)...\n');

  await seedCollectionStrippingId('vehicles', './seed-data/vehicles.json');
  await seedCollectionStrippingId('serviceIntervalRules', './seed-data/serviceIntervalRules.json');
  await seedWarrantyRules('./seed-data/warrantyRules.json');

  console.log('\nDone.');
  console.log('\nREMINDER: verificationStatus on the seeded vehicles is set to');
  console.log('"needs_review" — this is example data (KTM 390 Duke, Bajaj Pulsar');
  console.log('NS200), not independently verified against real manuals. Replace');
  console.log('with your teammate\'s real dataset via the v2 data handoff kit');
  console.log('(mainstnd-module3-data-template-v2.xlsx + convert_template_v2.py)');
  console.log('as soon as it\'s ready — don\'t ship this placeholder data to real users.');
}

main().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
