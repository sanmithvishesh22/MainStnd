// MainStnd T-301 production sync Worker — POST /sync/write.
//
// Atomic backend write with server-stamped updatedAt and VERIFIED idempotent
// replay: the first request commits [entity, syncOps/{key}] in one
// Firestore commit, where syncOps carries the full logical-operation
// identity (uid, entityType, entityId, operation, doc path) plus a
// server-computed payload fingerprint. A replayed key returns the stored
// result ONLY when the stored identity and fingerprint match the incoming
// request; a reused key with a different operation/payload is a 409
// conflict (never an old-result echo), and a key owned by another uid is
// 403. Bare-integer keys predate stable operation identities and stay on
// the deprecated key-match path (namespaces cannot collide: new keys
// always carry `owner:type:id:operation` segments). No debug/timing fields
// in responses.

import { AuthError, TokenVerifier } from './auth.js';
import {
  EnvelopeError,
  envelopeFingerprint,
  parseEnvelope,
  type ValidEnvelope,
} from './validate.js';
import {
  FirestoreClient,
  FirestoreError,
  type FetchImpl,
  type FirestoreEnv,
  type IdempotencyRecord,
} from './firestore.js';

export interface Env extends FirestoreEnv {
  PROJECT_ID: string;
}

const MAX_BODY_BYTES = 64 * 1024;

export interface HandlerDeps {
  /** Override the token verifier (tests). Production always verifies. */
  verifyUid?: (token: string) => Promise<string>;
  /** Fetch used for Firestore REST (tests point at the emulator). */
  firestoreFetch?: FetchImpl;
}

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

const ok = (
  updatedAt: string,
  key: string,
  duplicate: boolean,
  env: ValidEnvelope,
) =>
  json(200, {
    success: true,
    updatedAt,
    idempotencyKey: key,
    duplicate,
    entityType: env.entityType,
    entityId: env.entityId,
    operation: env.operation,
  });

const fail = (status: number, code: string, message: string) =>
  json(status, { success: false, error: { code, message } });

async function readBody(request: Request): Promise<unknown> {
  const len = request.headers.get('content-length');
  if (len !== null && Number(len) > MAX_BODY_BYTES) {
    throw new EnvelopeError('body too large', 400);
  }
  // Stream with a cap so a lying/missing Content-Length can't OOM us.
  const reader = request.body?.getReader();
  if (!reader) throw new EnvelopeError('empty body', 400);
  const chunks: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > MAX_BODY_BYTES) {
      await reader.cancel().catch(() => {});
      throw new EnvelopeError('body too large', 400);
    }
    chunks.push(value);
  }
  const merged = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) {
    merged.set(c, off);
    off += c.byteLength;
  }
  const raw = new TextDecoder().decode(merged);
  try {
    return JSON.parse(raw);
  } catch {
    throw new EnvelopeError('invalid JSON', 400);
  }
}

/** Maps a Firestore failure to the HTTP contract BackendSyncWriter reads:
 *  401 refresh-once, 400/403 terminal, 429/5xx retryable. */
function firestoreStatus(e: FirestoreError): Response {
  switch (e.status) {
    case 'FAILED_PRECONDITION':
    case 'ALREADY_EXISTS':
      // Decided by the caller (duplicate path); reaching here means the
      // guard read raced — retryable, never terminal.
      return fail(503, 'UNAVAILABLE', 'transient write conflict');
    case 'ABORTED':
      return fail(503, 'UNAVAILABLE', 'transient write conflict');
    case 'RESOURCE_EXHAUSTED':
      return fail(429, 'RESOURCE_EXHAUSTED', 'rate limited');
    case 'UNAVAILABLE':
    case 'DEADLINE_EXCEEDED':
    case 'INTERNAL':
    case 'UNKNOWN':
    case 'DATA_LOSS':
      return fail(503, 'UNAVAILABLE', 'backend unavailable');
    case 'INVALID_ARGUMENT':
      return fail(400, 'INVALID_ARGUMENT', 'rejected write');
    case 'NOT_FOUND':
      return fail(400, 'INVALID_ARGUMENT', 'rejected write');
    case 'PERMISSION_DENIED':
    case 'UNAUTHENTICATED':
      // Server-side credential/config failure: 5xx so the client treats
      // it as retryable, and no credential detail leaves the Worker.
      return fail(500, 'INTERNAL', 'backend unavailable');
    default:
      return fail(503, 'UNAVAILABLE', 'backend unavailable');
  }
}

/** Keys minted by the pre-fix client (SQLite row ids). They carry no
 *  operation identity, so stored records for them cannot be verified —
 *  they stay on the deprecated key-match path. New keys always embed
 *  `owner:type:id:operation` segments and never look like this. */
function isLegacyIntegerKey(key: string): boolean {
  return /^[0-9]+$/.test(key);
}

