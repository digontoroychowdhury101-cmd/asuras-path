"""A2 River Ravine crossing (MAP_GREYBOX_AUDIT section 5A, rank 2): Gateway Glade > River Ravine, the first alternate a new
player sees, 60 s with nothing on it. Offline build 3, the last (b1 agy 3/10, b2 5/10); nothing uploaded.

  cd work/a2 && ../bin/luau/luau.exe a2_site.luau > ../../assets/source/aqueduct/parts/a2x_site.json
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/ravine_crossing.py
  AMBER_NORENDER=1 skips renders.

The site: the road crosses the Headwater's gorge 1,347 studs along the leg, at (-2527, -2344), on a graded earth fill level
with both banks. The gorge's bed (91-103) lies above Frame.WaterY, so it is dry mud: no water to ford or turn a wheel. So
the crossing carries the site, with no route change (orchestrator, 16 Dec). Build 3 (orchestrator's ruling on b2, 5/10): on each
flank, at the foot of the fill on the channel's old line, a coursed headwall stands against the bank as it is, round one big
arch that is a blind recess with a dark rough stone back (no tunnel, no terrain carve, no ford), its ends sunk into the
gorge's banks; rubble parapets of mixed stones, through-stones and an uneven coping line the road pillar to pillar, with two
fallen breaks that keep a ragged kerb; plain granite pillars mark the ends. A small open wayside post with one bell on a yoke
and one bronze lantern, its arm on stone corbels, stands on the near bank; its lantern is the only light. Why the channel is dry is not stated anywhere (an open question for canon-world). Bellwood
stone, granite, timber and dark bronze (no green). The lantern throws warm light (in game the site placer adds PointLights, see PARTS_LIST).
Frame: origin at the crossing on the road, Blender +X along the road toward the River Ravine, +Y to the road's left, Z = 0
at heightAt there. The river's old line runs through the origin at about 60 degrees to the road.
"""
import os
import bpy
from pathlib import Path

_fort_src = (Path(__file__).resolve().parent / "toll_fort.py").read_text(encoding="utf-8")
exec(compile(_fort_src.split("\nprep()\n")[0], "toll_fort.py", "exec"), globals())  # its helpers only, not its run
FAMILY = "ravine_crossing"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}
NAME = "Crossing_Ravine_A2"
SITE = json.loads((PARTS / "a2x_site.json").read_text(encoding="utf-8"))
SURF = 2.0  # MapGreybox.Surface: terrain is drawn this far over heightAt
_nu, _nv, _flat = SITE["grid"]["nu"], SITE["grid"]["nv"], SITE["grid"]["h"]
# toll_fort's gnd reads rows in box z (= -Blender y) from z0; the export's rows run in +v (= +Blender y) from v0, so flip them
_G = {"x0": SITE["grid"]["u0"], "z0": -(SITE["grid"]["v0"] + (_nv - 1) * SITE["grid"]["step"]), "step": SITE["grid"]["step"],
      "nx": _nu, "nz": _nv, "h": [[_flat[(_nv - 1 - j) * _nu + i] for i in range(_nu)] for j in range(_nv)]}
BOX = {}
PARTS_LIST = {NAME: {"size_xyz": [100.0, 37.0, 17.0], "note": "frame at heightAt on the road over the Headwater gorge, (-2527, -2344), "
                                                                "+X along Altar_MonasteryGate>F3_RiverRavine; lights: the site placer adds a warm "
                                                                "PointLight (1, 0.56, 0.24), Range 22, Brightness 1.6, in the wayside post's lantern "
                                                                "(position in lights); road set only (parapets, end pillars, wayside post) on the terrain as it is: no carve"}}
TOE = {}  # side -> (x, y, floor z) at the foot of each headwall
ARCH = {}  # side -> (x, y, springing z) of each headwall's arch
BELL_PROF = [(0.45, 4.5), (0.75, 4.35), (1.2, 4.0), (1.65, 3.5), (2.0, 2.5), (2.4, 1.2), (2.85, 0.25), (3.05, 0.0), (2.6, 0.0),
             (2.2, 1.0), (1.8, 2.3), (1.4, 3.2), (0.7, 3.7), (0.3, 3.9)]  # bellwood_built_a's profile, hook at 4.5
