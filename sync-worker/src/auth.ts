// Firebase ID token verification (RS256, Google JWKS, cached).
//
// Verifies the Bearer token against Google's public keys for
// securetoken@system.gserviceaccount.com, served as a JWKS document.
// Keys are cached in module memory honoring Cache-Control max-age and
// refreshed once on an unknown kid — the same cache-then-refresh
// behavior Firebase Admin SDKs use. No test-token or stub-credential
// path exists here: without a Google-signed token, verification fails.

export const GOOGLE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

const DEFAULT_MAX_AGE_MS = 60 * 60 * 1000; // 1h when no Cache-Control.

export type FetchImpl = typeof fetch;

// NOTE: never store a bare `fetch` reference — the Workers runtime throws
// "Illegal invocation" when fetch is called detached from its `this`.
// The arrow wrapper preserves the global call in production; tests inject
// their own fetchImpl and are unaffected.
export const workerFetch: FetchImpl = (input, init) => fetch(input, init);

export interface VerifierOptions {
  projectId: string;
  fetchImpl?: FetchImpl;
  nowMs?: () => number;
}

export class AuthError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'AuthError';
  }
}

interface CachedKeys {
  keys: Map<string, CryptoKey>;
  expiresAt: number;
}

function b64urlToBytes(s: string): Uint8Array<ArrayBuffer> {
  const b64 = s.replace(/-/g, '+').replace(/_/g, '/');
  const bin = atob(b64.padEnd(b64.length + ((4 - (b64.length % 4)) % 4), '='));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function parseMaxAge(header: string | null): number {
  if (!header) return DEFAULT_MAX_AGE_MS;
  const m = /max-age=(\d+)/.exec(header);
  if (!m?.[1]) return DEFAULT_MAX_AGE_MS;
  return Math.max(60_000, parseInt(m[1], 10) * 1000);
}

async function importJwkKey(jwk: JsonWebKey): Promise<CryptoKey> {
  return crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
}

/// Verifies Firebase ID tokens. Create once per isolate; the key cache
/// lives on the instance.
export class TokenVerifier {
  private cache: CachedKeys | null = null;
  private readonly projectId: string;
  private readonly fetchImpl: FetchImpl;
  private readonly nowMs: () => number;

  constructor(opts: VerifierOptions) {
    this.projectId = opts.projectId;
    this.fetchImpl = opts.fetchImpl ?? workerFetch;
    this.nowMs = opts.nowMs ?? Date.now;
  }

  /// Returns the uid (`sub`) of a valid token, else throws AuthError.
  async verifyUid(token: string): Promise<string> {
    const parts = token.split('.');
    if (parts.length !== 3 || parts.some((p) => !p)) {
      throw new AuthError('malformed token');
    }
    const [hB64, pB64, sigB64] = parts as [string, string, string];
    let header: { alg?: string; kid?: string };
    let payload: Record<string, unknown>;
    try {
      header = JSON.parse(new TextDecoder().decode(b64urlToBytes(hB64)));
      payload = JSON.parse(new TextDecoder().decode(b64urlToBytes(pB64)));
    } catch {
      throw new AuthError('malformed token');
    }
    if (header.alg !== 'RS256' || typeof header.kid !== 'string' || !header.kid) {
      throw new AuthError('unexpected token algorithm');
    }
    let key = await this.keyFor(header.kid, false);
    const signed = new TextEncoder().encode(`${hB64}.${pB64}`);
    // NOTE: the algorithm must be an explicit {name, hash} object. A bare
    // 'RSASSA-PKCS1-v1_5' string verifies in Node but throws in the Workers
    // runtime (caught below as a failed verify) — always use the object form.
    const alg = {
      name: 'RSASSA-PKCS1-v1_5',
      hash: 'SHA-256',
    };
    let ok = await crypto.subtle
      .verify(alg, key, b64urlToBytes(sigB64), signed)
      .catch(() => false);
    if (!ok) {
      // Unknown-kid rotation: one refresh, then fail closed.
      key = await this.keyFor(header.kid, true);
      ok = await crypto.subtle
        .verify(alg, key, b64urlToBytes(sigB64), signed)
        .catch(() => false);
      if (!ok) throw new AuthError('invalid signature');
    }

    const nowSec = Math.floor(this.nowMs() / 1000);
    if (payload['iss'] !== `https://securetoken.google.com/${this.projectId}`) {
      throw new AuthError('wrong issuer');
    }
    if (payload['aud'] !== this.projectId) {
      throw new AuthError('wrong audience');
    }
    if (typeof payload['exp'] !== 'number' || !(payload['exp'] > nowSec)) {
      throw new AuthError('expired token');
    }
    if (
      typeof payload['nbf'] === 'number' &&
      (payload['nbf'] as number) > nowSec
    ) {
      throw new AuthError('token not yet valid');
    }
    const sub = payload['sub'];
    if (typeof sub !== 'string' || !sub) throw new AuthError('missing sub');
    return sub;
  }

  private async keyFor(kid: string, forceRefresh: boolean): Promise<CryptoKey> {
    const now = this.nowMs();
    if (!forceRefresh && this.cache && this.cache.expiresAt > now) {
      const hit = this.cache.keys.get(kid);
      if (hit) return hit;
      // Valid cache, unknown kid: exactly one refresh (rotation).
      await this.refresh();
    } else if (!this.cache || this.cache.expiresAt <= now || forceRefresh) {
      await this.refresh();
    }
    const key = this.cache?.keys.get(kid);
    if (!key) throw new AuthError('unknown key');
    return key;
  }

  private async refresh(): Promise<void> {
    let res: Response;
    try {
      res = await this.fetchImpl(GOOGLE_JWKS_URL);
    } catch {
      throw new AuthError('key fetch failed');
    }
    if (!res.ok) throw new AuthError('key fetch failed');
    let doc: { keys?: Array<JsonWebKey & { kid?: unknown }> };
    try {
      doc = (await res.json()) as { keys?: JsonWebKey[] };
    } catch {
      throw new AuthError('key fetch failed');
    }
    if (!Array.isArray(doc.keys)) throw new AuthError('key fetch failed');
    const keys = new Map<string, CryptoKey>();
    for (const jwk of doc.keys) {
      if (typeof jwk.kid !== 'string' || !jwk.kid) continue;
      const { kid: _kid, ...keyMaterial } = jwk;
      try {
        keys.set(jwk.kid, await importJwkKey(keyMaterial));
      } catch {
        // Skip unusable entries; verification fails closed below.
      }
    }
    this.cache = {
      keys,
      expiresAt: this.nowMs() + parseMaxAge(res.headers.get('cache-control')),
    };
  }
}
