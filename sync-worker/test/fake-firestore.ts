// Stateful in-memory Firestore REST fake for handler/E2E-adjacent tests.
// Mirrors real guard semantics: syncOps create with exists:false fails
// FAILED_PRECONDITION once the key exists. One winner, no duplicates.

export const SERVER_TIME = '2026-09-17T04:04:17.207Z';

export interface FakeState {
  docs: Map<string, { fields: Record<string, unknown>; updateTime: string }>;
  commitCalls: number;
  lastCommitBody: { writes: Array<Record<string, any>> } | null;
  lastHeaders: Record<string, string> | null;
  failures: Array<{ status: string; http: number }>;
}

export function newState(): FakeState {
  return { docs: new Map(), commitCalls: 0, lastCommitBody: null, lastHeaders: null, failures: [] };
}

export function fakeFetch(state: FakeState) {
  return (async (url: string | URL | Request, init?: RequestInit): Promise<Response> => {
    const u = String(url);
    state.lastHeaders = (init?.headers ?? {}) as Record<string, string>;
    if (u.endsWith(':commit')) {
      state.commitCalls++;
      const queued = state.failures.shift();
      if (queued) {
        return new Response(JSON.stringify({ error: { status: queued.status } }), {
          status: queued.http,
        });
      }
      const body = JSON.parse(init?.body as string) as {
        writes: Array<{ update?: { name: string; fields: Record<string, unknown> }; currentDocument?: { exists?: boolean } }>;
      };
      state.lastCommitBody = body as FakeState['lastCommitBody'];
      const guard = body.writes[1]?.update;
      if (guard && body.writes[1]?.currentDocument?.exists === false && state.docs.has(guard.name)) {
        return new Response(JSON.stringify({ error: { status: 'FAILED_PRECONDITION' } }), { status: 400 });
      }
      for (const w of body.writes) {
        if (w.update) {
          state.docs.set(w.update.name, {
            fields: { ...w.update.fields, updatedAt: { timestampValue: SERVER_TIME } },
            updateTime: SERVER_TIME,
          });
        }
      }
      return new Response(
        JSON.stringify({
          commitTime: SERVER_TIME,
          writeResults: [{ transformResults: [{ timestampValue: SERVER_TIME }] }, {}],
        }),
        { status: 200 },
      );
    }
    // Document GET: committed docs are keyed by relative resource name;
    // strip the URL prefix to the same form.
    const key = u.includes('/v1/') ? u.slice(u.indexOf('/v1/') + 4) : u;
    const doc = state.docs.get(key);
    if (!doc) return new Response('{}', { status: 404 });
    return new Response(
      JSON.stringify({ name: key, fields: doc.fields, updateTime: doc.updateTime }),
      { status: 200 },
    );
  }) as typeof fetch;
}