BELL = ROOT / "assets/source/overworld/upload/bellwood_built_a/maps"
RD = Vector((0.5043, 0.8635, 0.0))  # the old river's line, local (through the origin)
BED = min(min(r) for r in _G["h"])  # the gorge's lowest ground
LIGHTS = []  # (x, y, z) of each warm light


def axis_at(v):
    """The river line's x where it crosses y = v."""
    return v * RD.x / RD.y


def bell_mats():
    def load(n, k, data):
        p = BELL / f"{n}_{k}.png"
        if not p.exists():
            return None
        i = bpy.data.images.load(str(p))
        if data:
            i.colorspace_settings.name = "Non-Color"
        return i
    for n in ("Bell_Stone", "Bell_Granite", "Bell_Timber"):
        material(n, load(n, "Color", False), load(n, "Roughness", True), load(n, "Normal", True), load(n, "Metal", True))
    oss = ROOT / "assets/source/overworld/frostmere/maps"  # the Ossuary's dark bronze: Bell_Bronze carries green patches (no verdigris)
    im = lambda k, data: (lambda i: (setattr(i.colorspace_settings, "name", "Non-Color") if data else None, i)[1])(
        bpy.data.images.load(str(oss / f"Oss_Bronze_{k}.png")))
    material("Oss_Bronze", im("Color", False), im("Roughness", True), im("Normal", True), im("Metal", True))
    for n, k in (("Bell_StoneDark", 0.42), ("Bell_Silt", 0.0)):  # the culverts' shadowed lining; the silt in their mouths
        src = load("Bell_Stone", "Color", False)
        im = bpy.data.images.new(n + "_Color", *src.size, alpha=False)
        px = np.array(src.pixels[:], np.float32).reshape(-1, 4)
        if k:
            px[:, :3] *= k
        else:  # silt: the stone's grain over a damp brown
            g = px[:, :3].mean(axis=1, keepdims=True)
            px[:, :3] = np.array([0.30, 0.24, 0.17]) * (0.7 + 0.6 * g)
        im.pixels.foreach_set(px.ravel())
        im.pack()
        material(n, im, load("Bell_Stone", "Roughness", True), load("Bell_Stone", "Normal", True))


def rcourse(bm, rr, a0, a1, c, d, z0, h, L=2.4, along_x=True, jag=0.05, hj=0.0):
    """One course of rubble ashlar: blocks of uneven length, each sat a little proud or shy and a hair low, so no run
    repeats (A1's lesson: no rows of identical placed blocks)."""
    a = a0
    while a < a1 - 0.05:
        w = min(L * rr.uniform(0.5, 1.5), a1 - a)
        if a1 - (a + w) < 0.9:
            w = a1 - a
        m, dd, dz = a + w / 2, d + rr.uniform(-0.25, 0.2), rr.uniform(0.0, 0.1)
        hh = h - GAP - 0.04 + (rr.uniform(0.0, hj) if hj else 0.0)  # hj: some stones stand taller and break the course line; none shorter, so no joint opens
        n0 = len(bm.faces)
        if along_x:
            bx(bm, m, c + rr.uniform(-0.1, 0.1), z0 - dz, w - GAP * 2, dd, hh, bev=0.1, jag=jag)
        else:
            bx(bm, c + rr.uniform(-0.1, 0.1), m, z0 - dz, dd, w - GAP * 2, hh, bev=0.1, jag=jag)
        calm_uv(bm, n0, rr)
        a += w


def lean(x, y, d=1.6):
    """The ground's tilt under (x, y) as Euler X/Y angles, and its slope."""
    gx = (gnd(x + d, y) - gnd(x - d, y)) / (2 * d)
    gy = (gnd(x, y + d) - gnd(x, y - d)) / (2 * d)
    return math.atan(gy), -math.atan(gx), math.hypot(gx, gy)


