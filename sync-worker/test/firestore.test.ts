// FirestoreClient unit: atomic commit shape, guard semantics,
// ABORTED retry, error mapping, SA token exchange (generated key),
// idempotency reads, and deadline wiring.

import { describe, expect, test } from 'vitest';
import { FirestoreClient, FirestoreError } from '../src/firestore.js';
import { parseEnvelope } from '../src/validate.js';
import { UID, PROJECT_ID, envelope } from './util.js';
import { SERVER_TIME, fakeFetch, newState, type FakeState } from './fake-firestore.js';

const ENV = { PROJECT_ID, FIRESTORE_EMULATOR_HOST: 'fake:8080' };

function client(state: FakeState) {
  return new FirestoreClient(ENV, fakeFetch(state));
}

function fillEnv() {
  return parseEnvelope(envelope('fill_up'), UID);
}

describe('atomic commit', () => {
  test('single commit carries entity + exists:false guard', async () => {
    const state = newState();
    const updatedAt = await client(state).commitWrite(fillEnv(), UID);
    expect(updatedAt).toBe(SERVER_TIME);
    expect(state.commitCalls).toBe(1);
    const writes = state.lastCommitBody!.writes;
    expect(writes).toHaveLength(2);
    // Entity write stamps server REQUEST_TIME, never client time.
    expect(writes[0]?.updateTransforms).toEqual([
      { fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' },
    ]);
    const entityFields = writes[0]?.update?.fields as Record<string, { timestampValue?: string }>;
    expect(entityFields['updatedAt']).toBeUndefined();
    expect(entityFields['timestamp']).toEqual({ timestampValue: '2026-09-01T08:00:00.000Z' });
    expect(writes[0]?.update?.name).toContain('/documents/users/uid-1/bikes/bike-1/fillUps/fill_up-1');
    // Guard create with precondition.
    expect(writes[1]?.currentDocument).toEqual({ exists: false });
    expect(writes[1]?.update?.name).toContain('/documents/syncOps/key-fill_up-1');
  });

  test('duplicate commit fails FAILED_PRECONDITION (no second entity)', async () => {
    const state = newState();
    const c = client(state);
    await c.commitWrite(fillEnv(), UID);
    await expect(c.commitWrite(fillEnv(), UID)).rejects.toMatchObject({ status: 'FAILED_PRECONDITION' });
  });

  test('ABORTED is retried in-client and converges', async () => {
    const state = newState();
    state.failures.push({ status: 'ABORTED', http: 409 });
    const updatedAt = await client(state).commitWrite(fillEnv(), UID);
    expect(updatedAt).toBe(SERVER_TIME);
    expect(state.commitCalls).toBe(2);
  });

  test('persistent ABORTED surfaces after bounded retries', async () => {
    const state = newState();
    state.failures.push({ status: 'ABORTED', http: 409 }, { status: 'ABORTED', http: 409 }, { status: 'ABORTED', http: 409 }, { status: 'ABORTED', http: 409 });
    await expect(client(state).commitWrite(fillEnv(), UID)).rejects.toMatchObject({ status: 'ABORTED' });
    expect(state.commitCalls).toBe(4);
  });

  test('non-ABORTED errors are not retried', async () => {
    const state = newState();
    state.failures.push({ status: 'UNAVAILABLE', http: 503 });
    await expect(client(state).commitWrite(fillEnv(), UID)).rejects.toMatchObject({ status: 'UNAVAILABLE' });
    expect(state.commitCalls).toBe(1);
  });

  test('HTTP-code-only errors classify (409→ABORTED, 429, 5xx)', async () => {
    for (const [http, status] of [[409, 'ABORTED'], [429, 'RESOURCE_EXHAUSTED'], [503, 'UNAVAILABLE']] as const) {
      const fetchImpl = (async (): Promise<Response> =>
        new Response('not json', { status: http })) as typeof fetch;
      const c = new FirestoreClient(ENV, fetchImpl);
      await expect(c.commitWrite(fillEnv(), UID)).rejects.toMatchObject({ status });
    }
  });
});

describe('idempotency reads', () => {
  test('stored record returned after first write', async () => {
    const state = newState();
    const c = client(state);
    await expect(c.readIdempotency('key-fill_up-1')).resolves.toBeNull();
    await c.commitWrite(fillEnv(), UID);
    await expect(c.readIdempotency('key-fill_up-1')).resolves.toMatchObject({
      updatedAt: SERVER_TIME,
      uid: UID,
      entityType: 'fill_up',
      entityId: 'fill_up-1',
      operation: 'create',
    });
  });

  test('stored record carries a fingerprint of the written operation', async () => {
    const state = newState();
    const c = client(state);
    await c.commitWrite(fillEnv(), UID);
    const rec = await c.readIdempotency('key-fill_up-1');
    expect(typeof rec?.fingerprint).toBe('string');
    expect(rec?.fingerprint?.length).toBeGreaterThan(0);
    // Same logical operation, recomputed: identical fingerprint.
    const { envelopeFingerprint } = await import('../src/validate.js');
    const { parseEnvelope } = await import('../src/validate.js');
    const { envelope } = await import('./util.js');
    expect(rec?.fingerprint).toBe(
      envelopeFingerprint(parseEnvelope(envelope('fill_up'), UID)),
    );
  });
});

describe('deadline + emulator auth', () => {
  test('hanging Firestore call aborts on the deadline', async () => {
    const hanging = ((_u: unknown, init?: RequestInit): Promise<Response> =>
      new Promise((_res, rej) => {
        init?.signal?.addEventListener('abort', () => rej(new DOMException('aborted', 'TimeoutError')));
      })) as typeof fetch;
    const c = new FirestoreClient(ENV, hanging);
    await expect(c.commitWrite(fillEnv(), UID, 50)).rejects.toMatchObject({ name: 'TimeoutError' });
  });

  test('emulator host sends no Authorization header', async () => {
    const state = newState();
    await client(state).commitWrite(fillEnv(), UID);
    expect(state.lastHeaders?.['Authorization']).toBeUndefined();
  });
});

describe('service-account token exchange', () => {
  async function saJson(): Promise<string> {
    const pair = await crypto.subtle.generateKey(
      { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
      true,
      ['sign', 'verify'],
    );
    const der = new Uint8Array(await crypto.subtle.exportKey('pkcs8', pair.privateKey));
    let bin = '';
    for (const b of der) bin += String.fromCharCode(b);
    const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(bin)}\n-----END PRIVATE KEY-----\n`;
    return JSON.stringify({ client_email: 'test@mainstnd-dev.iam.gserviceaccount.com', private_key: pem });
  }

  test('assertion exchanged once, then cached', async () => {
    let tokenCalls = 0;
    const sa = await saJson();
    const fetchImpl = (async (url: string | URL | Request, init?: RequestInit): Promise<Response> => {
      const u = String(url);
      if (u === 'https://oauth2.googleapis.com/token') {
        tokenCalls++;
        expect(init?.body as string).toContain('grant_type=');
        return new Response(JSON.stringify({ access_token: 'ya29.test', expires_in: 3600 }), { status: 200 });
      }
      // Commit: authorized with the exchanged token.
      expect((init?.headers as Record<string, string>)['Authorization']).toBe('Bearer ya29.test');
      return new Response(
        JSON.stringify({ commitTime: SERVER_TIME, writeResults: [{ transformResults: [{ timestampValue: SERVER_TIME }] }] }),
        { status: 200 },
      );
    }) as typeof fetch;
    const c = new FirestoreClient({ PROJECT_ID, SA_JSON: sa }, fetchImpl);
    await c.commitWrite(fillEnv(), UID);
    await c.commitWrite(parseEnvelope(envelope('fill_up', { entityId: 'fill_up-2', idempotencyKey: 'key-2' }), UID), UID);
    expect(tokenCalls).toBe(1);
  });

  test('missing SA_JSON fails without network token call', async () => {
    let called = false;
    const fetchImpl = (async (): Promise<Response> => {
      called = true;
      return new Response('{}', { status: 200 });
    }) as typeof fetch;
    const c = new FirestoreClient({ PROJECT_ID }, fetchImpl);
    await expect(c.commitWrite(fillEnv(), UID)).rejects.toBeInstanceOf(FirestoreError);
    expect(called).toBe(false);
  });
});
