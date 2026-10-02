// Auth: Firebase ID token verification with real RSA signatures.
// JWKS is served by a stub fetch; tokens are minted in-test. No stub
// credentials exist in src — every success here is a real RS256 verify.

import { describe, expect, test, vi } from 'vitest';
import { TokenVerifier, GOOGLE_JWKS_URL } from '../src/auth.js';

const PROJECT_ID = 'mainstnd-dev';
const NOW = 1_780_000_000_000;

function b64urlJson(v: unknown): string {
  return Buffer.from(JSON.stringify(v))
    .toString('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');
}

function b64urlBytes(b: Uint8Array): string {
  return Buffer.from(b).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

interface KeyMaterial {
  privateKey: CryptoKey;
  jwk: JsonWebKey & { kid: string };
  kid: string;
}

async function makeKey(kid: string): Promise<KeyMaterial> {
  const pair = await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  );
  const jwk = (await crypto.subtle.exportKey('jwk', pair.publicKey)) as JsonWebKey;
  return { privateKey: pair.privateKey, jwk: { ...jwk, kid, alg: 'RS256', use: 'sig' }, kid };
}

async function mint(
  key: KeyMaterial,
  claims: Record<string, unknown>,
  header: Record<string, unknown> = {},
): Promise<string> {
  const h = b64urlJson({ alg: 'RS256', kid: key.kid, typ: 'JWT', ...header });
  const p = b64urlJson(claims);
  const sig = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key.privateKey,
    new TextEncoder().encode(`${h}.${p}`),
  );
  return `${h}.${p}.${b64urlBytes(new Uint8Array(sig))}`;
}

function validClaims(sub = 'uid-1') {
  const nowSec = Math.floor(NOW / 1000);
  return {
    iss: `https://securetoken.google.com/${PROJECT_ID}`,
    aud: PROJECT_ID,
    sub,
    iat: nowSec - 10,
    exp: nowSec + 3600,
  };
}

/** Stub fetch serving the given keys as the Google JWKS document. */
function jwksFetch(keys: JsonWebKey[], calls: { n: number }, maxAge = 'max-age=3600') {
  return async (url: string | URL | Request): Promise<Response> => {
    calls.n++;
    expect(String(url)).toBe(GOOGLE_JWKS_URL);
    return new Response(JSON.stringify({ keys }), {
      headers: { 'Cache-Control': maxAge },
    });
  };
}

describe('authentication', () => {
  test('valid Google-signed token returns sub', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(v.verifyUid(await mint(key, validClaims()))).resolves.toBe('uid-1');
  });

  test('uid comes from verified sub only', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(v.verifyUid(await mint(key, validClaims('uid-xyz')))).resolves.toBe('uid-xyz');
  });

  test('wrong signature fails', async () => {
    const key = await makeKey('kid-a');
    const other = await makeKey('kid-a'); // same kid, different key
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(v.verifyUid(await mint(other, validClaims()))).rejects.toThrow();
  });

  test('wrong audience fails', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(
      v.verifyUid(await mint(key, { ...validClaims(), aud: 'other-project' })),
    ).rejects.toThrow();
  });

  test('wrong issuer fails', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(
      v.verifyUid(await mint(key, { ...validClaims(), iss: 'https://evil.example' })),
    ).rejects.toThrow();
  });

  test('expired token fails (exp enforced)', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    const nowSec = Math.floor(NOW / 1000);
    await expect(
      v.verifyUid(await mint(key, { ...validClaims(), exp: nowSec - 1 })),
    ).rejects.toThrow();
  });

  test('non-RS256 alg fails', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(
      v.verifyUid(await mint(key, validClaims(), { alg: 'none', kid: '' })),
    ).rejects.toThrow();
  });

  test('malformed token fails', async () => {
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(v.verifyUid('not.a.token.at.all.x')).rejects.toThrow();
    await expect(v.verifyUid('abc')).rejects.toThrow();
    expect(calls.n).toBe(0); // no key fetch for garbage
  });

  test('keys cached: one fetch for repeated verifies', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    const t = await mint(key, validClaims());
    await v.verifyUid(t);
    await v.verifyUid(t);
    expect(calls.n).toBe(1);
  });

  test('unknown kid triggers exactly one refresh, then converges', async () => {
    const oldKey = await makeKey('kid-old');
    const newKey = await makeKey('kid-new');
    const calls = { n: 0 };
    let current: JsonWebKey[] = [oldKey.jwk];
    const fetchImpl = (async (): Promise<Response> => {
      calls.n++;
      return new Response(JSON.stringify({ keys: current }), {
        headers: { 'Cache-Control': 'max-age=3600' },
      });
    }) as typeof fetch;
    const v = new TokenVerifier({ projectId: PROJECT_ID, fetchImpl, nowMs: () => NOW });
    await v.verifyUid(await mint(oldKey, validClaims())); // primes cache
    expect(calls.n).toBe(1);
    current = [newKey.jwk]; // rotation
    await expect(v.verifyUid(await mint(newKey, validClaims()))).resolves.toBe('uid-1');
    expect(calls.n).toBe(2); // exactly one refresh
  });

  test('persistently unknown kid fails closed', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(v.verifyUid(await mint(key, validClaims()))).rejects.toThrow();
  });

  test('expired cache refetches', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    let now = NOW;
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls, 'max-age=60') as typeof fetch,
      nowMs: () => now,
    });
    const t = await mint(key, validClaims());
    await v.verifyUid(t);
    expect(calls.n).toBe(1);
    now += 61_000; // cache (60s max-age) expired, token (1h) still valid
    await expect(v.verifyUid(t)).resolves.toBe('uid-1');
    expect(calls.n).toBe(2);
  });

  test('key fetch failure fails closed', async () => {
    const key = await makeKey('kid-a');
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: (async () => {
        throw new Error('down');
      }) as typeof fetch,
      nowMs: () => NOW,
    });
    await expect(v.verifyUid(await mint(key, validClaims()))).rejects.toThrow();
  });

  test('missing sub fails', async () => {
    const key = await makeKey('kid-a');
    const calls = { n: 0 };
    const v = new TokenVerifier({
      projectId: PROJECT_ID,
      fetchImpl: jwksFetch([key.jwk], calls) as typeof fetch,
      nowMs: () => NOW,
    });
    const { sub: _s, ...noSub } = validClaims();
    await expect(v.verifyUid(await mint(key, noSub))).rejects.toThrow();
  });

  test('vi smoke: suite uses real WebCrypto, no clock mocks leak', () => {
    expect(vi.isMockFunction(Date.now)).toBe(false);
  });
});

describe('worker runtime guard', () => {
  test('default fetch is an indirection, never a detached bare fetch', async () => {
    // The Workers runtime throws "Illegal invocation" for a stored bare
    // fetch reference. Pin the wrapper so it cannot be simplified away.
    const { workerFetch } = await import('../src/auth.js');
    expect(workerFetch).not.toBe(fetch);
    expect(typeof workerFetch).toBe('function');
  });
});
