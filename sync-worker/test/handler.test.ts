// HTTP contract: routing, 401/403/400/413/429/5xx behavior, success
// and duplicate shapes, failure classification, update support, and
// all four entity paths. Auth is a stub; Firestore is the stateful
// fake (guard semantics identical to production).

import { describe, expect, test } from 'vitest';
import { AuthError } from '../src/auth.js';
import { createHandler, type Env } from '../src/index.js';
import { UID, PROJECT_ID, envelope, postRequest } from './util.js';
import { SERVER_TIME, fakeFetch, newState } from './fake-firestore.js';

const ENV: Env = { PROJECT_ID, FIRESTORE_EMULATOR_HOST: 'fake:8080' };

function handler(
  opts: {
    uid?: string | null;
    failures?: Array<{ status: string; http: number }>;
  } = {},
) {
  const state = newState();
  if (opts.failures) state.failures.push(...opts.failures);
  const verifyUid =
    opts.uid === null
      ? async (_t: string): Promise<string> => {
          throw new AuthError('bad token');
        }
      : async (_t: string): Promise<string> => opts.uid ?? UID;
  const handle = createHandler(ENV, { verifyUid, firestoreFetch: fakeFetch(state) });
  return { handle, state };
}

describe('routing + auth', () => {
  test('only POST /sync/write is served', async () => {
    const { handle } = handler();
    expect((await handle(new Request('https://worker.test/sync/write'))).status).toBe(404);
    expect(
      (await handle(new Request('https://worker.test/other', { method: 'POST' }))).status,
    ).toBe(404);
  });

  test('missing Authorization → 401', async () => {
    const { handle } = handler();
    const res = await handle(
      new Request('https://worker.test/sync/write', {
        method: 'POST',
        body: JSON.stringify(envelope('fill_up')),
      }),
    );
    expect(res.status).toBe(401);
  });

  test('invalid token → 401 (Flutter refresh-once path)', async () => {
    const { handle } = handler({ uid: null });
    const res = await handle(postRequest(envelope('fill_up'), 'bad'));
    expect(res.status).toBe(401);
    expect(await res.json()).toEqual({
      success: false,
      error: { code: 'UNAUTHENTICATED', message: 'invalid credentials' },
    });
  });
});

describe('envelope + ownership over HTTP', () => {
  test('malformed JSON → 400', async () => {
    const { handle } = handler();
    expect((await handle(postRequest('{broken'))).status).toBe(400);
  });

  test('unknown entityType → 400; ownership mismatch → 403', async () => {
    const { handle } = handler();
    expect((await handle(postRequest(envelope('pocEntity')))).status).toBe(400);
    const res = await handle(
      postRequest(envelope('fill_up', { parentPath: 'users/other/bikes/bike-1' })),
    );
    expect(res.status).toBe(403);
    expect(await res.json()).toEqual({
      success: false,
      error: { code: 'PERMISSION_DENIED', message: 'path mismatch' },
    });
  });

  test('denylisted payload fields → 400', async () => {
    const { handle } = handler();
    for (const f of ['ownerUid', 'uid', 'updatedAt']) {
      const res = await handle(
        postRequest(envelope('fill_up', { payload: { ts: 1, [f]: 'x' } })),
      );
      expect(res.status, f).toBe(400);
    }
  });

  test('oversized body → 413 (terminal for the client)', async () => {
    const { handle } = handler();
    const big = postRequest(envelope('fill_up', { payload: { blob: 'x'.repeat(70_000) } }));
    expect((await handle(big)).status).toBe(413);
  });

  test('oversized streamed body without Content-Length → 413', async () => {
    const { handle } = handler();
    const stream = new ReadableStream({
      start(c) {
        c.enqueue(new TextEncoder().encode('{"a":"'));
        c.enqueue(new TextEncoder().encode('x'.repeat(70_000)));
        c.enqueue(new TextEncoder().encode('"}'));
        c.close();
      },
    });
    const req = new Request('https://worker.test/sync/write', {
      method: 'POST',
      headers: { Authorization: 'Bearer t', 'Content-Type': 'application/json' },
      body: stream,
      duplex: 'half',
    } as RequestInit);
    expect((await handle(req)).status).toBe(413);
  });
});

