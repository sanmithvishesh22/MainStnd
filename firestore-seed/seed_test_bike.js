/**
 * MainStnd — seed a single test bike document.
 *
 * One-off helper, separate from the main firestore-seed/seed.js
 * pipeline (which seeds vehicles/serviceIntervalRules/warrantyRules
 * from convert_template_v2.py's output). This script exists only to
 * create a users/{uid}/bikes/{bikeId} document for manual testing —
 * e.g. verifying nextServiceReminderProvider against real Firestore
 * data via the maintenance debug screen.
 *
 * Usage:
 *   node seed_test_bike.js <test-user-email>
 *
 * ES module syntax to match this project's package.json ("type":
 * "module") — the CommonJS require() version errored out for exactly
 * that reason. Requires the same service-account-key.json used by
 * the main seed script (Admin SDK — bypasses firestore.rules
 * entirely, same as seed.js).
 */

import admin from 'firebase-admin';
import { readFileSync } from 'fs';
import { fileURLToPath } from 'url';
import path from 'path';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

const email = process.argv[2];
if (!email) {
  console.error('Usage: node seed_test_bike.js <test-user-email>');
  process.exit(1);
}

const serviceAccount = JSON.parse(
  readFileSync(path.join(__dirname, 'service-account-key.json'), 'utf8')
);

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

async function main() {
  const userRecord = await admin.auth().getUserByEmail(email);
  const uid = userRecord.uid;
  console.log(`Found user ${email} -> uid: ${uid}`);

  const db = admin.firestore();
  const bikeRef = db.collection('users').doc(uid).collection('bikes').doc();

  // Test values chosen to land as urgency: due, trigger: mileage —
  // 50km past the 1st Free Service's 500km threshold, but well
  // inside the 30-day time threshold and the overdue buffers.
  const purchaseDate = new Date();
  purchaseDate.setDate(purchaseDate.getDate() - 10); // 10 days ago

  await bikeRef.set({
    vehicleId: 'ktm_390_duke_399',
    purchaseDate: admin.firestore.Timestamp.fromDate(purchaseDate),
    currentOdometer: 550,
    registrationNumber: null,
    photoUrl: null,
    createdAt: admin.firestore.Timestamp.now(),
  });

  console.log(`Created bike document: ${bikeRef.id}`);
  console.log(`Full path: users/${uid}/bikes/${bikeRef.id}`);
  console.log(`\nPaste this bikeId into the maintenance debug screen: ${bikeRef.id}`);
}

main()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('Failed:', err);
    process.exit(1);
  });
