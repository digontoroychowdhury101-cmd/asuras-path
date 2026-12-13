"""Exercise the Bellwood tree delta CLI with synthetic packs and registries."""

import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory


TOOL = Path(__file__).resolve().parent / "assets/bellwood_tree_delta.py"
KIT = "Bellwood_ColossalTemple"


def part(section):
    return f"{KIT}__{section}_01_Part01"


def run_cli(folder, manifest, expected_exit=0):
    registry = folder / "registry.luau"
    registry.write_text(
        'return {\n'
        f'\t["{KIT}"] = {{\n'
        + "".join(
            f'\t\t["{part(section)}"] = {{ MeshId = "fake" }},\n'
            for section in ("Tile07", "Roots02", "CrownShoots24", "Masonry04", "BarkTwigs03", "Crown42")
        )
        + '\t},\n\t["OtherKit__Roots02_01_Part01"] = {},\n}\n',
        encoding="utf-8",
    )
    manifest_path = folder / "manifest.json"
    manifest_path.write_text(manifest, encoding="utf-8")
    output = folder / "delta.json"
    result = subprocess.run(
        [sys.executable, str(TOOL), str(manifest_path), "--registry", str(registry), "--out", str(output)],
        cwd=folder, capture_output=True, text=True,
    )
    assert result.returncode == expected_exit, result.stderr.strip() or result.stdout.strip()
    if expected_exit == 2:
        assert not output.exists()
        return result.stderr

    delta, end = json.JSONDecoder().raw_decode(result.stdout)
    assert json.loads(output.read_text(encoding="utf-8")) == delta
    return delta, result.stdout[end:].strip("\n"), result.stderr


def manifest_for(parts):
    return json.dumps({"pieces": {KIT: {"sub_meshes": parts}}})


def test_tree_delta(folder):
    parts = dict.fromkeys(map(part, (
        "Roots17", "Roots00", "Crown07", "BarkTwigs05", "Roots16", "Roots15", "CrownShoots04",
    )), 1200)
    parts[part("Roots17")] = 18000
    manifest = json.dumps({"pieces": {
        "OtherKit": {"sub_meshes": {part("Tile09"): 1}},
        KIT: {"sub_meshes": parts},
    }})
    delta, block, stderr = run_cli(folder, manifest)
    assert delta == {
        "remove": [part("BarkTwigs03"), part("Crown42"), part("CrownShoots24"), part("Roots02")],
        "keep": 2,
        "add": sorted(parts),
        "foreign": [],
        "replaces": [part("BarkTwigs05"), part("Roots00"), part("Roots15")],
        "triangles": 18000,
    }, delta
    assert block.splitlines() == [
        "Replaces = {",
        f'\t\t\t\t\t"{part("BarkTwigs05")}", "{part("Roots00")}",',
        f'\t\t\t\t\t"{part("Roots15")}",',
        "\t\t\t\t},",
    ], repr(block)
    assert not stderr, stderr


def test_single_piece_fallback(folder):
    parts = {part("CrownShoots11"): 30}
    manifest = json.dumps({"pieces": {"TreeExport": {"sub_meshes": parts}}})
    delta, _, _ = run_cli(folder, manifest)
    assert delta["add"] == list(parts) and delta["foreign"] == [], delta


def test_foreign_parts(folder):
    parts = {part("Masonry04"): 900, part("CrownShootsExtra08"): 100}
    delta, _, stderr = run_cli(folder, manifest_for(parts), expected_exit=1)
    assert delta["add"] == delta["foreign"] == sorted(parts), delta
    assert all(name in stderr for name in parts), stderr


def test_triangle_limit(folder):
    delta, _, stderr = run_cli(folder, manifest_for({part("Roots04"): 18001}), expected_exit=1)
    assert delta["triangles"] == 18001 and delta["foreign"] == [], delta
    assert "18001" in stderr and "18000" in stderr, stderr


def test_both_violations(folder):
    name = part("Tile01")
    delta, _, stderr = run_cli(folder, manifest_for({name: 18002}), expected_exit=1)
    assert delta["foreign"] == [name] and delta["triangles"] == 18002, delta
    assert name in stderr and "18002" in stderr and "18000" in stderr, stderr


def test_tier_letters(folder):
    parts = dict.fromkeys(map(part, ("RootsR02", "BarkTwigsR03", "BarkTwigsF20", "CrownM07", "CrownShootsF11")), 900)
    parts[part("CrownShootsExtraF08")] = 100
    parts["Bellwood_ColossalTemple__CrownF54_01a_Part02"] = parts["Bellwood_ColossalTemple__CrownR36_01aab_Part01"] = 900
    delta, _, _ = run_cli(folder, manifest_for(parts), expected_exit=1)
    assert delta["foreign"] == [part("CrownShootsExtraF08")], delta
    assert delta["replaces"] == [part("BarkTwigsR03"), part("RootsR02")], delta


def test_parse_errors(folder):
    assert "error:" in run_cli(folder, "{", expected_exit=2)
    assert "error:" in run_cli(folder, manifest_for({part("Roots02"): "900"}), expected_exit=2)


def main():
    tests = (test_tree_delta, test_single_piece_fallback, test_foreign_parts,
             test_triangle_limit, test_both_violations, test_tier_letters, test_parse_errors)
    for test in tests:
        try:
            with TemporaryDirectory() as folder:
                test(Path(folder))
        except (AssertionError, ValueError, OSError) as error:
            print(f"FAIL {test.__name__}: {error}")
            return 1
    print(f"bellwood tree delta: {len(tests)} passed, 0 failed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
