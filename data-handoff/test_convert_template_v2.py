"""T-105 Check for convert_template_v2.py.

Run it directly, no test framework needed:

    pip install openpyxl --break-system-packages   # if not already installed
    python3 test_convert_template_v2.py

Every workbook is generated into a temporary directory and deleted with it, so
no binary .xlsx fixture is committed — a fixture nobody can diff is worse than
no fixture. The converter is run as a subprocess with cwd set to that temporary
directory, so the exit code is the real one an operator sees and the output/
folder never lands in the repository.

Each generated sheet copies the shape of the shipped template: a header row,
the built-in KTM example rows, real data rows, one blank separator row, then
legend prose in column A. Tests that need to prove the separator no longer
truncates anything put their data *below* the legend.
"""

import contextlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import openpyxl

CONVERTER = Path(__file__).resolve().parent / "convert_template_v2.py"

HEADERS = {
    "Vehicles": [
        "vehicleId*", "brand*", "model*", "variant", "category*", "engineDisplacement*",
        "fuelType*", "emissionStandard*", "buildType*", "buildTypeSourceText", "generation",
        "productionFrom", "productionTo", "market*", "status*", "manufacturerModelCode",
        "verificationStatus*", "sourceUrl*", "sourceTitle*", "sourceType*", "sourceVersion*",
        "sourceDate*", "sourcePage", "lastVerified*", "costTier*",
    ],
    "ServiceSchedule": ["vehicleId*", "serviceNumber*", "serviceLabel*", "serviceType*", "intervalKm", "intervalDays"],
    "MaintenanceItems": [
        "vehicleId*", "serviceNumber*", "item*", "action*", "priority*", "notes", "itemType",
    ],
    "ServiceRulesSource": [
        "vehicleId*", "sourceUrl*", "sourceTitle*", "sourceType*", "sourceVersion*",
        "sourceDate*", "sourcePages", "lastVerified*",
    ],
    "WarrantyRules": [
        "brand*", "category", "warrantyPeriodMonths", "warrantyPeriodKm", "paidServiceWindowDays",
        "disclaimerNote*", "sourceUrl*", "sourceTitle*", "sourceType*", "sourceVersion*",
        "sourceDate*", "sourcePages", "lastVerified*",
    ],
    "WarrantyConditions": ["brand*", "type*", "description*", "severity*"],
}

# Column-A-only prose, the shape every legend block in the real template has.
LEGEND = {
    "Vehicles": ["vehicleId: YOU choose this — becomes the document ID", "costTier: see ControlledValues"],
    "ServiceSchedule": ["vehicleId: must match the Vehicles sheet", "intervalKm / intervalDays: at least one", "serviceType: free or paid, per service from the manual"],
    "MaintenanceItems": ["vehicleId + serviceNumber: must match ServiceSchedule", "itemType: replace/adjust only"],
    "ServiceRulesSource": ["One row per vehicleId", "sourcePages: page range if applicable"],
    "WarrantyRules": ["One row per brand + category, blank category is brand-wide", "warrantyPeriodKm: blank if unknown"],
    "WarrantyConditions": ["brand: must match WarrantyRules", "One row per condition"],
}

# The built-in example rows the converter skips by position (rows 2 and 3).
EXAMPLE_COUNT = {
    "Vehicles": 1, "ServiceSchedule": 2, "MaintenanceItems": 2,
    "ServiceRulesSource": 1, "WarrantyRules": 1, "WarrantyConditions": 2,
}

SOURCE = {
    "sourceUrl*": "https://example-oem.com/owners-manual",
    "sourceTitle*": "Owner's Manual",
    "sourceType*": "owner_manual",
    "sourceVersion*": "2026 Edition",
    "sourceDate*": "2026-04-20",
    "lastVerified*": "2026-08-13",
}


def _apply(row, over):
    """Apply keyword overrides to a row. Python keywords cannot carry the header
    asterisk, so `serviceNumber=...` overrides the `serviceNumber*` column. An
    unknown column raises rather than silently doing nothing."""
    for key, value in over.items():
        if key in row:
            row[key] = value
        elif f"{key}*" in row:
            row[f"{key}*"] = value
        else:
            raise KeyError(f"no such column: {key}")
    return row


