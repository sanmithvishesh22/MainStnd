// MainStnd — read-only inspector for the fillUps collection group.
//
// WHY THIS EXISTS
// The Dart model `FillUp.fromFirestore` assumes `litres` and `odometerKm`
// are always present, on the grounds that firestore.rules require them.
// That holds for client SDK writes only — the Admin SDK and the Firebase
// console bypass rules completely. So a hand-created doc can be missing
// `litres`, or spell it `liters`, and the model's unguarded
// `(data['litres'] as num)` cast then throws a raw TypeError on READ.
// This script reports what is actually stored so the model can be
// verified against reality instead of against an assumption.
//
// THIS SCRIPT WRITES NOTHING. It only calls .get().
//
// Run (from the firestore-seed directory, so its dependencies and the
// service-account key resolve normally):
//   cd firestore-seed && node tools/inspect_fillups.js

import { readFileSync } from 'node:fs';
import { initializeApp, cert } from 'firebase-admin/app';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

const serviceAccount = JSON.parse(
  readFileSync('./service-account-key.json', 'utf8')
);

initializeApp({ credential: cert(serviceAccount) });
const db = getFirestore();

// The 12 stored fields FillUp reads (id comes from doc.id, not the data).
const MODEL_FIELDS = [
  'timestamp',
  'litres',
  'odometerKm',
  'isFullTank',
  'costInr',
  'ocrConfidence',
  'wasManuallyCorrected',
  'correctedFields',
  'odometerPhotoUrl',
  'pumpMeterPhotoUrl',
  'odometerOcrRawText',
  'pumpMeterOcrRawText',
];

function describe(value) {
  if (value === null) return 'null';
  if (value instanceof Timestamp) {
    return `Timestamp(${value.toDate().toISOString()})`;
  }
  if (Array.isArray(value)) {
    return `array[${value.length}] ${JSON.stringify(value)}`;
  }
  if (typeof value === 'number') {
    return Number.isInteger(value) ? `number(int ${value})` : `number(double ${value})`;
  }
  if (typeof value === 'string') {
    return value.length > 60 ? `string(${value.length} chars)` : `string("${value}")`;
  }
  return `${typeof value}(${String(value)})`;
}

// Mirrors FillUp.fromFirestore's failure modes without needing Dart.
function predictDartOutcome(data) {
  const problems = [];

  if (!(data.timestamp instanceof Timestamp)) {
    problems.push(
      `StateError: "timestamp" is ${describe(data.timestamp)}, not a Timestamp`
    );
  }
  if (typeof data.litres !== 'number') {
    problems.push(
      `TypeError on (data['litres'] as num) — "litres" is ${describe(data.litres)}` +
        (Object.prototype.hasOwnProperty.call(data, 'liters')
          ? ` while "liters" (American spelling) IS present as ${describe(data.liters)}`
          : '')
    );
  }
  if (typeof data.odometerKm !== 'number') {
    problems.push(
      `TypeError on (data['odometerKm'] as num) — "odometerKm" is ${describe(data.odometerKm)}`
    );
  }
  if ('isFullTank' in data && typeof data.isFullTank !== 'boolean') {
    problems.push(`TypeError: "isFullTank" is ${describe(data.isFullTank)}, not bool`);
  }
  if (Array.isArray(data.correctedFields)) {
    const bad = data.correctedFields.filter((e) => typeof e !== 'string');
    if (bad.length) {
      problems.push(`TypeError: "correctedFields" has ${bad.length} non-string element(s)`);
    }
  }
  return problems;
}

// Would firestore.rules accept this payload from a CLIENT write?
function predictRulesOutcome(data) {
  const reasons = [];
  if (typeof data.litres !== 'number') reasons.push('litres is not a number');
  else if (!(data.litres > 0)) reasons.push('litres is not > 0');
  if (typeof data.odometerKm !== 'number') reasons.push('odometerKm is not a number');
  else if (!(data.odometerKm >= 0)) reasons.push('odometerKm is not >= 0');
  if ('costInr' in data && data.costInr !== null) {
    if (typeof data.costInr !== 'number') reasons.push('costInr is neither null nor a number');
    else if (!(data.costInr >= 0)) reasons.push('costInr is not >= 0');
  }
  return reasons;
}

async function main() {
  console.log(`project: ${serviceAccount.project_id}`);
  console.log('querying collection group "fillUps" (read-only)\n');

  const snap = await db.collectionGroup('fillUps').get();

  if (snap.empty) {
    console.log('RESULT: no documents found in any fillUps collection.');
    console.log(
      'If you expected docs here, check the project id above — and note that\n' +
        '`test-fillup` also appears as a path in test/firestore_rules.test.js,\n' +
        'which runs against the local emulator, not this project.'
    );
    return;
  }

  console.log(`found ${snap.size} document(s)\n`);

  let dartFailures = 0;
  let rulesFailures = 0;
  const spellingOffenders = [];

  for (const doc of snap.docs) {
    const data = doc.data();
    const keys = Object.keys(data).sort();
    console.log('-'.repeat(70));
    console.log(`path: ${doc.ref.path}`);
    console.log(`  fields (${keys.length}):`);
    for (const k of keys) {
      const known = MODEL_FIELDS.includes(k) ? '' : '   <-- NOT read by FillUp';
      console.log(`    ${k.padEnd(22)} ${describe(data[k])}${known}`);
    }

    const missing = MODEL_FIELDS.filter((f) => !(f in data));
    if (missing.length) console.log(`  absent model fields: ${missing.join(', ')}`);

    if ('liters' in data) spellingOffenders.push(doc.ref.path);

    const dartProblems = predictDartOutcome(data);
    if (dartProblems.length) {
      dartFailures++;
      console.log('  FillUp.fromFirestore WOULD THROW:');
      for (const p of dartProblems) console.log(`    - ${p}`);
    } else {
      console.log('  FillUp.fromFirestore: parses cleanly');
    }

    const ruleReasons = predictRulesOutcome(data);
    if (ruleReasons.length) {
      rulesFailures++;
      console.log(`  firestore.rules would REJECT a client write: ${ruleReasons.join('; ')}`);
    } else {
      console.log('  firestore.rules: a client write of this payload would be allowed');
    }
  }

  console.log('-'.repeat(70));
  console.log('\nSUMMARY');
  console.log(`  documents inspected:            ${snap.size}`);
  console.log(`  would crash FillUp.fromFirestore: ${dartFailures}`);
  console.log(`  would be rejected by the rules:   ${rulesFailures}`);
  if (spellingOffenders.length) {
    console.log(`\n  *** "liters" (American) found in ${spellingOffenders.length} doc(s):`);
    for (const p of spellingOffenders) console.log(`        ${p}`);
    console.log('      These bypassed the rules (console/Admin SDK write) and are');
    console.log('      read-path landmines for the app. Decide: fix or delete.');
  } else {
    console.log('  "liters" (American spelling): not present in any doc');
  }
}

main()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('FAILED:', err.message);
    process.exit(1);
  });
