// Firestore REST layer: service-account access tokens (SA_JSON secret,
// never in source) and atomic documents:commit writes.
//
// One commit carries exactly two writes:
//   [0] entity upsert + REQUEST_TIME transform stamping updatedAt
//   [1] syncOps/{idempotencyKey} create guarded by exists:false
// The commit is atomic: a duplicate can never create a second entity,
// and an entity is never written without its idempotency guard.

import { envelopeFingerprint, fieldsObject, type ValidEnvelope, type FirestoreValue } from './validate.js';

export type FetchImpl = typeof fetch;

/** Same detached-fetch constraint as auth.ts: never store bare `fetch`. */
const workerFetch: FetchImpl = (input, init) => fetch(input, init);

export interface FirestoreEnv {
  PROJECT_ID: string;
  FIRESTORE_DATABASE_ID?: string;
  SA_JSON?: string;
  /** Standard emulator convention: http://host:port, no auth header. */
  FIRESTORE_EMULATOR_HOST?: string;
}

export class FirestoreError extends Error {
  constructor(
    /** Firestore status string, e.g. ABORTED, FAILED_PRECONDITION. */
    public readonly status: string,
    message: string,
    public readonly httpStatus: number,
  ) {
    super(message);
    this.name = 'FirestoreError';
  }
}

/** Stored idempotency record: the winner's authoritative timestamp plus
 *  the full logical-operation identity needed to verify a replay. Records
 *  written before fingerprinting carry nulls for the newer fields (legacy
 *  integer-key path); new keys always store all fields. */
export interface IdempotencyRecord {
  updatedAt: string;
  uid: string | null;
  entityType: string | null;
  entityId: string | null;
  operation: string | null;
  entityPath: string | null;
  fingerprint: string | null;
}