def vehicle(vid, brand, tier="economy", **over):
    row = {
        "vehicleId*": vid, "brand*": brand, "model*": "Test Model", "variant": "Standard",
        "category*": "motorcycle", "engineDisplacement*": 149.5, "fuelType*": "petrol",
        "emissionStandard*": "BS6_PHASE_2", "buildType*": "LOCAL",
        "buildTypeSourceText": "Made in India", "generation": "1G", "productionFrom": 2023,
        "productionTo": None, "market*": "India", "status*": "current",
        "manufacturerModelCode": None, "verificationStatus*": "verified",
        "sourcePage": "12", "costTier*": tier, **SOURCE,
    }
    return _apply(row, over)


def schedule(vid, snum=1, **over):
    # serviceType default is arbitrary test scaffolding (real coverage below
    # always passes explicit values); the converter itself has no default.
    row = {
        "vehicleId*": vid, "serviceNumber*": snum, "serviceLabel*": f"Service {snum}",
        "serviceType*": "paid", "intervalKm": 1000 * snum, "intervalDays": 90 * snum,
    }
    return _apply(row, over)


def item(vid, snum=1, **over):
    row = {
        "vehicleId*": vid, "serviceNumber*": snum, "item*": "Engine oil", "action*": "replace",
        "priority*": "required", "notes": None, "itemType": "engineOil",
    }
    return _apply(row, over)


def rules_source(vid, **over):
    return _apply({"vehicleId*": vid, "sourcePages": "10-12", **SOURCE}, over)


def warranty(brand, **over):
    row = {
        "brand*": brand, "category": None, "warrantyPeriodMonths": 36, "warrantyPeriodKm": 36000,
        "paidServiceWindowDays": 90, "disclaimerNote*": "Verify terms with your dealer.",
        "sourcePages": "3-4", **SOURCE,
    }
    return _apply(row, over)


def condition(brand, **over):
    row = {
        "brand*": brand, "type*": "modification",
        "description*": "Non-OEM parts void the warranty.", "severity*": "warranty_relevant",
    }
    return _apply(row, over)


EXAMPLES = {
    "Vehicles": [vehicle("ktm_390_duke_399", "KTM")],
    "ServiceSchedule": [schedule("ktm_390_duke_399", 1), schedule("ktm_390_duke_399", 2)],
    "MaintenanceItems": [item("ktm_390_duke_399", 1), item("ktm_390_duke_399", 1, item="Chain")],
    "ServiceRulesSource": [rules_source("ktm_390_duke_399")],
    "WarrantyRules": [warranty("KTM")],
    "WarrantyConditions": [condition("KTM"), condition("KTM", type="scheduled_service")],
}


def write_workbook(path, above, below):
    """Write a canonical-shaped workbook; return {sheet: {"above": [...], "below": [...]}}
    of the true Excel row numbers each supplied row landed on."""
    wb = openpyxl.Workbook()
    wb.remove(wb.active)
    placed = {}
    for sheet, headers in HEADERS.items():
        ws = wb.create_sheet(sheet)
        ws.append(headers)
        for row in EXAMPLES[sheet]:
            ws.append([row.get(h) for h in headers])
        assert ws.max_row == 1 + EXAMPLE_COUNT[sheet], f"{sheet}: example block moved"
        placed[sheet] = {"above": [], "below": []}
        for row in above.get(sheet, []):
            ws.append([row.get(h) for h in headers])
            placed[sheet]["above"].append(ws.max_row)
        ws.append([None] * len(headers))          # the blank separator row
        for line in LEGEND[sheet]:
            ws.append([line])                     # legend prose, column A only
        for row in below.get(sheet, []):
            ws.append([row.get(h) for h in headers])
            placed[sheet]["below"].append(ws.max_row)
    wb.save(path)
    return placed


class Result:
    def __init__(self, code, output, rows, workdir):
        self.code, self.output, self.rows, self.workdir = code, output, rows, workdir

    def docs(self, name):
        return json.loads((self.workdir / "output" / f"{name}.json").read_text())

    def wrote_output(self):
        return (self.workdir / "output").exists()


@contextlib.contextmanager
def converted(above=None, below=None):
    """Generate a workbook in a temp dir, run the converter there, clean up after."""
    with tempfile.TemporaryDirectory(prefix="t105-") as tmp:
        tmp = Path(tmp)
        xlsx = tmp / "generated-template.xlsx"
        rows = write_workbook(xlsx, above or {}, below or {})
        proc = subprocess.run(
            [sys.executable, str(CONVERTER), str(xlsx)],
            cwd=str(tmp), capture_output=True, text=True,
        )
        result = Result(proc.returncode, proc.stdout + proc.stderr, rows, tmp)
        assert "Traceback" not in result.output, f"uncontrolled traceback:\n{result.output}"
        yield result
    assert not tmp.exists(), "temporary workbook directory was not removed"


