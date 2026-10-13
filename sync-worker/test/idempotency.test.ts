// Verified idempotency: replay validation, conflict, and cross-uid behavior.
//
// The pre-fix Worker echoed the stored result for ANY reused key without
// checking identity, so a SQLite-id collision after reinstall silently
// acknowledged an unrelated operation. These tests pin the fixed contract:
// duplicate success only for a verified replay of the same logical
// operation; 409 conflict for key reuse with a different operation/payload
// (no mutation, no retryable flag so the client treats it as terminal and
// never acknowledges); 403 for cross-uid key reuse; and the deprecated
// bare-integer path preserved for pre-fix clients.

import { describe, expect, test } from 'vitest';
import { createHandler, verifyReplay, type Env } from '../src/index.js';
import { envelopeFingerprint, parseEnvelope } from '../src/validate.js';
import { UID, PROJECT_ID, envelope, fillUpPayload, postRequest } from './util.js';
import { SERVER_TIME, fakeFetch, newState } from './fake-firestore.js';

const ENV: Env = { PROJECT_ID, FIRESTORE_EMULATOR_HOST: 'fake:8080' };
const OTHER_UID = 'uid-2';

function handler(uid: string = UID) {
  const state = newState();
  const handle = createHandler(
    ENV,
    { verifyUid: async () => uid, firestoreFetch: fakeFetch(state) },
  );
  return { handle, state };
}

const OP_KEY = `${UID}:fill_up:fill-uuid-1:create`;

function opEnvelope(overrides: Record<string, unknown> = {}) {
  return envelope('fill_up', {
    entityId: 'fill-uuid-1',
    parentPath: `users/${UID}/bikes/bike-1`,
    operation: 'create',
    idempotencyKey: OP_KEY,
    ...overrides,
  });
}

function entityDocs(state: ReturnType<typeof newState>) {
  return [...state.docs.entries()].filter(([k]) => !k.includes('syncOps'));
}

describe('verified replay', () => {
  test('identical retry is a verified duplicate echoing the winner stamp', async () => {
    const { handle, state } = handler();
    const first = await handle(postRequest(opEnvelope()));
    const second = await handle(postRequest(opEnvelope()));
    expect(first.status).toBe(200);
    expect(second.status).toBe(200);
    const a = (await first.json()) as Record<string, unknown>;
    const b = (await second.json()) as Record<string, unknown>;
    expect(a).toMatchObject({ success: true, duplicate: false });
    expect(b).toEqual({ ...a, duplicate: true });
    expect(entityDocs(state)).toHaveLength(1);
  });

  test('SQLite-id reuse across installations cannot collide', async () => {
    // Two unrelated operations that would both have been row id 7 under
    // the old scheme now carry disjoint stable keys and both write.
    const { handle, state } = handler();
    const first = envelope('fill_up', {
      entityId: 'aaa-uuid-1',
      idempotencyKey: `${UID}:fill_up:aaa-uuid-1:create`,
    });
    const second = envelope('fill_up', {
      entityId: 'bbb-uuid-2',
      idempotencyKey: `${UID}:fill_up:bbb-uuid-2:create`,
    });
    expect((await handle(postRequest(first))).status).toBe(200);
    const res = await handle(postRequest(second));
    expect(res.status).toBe(200);
    expect(await res.json()).toMatchObject({ success: true, duplicate: false });
    expect(entityDocs(state)).toHaveLength(2);
  });

  test('two UIDs with otherwise identical keys cannot cross-acknowledge', async () => {
    const first = handler(UID);
    const res1 = await first.handle(postRequest(opEnvelope()));
    expect(res1.status).toBe(200);
    // Same key shape under another uid: independent namespace in practice
    // (keys embed the owner), but a replayed foreign key is rejected.
    const second = handler(OTHER_UID);
    const foreign = opEnvelope({ parentPath: `users/${OTHER_UID}/bikes/bike-1` });
    const res2 = await second.handle(postRequest(foreign));
    expect(res2.status).toBe(200);
    expect(await res2.json()).toMatchObject({ success: true, duplicate: false });
    // And the reverse: uid-2 presenting uid-1's exact envelope is a
    // path-mismatch 403 before idempotency is even reached.
    const res3 = await second.handle(postRequest(opEnvelope()));
    expect(res3.status).toBe(403);
  });

  test('cross-uid replay of an existing key is 403, never duplicate', async () => {
    const mine = handler(UID);
    expect((await mine.handle(postRequest(opEnvelope()))).status).toBe(200);
    // Forge a request that passes envelope validation for uid-2 but names
    // uid-1's key: uid is re-derived from the token, so the stored uid
    // (uid-1) mismatches the caller (uid-2) at replay time.
    const other = handler(OTHER_UID);
    const state = mine.state;
    const readHandle = createHandler(
      ENV,
      { verifyUid: async () => OTHER_UID, firestoreFetch: fakeFetch(state) },
    );
    const res = await readHandle(
      postRequest(
        envelope('fill_up', {
          entityId: 'fill-uuid-1',
          parentPath: `users/${OTHER_UID}/bikes/bike-1`,
          operation: 'create',
          idempotencyKey: OP_KEY,
        }),
      ),
    );
    // Same shared state: the key exists under uid-1, caller is uid-2.
    expect(res.status).toBe(403);
    expect(other).toBeDefined();
  });
});

