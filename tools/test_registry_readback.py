"""Tests for tools/assets/registry_readback.py region(): split pieces, merge into the kit registry, error paths, CLI parsing.
Readback is replaced by a canned fake; everything is written to a temp dir (cwd is switched there and restored). No network, no Studio."""
import contextlib
import copy
import io
import json
import os
import sys
import tempfile
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/assets"))
import registry_readback as R  # noqa: E402

CHECKS = 0


def check(cond, label):
    global CHECKS
    assert cond, label
    CHECKS += 1


def rb(n):
    return f"rbxassetid://{n}"


def sub(mesh, centre):
    return {"MeshId": rb(mesh), "ColorMap": rb(mesh + 1), "NormalMap": "", "RoughnessMap": rb(mesh + 2), "MetalnessMap": "", "center": centre}


# Canned readback by assetId. Readback centres ([9, 9, 9]) differ from split.json centres on purpose.
CANNED = {
    "1001": {"Ash_Solo__Stone": sub(7001, [0, 4.93, 0])},  # unsplit piece
    "2001": {"Ash_Split__A": sub(8001, [9, 9, 9])},         # Ash_Split__p1
    "2002": {"Ash_Split__B": sub(8002, [9, 9, 9]), "Ash_Split__C": sub(8003, [9, 9, 9])},  # p2
    "2003": {"Ash_Split__D": sub(8004, [9, 9, 9])},         # p3
    "3002": {"Ash_Split__B": sub(8005, [9, 9, 9])},         # p2 with C missing: mismatch case
}

MANIFEST = {"pieces": {
    "Ash_Solo": {"sub_meshes": ["Ash_Solo__Stone"]},
    "Ash_Split": {"sub_meshes": ["Ash_Split__A", "Ash_Split__B", "Ash_Split__C", "Ash_Split__D"]},
}}

SPLIT = {"source": "fake.glb",
         "parts": {"Ash_Split__p1.glb": ["Ash_Split__A"],
                   "Ash_Split__p2.glb": ["Ash_Split__B", "Ash_Split__C"],
                   "Ash_Split__p3.glb": ["Ash_Split__D"]},
         "centres": {"Ash_Split__A": [1, 2, 3], "Ash_Split__B": [4, 5, 6],
                     "Ash_Split__C": [-4, 0.5, 2.25], "Ash_Split__D": [0, 7.825, 0]}}

# Existing registry: Ash_Keep is not in any ledger and must survive. Ash_Solo / Ash_Split are re-read (replaced).
EXISTING = {
    "note": "existing note kept",
    "modelAssets": {
        "Ash_Keep": {"assetId": rb(5555), "moderationState": "Approved", "operationId": "op-keep",
                     "source": "assets/source/overworld/upload/ashen/Ash_Keep.glb", "uploaded": "2026-11-21"},
        "Ash_Solo": {"assetId": rb(1001), "moderationState": "Approved", "operationId": "op-old",
                     "source": "assets/source/overworld/upload/ashen/Ash_Solo.glb", "uploaded": "2026-01-05"},
        "Ash_Split": {"assetId": rb(2001), "moderationState": "Approved", "operationId": "op-old",
                      "source": "assets/source/overworld/upload/ashen/Ash_Split__p1.glb", "uploaded": "2026-02-02"},
    },
    "pieces": {
        "Ash_Keep": {"Ash_Keep__Stone": {"MeshId": rb(6001), "ColorMap": rb(6002), "center": [0, 1, 0], "operations": {"Asset": "op-keep"}}},
        "Ash_Solo": {"Ash_Solo__Old": {"MeshId": rb(6003), "center": [1, 1, 1], "operations": {"Asset": "op-old"}}},
        "Ash_Split": {"Ash_Split__Old": {"MeshId": rb(6004), "center": [2, 2, 2], "operations": {"Asset": "op-old"}}},
    },
}


def ledger_full():
    return {
        "ashen/Ash_Solo": {"assetId": "1001", "operationId": "op-1001", "moderation": "Approved"},
        "ashen/Ash_Split__p1": {"assetId": "2001", "operationId": "op-2001", "moderation": "Approved"},
        "ashen/Ash_Split__p2": {"assetId": "2002", "operationId": "op-2002", "moderation": "Approved"},
        "ashen/Ash_Split__p3": {"assetId": "2003", "operationId": "op-2003", "moderation": "Approved"},
    }


def fake_readback(ids, cache_path, with_center=False):
    assert with_center, "region must ask the readback for centres"
    return {i: copy.deepcopy(CANNED[i]) for i in ids}


def setup_root(root, registry):
    (root / "assets/source/overworld/upload/ashen").mkdir(parents=True)
    (root / "assets/source/overworld/upload/ashen/upload_manifest.json").write_text(json.dumps(MANIFEST), encoding="utf-8")
    (root / "split/Ash_Split").mkdir(parents=True)
    (root / "split/Ash_Split/Ash_Split.split.json").write_text(json.dumps(SPLIT), encoding="utf-8")
    if registry is not None:
        (root / "assets/ASHEN_KIT_UPLOADED.json").write_text(json.dumps(registry, indent=2, sort_keys=True) + "\n", encoding="utf-8")