def one_vehicle(vid="honda_activa_110", brand="Honda", tier="economy"):
    """The minimum coherent dataset: one vehicle, one service, one item, one brand."""
    return {
        "Vehicles": [vehicle(vid, brand, tier)],
        "ServiceSchedule": [schedule(vid, 1)],
        "MaintenanceItems": [item(vid, 1)],
        "ServiceRulesSource": [rules_source(vid)],
        "WarrantyRules": [warranty(brand)],
        "WarrantyConditions": [condition(brand)],
    }


def test_filled_workbook_converts_and_legend_prose_is_ignored():
    """A legitimately filled canonical workbook still converts, and the legend
    prose below the separator is not mistaken for data (if it were, every sheet
    would raise required-field errors and the run would fail)."""
    with converted(above=one_vehicle()) as r:
        assert r.code == 0, r.output
        assert [d["id"] for d in r.docs("vehicles")] == ["honda_activa_110"]
        rules = r.docs("serviceIntervalRules")
        assert [d["id"] for d in rules] == ["honda_activa_110"]
        assert rules[0]["costTier"] == "economy"
        assert rules[0]["serviceSchedule"][0]["maintenanceItems"][0]["itemType"] == "engineOil"
        assert rules[0]["serviceSchedule"][0]["intervalKm"] == 1000
        assert [d["id"] for d in r.docs("warrantyRules")] == ["honda"]
        assert "ERROR" not in r.output, r.output


def test_data_below_the_separator_is_not_truncated():
    """D1: the old reader stopped at the first blank row, so a second vehicle
    pasted below the separator and the legend vanished with no warning."""
    with converted(above=one_vehicle(), below=one_vehicle("tvs_jupiter_110", "TVS")) as r:
        assert r.code == 0, r.output
        assert sorted(d["id"] for d in r.docs("vehicles")) == ["honda_activa_110", "tvs_jupiter_110"]
        assert len(r.docs("serviceIntervalRules")) == 2


def test_malformed_row_below_the_separator_fails_with_the_true_excel_row():
    """D1 + D2: a broken data row below the separator must fail the run, and the
    error must name the row Excel shows — not its position after filtering."""
    below = {"ServiceSchedule": [schedule("honda_activa_110", serviceNumber="two")]}
    with converted(above=one_vehicle(), below=below) as r:
        true_row = r.rows["ServiceSchedule"]["below"][0]
        assert true_row == 9, r.rows            # header, 2 examples, 1 data, blank, 3 legend
        assert r.code != 0, r.output
        assert f"ServiceSchedule row {true_row}, column 'serviceNumber'" in r.output, r.output
        assert "ServiceSchedule row 5" not in r.output, "reported a post-filter index, not the Excel row"
        assert not r.wrote_output(), "output written despite an error"


def test_orphaned_maintenance_item_fails_with_the_row_identified():
    """The severe defect: an item whose serviceNumber has no schedule row used to
    be collected, never read back, and the run still exited 0."""
    data = one_vehicle()
    data["MaintenanceItems"] = [item("honda_activa_110", 1), item("honda_activa_110", 9)]
    with converted(above=data) as r:
        orphan_row = r.rows["MaintenanceItems"]["above"][1]
        assert r.code != 0, r.output
        assert f"MaintenanceItems row {orphan_row}" in r.output, r.output
        assert "no matching row in ServiceSchedule" in r.output, r.output
        assert not r.wrote_output()


def test_non_numeric_columns_report_sheet_row_and_column():
    """Every int() used to be unguarded: one typo produced a raw traceback."""
    cases = [
        ("ServiceSchedule", "intervalKm", {"ServiceSchedule": [schedule("honda_activa_110", 1, intervalKm="1,000")]}),
        ("MaintenanceItems", "serviceNumber", {"MaintenanceItems": [item("honda_activa_110", "one")]}),
        ("WarrantyRules", "warrantyPeriodMonths", {"WarrantyRules": [warranty("Honda", warrantyPeriodMonths="two years")]}),
    ]
    for sheet, column, override in cases:
        data = {**one_vehicle(), **override}
        with converted(above=data) as r:
            row = r.rows[sheet]["above"][0]
            assert r.code != 0, f"{sheet}.{column} accepted a non-numeric value\n{r.output}"
            assert f"{sheet} row {row}, column '{column}'" in r.output, r.output
            assert not r.wrote_output()


