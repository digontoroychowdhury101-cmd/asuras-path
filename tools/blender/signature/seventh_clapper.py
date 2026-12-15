"""The Seventh Clapper (id SeventhClapper): signature bell-maul, built in code (docs/design/SIGNATURE_WEAPONS.md, section 1).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/blender/signature/seventh_clapper.py

Lore: the clapper of the seventh bell, torn out still seated in the bell's crown and its six cannons. The crown's chain is wound
down the haft, and one end hangs loose. The pommel is a little hand bell whose iron tongue sits in its mouth and never sounds.

Frame (studs, as midnight_scythe.py): haft along Blender +Y, pommel mouth at y -3.30, the clapper's flight tip at y +3.48;
glTF reach -Z, hand end +Z. Sub-meshes, each under 18k triangles (asserted): Haft, Pommel, Chain, Crown, Head, Runes.
Runes is its own part so Roblox can draw it as Neon and pulse it. Maps: one 2048 atlas (Color, MetalRough, Normal).
Aged dark bell-bronze with no green anywhere (creator, 8 Dec), bright only on the band where it struck the bell.
"""
import json
import math
import os
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/blender/signature"))
import midnight_scythe as ms  # noqa: E402  (ring, band, ribbon, GLYPHS, textured, setup_review; pulls in jian and gw)

jian, gw = ms.jian, ms.gw
ms.cx = lambda y: 0.0  # a straight haft: ms.ring and ms.ribbon read cx from their own module

ASSET, WHICH = "AsuraWeapon_SeventhClapper", "SeventhClapper"
SIDE, Q = 2048, 512
TILES = {
    "Bronze": (0, 0, SIDE, Q), "Wood": (0, Q, SIDE, Q),
    "Iron": (0, 2 * Q, Q, Q), "BronzeWorn": (Q, 2 * Q, Q, Q), "Leather": (2 * Q, 2 * Q, Q, Q), "Strap": (3 * Q, 2 * Q, Q, Q),
    "Rune": (0, 3 * Q, Q, Q), "Chain": (Q, 3 * Q, Q, Q),
}
# sRGB base, metalness, roughness. Dark aged bronze (brown-black, never green), blackened oak, blackened iron, ember runes.
FINISHES = {
    "Bronze": ((84, 60, 38), 0.90, 0.46), "BronzeWorn": ((172, 124, 70), 1.0, 0.26), "Wood": ((46, 34, 26), 0.0, 0.70),
    "Iron": ((44, 42, 42), 0.80, 0.56), "Leather": ((50, 33, 26), 0.0, 0.72), "Strap": ((36, 34, 36), 0.85, 0.46),
    "Rune": ((190, 96, 20), 0.0, 0.50), "Chain": ((54, 50, 48), 0.85, 0.50),
}
jian.TILES = TILES

# Parts list (checklist item 3): y extents in studs; each part meets the next with zero gap.
PARTS = {
    "Pommel": (-3.30, -2.80), "Haft": (-2.80, 0.98), "Chain": (-0.95, 1.42), "Crown": (0.26, 1.42),
    "Head": (1.36, 3.48), "Runes": (1.40, 2.25),
}
HAFT_R = 0.120
# The clapper: shank, pear-shaped ball, flight. (y, r); the strike band is BAND.
# Round 2: the broad end outward, 1.18 studs across (round 1's 0.85 pear, narrow end out, read as a gourd rattle).
# Round 3: a short, thick shank so the ball sits on the crown (round 2's long neck read as a lollipop).
HEAD = [(1.36, 0.125), (1.46, 0.115), (1.62, 0.112), (1.74, 0.125), (1.82, 0.170), (1.92, 0.260), (2.05, 0.360), (2.22, 0.460),
        (2.42, 0.540), (2.62, 0.585), (2.74, 0.590), (2.86, 0.570), (3.00, 0.510), (3.12, 0.420), (3.21, 0.320), (3.26, 0.220),
        (3.30, 0.200), (3.42, 0.190), (3.48, 0.100)]
BAND = (2.64, 2.82)
TIP = 3.48
GROOVES = ((0.88, 0.012), (0.70, 0.010))  # the bell's moulding lines on its shoulder


