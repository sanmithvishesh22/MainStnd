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

T-105 (4 Sep 2026) — five defects fixed, all of them ways this script
could lose or misreport data while still exiting 0:

  1. A maintenance-item row whose serviceNumber matched no schedule row
     was collected and then never read back — silently dropped.
  2. The sheet reader stopped at the first blank row, so one separator
     row truncated everything below it. It now skips blanks and legend
     prose and reads to the end of the sheet.
  3. Every int() was unguarded, so one typo in a numeric column raised
     a raw traceback naming no sheet, row or column.
  4. The warranty cross-check compared the display `brand` field while
     the document is stored under a slug id, so it never checked the
     identifier anything looks up by.
  5. A run producing zero rows wrote three empty JSON arrays, exit 0.

costTier is also validated against the controlled vocabulary now
(economy / mid-range / premium, exactly as spelled) instead of being
passed straight through to Firestore.

Reported row numbers are always the row Excel shows, never a position
in a filtered list.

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

# The controlled cost-tier vocabulary, matching the workbook's ControlledValues
# sheet (row 12) and Appendix A of the schema doc. Compared exactly: 'mid',
# 'Mid-Range' and 'Premium' are all rejected rather than corrected, because a
# wrong tier silently changes every cost estimate the app shows.
COST_TIERS = ("economy", "mid-range", "premium")

# The controlled service-type vocabulary (ControlledValues sheet). Brand data,
# not a rule: each service's type comes from that brand's owner's manual and
# varies freely by brand and service (free/free/paid/paid for one brand,
# paid/paid/paid for another), so the converter preserves whatever the sheet
# says and never derives anything from serviceNumber. Compared exactly like
# COST_TIERS: blanks and misspellings fail the run rather than being
# defaulted or corrected.
SERVICE_TYPES = ("free", "paid")


def is_blank(v):
    return v is None or (isinstance(v, str) and v.strip() == "")


def as_date_str(v):
    if isinstance(v, datetime):
        return v.strftime("%Y-%m-%d")
    return str(v).strip() if v is not None else None


def parse_int(value, column, label, errors):
    """Whole-number cast that reports where the bad cell is instead of raising.

    Returns None and records a controlled error on failure, so the operator gets
    `MaintenanceItems row 17, column 'serviceNumber': 'two' is not a whole
    number` rather than a traceback that names nothing.
    """
    if isinstance(value, bool):
        # openpyxl returns real bools for TRUE/FALSE cells; int(True) == 1 is
        # never what a numeric column meant.
        pass
    elif isinstance(value, int):
        return value
    elif isinstance(value, float):
        if value.is_integer():
            return int(value)
    else:
        try:
            return int(str(value).strip())
        except (TypeError, ValueError):
            pass
    errors.append(
        f"{label}, column '{column}': {value!r} is not a whole number — "
        f"correct the cell in the spreadsheet, or leave it blank if it does not apply"
    )
    return None


def parse_optional_int(value, column, label, errors):
    """None for a blank cell, otherwise the guarded cast above."""
    return None if is_blank(value) else parse_int(value, column, label, errors)


def brand_doc_id(brand):
    """The warrantyRules/{docId} slug a brand name is stored under.

    Kept in one place so the cross-check in main() compares the identifier the
    app actually looks up by, not the display `brand` field beside it.
    """
    return str(brand).strip().lower().replace(" ", "_")


def warranty_doc_id(brand, category):
    """The warrantyRules/{docId} for one brand + category rule.

    A blank category is the general brand-wide rule and keeps the historical
    brand-slug id, so existing documents are untouched. A categorized rule
    appends the category slug, keeping every brand + category document
    distinct without touching the display `brand` field.
    """
    slug = brand_doc_id(brand)
    if category is None:
        return slug
    return f"{slug}__{brand_doc_id(category)}"


