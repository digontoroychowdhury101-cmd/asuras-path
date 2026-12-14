"""Run with stock Python, without bpy, NumPy or generated assets."""
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent/"blender/overworld/forest_look"))
import ancient_giant as giant


def test_giant():
    assert set(giant.SPECS) == {"Ancient_Giant_A", "Ancient_Giant_B"}
    assert giant.SIZE == 2048 and giant.CAP == 18000
    assert .8 <= giant.DEPTH <= 1.5
    pieces = {}
    layouts = []
    for name, s in giant.SPECS.items():
        plan = giant.layout(s)
        assert plan == giant.layout(s)
        layouts.append([r["angle"] for r in plan["roots"]])
        assert 230 <= s["height"] <= 260 and 150 <= s["base"] <= 170
        assert 24 <= s["diameter"] <= 30 and 40 <= s["flare"] <= 48
        assert 2 <= s["diameter"]*math.pi/giant.FURROWS <= 3
        assert 2 <= s["lean"] <= 5 and 3 <= s["seat"] <= 4
        assert 90 <= s["width"] <= 130
        assert 8 <= len(plan["roots"]) <= 9
        assert any(r["arch"] for r in plan["roots"])
        for r in plan["roots"]:
            assert 30 <= r["reach"]-10 <= r["reach"] <= 60
            assert 6 <= r["start"] <= 12 and 6 <= r["diameter"] <= 8
            assert r["forks"] in (1, 2)
        assert 4 <= len(plan["limbs"]) <= 6
        for limb in plan["limbs"]:
            assert 120 <= limb["start"] <= 170 and 30 <= limb["reach"] <= 50
        assert 25 <= len(plan["drops"]) <= 45
        assert all(6 <= d <= 20 for d in plan["drops"])
        counts = giant.budgets(plan)
        forks = sum(r["forks"] for r in plan["roots"])
        assert counts == dict(Trunk=160*(54*2+2), Roots=s["roots"]*20*58+forks*10*30,
                              Limbs=s["limbs"]*(24*62+3*12*34),
                              Crown_1=48*48*4, Crown_2=48*48*4, MossHang=s["strands"]*10*4)
        assert all(0 < n < 18000 for n in counts.values())
        bounds = {r: ([-50, -s["seat"], -55], [50, s["height"], 55]) for r in counts}
        pieces[name] = giant.piece(name, counts, bounds, 1234)
        print(name, counts, "total", sum(counts.values()), "forks", forks)
    a, b = giant.SPECS.values()
    assert a["seed"] != b["seed"] and layouts[0][0] != layouts[1][0]
    assert giant.layout(dict(a, seed=b["seed"]))["roots"] != giant.layout(a)["roots"]
    pack = json.loads(json.dumps(giant.manifest(pieces)))
    assert pack["no_ids_yet"] and pack["tri_cap_per_sub_mesh"] == 18000
    assert set(pack["pieces"]) == set(giant.SPECS)
    for name, p in pack["pieces"].items():
        assert p["file"] == name+".glb" and p["file_size_bytes"] == 1234
        assert p["pivot_studs"] == [0, 0, 0] and "Y up" in p["pivot"]
        s = giant.SPECS[name]
        assert p["size_studs_xyz_roblox"] == [100, s["height"]+s["seat"], 110]
        assert p["tris_total"] == sum(p["sub_meshes"].values())
        assert set(p["sub_meshes"]) == set(p["sub_mesh_materials"]) == set(p["parts"])
        for role in giant.ROLES:
            key = name+"__"+role
            mat = p["sub_mesh_materials"][key]
            part = p["parts"][key]
            assert part["tris"] == p["sub_meshes"][key]
            assert part["size_studs_xyz_roblox"] == p["size_studs_xyz_roblox"]
            slots = pack["materials"][mat]
            assert slots == p["maps_per_material"][mat] == part["maps"]
            required = {"ColorMap"}
            if role != "MossHang":
                required.add("NormalMap")
            if role in ("Trunk", "Roots", "Limbs"):
                required.add("RoughnessMap")
            assert set(slots) == required
            for k, item in slots.items():
                assert item == dict(file=f"maps/{mat}_{k[:-3]}.png", size_px=[2048, 2048])


if __name__ == "__main__":
    test_giant()
    print("Ancient Giant spec passed")