def test_fractional_value_in_a_whole_number_column_is_rejected_not_truncated():
    """int(5000.5) silently became 5000 — a wrong interval nobody would notice."""
    data = {**one_vehicle(), "ServiceSchedule": [schedule("honda_activa_110", 1, intervalKm=1000.5)]}
    with converted(above=data) as r:
        assert r.code != 0, r.output
        assert "column 'intervalKm'" in r.output, r.output


def test_cost_tier_vocabulary_is_exact():
    """D4: economy / mid-range / premium accepted; anything else rejected, never
    corrected into a valid tier."""
    for tier in ("economy", "mid-range", "premium"):
        with converted(above=one_vehicle(tier=tier)) as r:
            assert r.code == 0, f"{tier!r} rejected\n{r.output}"
            assert r.docs("serviceIntervalRules")[0]["costTier"] == tier
    for tier in ("mid", "Mid-Range", "Premium", "MID-RANGE", "budget", "economy/mid"):
        with converted(above=one_vehicle(tier=tier)) as r:
            assert r.code != 0, f"{tier!r} was accepted\n{r.output}"
            assert "is not a valid cost tier" in r.output, r.output
            # A rejected vehicle also trips the pre-existing downstream complaints
            # ("no costTier defined", "ServiceRulesSource has no matching row") —
            # a blank costTier produces the same two before T-105. Acceptable, but
            # the one message naming the row, column and fix must be the first an
            # operator reads, never buried beneath its own consequences.
            reported = [l.strip() for l in r.output.splitlines() if l.strip().startswith("ERROR:")]
            assert reported and "is not a valid cost tier" in reported[0], reported
            assert not r.wrote_output()


def test_zero_output_rows_is_an_error():
    """An unfilled workbook used to write three empty JSON arrays and exit 0,
    so an empty dataset could be seeded without anyone noticing."""
    with converted() as r:
        assert r.code != 0, r.output
        assert "zero output rows" in r.output, r.output
        assert not r.wrote_output(), "empty JSON files were written"


def test_service_type_is_carried_through_unchanged_for_each_brand():
    """serviceType is brand data, never derived from serviceNumber: an
    inverted paid/free/paid/free pattern and an all-paid pattern must both
    survive conversion exactly, independently of each other."""
    data = one_vehicle("honda_activa_110", "Honda")
    data["ServiceSchedule"] = [
        schedule("honda_activa_110", 1, serviceType="paid"),
        schedule("honda_activa_110", 2, serviceType="free"),
        schedule("honda_activa_110", 3, serviceType="paid"),
        schedule("honda_activa_110", 4, serviceType="free"),
    ]
    data["MaintenanceItems"] = [
        item("honda_activa_110", 1), item("honda_activa_110", 2),
        item("honda_activa_110", 3), item("honda_activa_110", 4),
    ]
    other = one_vehicle("tvs_jupiter_110", "TVS")
    other["ServiceSchedule"] = [
        schedule("tvs_jupiter_110", 1, serviceType="paid"),
        schedule("tvs_jupiter_110", 2, serviceType="paid"),
        schedule("tvs_jupiter_110", 3, serviceType="paid"),
    ]
    other["MaintenanceItems"] = [
        item("tvs_jupiter_110", 1), item("tvs_jupiter_110", 2), item("tvs_jupiter_110", 3),
    ]
    merged = {}
    for key in data:
        merged[key] = data[key] + other.get(key, [])
    with converted(above=merged) as r:
        assert r.code == 0, r.output
        by_id = {d["id"]: d for d in r.docs("serviceIntervalRules")}
        honda = {s["serviceNumber"]: s["serviceType"] for s in by_id["honda_activa_110"]["serviceSchedule"]}
        assert honda == {1: "paid", 2: "free", 3: "paid", 4: "free"}, honda
        tvs = {s["serviceNumber"]: s["serviceType"] for s in by_id["tvs_jupiter_110"]["serviceSchedule"]}
        assert tvs == {1: "paid", 2: "paid", 3: "paid"}, tvs