def culvert(H, Dk, rr, side):
    """A headwall at the foot of one flank, on the river's old line, set against the real bank: a coursed wall round one big
    voussoir arch that is a blind recess (a shallow niche with a dark rough stone back), so the ground stays as it is and no
    sky shows through. Its ends run on until they sink into the gorge's banks; a coping course caps it."""
    v = side * 14.0
    while abs(v) < 90.0 and gnd(axis_at(v), v) > BED + 3.0:  # walk the line out to the foot of the fill
        v += side * 1.0
    fx, fy = axis_at(v), v
    yaw = math.atan2(side * RD.x, -side * RD.y)  # local +Y into the fill
    cs, sn = math.cos(yaw), math.sin(yaw)
    wg = lambda lx, ly: gnd(fx + lx * cs - ly * sn, fy + lx * sn + ly * cs) + SURF
    zf = min(wg(a, 0.0) for a in (-6.0, -3.0, 0.0, 3.0, 6.0))  # the lowest ground across the opening
    r, ring_d, rec = 7.0, 2.4, 1.6  # the arch's radius, its ring, the recess's depth
    zs = zf + 1.0
    top = zs + r + ring_d + 1.6
    ends = []
    for sg in (-1, 1):  # each end runs on until the bank stands within 1.5 of the coping: sunk into it
        e = r + ring_d + 3.0
        while e < 34.0 and wg(sg * e, 0.0) < top - 1.5:
            e += 1.0
        ends.append(e + 2.0)
    T, D = bmesh.new(), bmesh.new()  # local: +X across, +Y into the fill, face at y 0
    for z, h, kk in courses(zf - 2.0, top - 0.6, 1.7):  # the headwall, coursed round the opening, down into the ground
        zc = z + h / 2
        # the opening's edge at the course's top, where the ring is narrowest: any overlap hides behind the proud ring, no slit opens
        o = r if zc < zs else math.sqrt(max(0.0, (r + ring_d) ** 2 - (z + h - zs) ** 2))
        lo, hi = -ends[0] + rr.uniform(-0.6, 0.6), ends[1] + rr.uniform(-0.6, 0.6)
        if o <= 0:
            rcourse(T, rr, lo, hi, 0.6, 2.8, z, h, L=2.8)
        else:
            rcourse(T, rr, lo, -o, 0.6, 2.8, z, h, L=2.8)
            rcourse(T, rr, o, hi, 0.6, 2.8, z, h, L=2.8)
    c = -ends[0]
    while c < ends[1] - 0.3:  # the coping, stones of uneven length, laid over everything so no backing shows
        cw = min(rr.uniform(1.8, 3.4), ends[1] - c)
        bx(T, c + cw / 2, 0.7 + rr.uniform(-0.1, 0.1), top - 0.6 - rr.uniform(0.0, 0.1), cw - GAP * 2, 3.4, 0.6 + rr.uniform(0.0, 0.12),
           bev=0.12, jag=0.06)
        c += cw
    n = 19
    rm = r + ring_d / 2
    for i in range(n):  # the voussoirs, each as wide as the ring at its middle, so the joints stay closed
        a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
        am = (a0 + a1) / 2
        ro = r + ring_d + (0.4 if i == n // 2 else rr.uniform(-0.2, 0.25))
        V = bmesh.new()
        bx(V, 0.0, 0.0, -0.5 * (ro - r), 2 * rm * math.sin((a1 - a0) / 2) - GAP * 2, 2.9, ro - r, bev=0.1, jag=0.03)
        placed_piece(T, V, math.cos(am) * (r + (ro - r) / 2), -0.15, zs + math.sin(am) * (r + (ro - r) / 2),
                     (0.0, -(am - math.pi / 2), 0.0))
    for sg in (-1, 1):  # the jambs under the springing
        bx(T, sg * (r + 0.7), 0.6, zf - 2.0, 1.4, 2.8, zs - zf + 2.0, bev=0.1)
    # the recess: a dark rough back of rubble courses just behind the opening, wide and tall enough to close the ring's joints too
    z = zf - 2.0
    while z < zs + r + ring_d:
        h = rr.uniform(0.9, 1.5)
        rcourse(D, rr, -(r + ring_d), r + ring_d, rec + 0.6, 1.2, z, h, L=1.8, jag=0.1)
        z += h
    for i in range(16):  # the recess's short soffit, from the ring back to the dark back
        a0, a1 = math.pi * i / 16, math.pi * (i + 1) / 16
        am = (a0 + a1) / 2
        V = bmesh.new()
        bx(V, 0.0, 0.0, 0.0, 2 * r * math.sin((a1 - a0) / 2) + 0.05, rec, 0.45, bev=0.04, jag=0.05)
        placed_piece(D, V, math.cos(am) * (r + 0.05), 1.3 + rec / 2 - 0.3, zs + math.sin(am) * (r + 0.05),
                     (0.0, -(am - math.pi / 2), 0.0))
    rot = (0.0, 0.0, yaw)
    placed_piece(H, T, fx, fy, 0.0, rot)
    placed_piece(Dk, D, fx, fy, 0.0, rot)
    ARCH[side] = (fx, fy, zs)
    TOE[side] = (fx, fy, zf)


def parapet_run(Pp, rr, x0, x1, y, gaps=()):
    """A low rubble parapet on the road's shoulder, about 2.4 over the road: stones of mixed height in each course, so no course
    runs straight; a through-stone every few studs, proud of both faces; coping of uneven length and height, so the top edge
    wanders. The broken stretches keep a solid kerb (no one walks off into the gorge): its top is ragged, the wall either side
    steps down to it in broken blocks, and a few of its stones lie fallen at the outer foot."""
    edges = sorted({g[0] for g in gaps} | {g[1] for g in gaps})
    x = x0
    while x < x1 - 0.5:
        nxt = min([e for e in edges if e > x + 0.5] + [x1])
        seg = min(rr.uniform(4.0, 6.5), nxt - x)
        if nxt - (x + seg) < 1.5:
            seg = nxt - x
        xm = x + seg / 2
        gap = next((g for g in gaps if g[0] <= xm <= g[1]), None)
        zb = min(surf(x, y), surf(x + seg, y)) - 0.8
        top = SURF + 2.4 + rr.uniform(-0.3, 0.15)
        parts = [(x, x + seg, top, not gap)]
        if gap:
            parts = []
            c = x
            while c < x + seg - 0.2:  # a ragged kerb: stretches of different heights
                cw = min(rr.uniform(1.2, 2.4), x + seg - c)
                parts.append((c, c + cw, SURF + max(1.1, gap[2]) + rr.uniform(0.0, 0.5), False))
                c += cw
        else:  # a stretch beside a break steps down to it in broken blocks
            for e in edges:
                if abs(e - (x + seg)) < 0.01 and seg > 3.4:
                    parts = [(x, x + seg - 2.4, top, True), (x + seg - 2.4, x + seg - 1.2, SURF + rr.uniform(1.9, 2.1), False),
                             (x + seg - 1.2, x + seg, SURF + rr.uniform(1.4, 1.7), False)]
                elif abs(e - x) < 0.01 and seg > 3.4:
                    parts = [(x, x + 1.2, SURF + rr.uniform(1.4, 1.7), False), (x + 1.2, x + 2.4, SURF + rr.uniform(1.9, 2.1), False),
                             (x + 2.4, x + seg, top, True)]
        for a0, a1, t, coped in parts:
            z = zb
            while z < t - 0.3:
                h = min(rr.uniform(0.7, 1.3), t - z)
                if t - (z + h) < 0.4:
                    h = t - z
                rcourse(Pp, rr, a0, a1, y, 1.3, z, h, L=rr.uniform(1.0, 2.6), jag=0.08, hj=0.28)
                z += h
            c = a0
            while coped and c < a1 - 0.3:  # coping of uneven length and height; now and then one is missing
                cw = min(rr.uniform(1.3, 3.0), a1 - c)
                if rr.random() > 0.12:
                    bx(Pp, c + cw / 2, y + rr.uniform(-0.1, 0.1), t - rr.uniform(0.0, 0.2), cw - GAP * 2, 1.7 + rr.uniform(-0.2, 0.15),
                       0.45 + rr.uniform(0.0, 0.3), bev=0.12, jag=0.07)
                c += cw
            c = a0 + rr.uniform(1.0, 2.5)
            while coped and c < a1 - 0.6:  # through-stones, tied through the wall, proud of both faces
                bx(Pp, c, y + rr.uniform(-0.08, 0.08), zb + 0.8 + rr.uniform(0.0, 0.5), rr.uniform(0.8, 1.2), 1.9 + rr.uniform(0.0, 0.2),
                   rr.uniform(0.7, 1.0), bev=0.1, jag=0.06)
                c += rr.uniform(3.5, 5.0)
        if gap:  # its stones fallen at the outer foot, bedded in the slope, against the wall
            for _ in range(3):
                px = xm + rr.uniform(-seg / 2 + 0.8, seg / 2 - 0.8)
                py = y + math.copysign(rr.uniform(1.4, 2.4), y)
                k = rr.uniform(0.7, 1.0)
                tumble(Pp, rr, px, py, surf(px, py) - 0.15, 2.0 * k, 1.2 * k, 0.9 * k, bev=0.1, jag=0.1)
        x += seg


def pillar(G, rr, x, y):
    """A plain granite end pillar marking where the crossing meets the bank; unlit, so the wayside lantern is the light here."""
    zb = surf(x, y) - 1.0
    for z, h, k in courses(zb, SURF + 4.2, 1.5):
        bx(G, x + rr.uniform(-0.06, 0.06), y + rr.uniform(-0.06, 0.06), z, 2.7 + rr.uniform(-0.2, 0.1), 2.7 + rr.uniform(-0.2, 0.1),
           h + 0.02, bev=0.12, jag=0.05)
    bx(G, x, y, SURF + 4.2, 3.2, 3.2, 0.55, bev=0.18)
    bx(G, x, y, SURF + 4.75, 2.0, 2.0, 0.45, bev=0.15)


def shrine(Pl, Tm, Rf, Br, Lb, Gl, rr, cx, cy):
    """A wayside post on the near bank, open, small: a rough granite post on a few footing stones, a timber arm toward the
    road with one bell on a yoke and ring, and one bronze lantern hung in the open from a bracket on the post's side."""
    g = min(surf(cx + a, cy + b) for a in (-1.5, 1.5) for b in (-1.5, 1.5))
    for i in range(5):  # footing stones round the post
        a = 2 * math.pi * i / 5 + rr.uniform(-0.3, 0.3)
        tumble(Pl, rr, cx + 1.9 * math.cos(a), cy + 1.9 * math.sin(a), g + 0.2, rr.uniform(1.4, 2.2), rr.uniform(1.2, 1.8), 0.9,
               bev=0.15, jag=0.1)
    zz = g - 1.0
    for k, h in enumerate((2.4, 2.1, 2.3, 1.9)):  # the post, four rough drums, slightly off true, bedded on each other
        w = 1.9 - 0.12 * k + rr.uniform(-0.08, 0.08)
        bx(Pl, cx + rr.uniform(-0.05, 0.05), cy + rr.uniform(-0.05, 0.05), zz, w, w, h + 0.04, bev=0.14, jag=0.06)
        zz += h
    bx(Rf, cx, cy, zz, 2.9, 2.9, 0.45, bev=0.14)  # a cap stone, eaves turned out
    bx(Rf, cx, cy, zz + 0.45, 1.6, 1.6, 0.5, bev=0.14)
    top = zz
    bx(Tm, cx, cy - 2.7, top - 1.4, 0.7, 5.4, 0.7, mode="timber", bev=0.06)  # the arm, toward the road (-y)
    bx(Rf, cx, cy - 1.15, top - 1.95, 1.3, 0.9, 0.55, bev=0.1)  # two stepped stone corbels carry the arm (no brace near the lantern)
    bx(Rf, cx, cy - 0.95, top - 2.55, 1.1, 0.6, 0.6, bev=0.1)
    by, k = cy - 4.6, 0.41
    bx(Tm, cx, by, top - 1.95, 1.5, 0.75, 0.55, mode="timber", bev=0.05)  # the yoke under the arm
    cyl(Br, cx, by, top - 2.45, 0.32, 0.26, 0.5, seg=10)  # the crown ring
    lathe(Br, [(r * k, z * k) for r, z in BELL_PROF], x=cx, y=by, z0=top - 2.45 - 4.5 * k, seg=24, turns=3, uvs=2.0)
    bx(Tm, cx + 1.95, cy, top - 0.9, 3.1, 0.38, 0.38, mode="timber", bev=0.04)  # the lantern's bracket, out from the post's side
    lx, lz = cx + 3.1, top - 3.25  # its cage clears the post by over a stud
    cyl(Lb, lx, cy, lz + 1.65, 0.06, 0.06, 0.7, seg=6)  # its hanger
    bx(Lb, lx, cy, lz, 1.1, 1.1, 0.18, bev=0.03)
    bx(Lb, lx, cy, lz + 1.25, 1.25, 1.25, 0.2, bev=0.03)
    bx(Lb, lx, cy, lz + 1.45, 0.7, 0.7, 0.2, bev=0.03)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bx(Lb, lx + sx * 0.47, cy + sy * 0.47, lz + 0.18, 0.12, 0.12, 1.07, bev=0.0)
    bx(Gl, lx, cy, lz + 0.2, 0.72, 0.72, 1.0, bev=0.05)
    LIGHTS.append((lx, cy, lz + 0.7))


def ravine_crossing():
    rr = random.Random(2344)
    Pp, Pp2, G, Gl, Pl, Tm, Rf, Br, Lb = (bmesh.new() for _ in range(9))  # one parapet mesh a side, under the cap
    # build 3 failed agy's gorge bar (3/10): the ruling ships the road set only, so the headwalls are not built (culvert() kept)
    # the parapets run pillar to pillar over the gorge (its rim crosses the shoulders about x -40..48 left, -50..36 right)
    parapet_run(Pp, rr, -37.2, 47.2, 11.8, gaps=((8.0, 16.0, 1.1),))
    parapet_run(Pp2, rr, -47.2, 35.2, -11.8, gaps=((-22.0, -14.0, 1.1), (20.0, 26.0, 1.3)))
    for x, y in ((-38.5, 11.8), (48.5, 11.8), (-48.5, -11.8), (36.5, -11.8)):
        pillar(G, rr, x, y)
    shrine(Pl, Tm, Rf, Br, Lb, Gl, rr, -45.0, 19.0)
    for bm in (Pp, Pp2, G, Pl, Rf, Lb):
        bm.normal_update()
        calm_uv(bm, 0, rr)
    obj(NAME, "ParapetL", Pp, MATS["Bell_Stone"])
    obj(NAME, "ParapetR", Pp2, MATS["Bell_Stone"])
    obj(NAME, "Granite", G, MATS["Bell_Granite"])
    obj(NAME, "Post", Pl, MATS["Bell_Granite"])
    obj(NAME, "Caps", Rf, MATS["Bell_Granite"])
    obj(NAME, "Timber", Tm, MATS["Bell_Timber"])
    obj(NAME, "Glow", Gl, MATS["Amb_Glow"])
    obj(NAME, "Bronze", Br, MATS["Oss_Bronze"], smooth=True)
    obj(NAME, "Lantern", Lb, MATS["Oss_Bronze"])


BUILD = [(NAME, ravine_crossing)]


def ground_mats():
    """Render-only ground: forest grass on the banks and the fill's crown, dry mud in the gorge."""
    out = []
    for n, c in (("Grd_Grass", (0.16, 0.22, 0.08)), ("Grd_Mud", (0.24, 0.18, 0.12))):
        m = bpy.data.materials.new(n)
        m.use_nodes = True
        p = next(k for k in m.node_tree.nodes if k.type == "BSDF_PRINCIPLED")
        p.inputs["Roughness"].default_value = 0.95
        nt = m.node_tree  # broken up so the ground does not read as flat plastic (render only; in game it is terrain)
        nz, ramp = nt.nodes.new("ShaderNodeTexNoise"), nt.nodes.new("ShaderNodeValToRGB")
        nz.inputs["Scale"].default_value = 0.35
        nz.inputs["Detail"].default_value = 8.0
        ramp.color_ramp.elements[0].color = (c[0] * 0.7, c[1] * 0.7, c[2] * 0.7, 1)
        ramp.color_ramp.elements[1].color = (c[0] * 1.25, c[1] * 1.2, c[2] * 1.1, 1)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
        nz.inputs["Scale"].default_value = 0.05  # per stud: patches a few studs across
        nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], p.inputs["Base Color"])
        out.append(m)
    return out


