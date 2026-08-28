"""
MainStnd — Module 3 data handoff converter (v2.1)

Converts the filled-in mainstnd-module3-data-template-v2.1.xlsx into the
exact JSON shape the final v1.1 Firestore schema expects, including
reassembling normalized spreadsheet rows into nested arrays/objects:

  Vehicles sheet                      -> vehicles.json
  ServiceSchedule + MaintenanceItems  -> serviceIntervalRules.json
    + ServiceRulesSource                 (with nested serviceSchedule[]
                                           -> maintenanceItems[], a nested
                                           source{} object, and costTier
                                           — see below)
  WarrantyRules + WarrantyConditions  -> warrantyRules.json
    (with nested conditions[] and a nested source{} object)

Per schema v1.0: vehicleId and brand are NOT duplicated as fields inside
the vehicles/serviceIntervalRules documents — the document ID itself is
the identity. warrantyRules DOES keep `brand` as a field (it's listed
explicitly as "Brand name / document identity" in the schema doc).

Schema v1.1 note (cost-tier benchmarking): costTier is filled in on the
Vehicles sheet (one per vehicleId, for convenience) but is written into
serviceIntervalRules.json, not vehicles.json — that's where it lives
per the schema. itemType is read from MaintenanceItems and is required
only on rows where action is "replace" or "adjust"; it must be blank
otherwise. Actual ₹ cost ranges are NOT part of this pipeline — they're
bundled as a static constant in the Flutter app, not stored in
Firestore. See the schema addendum for the full design.

Usage:
    pip install openpyxl --break-system-packages   # if not already installed
    python3 convert_template_v2.py mainstnd-module3-data-template-v2.1.xlsx

Output: writes vehicles.json, serviceIntervalRules.json, warrantyRules.json
to ./output/
"""

import sys
import json
import re
from pathlib import Path
from datetime import datetime
from collections import defaultdict
import openpyxl

DATE_PATTERN = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def is_blank(v):
    return v is None or (isinstance(v, str) and v.strip() == "")


def as_date_str(v):
    if isinstance(v, datetime):
        return v.strftime("%Y-%m-%d")
    return str(v).strip() if v is not None else None


def read_sheet_rows(ws):
    """Read data rows starting at row 2, stopping at the first fully
    blank row (the buffer row before the legend notes)."""
    headers = [str(c.value).strip() if c.value else "" for c in ws[1]]
    rows = []
    for row in ws.iter_rows(min_row=2, values_only=True):
        if all(is_blank(v) for v in row):
            break
        rows.append(dict(zip(headers, row)))
    return rows


def is_example_row(row, keyfield="vehicleId*"):
    # Example rows are the first data row on most sheets; we detect them
    # by checking against the known example vehicleId/brand used in the
    # template. Anything else is treated as real data.
    return False  # handled per-sheet below with explicit example markers


# ---------------------------------------------------------------------
# Vehicles
# ---------------------------------------------------------------------

VEHICLE_SOURCE_FIELDS = ["sourceUrl*", "sourceTitle*", "sourceType*", "sourceVersion*", "sourceDate*", "sourcePage"]
VEHICLE_TOP_FIELDS = [
    "brand*", "model*", "variant", "category*", "engineDisplacement*", "fuelType*",
    "emissionStandard*", "buildType*", "buildTypeSourceText", "generation",
    "productionFrom", "productionTo", "market*", "status*", "manufacturerModelCode",
    "verificationStatus*",
]


def convert_vehicles(ws, errors):
    out = []
    cost_tiers = {}  # vehicleId -> costTier, handed off to serviceIntervalRules (see Section 4a, schema v1.1)
    seen_ids = set()
    for i, row in enumerate(read_sheet_rows(ws), start=2):
        label = f"Vehicles row {i}"
        vid = row.get("vehicleId*")
        if is_blank(vid):
            errors.append(f"{label}: vehicleId is required")
            continue
        vid = str(vid).strip()
        if vid == "ktm_390_duke_399" and i == 2:
            continue  # skip the built-in example row
        if vid in seen_ids:
            errors.append(f"{label}: duplicate vehicleId '{vid}' — must be unique")
            continue
        seen_ids.add(vid)

        doc = {"id": vid}
        ok = True
        for f in VEHICLE_TOP_FIELDS:
            v = row.get(f)
            required = f.endswith("*")
            key = f.rstrip("*")
            if required and is_blank(v):
                errors.append(f"{label}: '{key}' is required")
                ok = False
                continue
            doc[key] = v if not is_blank(v) else None

        # costTier (schema v1.1) is filled in on this sheet for convenience —
        # one per vehicleId, alongside the rest of the vehicle row — but it
        # is NOT a vehicles/{vehicleId} field. It belongs on
        # serviceIntervalRules/{vehicleId} (see Section 4a of the schema),
        # so it's collected here and merged in later by
        # convert_service_interval_rules, not written into `doc`.
        cost_tier = row.get("costTier*")
        if is_blank(cost_tier):
            errors.append(f"{label}: costTier is required")
            ok = False
        else:
            cost_tiers[vid] = str(cost_tier).strip()

        source = {}
        for f in VEHICLE_SOURCE_FIELDS:
            v = row.get(f)
            required = f.endswith("*")
            key = f.rstrip("*")
            if required and is_blank(v):
                errors.append(f"{label}: '{key}' is required")
                ok = False
                continue
            source[key] = as_date_str(v) if "date" in key.lower() else (v if not is_blank(v) else None)
        doc["source"] = source

        last_verified = row.get("lastVerified*")
        if is_blank(last_verified):
            errors.append(f"{label}: lastVerified is required")
            ok = False
        else:
            doc["lastVerified"] = as_date_str(last_verified)

        if ok:
            out.append(doc)
    return out, cost_tiers