describe('success + idempotency', () => {
  test('first write: exact success shape, no debug fields', async () => {
    const { handle, state } = handler();
    const res = await handle(postRequest(envelope('fill_up')));
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      success: true,
      updatedAt: SERVER_TIME,
      idempotencyKey: 'key-fill_up-1',
      duplicate: false,
      entityType: 'fill_up',
      entityId: 'fill_up-1',
      operation: 'create',
    });
    expect(state.commitCalls).toBe(1);
  });

  test('exact duplicate replay returns stored result, duplicate:true', async () => {
    const { handle, state } = handler();
    const first = await handle(postRequest(envelope('fill_up')));
    const second = await handle(postRequest(envelope('fill_up')));
    expect(second.status).toBe(200);
    expect(await second.json()).toEqual({
      success: true,
      updatedAt: SERVER_TIME,
      idempotencyKey: 'key-fill_up-1',
      duplicate: true,
      entityType: 'fill_up',
      entityId: 'fill_up-1',
      operation: 'create',
    });
    expect(await first.json()).toMatchObject({ duplicate: false });
    // One entity write ever: winner committed once, replay only read.
    expect(state.commitCalls).toBe(2); // second attempt hit the guard
    const entities = [...state.docs.keys()].filter((k) => !k.includes('syncOps'));
    expect(entities).toHaveLength(1);
  });

  test('all four entity types write to their contracted paths', async () => {
    const expected: Record<string, string> = {
      fill_up: 'fillUps',
      service_record: 'serviceRecords',
      document: 'documents',
      rider_metrics: 'riderMetrics',
    };
    for (const [type, coll] of Object.entries(expected)) {
      const { handle, state } = handler();
      const res = await handle(postRequest(envelope(type)));
      expect(res.status, type).toBe(200);
      expect(await res.json()).toMatchObject({ success: true, duplicate: false });
      const keys = [...state.docs.keys()];
      expect(keys.some((k) => k.includes(`/${coll}/`)), type).toBe(true);
      expect(keys.some((k) => k.includes('/syncOps/')), type).toBe(true);
    }
  });

  test('update operation writes through the same atomic path', async () => {
    const { handle } = handler();
    const res = await handle(postRequest(envelope('fill_up', { operation: 'update' })));
    expect(res.status).toBe(200);
    expect(await res.json()).toMatchObject({ success: true, duplicate: false });
  });
});

describe('failure classification', () => {
  test('ABORTED then success converges (contention stays retryable in-worker)', async () => {
    const { handle } = handler({ failures: [{ status: 'ABORTED', http: 409 }] });
    const res = await handle(postRequest(envelope('fill_up')));
    expect(res.status).toBe(200);
    expect(await res.json()).toMatchObject({ duplicate: false });
  });

  test('persistent ABORTED → 503', async () => {
    const { handle } = handler({
      failures: [
        { status: 'ABORTED', http: 409 },
        { status: 'ABORTED', http: 409 },
        { status: 'ABORTED', http: 409 },
        { status: 'ABORTED', http: 409 },
      ],
    });
    expect((await handle(postRequest(envelope('fill_up')))).status).toBe(503);
  });

  test('guard race with missing record → 503 (retryable, never terminal)', async () => {
    const { handle } = handler({ failures: [{ status: 'FAILED_PRECONDITION', http: 400 }] });
    expect((await handle(postRequest(envelope('fill_up')))).status).toBe(503);
  });

  test('RESOURCE_EXHAUSTED → 429; UNAVAILABLE/INTERNAL → 503', async () => {
    for (const [status, want] of [['RESOURCE_EXHAUSTED', 429], ['UNAVAILABLE', 503], ['INTERNAL', 503]] as const) {
      const { handle } = handler({ failures: [{ status, http: status === 'RESOURCE_EXHAUSTED' ? 429 : 503 }] });
      expect((await handle(postRequest(envelope('fill_up')))).status, status).toBe(want);
    }
  });

  test('Firestore INVALID_ARGUMENT → 400; credential failure → 500 without detail', async () => {
    const bad = handler({ failures: [{ status: 'INVALID_ARGUMENT', http: 400 }] });
    expect((await bad.handle(postRequest(envelope('fill_up')))).status).toBe(400);
    for (const status of ['PERMISSION_DENIED', 'UNAUTHENTICATED']) {
      const { handle } = handler({ failures: [{ status, http: status === 'PERMISSION_DENIED' ? 403 : 401 }] });
      const res = await handle(postRequest(envelope('fill_up')));
      expect(res.status, status).toBe(500);
      expect(await res.text()).not.toContain('service_account');
    }
  });
});
