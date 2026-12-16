"""Bellwood landmark: braided cords over the hero tree's trunk below the fork (16 Dec 2026, v22 trunk job).

The creator's stair plate shows the trunk as a bundle of twisted cords with dark crevices between them, spreading at its
foot into cords that pour over the upper roofs. The live v22 trunk is one fluted column: its 18 strands are 3-7.5 studs
thick against a 40-stud core and mostly sunk, they turn 0.34 rad per segment, and the column runs straight into the roofs.
This adds, without touching any live sub-mesh:
  1. CORDS cords 4.5-8 studs thick, half proud of the live bark, so neighbours leave V crevices between them;
  2. a visible twist (about 110-140 deg from fork to trunk foot), with one cord in four counter-wound so the bundle reads braided;
  3. at the roof the trunk passes through, each front-facing cord turns outward and drapes over that roof, then buries
     its tip in the tiles or a wall.
Every cord's top end is buried in the bark under the fork (the trunk's own leaders stay as built), and every draped
sample sits pressed into the roof below it. No span hangs in the air.

Run on the built v21c scene as a pre-pass, like crown_fans.py (never saves the blend):
  blender -b <bellwood_stair_reference.blend> -P tools/blender/landmarks/bellwood_trunk_cords.py -P <next script>
It adds object Bellwood_Colossal_RootsCords with the live bark material. The pack (preserve_pack.py, role RootsCords)
names its sub-meshes Bellwood_ColossalTemple__RootsCords..., which LandmarkWorld tints with the bark tint ("Roots").
Env: CORDS_OUT (report folder; default work/claude-bellwood-v22/cords). Units: studs, Z up, the recipe's own axes.
"""
import json
import math
import os
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "assets/source/landmarks/bellwood_temple_colossal"))
sys.path.insert(0, str(ROOT / "tools/blender"))
from stair_reference import TRUNK  # the live trunk's centre line: (x, y, z) controls, z rising
from lobby_kit_geo import Mesh

OUT = Path(os.environ.get("CORDS_OUT", ROOT / "work/claude-bellwood-v22/cords")).resolve()
PREFIX = "Bellwood_Colossal_"
ROLE = "RootsCords"
SEED, CORDS, SIDES, STEP = 1612, 26, 16, 3.0
TRUNK_R = [40, 39, 34, 30, 26, 22]  # stair_reference's trunk radii at the TRUNK controls
STONE = ("Tile", "Masonry", "Lacquer", "Soffit", "DarkStone", "Gold")
UP = Vector((0, 0, 1))


def bvh(obj):
    m = obj.matrix_world
    return BVHTree.FromPolygons([m @ v.co for v in obj.data.vertices], [p.vertices[:] for p in obj.data.polygons])


def axis(z):
    """Trunk centre and nominal radius at height z (linear between the recipe's controls)."""
    z = min(max(z, TRUNK[0].z), TRUNK[-1].z)
    for i in range(len(TRUNK) - 1):
        a, b = TRUNK[i], TRUNK[i + 1]
        if a.z <= z <= b.z:
            t = (z - a.z) / (b.z - a.z)
            return a.lerp(b, t), TRUNK_R[i] + (TRUNK_R[i + 1] - TRUNK_R[i]) * t
    return TRUNK[-1].copy(), TRUNK_R[-1]


def smooth(values, passes=3):
    for _ in range(passes):
        values = [values[0]] + [(values[i - 1] + 2 * values[i] + values[i + 1]) / 4 for i in range(1, len(values) - 1)] + [values[-1]]
    return values