# ---------------------------------------------------------------------
# Service Interval Rules (ServiceSchedule + MaintenanceItems + ServiceRulesSource)
# ---------------------------------------------------------------------

ITEMTYPE_ACTIONS = {"replace", "adjust"}  # only these actions carry a cost-lookup itemType (schema v1.1, Section 4a)

# Per Appendix A of the schema doc — itemType is only valid for its
# specific action, not interchangeably. A replace-only value on an
# adjust row (or vice versa) is exactly the "drift" itemType exists
# to prevent, so it's checked explicitly, not just presence/absence.
REPLACE_ITEM_TYPES = {
    "engineOil", "oilFilter", "airFilter", "sparkPlug", "brakePadsShoes",
    "brakeFluid", "coolant", "fuelFilter", "battery", "frontForkOil",
    "frontForkSeals", "brakeDiscDrum", "driveChain", "chainSprockets",
    "cvtBelt", "cvtRollers", "transmissionFinalDriveOil", "tyres",
}
ADJUST_ITEM_TYPES = {
    "chainTension", "valveClearance", "clutch", "throttleCable",
    "brakeLeverPedal", "idleSpeed", "wheelAlignment", "driveBeltTension",
}


def convert_service_interval_rules(schedule_ws, items_ws, source_ws, cost_tiers, errors):
    # 1. Read maintenance items, grouped by (vehicleId, serviceNumber)
    items_by_service = defaultdict(list)
    for i, row in enumerate(read_sheet_rows(items_ws), start=2):
        label = f"MaintenanceItems row {i}"
        vid = row.get("vehicleId*")
        snum = row.get("serviceNumber*")
        if vid == "ktm_390_duke_399" and i in (2, 3):
            continue  # skip built-in example rows
        if is_blank(vid) or is_blank(snum):
            errors.append(f"{label}: vehicleId and serviceNumber are required")
            continue
        item = row.get("item*")
        action = row.get("action*")
        priority = row.get("priority*")
        if is_blank(item) or is_blank(action) or is_blank(priority):
            errors.append(f"{label}: item, action, and priority are all required")
            continue
        action_str = str(action).strip()

        # itemType (schema v1.1): required when action is replace/adjust
        # (that's the only case a cost-tier lookup applies), must be blank
        # otherwise — a stray value there almost always means the wrong
        # dropdown option got picked.
        item_type = row.get("itemType")
        if action_str in ITEMTYPE_ACTIONS:
            if is_blank(item_type):
                errors.append(f"{label}: itemType is required when action is '{action_str}'")
                continue
            item_type_val = str(item_type).strip()
            valid_set = REPLACE_ITEM_TYPES if action_str == "replace" else ADJUST_ITEM_TYPES
            if item_type_val not in valid_set:
                errors.append(
                    f"{label}: itemType '{item_type_val}' is not valid for action='{action_str}' "
                    f"(expected one of: {', '.join(sorted(valid_set))})"
                )
                continue
        else:
            if not is_blank(item_type):
                errors.append(
                    f"{label}: itemType must be blank when action is '{action_str}' "
                    f"(only replace/adjust rows use itemType)"
                )
                continue
            item_type_val = None

        items_by_service[(str(vid).strip(), int(snum))].append({
            "item": str(item).strip(),
            "action": action_str,
            "itemType": item_type_val,
            "priority": str(priority).strip(),
            "notes": row.get("notes") if not is_blank(row.get("notes")) else None,
        })

    # 2. Read service schedule rows, grouped by vehicleId
    schedule_by_vehicle = defaultdict(list)
    for i, row in enumerate(read_sheet_rows(schedule_ws), start=2):
        label = f"ServiceSchedule row {i}"
        vid = row.get("vehicleId*")
        if vid == "ktm_390_duke_399" and i in (2, 3):
            continue  # skip built-in example rows
        if is_blank(vid):
            errors.append(f"{label}: vehicleId is required")
            continue
        vid = str(vid).strip()
        snum = row.get("serviceNumber*")
        label_txt = row.get("serviceLabel*")
        if is_blank(snum) or is_blank(label_txt):
            errors.append(f"{label}: serviceNumber and serviceLabel are required")
            continue
        interval_km = row.get("intervalKm")
        interval_days = row.get("intervalDays")
        if is_blank(interval_km) and is_blank(interval_days):
            errors.append(f"{label}: at least one of intervalKm or intervalDays must be filled in")
            continue
        schedule_by_vehicle[vid].append({
            "serviceNumber": int(snum),
            "serviceLabel": str(label_txt).strip(),
            "intervalKm": int(interval_km) if not is_blank(interval_km) else None,
            "intervalDays": int(interval_days) if not is_blank(interval_days) else None,
            "maintenanceItems": items_by_service.get((vid, int(snum)), []),
        })

    # 3. Read source metadata, one row per vehicleId
    out = []
    for i, row in enumerate(read_sheet_rows(source_ws), start=2):
        label = f"ServiceRulesSource row {i}"
        vid = row.get("vehicleId*")
        if vid == "ktm_390_duke_399" and i == 2:
            continue  # skip built-in example row
        if is_blank(vid):
            errors.append(f"{label}: vehicleId is required")
            continue
        vid = str(vid).strip()

        required_source_fields = ["sourceUrl*", "sourceTitle*", "sourceType*", "sourceVersion*", "sourceDate*"]
        ok = True
        for f in required_source_fields:
            if is_blank(row.get(f)):
                errors.append(f"{label}: '{f.rstrip('*')}' is required")
                ok = False
        last_verified = row.get("lastVerified*")
        if is_blank(last_verified):
            errors.append(f"{label}: lastVerified is required")
            ok = False
        if not ok:
            continue

        if vid not in schedule_by_vehicle:
            errors.append(f"{label}: vehicleId '{vid}' has a source entry but no rows in ServiceSchedule")
            continue

        if vid not in cost_tiers:
            errors.append(f"{label}: vehicleId '{vid}' has no costTier defined on the Vehicles sheet")
            continue

        source_pages = row.get("sourcePages")
        out.append({
            "id": vid,
            "costTier": cost_tiers[vid],
            "serviceSchedule": sorted(schedule_by_vehicle[vid], key=lambda s: s["serviceNumber"]),
            "source": {
                "sourceUrl": row.get("sourceUrl*"),
                "sourceTitle": row.get("sourceTitle*"),
                "sourceType": row.get("sourceType*"),
                "sourceVersion": row.get("sourceVersion*"),
                "sourceDate": as_date_str(row.get("sourceDate*")),
                "sourcePages": [p.strip() for p in str(source_pages).split(",")] if not is_blank(source_pages) else [],
            },
            "lastVerified": as_date_str(last_verified),
        })

    # Flag vehicles that have a schedule but no source row
    for vid in schedule_by_vehicle:
        if vid not in {d["id"] for d in out} and vid != "ktm_390_duke_399":
            errors.append(f"ServiceSchedule has rows for vehicleId '{vid}' but ServiceRulesSource has no matching row")

    return out


