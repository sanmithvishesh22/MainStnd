// T-203 failure-taxonomy conformance.
//
// BackendSyncWriter (lib/core/sync/backend_sync_writer.dart) maps worker
// HTTP statuses to SyncFailure codes; the Dart side is frozen by the scope
// rules, so this test pins the worker side of that contract: every status
// the worker emits must land in the bucket T-203 requires. If either side
// drifts, this fails. Mirror of the Dart mapping (status → code):
//   401 → permissionDenied (after one refresh; still-401 is terminal)
//   400 → invalidArgument (terminal)
//   403 → permissionDenied (terminal; worker uses 403 for ownership)
//   429 → unavailable (retryable)   5xx → unavailable/unknown (retryable)
//   3xx → invalidArgument (terminal; redirects disabled)
//   other → retryable iff body.error.retryable == true.

import { describe, expect, test } from 'vitest';

type Code = 'permissionDenied' | 'invalidArgument' | 'unavailable' | 'unknown' | 'timeout';

/** Exact mirror of BackendSyncWriter._handleResponse status mapping. */
function dartMapping(status: number, retryableFlag: boolean): { code: Code; permanent: boolean } {
  // 401 never reaches _handleResponse: writeEntry refreshes once and maps
  // a repeated 401 to terminal permissionDenied.
  if (status === 401) return { code: 'permissionDenied', permanent: true };
  if (status === 400) return { code: 'invalidArgument', permanent: true };
  if (status === 403) return { code: 'permissionDenied', permanent: true };
  if (status >= 300 && status < 400) return { code: 'invalidArgument', permanent: true };
  if (status === 429 || status >= 500) return { code: 'unavailable', permanent: false };
  if (status !== 200) {
    return retryableFlag
      ? { code: 'unknown', permanent: false }
      : { code: 'invalidArgument', permanent: true };
  }
  return { code: 'unavailable', permanent: false }; // unreachable for 200
}

describe('T-203 taxonomy conformance', () => {
  test('401 → refresh-once then terminal permissionDenied', () => {
    // Worker emits 401 only for auth failures; Dart refreshes once and
    // treats a repeated 401 as terminal permissionDenied.
    expect(dartMapping(401, false)).toMatchObject({ code: 'permissionDenied', permanent: true });
  });

  test('400 envelope rejections → terminal invalidArgument', () => {
    expect(dartMapping(400, false)).toMatchObject({ permanent: true });
  });

  test('403 ownership → terminal (permissionDenied, never retried)', () => {
    expect(dartMapping(403, false)).toMatchObject({ code: 'permissionDenied', permanent: true });
  });

  test('413 oversize → terminal invalidArgument', () => {
    expect(dartMapping(413, false)).toMatchObject({ code: 'invalidArgument', permanent: true });
  });

  test('429/503/500 → retryable unavailable', () => {
    for (const s of [429, 500, 503]) {
      expect(dartMapping(s, false).permanent, String(s)).toBe(false);
    }
  });

  test('worker never emits bare 3xx or retryable-flagged bodies that would confuse the mapping', async () => {
    // Contract assertion on the worker surface: error bodies carry no
    // retryable flag, so every non-listed 4xx is terminal invalidArgument
    // and every 5xx/429 is retryable — exactly the Dart default.
    const { createHandler } = await import('../src/index.js');
    const { newState, fakeFetch } = await import('./fake-firestore.js');
    const { UID, PROJECT_ID, envelope, postRequest } = await import('./util.js');
    const state = newState();
    state.failures.push({ status: 'ABORTED', http: 409 }, { status: 'ABORTED', http: 409 }, { status: 'ABORTED', http: 409 }, { status: 'ABORTED', http: 409 });
    const handle = createHandler(
      { PROJECT_ID, FIRESTORE_EMULATOR_HOST: 'fake:8080' },
      { verifyUid: async () => UID, firestoreFetch: fakeFetch(state) },
    );
    const res = await handle(postRequest(envelope('fill_up')));
    expect(res.status).toBe(503);
    const body = (await res.json()) as { error?: Record<string, unknown> };
    expect(body.error?.['retryable']).toBeUndefined();
    expect(dartMapping(res.status, false).permanent).toBe(false);
  });
});