def test_service_type_blank_is_rejected_not_defaulted():
    """No silent default: a blank serviceType fails the run and names the
    row, instead of being invented from the service number."""
    data = one_vehicle()
    data["ServiceSchedule"] = [schedule("honda_activa_110", 1, serviceType=None)]
    with converted(above=data) as r:
        row = r.rows["ServiceSchedule"]["above"][0]
        assert r.code != 0, r.output
        assert f"ServiceSchedule row {row}" in r.output, r.output
        assert "'serviceType' is required" in r.output, r.output
        assert not r.wrote_output()


def test_service_type_vocabulary_is_exact():
    """Only free/paid (stripped, lower case) are accepted; anything else is
    rejected rather than corrected or mapped from the service number."""
    for value in ("free", "paid", " paid "):
        data = one_vehicle()
        data["ServiceSchedule"] = [schedule("honda_activa_110", 1, serviceType=value)]
        with converted(above=data) as r:
            assert r.code == 0, f"{value!r} rejected\n{r.output}"
            entry = r.docs("serviceIntervalRules")[0]["serviceSchedule"][0]
            assert entry["serviceType"] == value.strip(), entry
    for value in ("Free", "PAID", "half", "gratis", "free/paid"):
        data = one_vehicle()
        data["ServiceSchedule"] = [schedule("honda_activa_110", 1, serviceType=value)]
        with converted(above=data) as r:
            assert r.code != 0, f"{value!r} was accepted\n{r.output}"
            assert "column 'serviceType'" in r.output, r.output
            assert not r.wrote_output()


def test_service_schedule_entry_key_order():
    """The generated entry carries serviceType between serviceLabel and
    intervalKm, per the required structure."""
    with converted(above=one_vehicle()) as r:
        assert r.code == 0, r.output
        entry = r.docs("serviceIntervalRules")[0]["serviceSchedule"][0]
        assert list(entry.keys()) == [
            "serviceNumber", "serviceLabel", "serviceType",
            "intervalKm", "intervalDays", "maintenanceItems",
        ], list(entry.keys())


def test_warranty_blank_category_is_a_valid_brand_wide_rule():
    """A blank category is a general brand-wide warranty, not a validation
    failure: it converts with category null under the plain brand-slug id."""
    with converted(above=one_vehicle()) as r:
        assert r.code == 0, r.output
        docs = r.docs("warrantyRules")
        assert len(docs) == 1, docs
        assert docs[0]["id"] == "honda", docs
        assert docs[0]["brand"] == "Honda", docs
        assert docs[0]["category"] is None, docs


def test_warranty_same_brand_motorcycle_plus_scooter_is_valid():
    """Uniqueness is brand + category: one brand may carry a motorcycle rule
    and a scooter rule, each under its own document id."""
    data = one_vehicle("hero_moto_a", "Hero MotoCorp")
    data["WarrantyRules"] = [
        warranty("Hero MotoCorp", category="motorcycle"),
        warranty("Hero MotoCorp", category="scooter"),
    ]
    data["WarrantyConditions"] = [condition("Hero MotoCorp")]
    with converted(above=data) as r:
        assert r.code == 0, r.output
        docs = r.docs("warrantyRules")
        by_id = {d["id"]: d for d in docs}
        assert set(by_id) == {"hero_motocorp__motorcycle", "hero_motocorp__scooter"}, by_id
        assert by_id["hero_motocorp__motorcycle"]["category"] == "motorcycle"
        assert by_id["hero_motocorp__scooter"]["category"] == "scooter"
        assert by_id["hero_motocorp__motorcycle"]["brand"] == "Hero MotoCorp"


def test_warranty_same_brand_plus_same_category_twice_is_rejected():
    """Duplicate brand + category combinations fail the run and name the
    row, instead of one document silently overwriting the other."""
    data = one_vehicle("hero_moto_a", "Hero MotoCorp")
    data["WarrantyRules"] = [
        warranty("Hero MotoCorp", category="motorcycle"),
        warranty("Hero MotoCorp", category="motorcycle"),
    ]
    data["WarrantyConditions"] = [condition("Hero MotoCorp")]
    with converted(above=data) as r:
        row = r.rows["WarrantyRules"]["above"][1]
        assert r.code != 0, r.output
        assert f"WarrantyRules row {row}" in r.output, r.output
        assert "duplicate warranty rule" in r.output, r.output
        assert not r.wrote_output()


def test_warranty_same_brand_blank_twice_is_rejected():
    """Two brand-wide (blank category) rules for one brand are duplicates."""
    data = one_vehicle("hero_moto_a", "Hero MotoCorp")
    data["WarrantyRules"] = [
        warranty("Hero MotoCorp"),
        warranty("Hero MotoCorp"),
    ]
    data["WarrantyConditions"] = [condition("Hero MotoCorp")]
    with converted(above=data) as r:
        assert r.code != 0, r.output
        assert "duplicate brand-wide warranty rule" in r.output, r.output
        assert not r.wrote_output()