/** Verifies a stored idempotency record against the incoming request:
 *  - 'duplicate' — same uid, same logical operation, same payload
 *    fingerprint: safe to echo the winner's result.
 *  - 'owner-mismatch' — the key belongs to another uid: 403, never echo.
 *  - 'conflict' — same key, different operation/payload (or an
 *    unverifiable new-key record): 409, never echo, never mutate.
 *  Legacy integer keys skip verification (deprecated path) but still
 *  enforce ownership when the stored uid is known. */
export function verifyReplay(
  stored: IdempotencyRecord,
  env: ValidEnvelope,
  uid: string,
): 'duplicate' | 'owner-mismatch' | 'conflict' {
  if (isLegacyIntegerKey(env.idempotencyKey)) {
    if (stored.uid !== null && stored.uid !== uid) return 'owner-mismatch';
    return 'duplicate';
  }
  if (stored.uid !== uid) return 'owner-mismatch';
  if (
    stored.entityType !== env.entityType ||
    stored.entityId !== env.entityId ||
    stored.operation !== env.operation ||
    stored.entityPath !== env.docPath
  ) {
    return 'conflict';
  }
  if (stored.fingerprint === null) return 'conflict';
  return stored.fingerprint === envelopeFingerprint(env)
    ? 'duplicate'
    : 'conflict';
}

export function createHandler(env: Env, deps: HandlerDeps = {}) {
  const tokenVerifier = new TokenVerifier({ projectId: env.PROJECT_ID });
  const verify = deps.verifyUid ?? ((t: string) => tokenVerifier.verifyUid(t));
  const store = new FirestoreClient(env, deps.firestoreFetch);

  return async function handle(request: Request): Promise<Response> {
    const url = new URL(request.url);
    if (request.method !== 'POST' || url.pathname !== '/sync/write') {
      return fail(404, 'NOT_FOUND', 'not found');
    }

    const auth = request.headers.get('authorization');
    if (!auth || !auth.startsWith('Bearer ')) {
      return fail(401, 'UNAUTHENTICATED', 'missing credentials');
    }
    let uid: string;
    try {
      uid = await verify(auth.slice('Bearer '.length).trim());
    } catch (e) {
      if (e instanceof AuthError) return fail(401, 'UNAUTHENTICATED', 'invalid credentials');
      return fail(500, 'INTERNAL', 'backend unavailable');
    }
    if (!uid) return fail(401, 'UNAUTHENTICATED', 'invalid credentials');

    let envelope: ValidEnvelope;
    try {
      envelope = parseEnvelope(await readBody(request), uid);
    } catch (e) {
      if (e instanceof EnvelopeError) {
        if (e.message === 'body too large') {
          // Terminal for the client (non-retryable 4xx without a
          // retryable flag maps to invalidArgument).
          return fail(413, 'INVALID_ARGUMENT', 'body too large');
        }
        return fail(e.status, e.status === 403 ? 'PERMISSION_DENIED' : 'INVALID_ARGUMENT', e.message);
      }
      return fail(400, 'INVALID_ARGUMENT', 'invalid envelope');
    }

    try {
      const updatedAt = await store.commitWrite(envelope, uid);
      return ok(updatedAt, envelope.idempotencyKey, false, envelope);
    } catch (e) {
      if (e instanceof FirestoreError) {
        if (e.status === 'FAILED_PRECONDITION' || e.status === 'ALREADY_EXISTS') {
          // Guard lost the race: the winner's atomic commit is visible.
          // Verify the stored operation identity BEFORE echoing its
          // result — a reused key with a different logical operation or
          // payload is a conflict, never a duplicate success.
          try {
            const stored = await store.readIdempotency(envelope.idempotencyKey);
            if (stored) {
              const verdict = verifyReplay(stored, envelope, uid);
              if (verdict === 'duplicate') {
                return ok(stored.updatedAt, envelope.idempotencyKey, true, envelope);
              }
              if (verdict === 'owner-mismatch') {
                return fail(403, 'PERMISSION_DENIED', 'path mismatch');
              }
              // Deliberately no `retryable` flag: the client maps a
              // flagless non-2xx to terminal invalidArgument, so the
              // conflicting operation is never acknowledged and never
              // retried blindly.
              return fail(409, 'CONFLICT', 'idempotency key already used by a different operation');
            }
          } catch {
            // Read failed: fall through to retryable below.
          }
          return fail(503, 'UNAVAILABLE', 'transient write conflict');
        }
        return firestoreStatus(e);
      }
      if (e instanceof DOMException && e.name === 'TimeoutError') {
        return fail(503, 'UNAVAILABLE', 'backend unavailable');
      }
      return fail(500, 'INTERNAL', 'backend unavailable');
    }
  };
}

const handlers = new WeakMap<object, (request: Request) => Promise<Response>>();

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    let handle = handlers.get(env as object);
    if (!handle) {
      handle = createHandler(env);
      handlers.set(env as object, handle);
    }
    return handle(request);
  },
};