def read_sheet_rows(ws):
    """Return [(excel_row_number, {header: value}), ...] for every data row.

    Blank rows are skipped, never treated as the end of the sheet: a single
    separator row used to truncate everything below it, so real data after it
    vanished with no warning. Scanning continues to the last row.

    A row whose only populated cell is column A, once a blank separator has been
    passed, is the legend/instruction prose every sheet in this template carries
    at the bottom — that is skipped. Anything with two or more populated cells
    below the separator is data and is processed like any other row, so a
    malformed one fails the conversion instead of disappearing.

    The row number comes from the worksheet before any filtering, so an error
    always names the row Excel shows.
    """
    headers = [str(c.value).strip() if c.value else "" for c in ws[1]]
    rows = []
    past_separator = False
    for excel_row, values in enumerate(ws.iter_rows(min_row=2, values_only=True), start=2):
        populated = [i for i, v in enumerate(values) if not is_blank(v)]
        if not populated:
            past_separator = True
            continue
        if past_separator and populated == [0]:
            continue
        rows.append((excel_row, dict(zip(headers, values))))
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
    for i, row in read_sheet_rows(ws):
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
        elif str(cost_tier).strip() not in COST_TIERS:
            errors.append(
                f"{label}, column 'costTier': {str(cost_tier).strip()!r} is not a valid cost tier "
                f"(expected exactly one of: {', '.join(COST_TIERS)} — lower case, spelled as shown)"
            )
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
    item_rows_by_service = defaultdict(list)  # same key -> [excel row, ...], for orphan reporting
    for i, row in read_sheet_rows(items_ws):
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

        snum_val = parse_int(snum, "serviceNumber", label, errors)
        if snum_val is None:
            continue
        item_key = (str(vid).strip(), snum_val)
        item_rows_by_service[item_key].append(i)
        items_by_service[item_key].append({
            "item": str(item).strip(),
            "action": action_str,
            "itemType": item_type_val,
            "priority": str(priority).strip(),
            "notes": row.get("notes") if not is_blank(row.get("notes")) else None,
        })

    # 2. Read service schedule rows, grouped by vehicleId
    schedule_by_vehicle = defaultdict(list)
    scheduled_keys = set()  # (vehicleId, serviceNumber) pairs a schedule row exists for
    for i, row in read_sheet_rows(schedule_ws):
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
        snum_val = parse_int(snum, "serviceNumber", label, errors)
        if snum_val is None:
            continue
        # serviceType is brand data, validated before the key is claimed: a
        # bad value fails this row, and its items then report as orphaned
        # (cascading errors, same accepted trade-off as a bad costTier) —
        # never a silent default, never inferred from serviceNumber.
        service_type = row.get("serviceType*")
        if is_blank(service_type):
            errors.append(f"{label}: 'serviceType' is required")
            continue
        service_type_val = str(service_type).strip()
        if service_type_val not in SERVICE_TYPES:
            errors.append(
                f"{label}, column 'serviceType': {service_type_val!r} is not a valid service type "
                f"(expected exactly one of: {', '.join(SERVICE_TYPES)} — lower case, spelled as shown)"
            )
            continue
        # Claimed as soon as the key is known, so a schedule row that fails a
        # later check does not also make its items look orphaned.
        scheduled_keys.add((vid, snum_val))
        interval_km = row.get("intervalKm")
        interval_days = row.get("intervalDays")
        if is_blank(interval_km) and is_blank(interval_days):
            errors.append(f"{label}: at least one of intervalKm or intervalDays must be filled in")
            continue
        schedule_by_vehicle[vid].append({
            "serviceNumber": snum_val,
            "serviceLabel": str(label_txt).strip(),
            "serviceType": service_type_val,
            "intervalKm": parse_optional_int(interval_km, "intervalKm", label, errors),
            "intervalDays": parse_optional_int(interval_days, "intervalDays", label, errors),
            "maintenanceItems": items_by_service.get((vid, snum_val), []),
        })

    # 2a. The severe defect: items collected above whose (vehicleId, serviceNumber)
    # matched no schedule row were never read back, so they left the pipeline
    # silently and the run still exited 0.
    for orphan_key in sorted(item_rows_by_service):
        if orphan_key in scheduled_keys:
            continue
        orphan_vid, orphan_snum = orphan_key
        for orphan_row in item_rows_by_service[orphan_key]:
            errors.append(
                f"MaintenanceItems row {orphan_row}: serviceNumber {orphan_snum} for vehicleId "
                f"'{orphan_vid}' has no matching row in ServiceSchedule — this item would be "
                f"dropped, so add the missing service row or correct the serviceNumber"
            )

    # 3. Read source metadata, one row per vehicleId
    out = []
    for i, row in read_sheet_rows(source_ws):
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
    for i, row in read_sheet_rows(conditions_ws):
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
    seen_brand_category = set()
    for i, row in read_sheet_rows(rules_ws):
        label = f"WarrantyRules row {i}"
        brand = row.get("brand*")
        if brand == "KTM" and i == 2:
            continue  # skip built-in example row
        if is_blank(brand):
            errors.append(f"{label}: brand is required")
            continue
        brand = str(brand).strip()

        # category is source data, never inferred: blank means a general
        # brand-wide rule, a value scopes the rule to that category. Only
        # stripped, never validated against a vocabulary or derived from
        # any other field.
        raw_category = row.get("category")
        category = None if is_blank(raw_category) else str(raw_category).strip()
        # Identity is brand + category: the same brand may carry one rule
        # per category plus at most one brand-wide rule. Normalized
        # lower-case so case variants cannot create shadow duplicates.
        identity = (brand_doc_id(brand), category.lower() if category is not None else None)
        if identity in seen_brand_category:
            if category is None:
                errors.append(
                    f"{label}: duplicate brand-wide warranty rule for brand '{brand}' — "
                    f"only one blank-category rule per brand"
                )
            else:
                errors.append(
                    f"{label}: duplicate warranty rule for brand '{brand}' + category '{category}' — "
                    f"only one rule per brand + category"
                )
            continue
        seen_brand_category.add(identity)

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
            "id": warranty_doc_id(brand, category),
            "brand": brand,
            "category": category,
            "warrantyPeriodMonths": parse_optional_int(months, "warrantyPeriodMonths", label, errors),
            "warrantyPeriodKm": parse_optional_int(km, "warrantyPeriodKm", label, errors),
            "paidServiceWindowDays": parse_optional_int(paid_window, "paidServiceWindowDays", label, errors),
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
    # Compared on the document id, not the display `brand` field: the document is
    # stored under the slug, so that is the only value a lookup can miss on.
    known_brand_ids = {brand_doc_id(v["brand"]) for v in vehicles}
    for doc in warranty_rules:
        # Compared on the brand slug derived from the display `brand` field,
        # not the document id: a categorized rule's id carries a category
        # suffix, so only the brand half can match a Vehicles row.
        if known_brand_ids and brand_doc_id(doc["brand"]) not in known_brand_ids:
            errors.append(
                f"warrantyRules document id '{doc['id']}' (brand '{doc['brand']}') has no matching "
                f"vehicle in the Vehicles sheet — double check the spelling matches exactly"
            )

    if len(vehicles) + len(service_rules) + len(warranty_rules) == 0:
        errors.append(
            "the run produced zero output rows — no vehicles, no service-interval rules and no "
            "warranty rules. An empty conversion is a failure, not a success: writing three empty "
            "JSON files would let an empty workbook be seeded without anyone noticing"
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