def site_ground(mats):
    nx, nz, st = _G["nx"], _G["nz"], _G["step"]
    bm = bmesh.new()
    V = [[bm.verts.new((_G["x0"] + i * st, -(_G["z0"] + j * st), _G["h"][j][i] + SURF)) for i in range(nx)] for j in range(nz)]
    for j in range(nz - 1):  # the real ground, uncut (build 3: no tunnel, no carve)
        for i in range(nx - 1):
            q = (V[j][i], V[j + 1][i], V[j + 1][i + 1], V[j][i + 1])
            f = bm.faces.new(q)
            zc = sum(v.co.z for v in f.verts) / 4 - SURF
            f.material_index = 1 if zc < -12.0 else 0  # the gorge below the banks
    me = bpy.data.meshes.new("SiteGround")
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new("SiteGround", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def afternoon():
    """The Bellwood's afternoon: soft green-grey sky fill, a warm low sun over the road's approach."""
    sc = bpy.context.scene
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.50, 0.56, 0.52, 1)
    bg.inputs["Strength"].default_value = 0.55
    sun = next(o for o in sc.objects if o.type == "LIGHT")
    sun.data.color, sun.data.energy = (1.0, 0.78, 0.55), 3.6
    sun.rotation_euler = (math.radians(68), 0.0, math.radians(-140))