def build(bark, stone):
    rng = random.Random(SEED)
    cords = []
    for i in range(CORDS):
        c = {"id": i, "theta0": i * math.tau / CORDS + rng.uniform(-.09, .09),
             "wind": -.7 if i % 4 == 3 else 1.0, "twist": rng.uniform(1.9, 2.4),
             "z_top": rng.uniform(440, 490), "r": rng.uniform(4.5, 8.0), "drape_len": rng.uniform(55, 120)}
        # descend the trunk: the cord's centre sits on the live bark (half proud), buried under the fork
        zs = [c["z_top"] - k * STEP for k in range(int((c["z_top"] - TRUNK[0].z - 8) / STEP))]
        ring = []
        for z in zs:
            a, nominal = axis(z)
            th = c["theta0"] + c["wind"] * c["twist"] * (c["z_top"] - z) / (c["z_top"] - TRUNK[0].z)
            d = Vector((math.cos(th), math.sin(th), 0))
            hit = bark.ray_cast(a, d, nominal * 1.6)  # from inside the fused shell outward: its first face is the bark
            rs = (hit[0] - a).length if hit[0] is not None else nominal
            ring.append((z, a, d, min(max(rs, nominal * .75), nominal * 1.3)))
        rs = smooth([r for *_, r in ring])
        pts, radii, outs, roof_at = [], [], [], None
        for k, ((z, a, d, _), r_s) in enumerate(zip(ring, rs)):
            top = c["z_top"] - z  # studs below the cord's top
            sink = -1.3 + 1.3 * min(1.0, top / 45)  # -1.3 r (buried) at the top -> centre on the bark 45 studs down
            r = c["r"] * (.2 + .8 * min(1.0, top / 45))  # and thin there, so no blunt end shows under the fork
            p = a + d * (r_s + sink * c["r"])
            below = stone.ray_cast(p, -UP, r + STEP)
            pts.append(p); radii.append(r); outs.append(d)
            if below[0] is not None and top > 45:  # the roof the trunk passes through: turn out over it
                roof_at = k
                break
        c["drape"], c["stop"] = 0, "length" if roof_at is not None else "trunk foot"
        if roof_at is None:  # reached the trunk foot under cover: bury the end in the bark
            for j in range(1, 4):
                pts[-j] = pts[-j] - ring[len(pts) - j][2] * c["r"] * (1.2 - .3 * j)
        else:
            p, d = pts[-1], ring[roof_at][2]
            r, walked = radii[-1], 0.0
            # front and sides only drape: the back of the trunk is unseen from the stair
            while math.sin(c["theta0"]) > -.35 and walked < c["drape_len"]:
                d = (Matrix.Rotation(c["wind"] * .012 * STEP, 3, "Z") @ d).normalized()  # keeps winding as it spreads
                ahead = p + d * STEP
                wall = stone.ray_cast(p, d, STEP + r)
                top = stone.ray_cast(ahead + UP * 40, -UP, 80)
                stop = ("wall" if wall[0] is not None else "no roof" if top[0] is None else "eave edge"
                        if top[0].z < p.z - r - 2 * STEP else "upper eave" if top[0].z > p.z + 2 * STEP else None)
                if stop:
                    c["stop"] = stop
                    break  # a wall or an upper eave ahead, or the eave edge: stop here and bury the tip
                n = top[1] if top[1].z > .2 else UP
                p = top[0] + n * (.55 * r)  # pressed into the tiles, about half its depth
                r *= .992
                walked += STEP
                pts.append(p); radii.append(r); outs.append(n.copy())
            c["drape"] = round(walked)
            for j in range(1, min(6, len(pts))):  # taper the tip over five samples and press it into the roof
                pts[-j] = pts[-j] - UP * r * (1.0 - .17 * j)
                radii[-j] *= .3 + .14 * (j - 1)
        # contact pass: a centre more than half its radius off the nearest bark or stone moves in to .3 r, so the
        # cord stays embedded where the bark recedes (smoothing and the radius clamp can lift it off)
        for k, (p, r) in enumerate(zip(pts, radii)):
            near = min((bark.find_nearest(p), stone.find_nearest(p)), key=lambda h: h[3] if h[3] is not None else 1e9)
            if near[0] is not None and near[3] > .5 * r:
                pts[k] = near[0] + (p - near[0]).normalized() * .3 * r
        c["pts"], c["radii"], c["outs"] = pts, radii, outs
        cords.append(c)
    return cords


def sweep(mesh, c, rng, attrs):
    """Parallel-transported rings with the recipe's cambium flutes. UVs as the live bark's (around x along, 6-stud
    units). bark_ridge: bright on the crest facing out, dark on the flanks where the cord meets bark or roof (the
    crevices), with the recipe's flute pattern; bark_moss on draped tops; bark_blend 0 (no box projection)."""
    pts, radii, outs, base = c["pts"], c["radii"], c["outs"], c["r"]
    flutes = max(6, round(math.tau * base / 4.6))
    tangent = (pts[1] - pts[0]).normalized()
    side = tangent.cross(Vector((0, 1, 0)) if abs(tangent.y) < .9 else Vector((1, 0, 0))).normalized()
    rings, uvs, s, ph = [], [], 0.0, rng.uniform(0, math.tau)
    start = len(attrs["bark_ridge"])
    for i, (p, r, out) in enumerate(zip(pts, radii, outs)):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = (side - t * t.dot(side)).normalized()
        up = side.cross(t).normalized()
        if i:
            s += (p - pts[i - 1]).length
        ring = []
        for k in range(SIDES):
            a = k * math.tau / SIDES
            f = 1 + .07 * math.sin(a * 5 + ph + i * .11) + .035 * math.sin(a * 9 - i * .17)
            radial = side * math.cos(a) + up * math.sin(a)
            ring.append(p + radial * r * f)
            flute = abs(math.sin(.5 * flutes * a + .45 * math.sin(s * .05 + ph))) ** .55
            expose = radial.dot(out)
            attrs["bark_ridge"].append(min(1.0, max(0.0, .5 + .22 * expose + .2 * (flute - .5) + .08 * (f - 1) * 10)))
            attrs["bark_moss"].append(min(1.0, max(0.0, (radial.z - .2) * 1.6)) * .6 if out.z > .2 else 0.0)
            attrs["bark_blend"].append(0.0)
        rings.append(ring)
        uvs.append([(math.tau * base * k / SIDES / 6, s / 6) for k in range(SIDES + 1)])
    mesh.grid(rings, uvs, wrap=True)
    first = {key: values[start:start + SIDES] for key, values in attrs.items()}
    last = {key: values[-SIDES:] for key, values in attrs.items()}
    mesh.poly(rings[0])  # poly() makes new vertices for each cap: give them the end rings' values (buried ends)
    mesh.poly(list(reversed(rings[-1])))
    for key in attrs:
        attrs[key] += first[key] + last[key][::-1]
    return rings