def bell_r(y):
    """Outer radius of the bell's shoulder below the crown, flaring toward the pommel."""
    r = float(np.interp(y, (0.25, 0.35, 0.55, 0.75, 0.90, 1.00), (0.49, 0.47, 0.43, 0.38, 0.30, 0.23)))
    return r + sum(h * math.exp(-((y - c) / 0.014) ** 2) for c, h in GROOVES)


def torn(a):
    """Where the shoulder broke off: sharp V breaks at three scales, deterministic (round 2's soft scallops read as a lampshade)."""
    def tri(x):
        return abs((x % 2) - 1)
    return 0.40 + 0.11 * tri(a * 2.3) + 0.07 * tri(a * 5.7 + 0.4) + 0.035 * tri(a * 13.1 + 0.9)


def shoulder(part, a0, a1, n=110, rows=16, thick=0.055):
    """A torn piece of the bell's shoulder still fused to the crown, cupping down over the haft between angles a0 and a1."""
    secs = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        edge = 1 if i in (0, n) else 0
        ys = np.linspace(1.00, torn(a) + 0.06 * edge, rows)
        loop = [(bell_r(y), y) for y in ys] + [(bell_r(y) - thick, y) for y in ys[::-1]]
        secs.append([(r * math.cos(a), y, r * math.sin(a)) for r, y in loop])
    part.rings(secs, "Bronze")


SHANK_TOP = 1.74
CANNON0 = 0.26  # angle of the first cannon


def head_r(y):
    ys, rs = zip(*HEAD)
    return float(np.interp(y, ys, rs))


def dent(a, y):
    """Hammer dents on the cast ball: a few percent in and out, fixed so every build matches."""
    return 1 + 0.010 * math.sin(7 * a + 13 * y) * math.sin(5 * a - 9 * y) + 0.006 * math.sin(17 * a + 29 * y)


def lathe(part, profile, tile, sides, phase=0.0, rough=False):
    part.rings([[(r * (dent(a, y) if rough else 1) * math.cos(a), y, r * (dent(a, y) if rough else 1) * math.sin(a))
                 for a in (phase + k * math.tau / sides for k in range(sides))] for y, r in profile], tile)


def fine(profile, y0, y1, n):
    """`profile` resampled at n rows between y0 and y1."""
    ys, rs = zip(*profile)
    return [(y, float(np.interp(y, ys, rs))) for y in np.linspace(y0, y1, n)]


def link(part, c, t, m, length=0.15, width=0.098, wire=0.022, n=12, sides=6):
    """One oval chain link round centre c, long along t, opening along m (both unit, perpendicular)."""
    k = t.cross(m)
    secs = []
    for i in range(n):
        th = i * math.tau / n
        p = c + t * (length / 2 - wire) * math.cos(th) + m * (width / 2 - wire) * math.sin(th)
        e = (t * math.cos(th) / (length / 2) + m * math.sin(th) / (width / 2)).normalized()
        secs.append([tuple(p + wire * (e * math.cos(f * math.tau / sides) + k * math.sin(f * math.tau / sides))) for f in range(sides)])
    part.rings(secs, "Chain", closed=True)


def chain_along(part, path, pitch=0.115, flat_axis=None):
    """Links every `pitch` along a dense polyline, alternating face-on and edge-on; returns the link count."""
    pts = [Vector(p) for p in path]
    i, left, n = 0, 0.0, 0
    while i < len(pts) - 1:
        seg = pts[i + 1] - pts[i]
        if left + seg.length < pitch:
            left += seg.length
            i += 1
            continue
        c = pts[i] + seg.normalized() * (pitch - left)
        pts[i], left = c, 0.0
        t = seg.normalized()
        radial = flat_axis(c) if flat_axis else Vector((0, 0, 1))
        radial = (radial - t * radial.dot(t)).normalized()
        link(part, c, t, radial if n % 2 else t.cross(radial).normalized())
        n += 1
    return n