# ---------------------------------------------------------------------
# Warranty Rules (WarrantyRules + WarrantyConditions)
# ---------------------------------------------------------------------

def convert_warranty_rules(rules_ws, conditions_ws, errors):
    conditions_by_brand = defaultdict(list)
    for i, row in enumerate(read_sheet_rows(conditions_ws), start=2):
        label = f"WarrantyConditions row {i}"
        brand = row.get("brand*")
        if brand == "KTM" and i in (2, 3):
            continue  # skip built-in example rows
        if is_blank(brand):
            errors.append(f"{label}: brand is required")
            continue
        ctype = row.get("type*")
        desc = row.get("description*")
        severity = row.get("severity*")
        if is_blank(ctype) or is_blank(desc) or is_blank(severity):
            errors.append(f"{label}: type, description, and severity are all required")
            continue
        conditions_by_brand[str(brand).strip()].append({
            "type": str(ctype).strip(),
            "description": str(desc).strip(),
            "severity": str(severity).strip(),
        })

    out = []
    for i, row in enumerate(read_sheet_rows(rules_ws), start=2):
        label = f"WarrantyRules row {i}"
        brand = row.get("brand*")
        if brand == "KTM" and i == 2:
            continue  # skip built-in example row
        if is_blank(brand):
            errors.append(f"{label}: brand is required")
            continue
        brand = str(brand).strip()

        disclaimer = row.get("disclaimerNote*")
        if is_blank(disclaimer):
            errors.append(f"{label}: disclaimerNote is required")
            continue

        required_source_fields = ["sourceUrl*", "sourceTitle*", "sourceType*", "sourceVersion*", "sourceDate*"]
        ok = True
        for f in required_source_fields:
            if is_blank(row.get(f)):
                errors.append(f"{label}: '{f.rstrip('*')}' is required")
                ok = False
        last_verified = row.get("lastVerified*")
        if is_blank(last_verified):
            errors.append(f"{label}: lastVerified is required")
            ok = False
        if not ok:
            continue

        months = row.get("warrantyPeriodMonths")
        km = row.get("warrantyPeriodKm")
        paid_window = row.get("paidServiceWindowDays")
        source_pages = row.get("sourcePages")

        out.append({
            "id": brand.lower().replace(" ", "_"),
            "brand": brand,
            "warrantyPeriodMonths": int(months) if not is_blank(months) else None,
            "warrantyPeriodKm": int(km) if not is_blank(km) else None,
            "paidServiceWindowDays": int(paid_window) if not is_blank(paid_window) else None,
            "disclaimerNote": str(disclaimer).strip(),
            "conditions": conditions_by_brand.get(brand, []),
            "source": {
                "sourceUrl": row.get("sourceUrl*"),
                "sourceTitle": row.get("sourceTitle*"),
                "sourceType": row.get("sourceType*"),
                "sourceVersion": row.get("sourceVersion*"),
                "sourceDate": as_date_str(row.get("sourceDate*")),
                "sourcePages": [p.strip() for p in str(source_pages).split(",")] if not is_blank(source_pages) else [],
            },
            "lastVerified": as_date_str(last_verified),
        })

    return out