function b64url(data: Uint8Array | string): string {
  const bin =
    typeof data === 'string'
      ? data
      : Array.from(data, (b) => String.fromCharCode(b)).join('');
  const b64 = typeof data === 'string' ? btoa(bin) : btoa(bin);
  return b64.replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToDer(pem: string, label: string): Uint8Array<ArrayBuffer> {
  const body = pem
    .replace(`-----BEGIN ${label}-----`, '')
    .replace(`-----END ${label}-----`, '')
    .replace(/\s+/g, '');
  const bin = atob(body);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

interface TokenCache {
  token: string;
  expiresAt: number;
}

export class FirestoreClient {
  private tokenCache: TokenCache | null = null;
  private readonly base: string;
  private readonly prefix: string;
  private readonly useEmulator: boolean;

  constructor(
    private readonly env: FirestoreEnv,
    private readonly fetchImpl: FetchImpl = workerFetch,
    private readonly nowMs: () => number = Date.now,
  ) {
    const db = env.FIRESTORE_DATABASE_ID || '(default)';
    this.prefix = `projects/${env.PROJECT_ID}/databases/${db}/documents`;
    if (env.FIRESTORE_EMULATOR_HOST) {
      this.useEmulator = true;
      this.base = `http://${env.FIRESTORE_EMULATOR_HOST}/v1/${this.prefix}`;
    } else {
      this.useEmulator = false;
      this.base = `https://firestore.googleapis.com/v1/${this.prefix}`;
    }
  }

  docName(relativePath: string): string {
    // Relative resource name: the commit/get `name` field and the GET
    // path suffix both use this form, never a full URL.
    return `${this.prefix}/${relativePath}`;
  }

  /** Commits the entity + idempotency guard atomically. Returns the
   *  authoritative updatedAt (ISO) stamped by the server. */
  async commitWrite(
    env: ValidEnvelope,
    uid: string,
    deadlineMs = 10_000,
  ): Promise<string> {
    const fields = fieldsObject(env.firestoreFields);
    const entityName = this.docName(env.docPath);
    const opsName = this.docName(`syncOps/${env.idempotencyKey}`);
    const body = {
      writes: [
        {
          update: { name: entityName, fields },
          updateMask: { fieldPaths: [...fieldsKeys(fields), 'updatedAt'] },
          updateTransforms: [
            { fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' },
          ],
        },
        {
          update: {
            name: opsName,
            fields: {
              uid: { stringValue: uid },
              entityType: { stringValue: env.entityType },
              entityId: { stringValue: env.entityId },
              operation: { stringValue: env.operation },
              entityPath: { stringValue: env.docPath },
              fingerprint: { stringValue: envelopeFingerprint(env) },
              success: { booleanValue: true },
            },
          },
          updateMask: {
            fieldPaths: ['uid', 'entityType', 'entityId', 'operation', 'entityPath', 'fingerprint', 'success', 'updatedAt'],
          },
          updateTransforms: [
            { fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' },
          ],
          currentDocument: { exists: false },
        },
      ],
    };
    // ABORTED/contention stays retryable: bounded resends with a small
    // backoff, then the caller maps the residual to 503 (Flutter retries).
    let last: FirestoreError | null = null;
    for (let attempt = 0; attempt < 4; attempt++) {
      try {
        const res = await this.rest(':commit', body, deadlineMs);
        return extractAuthoritativeTime(res);
      } catch (e) {
        if (e instanceof FirestoreError && e.status === 'ABORTED' && attempt < 3) {
          last = e;
          await new Promise((r) => setTimeout(r, 100 * (attempt + 1)));
          continue;
        }
        throw e;
      }
    }
    throw last ?? new FirestoreError('ABORTED', 'commit aborted', 409);
  }

  /** Reads the stored idempotency record. Null when never written. */
  async readIdempotency(key: string, deadlineMs = 10_000): Promise<IdempotencyRecord | null> {
    const res = await this.fetchImpl(`${this.base}/syncOps/${key}`, {
      headers: await this.headers(),
      signal: AbortSignal.timeout(deadlineMs),
    });
    if (res.status === 404) return null;
    if (!res.ok) throw await toFirestoreError(res);
    const doc = (await res.json()) as {
      fields?: Record<string, FirestoreValue>;
    };
    const ts = doc.fields?.['updatedAt']?.timestampValue;
    if (typeof ts !== 'string' || !ts) {
      throw new FirestoreError('INTERNAL', 'idempotency record corrupt', 500);
    }
    const str = (name: string): string | null => {
      const v = doc.fields?.[name]?.stringValue;
      return typeof v === 'string' ? v : null;
    };
    return {
      updatedAt: ts,
      uid: str('uid'),
      entityType: str('entityType'),
      entityId: str('entityId'),
      operation: str('operation'),
      entityPath: str('entityPath'),
      fingerprint: str('fingerprint'),
    };
  }

  private async rest(
    path: ':commit',
    body: unknown,
    deadlineMs: number,
  ): Promise<{ commitTime: string; writeResults: Array<{ transformResults?: Array<{ timestampValue?: string }> }> }> {
    const res = await this.fetchImpl(`${this.base}${path}`, {
      method: 'POST',
      headers: await this.headers(),
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(deadlineMs),
    });
    if (!res.ok) throw await toFirestoreError(res);
    return (await res.json()) as {
      commitTime: string;
      writeResults: Array<{ transformResults?: Array<{ timestampValue?: string }> }>;
    };
  }

  private async headers(): Promise<Record<string, string>> {
    const headers: Record<string, string> = { 'Content-Type': 'application/json' };
    if (!this.useEmulator) {
      headers['Authorization'] = `Bearer ${await this.accessToken()}`;
    }
    return headers;
  }

  private async accessToken(): Promise<string> {
    const now = this.nowMs();
    if (this.tokenCache && this.tokenCache.expiresAt > now + 60_000) {
      return this.tokenCache.token;
    }
    const saJson = this.env.SA_JSON;
    if (!saJson) throw new FirestoreError('UNAUTHENTICATED', 'no credentials', 500);
    let sa: { client_email?: string; private_key?: string; token_uri?: string };
    try {
      sa = JSON.parse(saJson) as typeof sa;
    } catch {
      throw new FirestoreError('UNAUTHENTICATED', 'bad credentials', 500);
    }
    if (!sa.client_email || !sa.private_key) {
      throw new FirestoreError('UNAUTHENTICATED', 'bad credentials', 500);
    }
    const iat = Math.floor(now / 1000);
    const claim = {
      iss: sa.client_email,
      scope: 'https://www.googleapis.com/auth/datastore',
      aud: sa.token_uri ?? 'https://oauth2.googleapis.com/token',
      iat,
      exp: iat + 3600,
    };
    const key = await crypto.subtle
      .importKey('pkcs8', pemToDer(sa.private_key, 'PRIVATE KEY'), {
        name: 'RSASSA-PKCS1-v1_5',
        hash: 'SHA-256',
      }, false, ['sign'])
      .catch(() => {
        throw new FirestoreError('UNAUTHENTICATED', 'bad credentials', 500);
      });
    const unsigned = `${b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${b64url(JSON.stringify(claim))}`;
    const sig = await crypto.subtle.sign(
      'RSASSA-PKCS1-v1_5',
      key,
      new TextEncoder().encode(unsigned),
    );
    const assertion = `${unsigned}.${b64url(new Uint8Array(sig))}`;
    const tokenRes = await this.fetchImpl(
      sa.token_uri ?? 'https://oauth2.googleapis.com/token',
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body:
          `grant_type=${encodeURIComponent('urn:ietf:params:oauth:grant-type:jwt-bearer')}` +
          `&assertion=${encodeURIComponent(assertion)}`,
        signal: AbortSignal.timeout(10_000),
      },
    );
    if (!tokenRes.ok) throw new FirestoreError('UNAUTHENTICATED', 'token exchange failed', 500);
    const parsed = (await tokenRes.json()) as {
      access_token?: string;
      expires_in?: number;
    };
    if (typeof parsed.access_token !== 'string' || !parsed.access_token) {
      throw new FirestoreError('UNAUTHENTICATED', 'token exchange failed', 500);
    }
    this.tokenCache = {
      token: parsed.access_token,
      expiresAt: now + (parsed.expires_in ?? 3600) * 1000,
    };
    return parsed.access_token;
  }
}

function fieldsKeys(fields: Record<string, FirestoreValue>): string[] {
  return Object.keys(fields);
}

function extractAuthoritativeTime(res: {
  commitTime: string;
  writeResults: Array<{ transformResults?: Array<{ timestampValue?: string }> }>;
}): string {
  const ts = res.writeResults?.[0]?.transformResults?.[0]?.timestampValue;
  if (typeof ts === 'string' && ts) return ts;
  if (typeof res.commitTime === 'string' && res.commitTime) return res.commitTime;
  throw new FirestoreError('INTERNAL', 'commit without timestamp', 500);
}

async function toFirestoreError(res: Response): Promise<FirestoreError> {
  let status = 'UNKNOWN';
  try {
    const body = (await res.json()) as { error?: { status?: string } };
    if (typeof body.error?.status === 'string') status = body.error.status;
  } catch {
    // Non-JSON error body: keep status from the HTTP code below.
  }
  if (status === 'UNKNOWN') {
    if (res.status === 409) status = 'ABORTED';
    else if (res.status === 429) status = 'RESOURCE_EXHAUSTED';
    else if (res.status >= 500) status = 'UNAVAILABLE';
  }
  return new FirestoreError(status, `firestore ${status}`, res.status);
}