@contextlib.contextmanager
def fixture(registry=EXISTING):
    """Fresh temp root with the fake readback patched in and cwd switched to the root; both restored on exit."""
    cwd = os.getcwd()
    real = R.readback
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        setup_root(root, registry)
        R.readback = fake_readback
        os.chdir(root)
        try:
            yield root
        finally:
            os.chdir(cwd)
            R.readback = real


def snapshot(root):
    files = {p.relative_to(root).as_posix(): p.read_bytes() for p in root.rglob("*") if p.is_file()}
    return files


def region_run(ledger, split_dir="split"):
    """Runs region() in the fixture cwd. Returns the error text if it exited, else None."""
    with contextlib.redirect_stdout(io.StringIO()):
        try:
            R.region(ledger, None, split_dir)
        except SystemExit as ex:
            return str(ex.code)
    return None


def load_reg(root):
    return json.loads((root / "assets/ASHEN_KIT_UPLOADED.json").read_text(encoding="utf-8"))


def test_unsplit_keeps_readback_centre():  # (a)
    with fixture() as root:
        err = region_run({"ashen/Ash_Solo": ledger_full()["ashen/Ash_Solo"]})
        check(err is None, f"unsplit run failed: {err}")
        reg = load_reg(root)
        check(reg["pieces"]["Ash_Solo"]["Ash_Solo__Stone"]["center"] == [0, 4.93, 0], "unsplit sub must keep the readback centre")
        check("Ash_Solo__Old" not in reg["pieces"]["Ash_Solo"], "re-registered unsplit piece is replaced, not merged")
        check("Asset" not in reg["pieces"]["Ash_Solo"]["Ash_Solo__Stone"], "unsplit sub must not carry Asset")
        check(reg["pieces"]["Ash_Solo"]["Ash_Solo__Stone"]["operations"] == {"Asset": "op-1001"}, "unsplit operations.Asset")
        ma = reg["modelAssets"]["Ash_Solo"]
        check(ma["source"] == "assets/source/overworld/upload/ashen/Ash_Solo.glb", "unsplit model source path")
        check(ma["assetId"] == rb(1001) and ma["operationId"] == "op-1001", "unsplit model ids")


def test_split_piece_uses_split_json():  # (b)
    with fixture() as root:
        ledger = {k: v for k, v in ledger_full().items() if "__p" in k}
        err = region_run(ledger)
        check(err is None, f"split run failed: {err}")
        subs = load_reg(root)["pieces"]["Ash_Split"]
        reg = load_reg(root)
        check(subs["Ash_Split__A"]["center"] == [1, 2, 3], "part 1 sub centre comes from split.json")
        check(subs["Ash_Split__B"]["center"] == [4, 5, 6], "part 2 sub centre comes from split.json")
        check(subs["Ash_Split__C"]["center"] == [-4, 0.5, 2.25], "part 2 second sub centre comes from split.json")
        check(subs["Ash_Split__D"]["center"] == [0, 7.825, 0], "part 3 sub centre comes from split.json")
        check(all(s["center"] != [9, 9, 9] for s in subs.values()), "readback centre must not be used for split subs")
        check("Asset" not in subs["Ash_Split__A"], "part 1 subs carry no Asset field")
        check(subs["Ash_Split__B"]["Asset"] == rb(2002) and subs["Ash_Split__C"]["Asset"] == rb(2002), "part 2 subs Asset = part 2 assetId")
        check(subs["Ash_Split__D"]["Asset"] == rb(2003), "part 3 sub Asset = part 3 assetId")
        check(subs["Ash_Split__A"]["operations"] == {"Asset": "op-2001"}, "part 1 operations.Asset")
        check(subs["Ash_Split__D"]["operations"] == {"Asset": "op-2003"}, "part 3 operations.Asset")
        check(set(subs) == {"Ash_Split__A", "Ash_Split__B", "Ash_Split__C", "Ash_Split__D"}, "stale Ash_Split__Old must be gone")
        models = reg["modelAssets"]
        check(set(k for k in models if k.startswith("Ash_Split")) == {"Ash_Split"}, "only part 1 makes a modelAssets entry")
        check(models["Ash_Split"]["assetId"] == rb(2001) and models["Ash_Split"]["operationId"] == "op-2001", "modelAssets from part 1")
        check(models["Ash_Split"]["source"] == "assets/source/overworld/upload/ashen/Ash_Split__p1.glb", "modelAssets source is part 1 glb")
        check(models["Ash_Split"]["moderationState"] == "Approved", "moderation carried from part 1")


