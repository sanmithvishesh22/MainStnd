# MainStnd — Module 3 Data Handoff Kit (v2)

Matches Firestore Schema v1.0 (15 Aug 2026) — the version with the
`vehicles` master catalog, nested `serviceSchedule[]`/`maintenanceItems[]`,
brand-level `warrantyRules` with `conditions[]`, and no `costBenchmarks`.

## Files

- **`mainstnd-module3-data-template-v2.xlsx`** — send this to your
  teammate. 8 sheets: Instructions, Vehicles, ServiceSchedule,
  MaintenanceItems, ServiceRulesSource, WarrantyRules,
  WarrantyConditions, ControlledValues (reference only).
- **`convert_template_v2.py`** — run this yourself once they send it
  back. Reassembles the normalized spreadsheet rows into the nested
  JSON shape Firestore expects.

## Why so many sheets

The real schema has nested arrays (a vehicle's service schedule is a
list of services, each with its own list of maintenance items; a
brand's warranty rules have a list of voiding conditions). A spreadsheet
can't represent nesting directly, so each nested level becomes its own
sheet, linked by `vehicleId` or `brand`:

```
Vehicles (1 row per vehicle)
  └─ ServiceSchedule (1 row per service, linked by vehicleId)
       └─ MaintenanceItems (1 row per item, linked by vehicleId + serviceNumber)
  └─ ServiceRulesSource (1 row per vehicle — source citation for its whole schedule)

WarrantyRules (1 row per brand)
  └─ WarrantyConditions (1 row per condition, linked by brand)
```

The conversion script does the reassembly — your teammate never has to
think about JSON nesting, just fill in rows and keep the linking IDs
spelled consistently.

## Workflow

1. Send the `.xlsx` to your teammate.
2. They fill in rows across the sheets, following the Instructions tab
   order (Vehicles first, since everything else links back to it).
3. You run:
   ```bash
   pip install openpyxl --break-system-packages   # if not already installed
   python3 convert_template_v2.py mainstnd-module3-data-template-v2.xlsx
   ```
4. If there are problems, the script lists them and writes nothing —
   including cross-sheet reference checks (e.g. a `ServiceSchedule` row
   pointing at a `vehicleId` that was never added to the `Vehicles`
   sheet gets caught, not silently dropped).
5. Once clean, it writes `vehicles.json`, `serviceIntervalRules.json`,
   `warrantyRules.json` to `output/` — copy these into your seed
   script's data folder.

## What's tested, not just written

Before shipping this, the conversion script was run against:
- The blank template (confirms built-in example rows are correctly
  skipped, not treated as real data)
- A fully filled second vehicle end-to-end (confirms services nest
  correctly under vehicles, maintenance items nest correctly under
  services — including a service with zero maintenance items, to prove
  the empty-array case works, not just the happy path)
- A deliberately broken cross-reference (a service pointing at a
  vehicleId that doesn't exist in the Vehicles sheet) — confirmed the
  script catches it and refuses to write output, rather than silently
  producing an orphaned record

## What it still doesn't catch

Same limits as before — this validates structure (required fields,
positive numbers, valid cross-references, dropdown-controlled values),
not factual accuracy. Whether a service interval or warranty term is
actually correct for a given bike is still your teammate's research to
get right, backed by a real citation in the source fields — not
something a script can verify.

# MainStnd — Module 3 Data Handoff Kit (v2.1)

Matches Firestore Schema v1.1 (17 Aug 2026) — the version with the
`vehicles` master catalog, nested `serviceSchedule[]`/`maintenanceItems[]`,
brand-level `warrantyRules` with `conditions[]`, and no standalone
`costBenchmarks` collection. Cost-tier benchmarking is back in v1
scope as of this version, but embedded — see "What's new in v2.1"
below.

## Files

- **`mainstnd-module3-data-template-v2.1.xlsx`** — send this to your
teammate. 8 sheets: Instructions, Vehicles, ServiceSchedule,
MaintenanceItems, ServiceRulesSource, WarrantyRules,
WarrantyConditions, ControlledValues (reference only).
- **`convert_template_v2.py`** — run this yourself once they send it
back. Reassembles the normalized spreadsheet rows into the nested
JSON shape Firestore expects.

## What's new in v2.1

Cost-tier benchmarking (giving an owner a rough cost estimate before a
service visit, to compare against the job sheet at the counter) was
cut from v1.0, then reinstated in a lighter-weight embedded form
rather than as its own Firestore collection:

- **`costTier`** — new column on the **Vehicles** sheet. One per
  vehicle: `economy`, `mid`, or `premium`. It's filled in here for
  convenience (alongside the rest of the vehicle row), but it doesn't
  end up in `vehicles.json` — the converter moves it into
  `serviceIntervalRules.json`, since that's where it lives per the
  schema.
- **`itemType`** — new column on the **MaintenanceItems** sheet.
  Required only when `action` is `replace` or `adjust` (26 controlled
  values total — 18 replace, 8 adjust); must be left blank for
  `inspect`/`check`/`clean`/`lubricate` rows, since those aren't
  separately priced on a typical job sheet. Full allowed-values list
  is in `ControlledValues`.
- **Actual ₹ cost ranges are not part of this kit at all.** They're
  bundled as a static constant inside the Flutter app, not stored in
  Firestore or sourced through this spreadsheet. This kit only
  collects the *classification* (which tier, which item type) — the
  real cost figures are a separate task.

If you're looking at an older copy of this kit (v2.0, no `costTier`/
`itemType` columns), it's stale — use this one.

## Why so many sheets

The real schema has nested arrays (a vehicle's service schedule is a
list of services, each with its own list of maintenance items; a
brand's warranty rules have a list of voiding conditions). A spreadsheet
can't represent nesting directly, so each nested level becomes its own
sheet, linked by `vehicleId` or `brand`:

```
Vehicles (1 row per vehicle, incl. costTier)
  └─ ServiceSchedule (1 row per service, linked by vehicleId)
       └─ MaintenanceItems (1 row per item, linked by vehicleId + serviceNumber, incl. itemType)
  └─ ServiceRulesSource (1 row per vehicle — source citation for its whole schedule)

WarrantyRules (1 row per brand)
  └─ WarrantyConditions (1 row per condition, linked by brand)
```

The conversion script does the reassembly — your teammate never has to
think about JSON nesting, just fill in rows and keep the linking IDs
spelled consistently.

## Workflow

1. Send the `.xlsx` to your teammate.
2. They fill in rows across the sheets, following the Instructions tab
order (Vehicles first, since everything else links back to it) —
including `costTier` per vehicle and `itemType` on replace/adjust rows.
3. You run:
```bash
pip install openpyxl --break-system-packages   # if not already installed
python3 convert_template_v2.py mainstnd-module3-data-template-v2.1.xlsx
```
4. If there are problems, the script lists them and writes nothing —
including cross-sheet reference checks (e.g. a `ServiceSchedule` row
pointing at a `vehicleId` that was never added to the `Vehicles`
sheet gets caught, not silently dropped), and the new `costTier`/
`itemType` checks (missing `costTier` on a vehicle, missing `itemType`
on a replace/adjust row, or a stray `itemType` on a row that shouldn't
have one).
5. Once clean, it writes `vehicles.json`, `serviceIntervalRules.json`,
`warrantyRules.json` to `output/` — copy these into your seed
script's data folder. `costTier` and `itemType` will be nested inside
`serviceIntervalRules.json`, not in a separate file.

## What's tested, not just written

Before shipping this, the conversion script was run against:
- The blank template (confirms built-in example rows are correctly
skipped, not treated as real data)
- A fully filled second vehicle end-to-end (confirms services nest
correctly under vehicles, maintenance items nest correctly under
services — including a service with zero maintenance items, to prove
the empty-array case works, not just the happy path)
- A deliberately broken cross-reference (a service pointing at a
vehicleId that doesn't exist in the Vehicles sheet) — confirmed the
script catches it and refuses to write output, rather than silently
producing an orphaned record
- (v2.1) A vehicle missing `costTier` — confirmed it's rejected with a
clear error, not silently written as `null`
- (v2.1) A `replace` row missing `itemType`, and an `inspect` row with
a stray `itemType` value — both confirmed to error out correctly

## What it still doesn't catch

Same limits as before — this validates structure (required fields,
positive numbers, valid cross-references, dropdown-controlled values),
not factual accuracy. Whether a service interval or warranty term is
actually correct for a given bike is still your teammate's research to
get right, backed by a real citation in the source fields — not
something a script can verify. The same applies to `costTier`
classification — the script confirms a value was chosen from the
controlled list, not that it's the *right* tier for that vehicle.