describe('conflict on key reuse', () => {
  test('same key, different payload → 409 without mutating the winner', async () => {
    const { handle, state } = handler();
    expect((await handle(postRequest(opEnvelope()))).status).toBe(200);
    const loser = opEnvelope({
      payload: { ...fillUpPayload(), litres: 99.9, odometerKm: 424242 },
    });
    const res = await handle(postRequest(loser));
    expect(res.status).toBe(409);
    const body = (await res.json()) as {
      success: boolean;
      error?: Record<string, unknown>;
    };
    expect(body.success).toBe(false);
    expect(body.error?.['code']).toBe('CONFLICT');
    // No retryable flag: the Dart client maps flagless non-2xx to
    // terminal invalidArgument — never acknowledged, never blindly retried.
    expect(body.error?.['retryable']).toBeUndefined();
    // Exactly one entity, still the winner's values.
    const entities = entityDocs(state);
    expect(entities).toHaveLength(1);
    const fields = entities[0]![1].fields as Record<string, { doubleValue?: number; integerValue?: string }>;
    expect(fields['litres']).toEqual({ doubleValue: 10.5 });
  });

  test('same key, different operation → 409', async () => {
    const { handle } = handler();
    expect((await handle(postRequest(opEnvelope()))).status).toBe(200);
    const res = await handle(postRequest(opEnvelope({ operation: 'update' })));
    expect(res.status).toBe(409);
    expect(((await res.json()) as { success: boolean }).success).toBe(false);
  });

  test('same key, different entity → 409', async () => {
    const { handle } = handler();
    expect((await handle(postRequest(opEnvelope()))).status).toBe(200);
    const res = await handle(
      postRequest(opEnvelope({ entityId: 'other-uuid-9' })),
    );
    expect(res.status).toBe(409);
  });

  test('concurrent same-key same-payload converges: one winner, rest duplicates', async () => {
    const { handle, state } = handler();
    const results = (await Promise.all(
      Array.from({ length: 8 }, () =>
        handle(postRequest(structuredClone(opEnvelope()))).then((r) => r.json()),
      ),
    )) as Array<Record<string, unknown>>;
    expect(results.every((r) => r['success'] === true)).toBe(true);
    expect(results.filter((r) => r['duplicate'] === false)).toHaveLength(1);
    expect(results.filter((r) => r['duplicate'] === true)).toHaveLength(7);
    expect(entityDocs(state)).toHaveLength(1);
  });

  test('concurrent same-key different-payload: one success, rest 409, one entity', async () => {
    const { handle, state } = handler();
    const variants = Array.from({ length: 6 }, (_, i) =>
      opEnvelope({
        payload: { ...fillUpPayload(), litres: 10 + i, odometerKm: 5000 + i },
      }),
    );
    const statuses = await Promise.all(
      variants.map((v) => handle(postRequest(v)).then((r) => r.status)),
    );
    expect(statuses.filter((s) => s === 200)).toHaveLength(1);
    expect(statuses.filter((s) => s === 409)).toHaveLength(5);
    expect(entityDocs(state)).toHaveLength(1);
  });
});

describe('legacy integer keys (deprecated path)', () => {
  test('bare-integer key replays as duplicate for the same owner', async () => {
    const { handle } = handler();
    const env = envelope('fill_up', { idempotencyKey: '7' });
    expect((await handle(postRequest(env))).status).toBe(200);
    const replay = await handle(postRequest(envelope('fill_up', { idempotencyKey: '7' })));
    expect(replay.status).toBe(200);
    expect(await replay.json()).toMatchObject({
      success: true,
      updatedAt: SERVER_TIME,
      idempotencyKey: '7',
      duplicate: true,
    });
  });

  test('bare-integer key presented by another uid is 403', async () => {
    const mine = handler(UID);
    expect(
      (await mine.handle(postRequest(envelope('fill_up', { idempotencyKey: '42' })))).status,
    ).toBe(200);
    const other = createHandler(
      ENV,
      { verifyUid: async () => OTHER_UID, firestoreFetch: fakeFetch(mine.state) },
    );
    const res = await other(
      postRequest(
        envelope('fill_up', {
          entityId: 'fill_up-1',
          parentPath: `users/${OTHER_UID}/bikes/bike-1`,
          idempotencyKey: '42',
        }),
      ),
    );
    expect(res.status).toBe(403);
  });
});

describe('verifyReplay units', () => {
  test('fingerprint is stable for identical envelopes, differs on change', async () => {
    const a = parseEnvelope(opEnvelope(), UID);
    const b = parseEnvelope(opEnvelope(), UID);
    expect(envelopeFingerprint(a)).toBe(envelopeFingerprint(b));
    const c = parseEnvelope(
      opEnvelope({ payload: { ...fillUpPayload(), litres: 1.5 } }),
      UID,
    );
    expect(envelopeFingerprint(c)).not.toBe(envelopeFingerprint(a));
  });

  test('unverifiable new-key record is a conflict, never a duplicate', () => {
    const env = parseEnvelope(opEnvelope(), UID);
    expect(
      verifyReplay(
        {
          updatedAt: SERVER_TIME,
          uid: UID,
          entityType: 'fill_up',
          entityId: 'fill-uuid-1',
          operation: 'create',
          entityPath: `users/${UID}/bikes/bike-1/fillUps/fill-uuid-1`,
          fingerprint: null,
        },
        env,
        UID,
      ),
    ).toBe('conflict');
  });
});