def vignette_crossing():
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    mats = ground_mats()
    ground.scale, ground.location = (1200, 1200, 1), Vector((0, 0, -45.0))
    ground.data.materials[0] = mats[0]
    site_ground(mats)
    afternoon()
    fig.hide_render = False
    for i, p in enumerate(LIGHTS):  # the lanterns' and the shrine's light (in game: the site placer's PointLights)
        ld = bpy.data.lights.new(f"Lamp{i}", "POINT")
        ld.color, ld.energy, ld.shadow_soft_size = (1.0, 0.55, 0.22), 2600.0, 0.5
        o = bpy.data.objects.new(f"Lamp{i}", ld)
        o.location = p
        sc.collection.objects.link(o)
    shots = [  # (figure, eye, aim, lens, name, before/after pair?)
        ((-30.0, -3.0), Vector((-250.0, -4.0, surf(-250.0, -4.0) + 8.0)), Vector((0.0, 0.0, 2.0)), 50.0, "250", True),
        ((-30.0, -3.0), Vector((-90.0, -2.0, surf(-90.0, 0.0) + 5.5)), Vector((0.0, 0.0, 1.0)), 28.0, "90", True),
        ((-41.0, 14.0), Vector((-72.0, 2.0, surf(-72.0, 2.0) + 5.0)), Vector((-42.0, 17.0, SURF + 4.5)), 24.0, "post", False),
        ((14.0, 3.0), Vector((-22.0, -1.5, SURF + 4.6)), Vector((40.0, 1.0, SURF + 3.0)), 24.0, "deck", False),  # a player's eye on the fill
    ]
    tag = "b3road"
    for (fx, fy), eye, aim, lens, out, pair in shots:
        fig.location = (fx, fy, surf(fx, fy))
        for bare in ((True, False) if pair else (False,)):
            for o in PIECES[NAME]:
                o.hide_render = bare
            for o in sc.objects:
                if o.type == "LIGHT" and o.name.startswith("Lamp"):
                    o.hide_render = bare
            shoot(sc, cam, eye, aim, lens, CAP / f"crossing_A2_{tag}_{out}_{'bare' if bare else 'built'}.png", res=(1280, 720))


prep()
for d in (OUT, UP, CAP, PARTS):
    d.mkdir(parents=True, exist_ok=True)
built_mats()
bell_mats()
(PARTS / f"{FAMILY}_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
bad = check_parts()
PARTS_LIST[NAME]["lights"] = [[round(c, 2) for c in p] for p in LIGHTS]
(PARTS / f"{FAMILY}_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
if not NORENDER:
    vignette_crossing()
print("AQ_PARTS_BAD", bad, flush=True)