def main():
    if len(sys.argv) != 2:
        print("Usage: python3 convert_template_v2.py <path-to-filled-template.xlsx>")
        sys.exit(1)

    path = Path(sys.argv[1])
    if not path.exists():
        print(f"File not found: {path}")
        sys.exit(1)

    wb = openpyxl.load_workbook(path, data_only=True)
    errors = []

    print("Converting Vehicles...")
    vehicles, cost_tiers = convert_vehicles(wb["Vehicles"], errors)
    print(f"  {len(vehicles)} valid vehicles")
    known_vehicle_ids = {v["id"] for v in vehicles}

    print("Converting ServiceIntervalRules (ServiceSchedule + MaintenanceItems + ServiceRulesSource)...")
    service_rules = convert_service_interval_rules(
        wb["ServiceSchedule"], wb["MaintenanceItems"], wb["ServiceRulesSource"], cost_tiers, errors
    )
    print(f"  {len(service_rules)} valid vehicle service-rule documents")
    for doc in service_rules:
        if doc["id"] not in known_vehicle_ids:
            errors.append(
                f"serviceIntervalRules for vehicleId '{doc['id']}' has no matching row in the Vehicles sheet"
            )

    print("Converting WarrantyRules (WarrantyRules + WarrantyConditions)...")
    warranty_rules = convert_warranty_rules(wb["WarrantyRules"], wb["WarrantyConditions"], errors)
    print(f"  {len(warranty_rules)} valid warranty-rule documents")
    known_brands = {v["brand"] for v in vehicles}
    for doc in warranty_rules:
        if known_brands and doc["brand"] not in known_brands:
            errors.append(
                f"warrantyRules for brand '{doc['brand']}' has no matching vehicle in the Vehicles sheet — "
                f"double check the spelling matches exactly"
            )

    if errors:
        print(f"\n{len(errors)} problem(s) found — fix these in the spreadsheet and re-run:\n")
        for e in errors:
            print(f"  ERROR: {e}")
        print("\nNo output written until these are fixed.")
        sys.exit(1)

    out_dir = Path("output")
    out_dir.mkdir(exist_ok=True)

    (out_dir / "vehicles.json").write_text(json.dumps(vehicles, indent=2))
    (out_dir / "serviceIntervalRules.json").write_text(json.dumps(service_rules, indent=2))
    (out_dir / "warrantyRules.json").write_text(json.dumps(warranty_rules, indent=2))

    print(f"\nDone. Wrote 3 JSON files to {out_dir}/")
    print("Copy these into your seed script's seed-data/ folder, then run the seed script.")
    print(
        "Note: there is no separate costBenchmarks.json — cost-tier data is embedded as "
        "costTier/itemType inside serviceIntervalRules.json (schema v1.1). Actual ₹ cost "
        "ranges are not in this pipeline at all; they're a static constant in the app."
    )


if __name__ == "__main__":
    main()