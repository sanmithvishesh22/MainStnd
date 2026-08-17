// MainStnd — Firestore seed script
//
// Populates the three server-authoritative reference collections
// (serviceIntervalRules, warrantyRules, costBenchmarks) using the
// Firebase Admin SDK, which bypasses firestore.rules — this is the
// legitimate way to write to collections your rules lock to
// `allow write: if false` for clients.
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

async function seedCollection(collectionName, dataFile) {
  const items = JSON.parse(readFileSync(dataFile, 'utf8'));
  const batch = db.batch();

  for (const item of items) {
    const { id, ...fields } = item;
    const ref = db.collection(collectionName).doc(id);
    batch.set(ref, fields);
  }

  await batch.commit();
  console.log(`  ${collectionName}: wrote ${items.length} documents`);
}

async function main() {
  console.log('Seeding MainStnd reference collections...\n');

  await seedCollection('serviceIntervalRules', './seed-data/serviceIntervalRules.json');
  await seedCollection('warrantyRules', './seed-data/warrantyRules.json');
  await seedCollection('costBenchmarks', './seed-data/costBenchmarks.json');

  console.log('\nDone.');
  console.log('\nREMINDER: this data is placeholder/example data — see the');
  console.log('sourceNote field on each document. Verify against official');
  console.log('manufacturer manuals before relying on it for warranty-void');
  console.log('alerts or reminder logic (risk register item 7).');
}

main().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
