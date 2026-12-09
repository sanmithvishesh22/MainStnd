# Security model

This document describes the security boundaries that are implemented in the
repository. It is not a claim of formal certification.

## Authentication

- Firebase Authentication is the identity provider.
- Supported methods: email/password and Google Sign-In.
- Email verification is required before the main application is shown.
- Sessions are persisted by the Firebase SDK.
- The application depends on a plain `AuthUser` domain type; only
  `lib/features/auth/data/auth_repository.dart` imports `firebase_auth`.

## Firestore rules

`firestore.rules` is deny-by-default. It defines three zones:

1. **Reference data** — `vehicles`, `serviceIntervalRules`, `warrantyRules`
   are readable by authenticated users and writable by no client.
2. **Rider-owned data** — `users/{uid}/...` requires
   `request.auth.uid == uid` for reads and writes. Creates validate the exact
   field set, types, ranges, and required values. History anchors such as bike
   identifiers are immutable.
3. **Everything else** — denied by the catch-all rule.

Bikes are not physically deletable through the client; selling changes
`status` and preserves history.

## Backend write boundary

The Cloudflare Worker (`sync-worker/`) is the only path for queued writes in
the production configuration.

- It accepts `POST /sync/write` only.
- It requires a Firebase ID token in the `Authorization: Bearer` header.
- Token signatures are verified against Google's JWKS. Issuer, audience,
  expiry, `nbf`, and `sub` are checked.
- Redirects are disabled on the client request, so a compromised DNS response
  cannot redirect the token.
- Request bodies are limited to 64 KiB and envelopes are validated against a
  closed set of entity types and operations.
- The Worker stamps `updatedAt` server-side; client time is not authoritative.
- Writes are committed together with an idempotency record in one Firestore
  transaction. Replaying a key with the same payload returns the stored
  result; reusing a key for a different operation is rejected.

## Token handling

- The Firebase ID token is held in memory by the Firebase SDK.
- Application code never logs, stores in Drift, or includes the token in
  exception messages.
- The token is requested only when a queued write is about to be delivered.

## Secrets and configuration

### Public by design

- Firebase Android configuration (`google-services.json`,
  `lib/firebase_options.dart`). These contain a client API key, which
  identifies the Firebase project but does not grant admin access.
- The Firebase project ID and application ID.

**Required operational control:** restrict the Android API key in Google Cloud
to the `com.rgclabs.mainstnd` package and the release signing certificate.
Firestore rules, not the API key, are the data boundary.

### Never committed

- Firebase Admin service-account keys
  (`firestore-seed/service-account-key.json`).
- Worker local secrets (`sync-worker/.dev.vars`).
- iOS `GoogleService-Info.plist`.
- Any `.env` file, private key, or Mappls SDK credential.

These paths are covered by `.gitignore` and by a pre-commit hook that inspects
staged content for credential file names and secret-shaped strings.

## Local data

- Rider data is stored in the app-private SQLite database.
- Documents and photos are referenced by path/URL; the database does not store
  credentials.
- Sign-out uses a dirty-state guard so unsynced work is not silently lost.

## Historical exposure

Two Mappls SDK credential files were committed in earlier project history
(`android/app/src/debug/assets/mappls-conf.txt` and
`android/app/com.rgclabs.mainstnd.a.olf`). The credential was rotated, and the
files were removed from the current tree and are ignored. The old values remain
retrievable from Git history; history was not rewritten.

## Reporting

If you believe you have found a vulnerability, please contact the repository
owner privately rather than opening a public issue with exploit details.