def main():
    scene = bpy.context.scene
    bark_obj = scene.objects[PREFIX + "Bark"]
    stone_objs = [scene.objects[PREFIX + r] for r in STONE if PREFIX + r in scene.objects]
    bark = bvh(bark_obj)
    sm = bmesh.new()
    for o in stone_objs:
        tmp = o.data.copy(); tmp.transform(o.matrix_world); sm.from_mesh(tmp); bpy.data.meshes.remove(tmp)
    stone = BVHTree.FromBMesh(sm)
    sm.free()
    cords = build(bark, stone)
    mesh = Mesh(PREFIX + ROLE, "Bark", 1.0)
    rng = random.Random(SEED + 1)
    report = []
    attrs = {"bark_ridge": [], "bark_moss": [], "bark_blend": []}  # per vertex, in bmesh vertex order
    for c in cords:
        rings = sweep(mesh, c, rng, attrs)
        # checks: the top end is buried in the bark; every draped sample touches stone (no span in the air)
        top = c["pts"][0]
        near = bark.find_nearest(top)
        buried = (top - near[0]).dot(near[1]) < 0
        hang = 0.0
        for p, r in zip(c["pts"], c["radii"]):
            gap = min((bark.find_nearest(p)[3] or 1e9), (stone.find_nearest(p)[3] or 1e9)) - r
            hang = max(hang, gap)
        report.append({"id": c["id"], "r": round(c["r"], 2), "z_top": round(c["z_top"]), "wind": c["wind"],
                       "twist_rad": round(c["twist"] * c["wind"], 2), "samples": len(c["pts"]), "drape_studs": c["drape"], "stop": c["stop"],
                       "top_buried": buried, "max_gap_to_surface": round(hang, 2), "tris": 2 * SIDES * (len(rings) - 1) + 2 * (SIDES - 2)})
    bm = mesh.finish()
    # finish() box-projects any face without fixed UVs; the caps are tiny, buried ends
    me = bpy.data.meshes.new(PREFIX + ROLE)
    bm.to_mesh(me)
    bm.free()
    for layer in bark_obj.data.uv_layers[1:]:  # the material may read either of the bark's UV sets: give it both
        new = me.uv_layers.new(name=layer.name)
        for a, b in zip(new.data, me.uv_layers[0].data):
            a.uv = b.uv
    assert all(len(v) == len(me.vertices) for v in attrs.values()), (len(me.vertices), {k: len(v) for k, v in attrs.items()})
    for name, values in attrs.items():
        me.attributes.new(name, "FLOAT", "POINT").data.foreach_set("value", values)
    me.shade_smooth()
    obj = bpy.data.objects.new(PREFIX + ROLE, me)
    obj.data.materials.append(bark_obj.data.materials[0])
    scene.collection.objects.link(obj)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    OUT.mkdir(parents=True, exist_ok=True)
    summary = {"cords": len(cords), "tris": tris, "draped": sum(1 for c in report if c["drape_studs"]),
               "uv_layers": [l.name for l in me.uv_layers], "material": bark_obj.data.materials[0].name, "parts": report}
    (OUT / "cords_parts.json").write_text(json.dumps(summary, indent=1))
    print("[cords]", json.dumps({k: v for k, v in summary.items() if k != "parts"}), flush=True)
    for r in report:
        print("[cords]", r, flush=True)
    assert all(r["top_buried"] for r in report), "a cord's top end sits outside the bark"
    assert max(r["max_gap_to_surface"] for r in report) < 1.0, "a cord span hangs clear of bark and stone"


main()
