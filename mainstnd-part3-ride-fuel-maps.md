---
title: "MainStnd — Part 3: Ride Tracking, Maps & Fuel (Modules 1 + 2)"
subtitle: "One of 3 parts — see note on shared machine below before starting"
---

## Before you start — shared machine rules

This project runs on one physical laptop, shared by turns. A few rules
that apply no matter which part you're working on:

1. **Git branch per part**, always. This part's branch:
   `flow/ride-fuel-maps`. Check it out before doing anything else.
2. **Never hand off the laptop mid-change.** Commit before you stop —
   `git commit -m "WIP: ..."` is fine if it's not finished. The next
   person needs a clean starting point, not your half-done edit.
3. **Firebase console changes are global, not per-branch or
   per-person.** If you enable an API or change a security rule here,
   it's live for everyone immediately. Note it in the shared work log
   (see below) so it's not a surprise to whoever's on Part 1 or 2 next.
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

Entirely about location, movement, and fuel — doesn't touch
maintenance/warranty data at all beyond referencing the same
`vehicleId`. This part also carries the single highest technical risk
on the whole project (GPS reliability), so it deserves focused,
uninterrupted sessions rather than being squeezed into small gaps
between other work.

**Depends on nothing from Part 2** (maintenance, logbook) — fully
independent domain.

**Depends on Part 1 for:** auth state and `vehicleId`. Same
stub-then-swap approach as Part 2 — build against Part 1's documented
interface first, don't wait for it to be fully finished.

## Tasks, in order

### 1. Mappls SDK integration spike
Time-boxed: get a map rendering and one routing API call working.
Decide between `mappls_gl` and `mappls-flutter-sdk` based on which has
better-maintained Flutter bindings — check recent commit activity and
open issues on both before committing to one.

### 2. GPS Reliability Spike
**The single highest-priority technical risk on the whole project.**
Build a minimal background-tracking prototype: foreground service +
persistent notification on Android, motion-triggered
significant-location-change on iOS. Test on **real hardware** —
specifically at least one Xiaomi/Oppo/Vivo device if accessible, not
just emulators/simulators, since the entire risk is OEM-specific
battery-killer behavior that emulators won't reproduce. Don't shortcut
this step — it's the thing everything else in this part depends on
being trustworthy.

### 3. Module 1: Ride Tracking
- Auto GPS start/stop detection — use a hybrid speed + motion
  approach, not GPS speed alone, to reduce false starts (walking with
  the bike, sitting in traffic)
- Live widget (distance/speed/time while riding)
- Route history + map replay
- Trip Planning (surfacing mechanics/fuel stops along a route) — later
  sub-feature, don't start until core ride tracking is solid and
  proven reliable

### 4. Module 2: Fuel & Mileage
- Fill-up photo capture + OCR (pump meter + odometer) — budget real
  time for accuracy tuning against India's varied pump displays and
  lighting; this isn't off-the-shelf-accurate
- A genuinely usable manual-correction fallback — treat this as
  load-bearing, not a rare edge case, at least for v1
- Mileage trend charts
- Anomaly detection (>15% km/l drop vs. rolling average), with a
  minimum-data-points guard so sparse fill-up logs don't produce false
  positives that erode user trust

## Exit criteria

- Mappls renders a map and completes one real routing call
- GPS background tracking proven reliable on real Indian-market
  Android hardware — or its specific failure modes clearly documented
  if it isn't fully solved yet
- Module 1 logs a complete, accurate ride end-to-end
- Module 2's OCR fill-up flow works with an acceptable correction rate,
  and anomaly detection doesn't fire false positives on realistic
  sparse data