def test_other_pieces_survive():  # (c)
    with fixture() as root:
        err = region_run({"ashen/Ash_Solo": ledger_full()["ashen/Ash_Solo"]})
        check(err is None, f"merge run failed: {err}")
        reg = load_reg(root)
        check(reg["modelAssets"]["Ash_Keep"] == EXISTING["modelAssets"]["Ash_Keep"], "Ash_Keep modelAssets unchanged")
        check(reg["pieces"]["Ash_Keep"] == EXISTING["pieces"]["Ash_Keep"], "Ash_Keep pieces unchanged")
        check(reg["pieces"]["Ash_Split"] == EXISTING["pieces"]["Ash_Split"], "pieces not in the ledger unchanged")
        check(reg["modelAssets"]["Ash_Split"] == EXISTING["modelAssets"]["Ash_Split"], "modelAssets not in the ledger unchanged")
        check(reg["note"] == EXISTING["note"], "note field kept")
        text = (root / "assets/ASHEN_KIT_UPLOADED.json").read_text(encoding="utf-8")
        check(text == json.dumps(reg, indent=2, sort_keys=True) + "\n", "registry written in indent=2, sort_keys, trailing-newline format")


def test_mismatch_writes_nothing():  # (d)
    with fixture() as root:
        before = snapshot(root)
        ledger = ledger_full()
        ledger["ashen/Ash_Split__p2"] = {"assetId": "3002", "operationId": "op-3002"}  # misses Ash_Split__C
        ledger["ashen/Ash_Nope"] = {"assetId": "1001", "operationId": "op-nope"}      # not in the manifest
        err = region_run(ledger)
        check(err is not None, "mismatched readback must fail")
        check("ashen/Ash_Split__p2" in err and "Ash_Split__C" in err, "error names the mismatched part and its missing sub")
        check("ashen/Ash_Nope" in err, "all errors are listed, not just the first")
        check(snapshot(root) == before, "a failed run must write nothing")


def test_missing_p1_fails():  # (e)
    with fixture() as root:
        before = snapshot(root)
        ledger = {k: v for k, v in ledger_full().items() if "__p1" not in k}
        err = region_run(ledger)
        check(err is not None and "no part 1" in err and "Ash_Split__p1" in err, f"missing p1 must fail clearly: {err}")
        check(snapshot(root) == before, "missing p1 must write nothing")
    with fixture() as root:
        err = region_run({k: v for k, v in ledger_full().items() if "__p" in k}, split_dir=None)
        check(err is not None and "Ash_Split.split.json" in err, "split keys without split_dir must fail clearly")
        ledger = {"ashen/Ash_Solo": ledger_full()["ashen/Ash_Solo"]}
        err = region_run(ledger, split_dir="split")
        check(err is None, "an unsplit key with split_dir set still works when the piece has no split.json")


def test_same_assetid_keeps_uploaded_date():  # (g)
    with fixture() as root:
        err = region_run(ledger_full())
        check(err is None, f"full run failed: {err}")
        models = load_reg(root)["modelAssets"]
        check(models["Ash_Solo"]["uploaded"] == "2026-01-05", "same assetId keeps the existing uploaded date (unsplit)")
        check(models["Ash_Split"]["uploaded"] == "2026-02-02", "same assetId keeps the existing uploaded date (split part 1)")
    changed = copy.deepcopy(EXISTING)
    changed["modelAssets"]["Ash_Solo"]["assetId"] = rb(777)
    with fixture(changed) as root:
        err = region_run(ledger_full())
        check(err is None, f"changed-id run failed: {err}")
        check(load_reg(root)["modelAssets"]["Ash_Solo"]["uploaded"] == date.today().isoformat(), "a new assetId gets today's date")


def test_cli_parses_old_and_new_forms():  # (f)
    captured = {}
    real = R.region
    R.region = lambda ledger, cache_path=None, split_dir=None: captured.update(ledger=ledger, cache=cache_path, split=split_dir)
    try:
        with tempfile.TemporaryDirectory() as tmp:
            lp = str(Path(tmp) / "ledger.json")
            Path(lp).write_text(json.dumps({"ashen/Ash_Solo": {"assetId": "1001"}}), encoding="utf-8")
            R.main(["region", lp])
            check(captured["split"] is None and captured["cache"] is None and "ashen/Ash_Solo" in captured["ledger"], "old 2-arg form parses")
            R.main(["region", lp, "--cache", "rb.json"])
            check(captured["split"] is None and captured["cache"] == "rb.json", "old form with --cache parses")
            R.main(["region", lp, "split", "--cache", "rb.json"])
            check(captured["split"] == "split" and captured["cache"] == "rb.json", "3-arg form with split_dir and --cache parses")
            R.main(["region", lp, "split"])
            check(captured["split"] == "split" and captured["cache"] is None, "3-arg form without --cache parses")
    finally:
        R.region = real


def run_all():
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_") and callable(v)]
    for t in tests:
        t()
    print(f"registry_readback: {CHECKS} checks passed")


if __name__ == "__main__":
    run_all()