def test_warranty_different_brands_same_category_are_valid():
    """The category does not leak across brands: Hero + motorcycle and
    Honda + motorcycle coexist."""
    data = one_vehicle("hero_moto_a", "Hero MotoCorp")
    data["WarrantyRules"] = [warranty("Hero MotoCorp", category="motorcycle")]
    data["WarrantyConditions"] = [condition("Hero MotoCorp")]
    other = one_vehicle("honda_activa_110", "Honda")
    other["WarrantyRules"] = [warranty("Honda", category="motorcycle")]
    other["WarrantyConditions"] = [condition("Honda")]
    merged = {}
    for key in data:
        merged[key] = data[key] + other.get(key, [])
    with converted(above=merged) as r:
        assert r.code == 0, r.output
        by_id = {d["id"]: d for d in r.docs("warrantyRules")}
        assert set(by_id) == {"hero_motocorp__motorcycle", "honda__motorcycle"}, by_id


def test_warranty_category_is_preserved_verbatim_not_inferred():
    """A supplied category survives conversion exactly (stripped, not
    corrected, not derived from warrantyPeriodKm or anything else)."""
    data = one_vehicle("hero_moto_a", "Hero MotoCorp")
    data["WarrantyRules"] = [warranty("Hero MotoCorp", category="  commuter ")]
    data["WarrantyConditions"] = [condition("Hero MotoCorp")]
    with converted(above=data) as r:
        assert r.code == 0, r.output
        docs = r.docs("warrantyRules")
        assert docs[0]["category"] == "commuter", docs
        assert docs[0]["id"] == "hero_motocorp__commuter", docs


def test_brand_cross_check_uses_the_document_id():
    """The check compared the display `brand` field while the document is stored
    under a slug, so it never tested the identifier a lookup uses."""
    with converted(above=one_vehicle("re_classic_350", "Royal Enfield")) as r:
        assert r.code == 0, r.output
        assert [d["id"] for d in r.docs("warrantyRules")] == ["royal_enfield"]

    mismatched = {**one_vehicle(), "WarrantyRules": [warranty("Yamaha")],
                  "WarrantyConditions": [condition("Yamaha")]}
    with converted(above=mismatched) as r:
        assert r.code != 0, r.output
        assert "warrantyRules document id 'yamaha'" in r.output, r.output


def test_all_four_ticket_defects_in_one_workbook_give_four_distinct_errors():
    """T-105's own Check: one deliberately broken sheet carrying all four
    defects must produce four distinct, readable errors and a non-zero exit."""
    above = {**one_vehicle(),
             "ServiceSchedule": [schedule("honda_activa_110", 1, intervalKm="1,000")],
             "MaintenanceItems": [item("honda_activa_110", 1), item("honda_activa_110", 9)],
             "WarrantyRules": [warranty("Yamaha")],
             "WarrantyConditions": [condition("Yamaha")]}
    below = {"ServiceSchedule": [schedule("honda_activa_110", 2, serviceLabel=None)]}
    with converted(above=above, below=below) as r:
        assert r.code != 0, r.output
        reported = [line.strip()[len("ERROR: "):] for line in r.output.splitlines()
                    if line.strip().startswith("ERROR:")]
        expected = [
            f"MaintenanceItems row {r.rows['MaintenanceItems']['above'][1]}: serviceNumber 9",
            f"ServiceSchedule row {r.rows['ServiceSchedule']['below'][0]}: serviceNumber and serviceLabel",
            f"ServiceSchedule row {r.rows['ServiceSchedule']['above'][0]}, column 'intervalKm'",
            "warrantyRules document id 'yamaha'",
        ]
        for fragment in expected:
            assert any(line.startswith(fragment) for line in reported), f"missing {fragment!r} in {reported}"
        assert len(reported) == len(expected), reported
        assert not r.wrote_output()


def main():
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_") and callable(v)]
    failed = 0
    for test in tests:
        try:
            test()
            print(f"  PASS  {test.__name__}")
        except AssertionError as exc:
            failed += 1
            print(f"  FAIL  {test.__name__}\n        {exc}")
    print(f"\n{len(tests) - failed}/{len(tests)} passed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