def glyph(part, at, y0, size_a, size_y, r_of, lift=0.010, g=0):
    """One of ms.GLYPHS stamped on a surface of revolution: the cell's x along the haft, its y round it."""
    for (ax, ay), (bx, by) in ms.GLYPHS[g % len(ms.GLYPHS)]:
        (ya, aa), (yb, ab) = [(y0 + gx * size_y, at + gy * size_a / r_of(y0 + gx * size_y)) for gx, gy in ((ax, ay), (bx, by))]
        secs = []
        for s in range(5):
            f = s / 4
            y, a = ya + (yb - ya) * f, aa + (ab - aa) * f
            r = r_of(y)
            radial, tang = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            d = Vector((0, 1, 0)) * (yb - ya) + tang * (ab - aa) * r  # stroke direction on the surface
            d = d.normalized() if d.length > 1e-6 else Vector((0, 1, 0))
            side = radial.cross(d).normalized() * 0.0075
            p = Vector((0, y, 0)) + radial * r + d * 0.006 * (1 if s == 4 else -1 if s == 0 else 0)  # ends overlap at corners
            lo, hi = p - radial * 0.004, p + radial * lift
            secs.append([tuple(lo + side), tuple(lo - side), tuple(hi - side), tuple(hi + side)])
        part.rings(secs, "Rune", smooth=False)


