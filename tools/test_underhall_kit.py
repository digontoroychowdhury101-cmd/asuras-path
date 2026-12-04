"""Check the Titan Underhall kit offline. Set UNDERHALL_MANIFEST to use a copy."""

import json
import math
import os
import re
import sys
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "assets/source/landmarks/titan_underhall_kit/manifest.json"
UPLOADED = ROOT / "assets/LANDMARK_KIT_UPLOADED.json"
REGISTRY = ROOT / "src/shared/LandmarkKitRegistry.luau"
LEDGER = ROOT / "work/titan_underhall_upload/uploads.json"

ASSET_ID = re.compile(r"rbxassetid://[1-9][0-9]*")
MAP_FIELDS = ("ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap")
PIECE_BLOCK = re.compile(r'^\t\["(Underhall_[^"]+)"\] = \{\n(.*?)^\t\},$', re.M | re.S)
SUB_MESH_ROW = re.compile(r'^\t\t\["([^"]+)"\] = \{(.*)\},$', re.M)
ASSET_FIELD = re.compile(r'\b(Asset|MeshId|ColorMap|NormalMap|RoughnessMap|MetalnessMap)\s*=\s*"([^"]*)"')


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


class UnderhallKitTests(unittest.TestCase):
    pending = []

    @classmethod
    def setUpClass(cls):
        cls.manifest_path = Path(os.environ.get("UNDERHALL_MANIFEST", MANIFEST))
        cls.pieces = read_json(cls.manifest_path)["pieces"]
        uploaded = read_json(UPLOADED)
        cls.models = {
            name: entry for name, entry in uploaded["modelAssets"].items()
            if name.startswith("Underhall_")
        }
        cls.uploaded = {
            name: entry for name, entry in uploaded["pieces"].items()
            if name.startswith("Underhall_")
        }
        cls.registry = {
            name: {sub: dict(ASSET_FIELD.findall(row)) for sub, row in SUB_MESH_ROW.findall(block)}
            for name, block in PIECE_BLOCK.findall(REGISTRY.read_text(encoding="utf-8"))
        }
        cls.registered = cls.models.keys() | cls.uploaded.keys() | cls.registry.keys()
        cls.pending = sorted(cls.pieces.keys() - cls.registered)

    def test_manifest_assets(self):
        for name, piece in self.pieces.items():
            for sub, tris in piece["sub_meshes"].items():
                with self.subTest(piece=name, sub_mesh=sub):
                    self.assertTrue(type(tris) is int and tris < 20000,
                                    f"{name}/{sub} has {tris!r} tris, expected fewer than 20000")
            for role, resolution in piece["map_resolution"].items():
                with self.subTest(piece=name, map_role=role):
                    self.assertTrue(type(resolution) is int and resolution == 2048,
                                    f"{name}/{role} map resolution is {resolution!r}, expected 2048")
            with self.subTest(piece=name, field="no_decimation"):
                self.assertIs(piece.get("no_decimation"), True, f"{name} must set no_decimation to true")
            with self.subTest(piece=name, field="file"):
                file = Path(piece["file"])
                self.assertTrue(file.name == str(file) and file.suffix.lower() == ".glb",
                                f"{name} must name a .glb next to the manifest")
                self.assertTrue((self.manifest_path.parent / file).is_file(),
                                f"{name} is missing {file} next to {self.manifest_path}")

    def test_colliders(self):
        for name, piece in self.pieces.items():
            for index, collider in enumerate(piece.get("colliders", []), start=1):
                with self.subTest(piece=name, collider=index):
                    self.assertIn(collider.get("shape"), ("Box", "Cylinder", "Ball"))
                    size = collider.get("size")
                    self.assertTrue(
                        isinstance(size, list) and len(size) == 3
                        and all(type(value) in (int, float) and value > 0 and math.isfinite(value)
                                for value in size),
                        f"expected three positive finite size values, got {size!r}",
                    )

    def test_registry(self):
        for name in sorted(self.registered):
            with self.subTest(piece=name):
                self.assertIn(name, self.pieces, "registered piece is missing from the manifest")
                self.assertIn(name, self.models, "missing from uploaded JSON modelAssets")
                self.assertIn(name, self.uploaded, "missing from uploaded JSON pieces")
                self.assertIn(name, self.registry, "missing from the Luau registry")
                model_id = self.models[name].get("assetId", "")
                self.assertRegex(model_id, ASSET_ID, "invalid model assetId in uploaded JSON")
                sub_meshes = set(self.pieces[name]["sub_meshes"])
                self.assertSetEqual(set(self.uploaded[name]), sub_meshes, "uploaded JSON sub-meshes")
                self.assertSetEqual(set(self.registry[name]), sub_meshes, "Luau registry sub-meshes")
                for sub, entry in self.uploaded[name].items():
                    with self.subTest(sub_mesh=sub):
                        expected = {"Asset": entry.get("Asset") or model_id, "MeshId": entry.get("MeshId", "")}
                        expected.update({field: entry[field] for field in MAP_FIELDS if entry.get(field)})
                        for field, asset_id in expected.items():
                            self.assertRegex(asset_id, ASSET_ID, f"invalid {field} in uploaded JSON")
                        self.assertDictEqual(self.registry[name][sub], expected, "Luau asset IDs differ from JSON")

    def test_upload_ledger(self):
        if not LEDGER.exists():
            self.skipTest("upload ledger is absent")
        uploads = read_json(LEDGER)
        for name, model in self.models.items():
            with self.subTest(piece=name):
                key = f"landmark/{name}"
                self.assertIn(key, uploads, "registered model is missing from the upload ledger")
                entry = uploads[key]
                self.assertEqual(f"rbxassetid://{entry['assetId']}", model["assetId"], "ledger model assetId")
                self.assertEqual(entry["operationId"], model["operationId"], "ledger operationId")


def print_ascii(message):
    print(message.encode("ascii", errors="backslashreplace").decode("ascii"))


class CheckResult(unittest.TestResult):
    def __init__(self):
        super().__init__()
        self.problems = []

    def startTest(self, test):
        super().startTest(test)
        self.problems = []

    def addSubTest(self, test, subtest, err):
        super().addSubTest(test, subtest, err)
        if err is not None:
            self.problems.append(f"{subtest}: {err[1]}")

    def addFailure(self, test, err):
        super().addFailure(test, err)
        self.problems.append(str(err[1]))

    def addError(self, test, err):
        super().addError(test, err)
        print_ascii(f"FAIL {test}: {err[1]}")

    def stopTest(self, test):
        group = test.id().rsplit(".test_", 1)[-1].replace("_", " ")
        if self.problems:
            print_ascii(f"FAIL {group}")
            for problem in self.problems:
                print_ascii(f"  {problem}")
        elif self.skipped and self.skipped[-1][0] == test:
            print_ascii(f"SKIP {group}: {self.skipped[-1][1]}")
        elif not self.errors or self.errors[-1][0] != test:
            print_ascii(f"PASS {group}")
        super().stopTest(test)


def main():
    result = CheckResult()
    unittest.defaultTestLoader.loadTestsFromTestCase(UnderhallKitTests).run(result)
    pending = UnderhallKitTests.pending
    for name in pending:
        print_ascii(f"{name}: pending registration")
    checks = result.testsRun - len(result.skipped)
    failures = len(result.failures) + len(result.errors)
    pending_names = ", ".join(pending) or "none"
    print_ascii(f"Summary: {checks} checks run, {failures} failures, pending registration ({len(pending)}): {pending_names}")
    return 0 if result.wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
