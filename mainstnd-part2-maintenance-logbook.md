---
title: "MainStnd — Part 2: Maintenance & Logbook (Modules 3 + 4)"
subtitle: "One of 3 parts — see note on shared machine below before starting"
---

## Before you start — shared machine rules

This project runs on one physical laptop, shared by turns. A few rules
that apply no matter which part you're working on:

1. **Git branch per part**, always. This part's branch:
   `flow/maintenance-logbook`. Check it out before doing anything else.
2. **Never hand off the laptop mid-change.** Commit before you stop —
   `git commit -m "WIP: ..."` is fine if it's not finished. The next
   person needs a clean starting point, not your half-done edit.
3. **Firebase console changes are global, not per-branch or
   per-person.** If you enable an API or change a security rule here,
   it's live for everyone immediately. Note it in the shared work log
   (see below) so it's not a surprise to whoever's on Part 1 or 3 next.
4. **`.env` and native dependency caches (CocoaPods, Gradle) are
   shared** since it's the same machine — convenient, no "works on my
   machine" drift. Still run `flutter pub get` after switching
   branches, since dependency sets can differ between them.
5. **Keep `WORK_LOG.md`** (plain text file in the repo root) noting
   who worked on what, when, and what state it's in. Substitutes for
   the context that separate people on separate machines get for free
   just by being able to see each other's screens.

---

## Why this part is independent

Almost entirely CRUD and display logic against Firestore data — no
GPS, no maps, no OCR, no device-specific native complexity. This is
the core differentiator of the whole project (the India-specific
warranty/service/cost modeling nothing else covers), and it can
proceed the moment Part 1's contract exists, building against stubs,
regardless of whether Part 1's real auth implementation is finished
yet.

**Depends on nothing from Part 3** (ride tracking, maps, fuel) —
fully independent domain.

**Depends on Part 1 for:** auth state (whose data is this) and
`vehicleId` (which vehicle's rules apply). Build against Part 1's
documented stub interface first; swap to the real providers once
available — don't wait for Part 1 to be fully finished.

## Tasks

### 1. Teammate's Module 3 dataset creation
Using the `mainstnd-module3-data-template-v2.xlsx` kit. This needs
zero code and can genuinely happen any time, independent of everything
else — including who's currently at the keyboard for code work.

### 2. Module 3 app logic
- **Dual-trigger reminders** (mileage OR time, whichever comes first)
  reading from `serviceIntervalRules`
- **Warranty-void alerts** against `warrantyRules`, surfacing
  `disclaimerNote` and the relevant entries from `conditions[]` —
  keep the "verify with your dealer" language visible, this is a
  legally-sensitive feature, not just a notification
- **UCN/free-service coupon tracker** — manual entry (deliberately not
  SMS-parsing, to avoid Play Store permission policy issues flagged
  earlier in the project)
- **Brand-tier cost benchmarking display** — ⚠️ **known gap:** the
  `costBenchmarks` Firestore collection was removed from the schema
  earlier in the project, but this feature is still in the original
  spec. This needs an actual decision — redesign where this data comes
  from, or consciously cut the feature for v1 — before building UI
  around data that doesn't exist. Don't assume the collection is still
  there.

### 3. Module 3 UI
Coordinate with whoever owns UI on the exact provider names/types from
Part 1's contract doc, so the UI layer isn't guessing at what's
available.

### 4. Module 4 Digital Logbook
- PDI (pre-delivery inspection) checklist template
- Photo-based service records — mind Firebase Storage costs (flagged
  as a risk early in the project); compress images on upload
- Accessory/mod install log, tracked separately from routine service
  records

## Exit criteria

- Real Module 3 dataset received from teammate and successfully seeded
  (via the updated seed script from Part 1)
- Reminders, warranty alerts, and UCN tracker working against real
  data
- Cost-benchmarking gap resolved one way or the other — not left as a
  silent assumption
- Digital Logbook — PDI checklist, photo records, accessory log all
  functional
