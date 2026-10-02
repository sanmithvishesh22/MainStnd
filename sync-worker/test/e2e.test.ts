// Emulator E2E: the real handler against a real Firestore (emulator)
// for all four entity types. Auth is a stub verifier returning a fixed
// uid (module seam, not a production bypass); every Firestore call is
// genuine REST. Run: FIRESTORE_EMULATOR_HOST=127.0.0.1:8081 vitest run.
//
// The repo-rules emulator on :8080 cannot be used: fillUps/documents/
// riderMetrics/syncOps are backend-only there by design.

import { describe, expect, test } from 'vitest';
import { createHandler } from '../src/index.js';
import { UID, envelope, postRequest } from './util.js';

const HOST = process.env['FIRESTORE_EMULATOR_HOST'] ?? '';
const PROJECT_ID = process.env['E2E_PROJECT_ID'] ?? 'demo-t301';
const BASE = `http://${HOST}/v1/projects/${PROJECT_ID}/databases/(default)`;

const run = HOST ? describe : describe.skip;

async function rawGet(docPath: string): Promise<Record<string, any>> {
  const res = await fetch(`${BASE}/documents/${docPath}`);
  expect(res.status, `GET ${docPath}`).toBe(200);
  const doc = (await res.json()) as { fields?: Record<string, any> };
  return doc.fields ?? {};
}

function e2eHandler() {
  return createHandler(
    { PROJECT_ID, FIRESTORE_EMULATOR_HOST: HOST },
    { verifyUid: async () => UID },
  );
}

// Unique per run: the emulator persists across runs, so fixed keys
// would replay as duplicates.
const RUN = Date.now().toString(36);
let n = 0;
function fresh(entityType: string) {
  n++;
  const tag = `${RUN}-${n}`;
  return envelope(entityType, { entityId: `e2e-${tag}`, idempotencyKey: `e2e-k-${tag}` });
}

run('emulator E2E', () => {
  test('fill_up round-trips with server timestamps', async () => {
    const handle = e2eHandler();
    const env = fresh('fill_up');
    const res = await handle(postRequest(env));
    expect(res.status).toBe(200);
    const body = (await res.json()) as Record<string, unknown>;
    expect(body).toMatchObject({ success: true, duplicate: false });
    expect(typeof body['updatedAt']).toBe('string');

    const fields = await rawGet(`users/${UID}/bikes/bike-1/fillUps/${env['entityId']}`);
    expect(Date.parse(fields['timestamp'].timestampValue)).toBe(Date.parse('2026-09-01T08:00:00.000Z'));
    expect(fields['litres']).toEqual({ doubleValue: 10.5 });
    expect(fields['odometerKm']).toEqual({ integerValue: '5000' });
    // Server-stamped, recent, ISO.
    const stamped = Date.parse(fields['updatedAt'].timestampValue as string);
    expect(Math.abs(Date.now() - stamped)).toBeLessThan(120_000);

    const guard = await rawGet(`syncOps/${env['idempotencyKey']}`);
    expect(guard['entityPath'].stringValue).toContain(`/fillUps/${env['entityId']}`);
    expect(guard['updatedAt'].timestampValue).toBe(body['updatedAt']);
  });

  test('service_record stores serviceDate as timestamp', async () => {
    const handle = e2eHandler();
    const env = fresh('service_record');
    const res = await handle(postRequest(env));
    expect(res.status).toBe(200);
    const fields = await rawGet(`users/${UID}/bikes/bike-1/serviceRecords/${env['entityId']}`);
    expect(Date.parse(fields['serviceDate'].timestampValue)).toBe(Date.parse('2026-09-02T00:00:00.000Z'));
    expect(fields['serviceType']).toEqual({ stringValue: 'Oil change' });
    expect(fields['updatedAt'].timestampValue).toBeDefined();
  });

  test('document stores issueDate/expiryDate as timestamps', async () => {
    const handle = e2eHandler();
    const env = fresh('document');
    const res = await handle(postRequest(env));
    expect(res.status).toBe(200);
    const fields = await rawGet(`users/${UID}/bikes/bike-1/documents/${env['entityId']}`);
    expect(Date.parse(fields['issueDate'].timestampValue)).toBe(Date.parse('2026-01-01T00:00:00.000Z'));
    expect(Date.parse(fields['expiryDate'].timestampValue)).toBe(Date.parse('2027-01-01T00:00:00.000Z'));
    expect(fields['docNumber']).toEqual({ stringValue: 'ABC-123' });
  });

  test('rider_metrics writes without client updatedAt', async () => {
    const handle = e2eHandler();
    const env = fresh('rider_metrics');
    const res = await handle(postRequest(env));
    expect(res.status).toBe(200);
    const fields = await rawGet(`users/${UID}/riderMetrics/${env['entityId']}`);
    expect(fields['fillUpsLogged']).toEqual({ integerValue: '3' });
    expect(fields['updatedAt'].timestampValue).toBeDefined();
  });

  test('duplicate replay echoes the stored authoritative timestamp', async () => {
    const handle = e2eHandler();
    const env = fresh('fill_up');
    const first = (await (await handle(postRequest(env))).json()) as Record<string, unknown>;
    const second = (await (await handle(postRequest(env))).json()) as Record<string, unknown>;
    expect(first['duplicate']).toBe(false);
    expect(second).toEqual({ ...first, duplicate: true });
  });

  test('concurrent same-key writes converge: one winner, N-1 duplicates', async () => {
    const handle = e2eHandler();
    const env = fresh('service_record');
    const results = (await Promise.all(
      Array.from({ length: 12 }, () => handle(postRequest(structuredClone(env))).then((r) => r.json())),
    )) as Array<Record<string, unknown>>;
    expect(results.every((r) => r['success'] === true)).toBe(true);
    expect(results.filter((r) => r['duplicate'] === false)).toHaveLength(1);
    expect(results.filter((r) => r['duplicate'] === true)).toHaveLength(11);
    const stamps = new Set(results.map((r) => r['updatedAt']));
    expect(stamps.size).toBe(1); // every replay echoes the winner's stamp
  });

  test('auth/ownership still enforced on the emulator path', async () => {
    const handle = e2eHandler();
    const badAuth = createHandler(
      { PROJECT_ID, FIRESTORE_EMULATOR_HOST: HOST },
      {
        verifyUid: async () => {
          throw new Error('no');
        },
      },
    );
    // Non-AuthError from a custom verifier is a server fault, not a 401 —
    // the production verifier only ever throws AuthError.
    expect((await badAuth(postRequest(envelope('fill_up')))).status).toBe(500);
    expect(
      (await handle(postRequest(envelope('fill_up', { parentPath: 'users/other/bikes/b' })))).status,
    ).toBe(403);
  });
});
