---
title: "MainStnd — Part 1: Foundation, Identity & Vehicle Data"
subtitle: "One of 3 parts — see note on shared machine below before starting"
---

## Before you start — shared machine rules

This project runs on one physical laptop, shared by turns. A few rules
that apply no matter which part you're working on:

1. **Git branch per part**, always. This part's branch:
   `flow/foundation-identity`. Check it out before doing anything else.
2. **Never hand off the laptop mid-change.** Commit before you stop —
   `git commit -m "WIP: ..."` is fine if it's not finished. The next
   person needs a clean starting point, not your half-done edit.
3. **Firebase console changes are global, not per-branch or
   per-person.** If you enable an API or change a security rule here,
   it's live for everyone immediately. Note it in the shared work log
   (see below) so it's not a surprise to whoever works on Part 2 or 3
   next.
4. **`.env` and native dependency caches (CocoaPods, Gradle) are
   shared** since it's the same machine — convenient, no "works on my
   machine" drift. Still run `flutter pub get` after switching
   branches, since dependency sets can differ between them.
5. **Keep `WORK_LOG.md`** (plain text file in the repo root) noting
   who worked on what, when, and what state it's in. Substitutes for
   the context that separate people on separate machines get for free
   just by being able to see each other's screens.

---

## Why this part exists first, and separately

Everything else in the app needs to know **"who's signed in"** and
**"which vehicle is this."** This part builds and owns both answers.
Its first job is defining the *contract* that Parts 2 and 3 build
against — not the features themselves. That contract is what lets
someone start real work on Part 2 or 3 immediately, without waiting
for this part to be finished.

## Task 0 — Define the contract (do this before anything else here)

Write down, concretely:
- Every Riverpod provider this part will expose, with its type
  signature — e.g. `authStateChangesProvider: StreamProvider<User?>`,
  `vehicleResolverProvider`: a function taking
  `(brand, model, variant, displacement, year)` and returning
  `Future<String?> vehicleId`
- What each returns in the "not ready yet" case, so Parts 2 and 3 can
  build a fake/stub version that compiles and returns sensible
  placeholder data, then swap in the real thing later without
  rewriting call sites

A single markdown file with function signatures and one-line
descriptions is enough. The point is Parts 2 and 3 can start today,
coding against stubs matching this contract.

## Remaining tasks, in order

1. **Git setup** — `git init` if not already done, verify
   `.gitignore` actually matches the current project (it's grown a
   lot since it was first written), first commit.
2. **iOS URL scheme for Google Sign-In** — native Xcode config using
   the `REVERSED_CLIENT_ID` value from `GoogleService-Info.plist`
   (Runner → Info → URL Types in Xcode). Without this, Google Sign-In
   fails silently on iOS at runtime — it won't show as a build error.
3. **Test real sign-in end-to-end** — Google, then Email/Password,
   then Phone — on both platforms. After each, check the Firestore
   console directly to confirm `/users/{uid}` was actually created
   correctly, not just that the app didn't crash.
4. **Phone Auth native setup** — APNs auth key uploaded to Firebase
   console (iOS), Play Integrity API enabled (Android). Without this,
   phone auth may still work in testing via a visible reCAPTCHA
   fallback, but won't be reliable for real users.
5. **Vehicle Resolver logic** — takes user-entered
   brand/model/variant/displacement/year, matches it against
   `/vehicles`, returns the correct `vehicleId`. Needs a defined
   behavior for "no match found," not just the happy path.
6. **Update the seed script** to the v2 nested schema — it currently
   still writes the old flat structure and needs to consume what
   `convert_template_v2.py` actually produces.
7. **Sign in with Apple** — blocked on Apple Developer Program
   enrollment, which is external and not a coding task. Check status
   periodically; implement for real once unblocked. Required before
   App Store submission (Guideline 4.8, since Google Sign-In is
   offered) — not optional long-term.

## What Parts 2 and 3 need from this part

At minimum, to move from stub-based development to real integration:
the auth state provider and the vehicle resolver, both working
end-to-end. Everything else in this list can lag behind without
blocking the other two parts.

## Exit criteria

- Git initialized, clean commit history started
- All three v1 sign-in methods verified working end-to-end on both
  platforms, with `/users/{uid}` creation confirmed in console
- Vehicle Resolver returns correct matches for known test inputs, and
  handles "no match" gracefully
- Seed script runs successfully against real v2-schema data
- Contract doc exists and has been shared with whoever's working
  Parts 2 and 3