def build():
    pommel = jian.Part("Pommel")
    # A small hand bell, mouth down: lip, waist, shoulder, then a cavity cut up inside with its iron tongue hanging in it.
    lathe(pommel, [(-2.80, 0.110), (-2.84, 0.112), (-2.88, 0.118), (-2.96, 0.130), (-3.08, 0.150), (-3.18, 0.178), (-3.25, 0.205),
                   (-3.29, 0.212), (-3.30, 0.200), (-3.29, 0.172), (-3.22, 0.140), (-3.08, 0.110), (-2.98, 0.060)], "Bronze", 32)
    for y, r in ((-3.12, 0.157), (-3.22, 0.192)):
        ms.band(pommel, y, r, "BronzeWorn", 0.008, 32)
    pommel.rings([[(0.05 * math.sin(b) * math.cos(a), -3.17 + 0.05 * math.cos(b), 0.05 * math.sin(b) * math.sin(a))
                   for a in (k * math.tau / 10 for k in range(10))] for b in np.linspace(0.25, math.pi - 0.25, 7)], "Iron")
    gw.sweep(pommel, [(0, -2.99, 0), (0, -3.10, 0), (0, -3.13, 0)], [(0.012, 0.012)] * 3, "Iron", 6, 0, up=(1, 0, 0))

    haft = jian.Part("Haft")
    # Blackened oak, soft flutes, a slight swell under the lead hand; iron ferrules at each end and either side of the grip.
    haft.rings([ms.ring(y, HAFT_R * (1 + 0.04 * math.exp(-((y + 0.2) / 0.9) ** 2)), 24, 0, 0.035) for y in np.linspace(-2.80, 0.98, 90)],
               "Wood")
    haft.rings([ms.ring(y, HAFT_R + 0.010, 24) for y in (-2.60, -0.96)], "Leather")
    for turns, lift in ((5.0, 0.012), (-5.0, 0.020)):
        ms.ribbon(haft, -2.58, -0.98, turns, 0.0, 0.070, lift, "Leather", 200, lambda y: HAFT_R + 0.010)
    for y, r, h in ((-2.76, 0.017, 0.05), (-2.62, 0.021, 0.03), (-0.94, 0.021, 0.03), (0.93, 0.019, 0.05)):
        ms.band(haft, y, HAFT_R + r, "Iron", h, 24)

    chain = jian.Part("Chain")
    R = HAFT_R + 0.024
    helix = [(R * math.cos(a), -0.85 + 1.20 * s, R * math.sin(a)) for s, a in ((s, 3.0 * math.tau * s) for s in np.linspace(0, 1, 900))]
    wound = chain_along(chain, helix, flat_axis=lambda c: Vector((c.x, 0, c.z)))
    # The loose end runs through the cannon over the shoulder's broken side and hangs past it (round 2).
    out = Vector((math.cos(CANNON0 + 5 * math.tau / 6), 0, math.sin(CANNON0 + 5 * math.tau / 6)))
    tail = [tuple(out * 0.17 + Vector((0, 1.38, 0)))] + [tuple(out * (0.30 + 0.10 * s ** 0.5) + Vector((0, 1.24 - 1.05 * s, 0)))
                                                         for s in np.linspace(0, 1, 160)]
    hang = chain_along(chain, tail, flat_axis=lambda c: out)

    crown = jian.Part("Crown")
    # The bell's crown: a flanged dome the clapper is still seated in, with six cannons (the loops a bell hangs by).
    lathe(crown, [(0.95, 0.150), (0.97, 0.205), (1.00, 0.228), (1.04, 0.222), (1.06, 0.196), (1.14, 0.186), (1.22, 0.168),
                  (1.30, 0.138), (1.36, 0.105), (1.40, 0.090)], "Bronze", 36, rough=True)
    ms.band(crown, 1.02, 0.229, "BronzeWorn", 0.006, 36)
    for k in range(6):  # round 2: twice the height, so the crown reads at fight distance
        d = Vector((math.cos(k * math.tau / 6 + CANNON0), 0, math.sin(k * math.tau / 6 + CANNON0)))
        perp = Vector((0, 1, 0)).cross(d)
        pts = [tuple(d * (0.170 + 0.070 * math.cos(th) + 0.03 * math.sin(th)) + Vector((0, 1.08 + 0.30 * math.sin(th), 0)))
               for th in np.linspace(0, math.pi, 20)]
        gw.sweep(crown, pts, [(0.030, 0.036)] * 20, "Bronze", 8, 0, up=tuple(perp))
    # The open side faces the loose chain's cannon; the shoulder covers the other 220 degrees.
    shoulder(crown, CANNON0 + 5 * math.tau / 6 + 1.25, CANNON0 + 5 * math.tau / 6 + 1.25 + math.radians(220))

    head = jian.Part("Head")
    lathe(head, fine(HEAD, 1.36, SHANK_TOP, 8), "Bronze", 8, math.pi / 8)  # the forged shank: eight flats carry the runes
    lathe(head, fine(HEAD, SHANK_TOP, BAND[0], 22), "Bronze", 40, rough=True)
    lathe(head, fine(HEAD, BAND[0], BAND[1], 7), "BronzeWorn", 40)  # polished where it struck the bell, centuries of tolls
    lathe(head, fine(HEAD, BAND[1], TIP, 18), "Bronze", 40, rough=True)
    for a in (0.0, math.pi):  # the mould's casting seam, filed but still standing proud
        ys = np.linspace(1.80, TIP - 0.04, 44)
        gw.sweep(head, [tuple(Vector((math.cos(a), 0, math.sin(a))) * (head_r(y) + 0.002) + Vector((0, y, 0))) for y in ys],
                 [(0.007, 0.006)] * len(ys), "Bronze", 4, math.pi / 4, up=(math.cos(a), 0, math.sin(a)))
    ms.band(head, 1.77, 0.135, "Iron", 0.03, 24)  # an iron collar where the shank swells into the ball

    runes = jian.Part("Runes")
    apothem = lambda y: head_r(y) * math.cos(math.pi / 8)  # noqa: E731
    for k in range(8):  # one tall glyph down each flat of the shank
        glyph(runes, k * math.pi / 4, 1.55, 0.034, 0.16, apothem, g=k)
    for k in range(16):  # a close ring of small glyphs round the ball's neck (round 1's were big enough to read as letters)
        glyph(runes, k * math.tau / 16, 2.12, 0.055, 0.060, lambda y: head_r(y) * 0.985, lift=0.010, g=k * 3 + 1)
    return [pommel, haft, chain, crown, head, runes], wound + hang


