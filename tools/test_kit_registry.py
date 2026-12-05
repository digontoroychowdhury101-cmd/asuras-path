"""Tests for tools/assets/kit_registry.py. Fixtures live in a temp dir with obviously fake IDs; nothing is written to assets/ or src/."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/assets"))
import kit_registry as K  # noqa: E402

LUAU = ROOT / "work/bin/luau/luau-compile"
n = iter(range(900001, 999999))


def rid():
    return f"rbxassetid://{next(n)}"


def manifest(far=False):
    mat = "Bell_Far_A" if far else "Bell_Stone"
    maps = {"ColorMap": {"file": "c.png"}} if far else {"ColorMap": "c.png", "NormalMap": "n.png", "RoughnessMap": "r.png"}
    subs = ["Canopy_Tree_A_Far__Bark", "Canopy_Tree_A_Far__Leaves"] if far else ["Bell_Stair__Stone", "Bell_Stair__Rail"]
    piece = subs[0].split("__")[0]
    return {"materials": {mat: maps}, "pieces": {piece: {"sub_mesh_materials": {s: mat for s in subs}}}}, piece, subs


def entry(far=False):
    e = {"MeshId": rid(), "ColorMap": rid()}
    if not far:
        e.update(NormalMap=rid(), RoughnessMap=rid())
    return e


def build(root, kit, packs, far=False, reg=None, no_models=False):
    man, piece, subs = manifest(far)
    for p in packs:
        d = root / "assets/source/overworld/upload" / p
        d.mkdir(parents=True)
        (d / "upload_manifest.json").write_text(json.dumps(man))
    (root / "src/shared").mkdir(parents=True)
    pieces = {piece: {s: entry(far) for s in subs}} if reg is None else reg(piece, subs)
    models = {} if no_models else {pc: {"assetId": rid()} for pc in pieces}
    (root / f"assets/{K.KITS[kit][0]}_KIT_UPLOADED.json").write_text(json.dumps({"modelAssets": models, "pieces": pieces}))
    return piece, subs


def unmapped_registry_modules(root):
    """Problems (sorted) for registry modules that are missing from src/shared or absent from default.project.json.
    Modules come from kit_registry.KITS, the BiomeDressing kit loop and SliceDressing.RegistryModules; fails loudly if either Luau list is not found."""
    import re
    root = Path(root)
    biome = (root / "src/shared/BiomeDressing.luau").read_text(encoding="utf-8")
    slice_dressing = (root / "src/shared/SliceDressing.luau").read_text(encoding="utf-8")
    loop = re.search(r"for _, moduleName in \{([^}]*)\} do", biome)
    if not loop:
        raise RuntimeError("BiomeDressing kit loop 'for _, moduleName in { ... } do' not found in src/shared/BiomeDressing.luau")
    listed = re.search(r"SliceDressing\.RegistryModules = \{([^}]*)\}", slice_dressing)
    if not listed:
        raise RuntimeError("'SliceDressing.RegistryModules = { ... }' not found in src/shared/SliceDressing.luau")
    modules = {module for _, module, _ in K.KITS.values()}
    modules |= set(re.findall(r'"(\w+)"', loop.group(1)))
    modules |= set(re.findall(r'"(\w+)"', listed.group(1)))
    mapped = set()

    def walk(node):
        if isinstance(node, dict):
            for key, value in node.items():
                if key == "$path" and isinstance(value, str):
                    mapped.add(value)
                walk(value)
        elif isinstance(node, list):
            for item in node:
                walk(item)

    walk(json.loads((root / "default.project.json").read_text(encoding="utf-8")))
    problems = []
    for module in modules:
        rel = f"src/shared/{module}.luau"
        if not (root / rel).is_file():
            problems.append(f"{module}: no {rel}")
        if rel not in mapped:
            problems.append(f"{module}: not mapped in default.project.json")
    return sorted(problems)


class KitRegistry(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.root = Path(self.t.name)
        self.addCleanup(self.t.cleanup)

    def test_valid_write_parses(self):
        build(self.root, "slice", ["slice"])
        self.assertEqual(K.main(["slice", "--root", str(self.root)]), 0)
        out = self.root / "src/shared/SliceKitRegistry.luau"
        text = out.read_text()
        self.assertIn('["Bell_Stair__Stone"] = { MeshId = "rbxassetid://', text)
        if LUAU.exists():
            r = subprocess.run([str(LUAU), "--null", str(out)], capture_output=True, text=True)
            self.assertEqual(r.returncode, 0, r.stderr)

    def test_model_asset_emitted_per_sub_and_required(self):
        build(self.root, "slice", ["slice"])
        want = json.loads((self.root / "assets/SLICE_KIT_UPLOADED.json").read_text())["modelAssets"]["Bell_Stair"]["assetId"]
        self.assertEqual(K.main(["slice", "--root", str(self.root)]), 0)
        text = (self.root / "src/shared/SliceKitRegistry.luau").read_text()
        self.assertEqual(text.count(f'Asset = "{want}"'), 2)  # one per sub-mesh
        with tempfile.TemporaryDirectory() as t:  # no modelAssets entry: refused, never invented
            build(Path(t), "slice", ["slice"], no_models=True)
            self.assertTrue(any("modelAssets.Bell_Stair.assetId" in e for e in K.validate("slice", Path(t))[0]))
        with tempfile.TemporaryDirectory() as t:  # non-numeric model id refused
            build(Path(t), "slice", ["slice"])
            f = Path(t) / "assets/SLICE_KIT_UPLOADED.json"
            d = json.loads(f.read_text())
            d["modelAssets"]["Bell_Stair"]["assetId"] = "rbxassetid://abc"
            f.write_text(json.dumps(d))
            self.assertEqual(K.main(["slice", "--check", "--root", t]), 1)

    def test_split_piece_sub_asset_needs_centers(self):
        part2 = rid()

        def reg(p, s, centers):
            subs = {k: entry() for k in s}
            subs[s[1]]["Asset"] = part2
            if centers:
                for e in subs.values():
                    e["center"] = [0, 1, 0]
            return {p: subs}
        build(self.root, "slice", ["slice"], reg=lambda p, s: reg(p, s, False))
        self.assertTrue(any("needs a center" in e for e in K.validate("slice", self.root)[0]))
        with tempfile.TemporaryDirectory() as t:
            build(Path(t), "slice", ["slice"], reg=lambda p, s: reg(p, s, True))
            self.assertEqual(K.main(["slice", "--root", t]), 0)
            self.assertEqual((Path(t) / "src/shared/SliceKitRegistry.luau").read_text().count(f'Asset = "{part2}"'), 1)

    def test_check_writes_nothing(self):
        build(self.root, "slice", ["slice"])
        self.assertEqual(K.main(["slice", "--check", "--root", str(self.root)]), 0)
        self.assertFalse((self.root / "src/shared/SliceKitRegistry.luau").exists())

    def test_missing_sub_refused_unless_listed(self):
        build(self.root, "slice", ["slice"], reg=lambda p, s: {p: {s[0]: entry()}})
        self.assertEqual(K.main(["slice", "--root", str(self.root)]), 1)
        self.assertFalse((self.root / "src/shared/SliceKitRegistry.luau").exists())
        self.assertEqual(K.main(["slice", "--root", str(self.root), "--allow-missing", "Bell_Stair__Rail"]), 0)
        self.assertNotIn("Bell_Stair__Rail", (self.root / "src/shared/SliceKitRegistry.luau").read_text())

    def test_non_numeric_id_refused(self):
        def reg(p, s):
            bad = entry()
            bad["MeshId"] = "rbxassetid://12ab56"
            return {p: {s[0]: bad, s[1]: entry()}}
        build(self.root, "slice", ["slice"], reg=reg)
        errs, _ = K.validate("slice", self.root)
        self.assertTrue(any("MeshId" in e for e in errs))
        self.assertEqual(K.main(["slice", "--root", str(self.root)]), 1)
        self.assertFalse((self.root / "src/shared/SliceKitRegistry.luau").exists())

    def test_duplicate_mesh_id_and_unknown_sub_refused(self):
        def reg(p, s):
            a = entry()
            b = entry()
            b["MeshId"] = a["MeshId"]
            return {p: {s[0]: a, s[1]: b, p + "__Ghost": entry()}}
        build(self.root, "slice", ["slice"], reg=reg)
        errs, _ = K.validate("slice", self.root)
        self.assertTrue(any("already used" in e for e in errs))
        self.assertTrue(any("Ghost" in e for e in errs))

    def test_far_keys(self):
        piece, subs = build(self.root, "bellwood_far", ["bellwood_far"], far=True)
        self.assertEqual(K.main(["bellwood_far", "--root", str(self.root)]), 0)
        text = (self.root / "src/shared/BellwoodFarKitRegistry.luau").read_text()
        self.assertIn('["Canopy_Tree_A_Far"] = {', text)
        self.assertIn('["Canopy_Tree_A_Far__Leaves"] = {', text)
        self.assertNotIn("NormalMap", text)  # far materials carry a colour map only
        with tempfile.TemporaryDirectory() as t:  # the re-toned far atlases add Normal/Roughness/Metalness maps
            build(Path(t), "bellwood_far", ["bellwood_far"], far=True,
                  reg=lambda p, s: {p: {k: dict(entry(), MetalnessMap=rid()) for k in s}})
            self.assertEqual(K.main(["bellwood_far", "--check", "--root", t]), 0)

    def test_missing_required_map_refused(self):
        def reg(p, s):
            e = entry()
            del e["NormalMap"]
            return {p: {s[0]: e, s[1]: entry()}}
        build(self.root, "slice", ["slice"], reg=reg)
        self.assertEqual(K.main(["slice", "--check", "--root", str(self.root)]), 1)

    def test_extra_metalness_and_shared_maps_allowed(self):
        def reg(p, s):
            a, b = entry(), entry()
            a["MetalnessMap"] = rid()
            b["NormalMap"], b["RoughnessMap"] = a["NormalMap"], a["RoughnessMap"]  # Roblox dedupes identical images
            return {p: {s[0]: a, s[1]: b}}
        build(self.root, "slice", ["slice"], reg=reg)
        self.assertEqual(K.validate("slice", self.root)[0], [])

    def test_bad_metalness_id_refused(self):
        def reg(p, s):
            a = entry()
            a["MetalnessMap"] = "rbxassetid://abc"
            return {p: {s[0]: a, s[1]: entry()}}
        build(self.root, "slice", ["slice"], reg=reg)
        self.assertTrue(any("MetalnessMap" in e for e in K.validate("slice", self.root)[0]))

    def test_bare_far_pieces_allowed_but_partial_refused(self):
        bare = lambda: {"MeshId": rid(), "ColorMap": "", "NormalMap": "", "RoughnessMap": "", "MetalnessMap": ""}
        build(self.root, "bellwood_far", ["bellwood_far"], far=True, reg=lambda p, s: {p: {s[0]: bare(), s[1]: bare()}})
        self.assertEqual(K.main(["bellwood_far", "--root", str(self.root)]), 0)
        self.assertNotIn("ColorMap", (self.root / "src/shared/BellwoodFarKitRegistry.luau").read_text())
        with tempfile.TemporaryDirectory() as t:  # missing MeshId is refused even on a bare piece
            build(Path(t), "bellwood_far", ["bellwood_far"], far=True, reg=lambda p, s: {p: {s[0]: dict(bare(), MeshId=""), s[1]: bare()}})
            self.assertTrue(any("MeshId" in e for e in K.validate("bellwood_far", Path(t))[0]))

    def test_shared_mesh_id_still_refused(self):
        def reg(p, s):
            a = entry()
            return {p: {s[0]: a, s[1]: dict(entry(), MeshId=a["MeshId"])}}
        build(self.root, "slice", ["slice"], reg=reg)
        self.assertTrue(any("already used" in e for e in K.validate("slice", self.root)[0]))

    def _salt(self, pieces, reg):
        d = self.root / "assets/source/overworld/upload/saltreach"
        d.mkdir(parents=True, exist_ok=True)
        (d / "upload_manifest.json").write_text(json.dumps({"materials": {"Salt_Rope": {"ColorMap": "c.png"}}, "pieces": pieces}))
        (self.root / "assets/SALTREACH_KIT_UPLOADED.json").write_text(json.dumps(reg))
        return K.validate("saltreach", self.root)[0]

    def test_mesh_id_shared_across_model_assets_only(self):
        # Identical geometry dedupes to one mesh ID (Sword v1 and v2 share their wraps). The loaders find a sub inside its own
        # model asset, so the ID may repeat across models; within one model the MeshId lookup would be ambiguous.
        names = ("Sword_A", "Sword_B")
        mesh = rid()
        pieces = {p: {"sub_mesh_materials": {p + "__Wraps": "Salt_Rope"}} for p in names}
        reg = {"modelAssets": {p: {"assetId": rid()} for p in names},
               "pieces": {p: {p + "__Wraps": {"MeshId": mesh, "ColorMap": rid()}} for p in names}}
        self.assertEqual(self._salt(pieces, reg), [])
        reg["modelAssets"]["Sword_B"] = reg["modelAssets"]["Sword_A"]
        self.assertTrue(any("Sword_B__Wraps.MeshId" in e and "already used by Sword_A__Wraps" in e for e in self._salt(pieces, reg)))

    def test_embedded_maps_name_the_required_slots(self):
        # A GLB that carries its own atlas lists it under embedded_maps_per_material (saltreach_tomb.py); those slots are then required,
        # and a map it does not list is refused. The importer derives MetalnessMap from the packed metallicRoughness map.
        slots = {s: [2048, 2048] for s in ("ColorMap", "NormalMap", "RoughnessMap")}
        pieces = {"Qasr_Gate": {"sub_mesh_materials": {"Qasr_Gate__Body": "Qasr_Atlas"}, "embedded_maps_per_material": {"Qasr_Atlas": slots}}}
        body = dict(entry(), MetalnessMap=rid())
        reg = {"modelAssets": {"Qasr_Gate": {"assetId": rid()}}, "pieces": {"Qasr_Gate": {"Qasr_Gate__Body": body}}}
        self.assertEqual(self._salt(pieces, reg), [])
        del body["NormalMap"]
        self.assertTrue(any("Qasr_Gate__Body.NormalMap" in e for e in self._salt(pieces, reg)))
        body["NormalMap"] = rid()
        pieces["Qasr_Gate"]["embedded_maps_per_material"] = {"Qasr_Atlas": {"ColorMap": [2048, 2048]}}
        self.assertTrue(any("Qasr_Gate__Body.NormalMap: material Qasr_Atlas has no such map" in e for e in self._salt(pieces, reg)))

    def _vesp(self, reg=None):
        for pack in ("kit", "props", "trees"):
            d = self.root / "assets/source/vesperhold" / pack
            d.mkdir(parents=True)
            piece = {"kit": "Arcade_Bay_40", "props": "Hooded_Statue_A", "trees": "Dead_Pine_Snapped_A"}[pack]
            (d / "manifest.json").write_text(json.dumps({"pieces": {piece: {"sub_meshes": {piece + "__Stone": 10}}}}))
        (self.root / "src/shared").mkdir(parents=True)
        if reg is not None:
            (self.root / "assets/VESPERHOLD_KIT_UPLOADED.json").write_text(json.dumps(reg))

    def test_vesperhold_absent_registry_writes_empty_module(self):
        self._vesp()
        self.assertEqual(K.main(["vesperhold", "--root", str(self.root)]), 0)
        self.assertNotIn("MeshId", (self.root / "src/shared/VesperholdKitRegistry.luau").read_text())

    def test_vesperhold_three_packs_one_module_maps_optional(self):
        names = {"Arcade_Bay_40": "kit", "Hooded_Statue_A": "props", "Dead_Pine_Snapped_A": "trees"}
        reg = {"modelAssets": {p: {"assetId": rid()} for p in names}, "pieces": {p: {p + "__Stone": {"MeshId": rid(), "ColorMap": rid()}} for p in names}}
        self._vesp(reg)
        self.assertEqual(K.main(["vesperhold", "--root", str(self.root)]), 0)
        text = (self.root / "src/shared/VesperholdKitRegistry.luau").read_text()
        for p in names:
            self.assertIn(f'["{p}__Stone"]', text)

    def test_landmark_split_piece_reads_landmark_manifest(self):
        d = self.root / "assets/source/landmarks/bellwood_face"
        d.mkdir(parents=True)
        subs = ["Bellwood_GiantFace__Shell", "Bellwood_GiantFace__Floor"]
        (d / "manifest.json").write_text(json.dumps({"pieces": {"Bellwood_GiantFace": {"sub_meshes": {s: 10 for s in subs}}}}))
        for pack in ("bellwood_temple", "bellwood_temple_colossal", "bellwood_colonnade", "bellwood_lotus", "bellwood_maple", "bellwood_beads", "bellwood_footings", "bellwood_root_grip", "amberfall_bridge", "amberfall_monastery", "saltreach_palace", "titan_underhall_kit", "starless_observatory_kit"):  # every landmark pack needs its manifest
            t = self.root / "assets/source/landmarks" / pack
            t.mkdir(parents=True)
            (t / "manifest.json").write_text(json.dumps({"pieces": {}}))
        gate = "Bellwood_GateTowers"
        gate_sub = gate + "__Stone"
        g = self.root / "assets/source/landmarks/bellwood_gate"
        g.mkdir(parents=True)
        (g / "manifest.json").write_text(json.dumps({"pieces": {gate: {"sub_meshes": {gate_sub: 10}}}}))
        (self.root / "src/shared").mkdir(parents=True)
        # Split across two model assets: the second part's sub names its own Asset, and both carry centers.
        reg = {"modelAssets": {"Bellwood_GiantFace": {"assetId": rid()}}, "pieces": {"Bellwood_GiantFace": {
            subs[0]: {"MeshId": rid(), "center": [0, 1, 2]}, subs[1]: {"MeshId": rid(), "Asset": rid(), "center": [3, 0, -1]}}}}
        reg["modelAssets"][gate] = {"assetId": rid()}
        reg["pieces"][gate] = {gate_sub: {"MeshId": rid()}}
        (self.root / "assets/LANDMARK_KIT_UPLOADED.json").write_text(json.dumps(reg))
        self.assertEqual(K.main(["landmark", "--root", str(self.root)]), 0)
        text = (self.root / "src/shared/LandmarkKitRegistry.luau").read_text()
        self.assertIn('["Bellwood_GiantFace__Floor"]', text)
        self.assertIn(f'["{gate_sub}"]', text)
        del reg["pieces"]["Bellwood_GiantFace"][subs[1]]["center"]
        (self.root / "assets/LANDMARK_KIT_UPLOADED.json").write_text(json.dumps(reg))
        self.assertTrue(any("needs a center" in e for e in K.validate("landmark", self.root)[0]))

    def test_landmark_lotus_pack_registers_floating_pieces(self):
        # The lake lotus / lily-pad kit (assets/source/landmarks/bellwood_lotus) validates and writes with the other landmark packs.
        packs = {"bellwood_face": {}, "bellwood_temple": {}, "bellwood_gate": {}, "bellwood_temple_colossal": {}, "bellwood_colonnade": {}, "bellwood_maple": {}, "bellwood_beads": {}, "bellwood_footings": {},
                 "bellwood_root_grip": {}, "amberfall_bridge": {}, "amberfall_monastery": {}, "saltreach_palace": {}, "titan_underhall_kit": {}, "starless_observatory_kit": {},
                 "bellwood_lotus": {"LilyPad_Cluster_A": ["LilyPad_Cluster_A__Pad"], "Lotus_Bloom_A": ["Lotus_Bloom_A__Pad", "Lotus_Bloom_A__Petals"]}}
        for pack, pieces in packs.items():
            d = self.root / "assets/source/landmarks" / pack
            d.mkdir(parents=True)
            (d / "manifest.json").write_text(json.dumps({"pieces": {p: {"sub_meshes": {s: 10 for s in subs}} for p, subs in pieces.items()}}))
        (self.root / "src/shared").mkdir(parents=True)
        lotus = packs["bellwood_lotus"]
        reg = {"modelAssets": {p: {"assetId": rid()} for p in lotus},
               "pieces": {p: {s: {"MeshId": rid(), "ColorMap": rid(), "NormalMap": rid()} for s in subs} for p, subs in lotus.items()}}
        (self.root / "assets/LANDMARK_KIT_UPLOADED.json").write_text(json.dumps(reg))
        self.assertEqual(K.main(["landmark", "--root", str(self.root)]), 0)
        text = (self.root / "src/shared/LandmarkKitRegistry.luau").read_text()
        for subs in lotus.values():
            for s in subs:
                self.assertIn(f'["{s}"]', text)
        del reg["pieces"]["Lotus_Bloom_A"]["Lotus_Bloom_A__Petals"]  # a sub the manifest lists but the upload lacks is refused
        (self.root / "assets/LANDMARK_KIT_UPLOADED.json").write_text(json.dumps(reg))
        self.assertTrue(any("Lotus_Bloom_A__Petals" in e for e in K.validate("landmark", self.root)[0]))

    def test_landmark_kit_includes_maple_pack(self):
        # The floating red maple leaves (assets/source/landmarks/bellwood_maple) are a landmark pack beside the lotus kit.
        self.assertIn("bellwood_maple", K.KITS["landmark"][2])

    def test_landmark_kit_includes_abbot_beads_pack(self):
        # The Fallen Abbot's beads and tray on Shen's relic altar (assets/source/landmarks/bellwood_beads).
        self.assertIn("bellwood_beads", K.KITS["landmark"][2])

    def test_landmark_kit_includes_temple_footings_pack(self):
        # Bedrock, buttress and scree that seat the colossal temple's rear and flank walls (assets/source/landmarks/bellwood_footings).
        self.assertIn("bellwood_footings", K.KITS["landmark"][2])

    def test_landmark_kit_includes_root_grip_pack(self):
        # The hero tree's braided roots on the colossal temple's lower terraces (assets/source/landmarks/bellwood_root_grip).
        self.assertIn("bellwood_root_grip", K.KITS["landmark"][2])

    def test_landmark_kit_includes_amberfall_bridge_pack(self):
        # Amberfall's Broken Ravine Bridge across the chasm (assets/source/landmarks/amberfall_bridge).
        self.assertIn("amberfall_bridge", K.KITS["landmark"][2])

    def test_landmark_kit_includes_amberfall_monastery_pack(self):
        # Amberfall's Cliff Monastery on the chasm's west wall (assets/source/landmarks/amberfall_monastery).
        self.assertIn("amberfall_monastery", K.KITS["landmark"][2])

    def test_landmark_kit_includes_titan_underhall_pack(self):
        # The Slumbering Titan's drowned hall: pillars and dais (assets/source/landmarks/titan_underhall_kit).
        self.assertIn("titan_underhall_kit", K.KITS["landmark"][2])

    def test_landmark_kit_includes_saltreach_palace_pack(self):
        # Saltreach's Buried Salt Palace on the rise north of the salt pan (assets/source/landmarks/saltreach_palace).
        self.assertIn("saltreach_palace", K.KITS["landmark"][2])

    def test_vesperhold_mesh_id_shared_across_pieces_only(self):
        # Roblox dedupes identical geometry (both hooded statues' plinths); the loader resolves each piece inside its own model.
        names = {"Arcade_Bay_40": "kit", "Hooded_Statue_A": "props", "Dead_Pine_Snapped_A": "trees"}
        mesh = rid()
        reg = {"modelAssets": {p: {"assetId": rid()} for p in names}, "pieces": {p: {p + "__Stone": {"MeshId": mesh}} for p in names}}
        self._vesp(reg)
        self.assertEqual(K.validate("vesperhold", self.root)[0], [])
        man = self.root / "assets/source/vesperhold/kit/manifest.json"
        man.write_text(json.dumps({"pieces": {"Arcade_Bay_40": {"sub_meshes": {"Arcade_Bay_40__Stone": 10, "Arcade_Bay_40__Trim": 10}}}}))
        reg["pieces"]["Arcade_Bay_40"]["Arcade_Bay_40__Trim"] = {"MeshId": mesh}
        (self.root / "assets/VESPERHOLD_KIT_UPLOADED.json").write_text(json.dumps(reg))
        self.assertTrue(any("already used by Arcade_Bay_40__" in e for e in K.validate("vesperhold", self.root)[0]))

    def test_vesperhold_unknown_sub_refused(self):
        reg = {"modelAssets": {"Arcade_Bay_40": {"assetId": rid()}}, "pieces": {"Arcade_Bay_40": {"Arcade_Bay_40__Ghost": {"MeshId": rid()}}}}
        self._vesp(reg)
        self.assertEqual(K.main(["vesperhold", "--check", "--allow-missing", "Hooded_Statue_A", "--allow-missing", "Dead_Pine_Snapped_A", "--allow-missing", "Arcade_Bay_40", "--root", str(self.root)]), 1)

    def test_every_registry_module_is_mapped_in_project(self):
        # A registry module missing from default.project.json silently falls back to placeholder geometry in the built place.
        self.assertEqual(unmapped_registry_modules(ROOT), [])



if __name__ == "__main__":
    unittest.main()