# ---------------------------------------------------------------- maps
def atlas(directory):
    colors, orm, normals = (np.zeros((SIDE, SIDE, 3), dtype=np.uint8) for _ in range(3))
    rng = np.random.default_rng(1977)
    for name, (x, y, w, h) in TILES.items():
        base, metal, rough = FINISHES[name]
        u, v = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h))
        low, grain = gw.blob(rng, h, w, 6), rng.normal(0, 1, (h, w)) * 0.12
        tint, rough_f = np.zeros((h, w, 3)), np.zeros((h, w))
        if name == "Bronze":  # cast and hammered: casting pits, soft facets, brown-black grime pooled in the low spots; no green
            pits = np.maximum(0, gw.blob(rng, h, w, 80) - 0.55) * 3
            field = 0.45 * low + 0.35 * gw.blob(rng, h, w, 14) - 1.2 * pits
            tint -= (26 * np.clip(-low, 0, None))[..., None] * np.array([1.0, 1.0, 0.9])
            tint += (10 * np.clip(low, 0, None))[..., None] * np.array([1.0, 0.75, 0.4])
            rough_f += 0.14 * pits - 0.06 * np.clip(low, 0, None)
        elif name == "BronzeWorn":  # strike polish, fine circumferential scratches
            field = 0.2 * low + 0.12 * np.sin(900 * u + 2 * low)
            rough_f += 0.05 * np.abs(np.sin(900 * u))
        elif name == "Wood":  # u along the haft, v round it: grain runs lengthwise, with a few dark checks
            checks = np.exp(-(gw.blob(rng, h, w, 20) / 0.02) ** 2)
            field = 0.35 * low + 0.45 * np.sin(140 * v + 5 * low + 2 * np.sin(6 * u)) - 1.0 * checks
            tint -= (22 * checks)[..., None]
        elif name in {"Iron", "Strap", "Chain"}:
            pits = np.maximum(0, gw.blob(rng, h, w, 60) - 0.5) * 3
            field = 0.6 * low - pits + 0.2 * gw.blob(rng, h, w, 25)
            rough_f += 0.12 * pits
        elif name == "Leather":
            field = 0.5 * low + 0.5 * np.sin(380 * u + 30 * v) * np.sin(270 * v - 20 * u)
        else:  # Rune
            field = 0.3 * low
        field = field + grain
        tile = np.s_[y:y + h, x:x + w]
        colors[tile] = np.clip(np.array(base)[None, None, :] + field[..., None] * 12 + tint, 0, 255)
        orm[tile] = np.stack([np.full_like(field, 255), np.clip(255 * (rough + rough_f) + 12 * field, 0, 255), np.full_like(field, 255 * metal)], -1)
        dy, dx = np.gradient(field)
        n = np.stack([-dx * 0.25, dy * 0.25, np.ones_like(field)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        normals[tile] = np.rint(np.clip(n * 0.5 + 0.5, 0, 1) * 255)
    for name in ("Bronze", "BronzeWorn"):  # no verdigris: green never above red in the bronze tiles
        x, y, w, h = TILES[name]
        rgb = colors[y:y + h, x:x + w].reshape(-1, 3).astype(int)
        assert not np.any(rgb[:, 1] > rgb[:, 0]), f"green crept into {name}"
    for name, data in (("Color", colors), ("MetalRough", orm), ("Normal", normals)):
        jian.png(directory / f"{WHICH}_{name}.png", data)


def ember_glow(mat):
    """Review only: the runes smoulder ember-gold (in Roblox the Runes part is Neon, pulsed by the aura script)."""
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Color"].default_value = (0.95, 0.38, 0.04, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.5


def main():
    import bmesh
    base = Path(os.environ.get("ASURA_SIG_SOURCE", ROOT / "assets/source/signature"))
    source, maps = base / WHICH, base / WHICH / "Maps"
    review = Path(os.environ.get("ASURA_SIG_REVIEW", ROOT / "outputs/signature-weapons-2026-12"))
    for d in (source, maps, review):
        d.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    collection = bpy.data.collections.new(f"COL_{WHICH}")
    bpy.context.scene.collection.children.link(collection)
    atlas(maps)
    files = {k: maps / f"{WHICH}_{k}.png" for k in ("Color", "MetalRough", "Normal")}
    mat = ms.textured(f"{WHICH}_Atlas", files, "FinishAtlas")
    parts, links = build()
    objs = []
    for p in parts:
        m = mat
        if p.name == "Runes":
            m = ms.textured(f"{WHICH}_Runes", files, "FinishAtlas")
            ember_glow(m)
        o = p.object(m, collection)
        if p.name in {"Runes", "Chain"}:
            o.data.set_sharp_from_angle(angle=math.radians(40))
        o.data.name = f"SM_{WHICH}_{o.name}"
        o.data.calc_loop_triangles()
        assert len(o.data.loop_triangles) < 18_000, (o.name, len(o.data.loop_triangles))
        lo, hi = PARTS[o.name]
        ys = [v.co.y for v in o.data.vertices]
        assert lo - 0.03 <= min(ys) and max(ys) <= hi + 0.03, (o.name, min(ys), max(ys))  # against the parts list
        objs.append(o)
    root = bpy.data.objects.new(ASSET, None)
    collection.objects.link(root)
    for o in objs:
        o.parent = root

    def gltf(v):
        return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]

    # Mass by part from closed-mesh volumes (g/cm3: bronze 8.8, iron 7.8; oak with its leather and iron fittings about 1.2).
    density = {"Pommel": 8.8, "Haft": 1.2, "Chain": 7.8, "Crown": 8.8, "Head": 8.8, "Runes": 8.8}
    mass, moment = {}, Vector()
    for o in objs:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        mass[o.name] = abs(bm.calc_volume()) * density[o.name]
        bm.free()
        moment += sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices) * mass[o.name]
    com = moment / sum(mass.values())
    grip, grip2 = Vector((0, -2.35, 0)), Vector((0, -1.20, 0))
    head_share = sum(m for k, m in mass.items() if k in {"Crown", "Head", "Runes"}) / sum(mass.values())
    pts = [gltf(o.matrix_world @ v.co) for o in objs for v in o.data.vertices]
    lo, hi = [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]
    info = {
        "asset": ASSET, "display_name": "The Seventh Clapper", "kind": "Bell-maul (Type=Odachi; see docs/design/SIGNATURE_WEAPONS.md)",
        "unit": "stud", "origin": "haft centre", "axes": "glTF/Roblox: reach -Z (Blender +Y), hand end +Z",
        "grip_gltf": gltf(grip), "grip2_gltf": gltf(grip2), "tip_gltf": gltf((0, TIP, 0)),
        "head_gltf": gltf((0, 2.73, 0)), "band_gltf": gltf((0, sum(BAND) / 2, 0)), "crown_gltf": gltf((0, 1.20, 0)),
        "length": round(hi[2] - lo[2], 3), "head_diameter": round(2 * max(r for _, r in HEAD), 3), "chain_links": links,
        "gltf_bounds": [[round(a, 3) for a in lo], [round(a, 3) for a in hi]],
        "head_mass_share": round(head_share, 3), "centre_of_mass_gltf": gltf(com), "com_from_rear_hand": round((com - grip).length, 3),
        "parts_triangles": {o.name: len(o.data.loop_triangles) for o in objs}, "texture_dimensions": [SIDE, SIDE],
        "maps": f"Maps/{WHICH}_Color|MetalRough|Normal.png",
        "source": "Original procedural geometry and maps (tools/blender/signature/seventh_clapper.py)",
        "blender": bpy.app.version_string,
    }
    print("MANIFEST", json.dumps(info))
    (source / "manifest.json").write_text(json.dumps(info, indent=2), encoding="utf-8")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(source / f"{WHICH}.blend"))
    for obj in bpy.context.scene.objects:
        obj.select_set(obj in objs or obj == root)
    bpy.ops.export_scene.gltf(filepath=str(source / f"{WHICH}.glb"), export_format="GLB", use_selection=True,
                              export_yup=True, export_extras=True, export_cameras=False, export_lights=False)
    if os.environ.get("ASURA_SIG_NO_RENDER") == "1":
        return
    scene = ms.setup_review()
    bpy.data.lights["LGT_Rim"].color = (1.0, 0.55, 0.20)  # ember rim, the runes' colour
    hero = jian.camera("CAM_Hero", (0, 0.11, 0), (0, 0.11, 30), 7.6, -0.45, axis=(1, 0, 0))
    head = jian.camera("CAM_Head", (0, 1.95, 0), (7, 3.3, 16), 3.5, -0.08, axis=(1, 0, 0))
    grip = jian.camera("CAM_Grip", (0, -0.30, 0), (-9, 0.6, 14), 3.4, 0.0, axis=(1, 0, 0))
    for cam, name, w, h in ((hero, "hero", 1200, 1600), (head, "head", 1400, 1400), (grip, "chain", 1400, 1000), (hero, "fight40", 150, 200)):
        scene.camera = cam
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = str(review / f"{WHICH}-{name}.jpg")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
