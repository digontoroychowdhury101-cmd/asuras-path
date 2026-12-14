"""Unrung Midnight (id MidnightScythe): the colossal signature scythe, built in code from the creator's 12 Dec 2026 reference.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P tools/blender/signature/midnight_scythe.py

Lore: the Ossuary Chapter rang no bell for its dead. The bronze of the bell it never struck was folded into iron for this blade,
so its edge carries bell-bronze layers between the steel, and its runes wake red the way the blood moon does.

Frame (studs, the guard weapons' convention): haft along Blender +Y, pommel spike tip at y -4.25, crown spike at y +4.25; the
blade lies in the XY plane (reaping edge on its concave side), the skull faces +Z, the blade's flat side. glTF: reach -Z, hand end +Z.
Sub-meshes, each under 18k triangles (asserted): Haft, PommelSpike, Collar, Blade, Runes, Skull.
Runes is its own part so Roblox can show it as Neon and pulse it; Skull reuses the CC0 Blender Studio skull already baked for the
Frostmere ossuary (assets/source/overworld/frostmere/parts/oss_skull.json and its maps; credited in assets/CREDITS.md).
Maps: one 2048 atlas (Color, MetalRough, Normal) for Haft, PommelSpike, Collar and Blade; the skull keeps its own 2048 maps.
"""
import json
import math
import os
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/blender"))
sys.path.insert(0, str(ROOT / "tools/blender/guards"))
import jian  # noqa: E402
import guard_weapons as gw  # noqa: E402  (sweep, blob)

ASSET, WHICH = "AsuraWeapon_MidnightScythe", "MidnightScythe"
SIDE, Q = 2048, 512
TILES = {
    "Bone": (0, 0, SIDE, Q), "Damascus": (0, Q, SIDE, Q),
    "Iron": (0, 2 * Q, Q, Q), "SteelEdge": (Q, 2 * Q, Q, Q), "Onyx": (2 * Q, 2 * Q, Q, Q), "Leather": (3 * Q, 2 * Q, Q, Q),
    "Rune": (0, 3 * Q, Q, Q), "Strap": (Q, 3 * Q, Q, Q),
}
# sRGB base, metalness, roughness. Blackened iron, yellowed bone, folded steel with dark bell-bronze layers (no green: creator, 8 Dec).
FINISHES = {
    "Bone": ((122, 102, 72), 0.0, 0.66), "Damascus": ((88, 90, 94), 0.92, 0.34), "Iron": ((44, 42, 42), 0.80, 0.56),
    "SteelEdge": ((200, 202, 204), 0.95, 0.20), "Onyx": ((20, 17, 24), 0.25, 0.12), "Leather": ((50, 33, 26), 0.0, 0.72),
    "Rune": ((150, 12, 30), 0.0, 0.50), "Strap": ((36, 34, 36), 0.85, 0.46),
}
jian.TILES = TILES

HALF = 4.25
Y0, L = -3.55, 6.0  # the bone haft runs y -3.55..2.45; its S-curve is one full sine wave over that span
KNUCKLES = (-2.45, -1.30, 1.10, 1.95)  # where two bones meet; round 3: four knobby joints, as the reference shows


def cx(y):
    """The haft's gentle S: 0.04 stud either way, zero at both iron fittings and mid-haft."""
    return 0.04 * math.sin(math.tau * (y - Y0) / L) if Y0 <= y <= Y0 + L else 0.0


def ring(y, r, sides, phase=0.0, flute=0.0):
    return [(cx(y) + r * (1 + flute * math.cos(3 * a)) * math.cos(a), y, r * (1 + flute * math.cos(3 * a)) * math.sin(a))
            for a in (phase + k * math.tau / sides for k in range(sides))]


def band(part, y, r, tile, h=0.03, sides=20):
    part.rings([ring(y - h, r * 0.93, sides), ring(y - h * 0.6, r, sides), ring(y + h * 0.6, r, sides), ring(y + h, r * 0.93, sides)], tile)


def bone_r(y):
    r = 0.100
    for k in KNUCKLES:
        r += 0.066 * math.exp(-((y - k) / 0.11) ** 2) - 0.014 * (math.exp(-((y - k - 0.21) / 0.07) ** 2) + math.exp(-((y - k + 0.21) / 0.07) ** 2))
    for end in (-3.45, 2.40, -0.80, 0.40):  # bone flares into each iron fitting
        r += 0.020 * math.exp(-((y - end) / 0.10) ** 2)
    return r


def ribbon(part, y0, y1, turns, phase, width, lift, tile, steps, r_of):
    """A flat strap wound round the haft: a 4-point section, `width` along the haft, `lift` proud of the surface."""
    secs = []
    for n in range(steps + 1):
        t = n / steps
        y = y0 + (y1 - y0) * t
        a = phase + turns * math.tau * t
        radial = Vector((math.cos(a), 0, math.sin(a)))
        c = Vector((cx(y), y, 0))
        r = r_of(y)
        ax = Vector((0, width / 2, 0))
        inner, outer = c + radial * (r - 0.004), c + radial * (r + lift)
        secs.append([tuple(inner - ax), tuple(inner + ax), tuple(outer + ax), tuple(outer - ax)])
    part.rings(secs, tile, smooth=False)


def gem(part, centre, radial, size, height, tile="Onyx", long=1.0):
    """A dark faceted stud set into the bone: square base on the surface, a point `height` out."""
    radial = Vector(radial).normalized()
    u = Vector((0, 1, 0))
    v = radial.cross(u).normalized()
    c = Vector(centre)

    def sq(o, s):
        return [tuple(o + (u * long * math.cos(k * math.pi / 2) + v * math.sin(k * math.pi / 2)) * s) for k in range(4)]
    part.rings([sq(c - radial * 0.01, size * 0.9), sq(c + radial * height * 0.35, size), sq(c + radial * height, size * 0.05)], tile, smooth=False)


def cone(part, base, tip, r, tile="Iron", sides=5, up=(0, 1, 0)):
    mid = Vector(base) * 0.6 + Vector(tip) * 0.4
    gw.sweep(part, [base, tuple(mid), tip], [(r, r), (r * 0.62, r * 0.62), (0.003, 0.003)], tile, sides, 0, up=up)


# ---------------------------------------------------------------- blade strips: one tile per face, the full tile across each face
def strip(part, sections, tiles, cap_tile):
    """Closed sections along a path. tiles[j] textures the face between section points j and j+1, its v running 0..1 across."""
    start, width, steps = len(part.vertices), len(sections[0]), len(sections)
    part.vertices.extend(p for s in sections for p in s)
    for i in range(steps - 1):
        a, b = start + i * width, start + (i + 1) * width
        u0, u1 = i / (steps - 1), (i + 1) / (steps - 1)
        for j in range(width):
            k = (j + 1) % width
            part.surface((a + j, b + j, b + k, a + k), tiles[j], [(u0, 0), (u1, 0), (u1, 1), (u0, 1)])
    uv = [(0.5 + 0.45 * math.cos(j * math.tau / width), 0.5 + 0.45 * math.sin(j * math.tau / width)) for j in range(width)]
    part.surface(range(start, start + width), cap_tile, uv)
    tail = start + (steps - 1) * width
    part.surface(range(tail, tail + width), cap_tile, uv)


def bezier(p0, p1, p2):
    return lambda t: Vector(p0) * (1 - t) ** 2 + Vector(p1) * 2 * t * (1 - t) + Vector(p2) * t * t


def blade_frame(spine, t, side, n=400):
    """Tangent and the inward direction (toward the reaping edge, the concave side) at t."""
    e = 1.0 / n
    d = (spine(min(1, t + e)) - spine(max(0, t - e))).normalized()
    inward = Vector((d.y, -d.x, 0)) if side > 0 else Vector((-d.y, d.x, 0))
    return d, inward


BEVEL = 0.30  # the honed bevel's share of the blade's width


def blade(part, spine, width, thick, side, n, notch=lambda t: 0.0):
    """Wedge section: spine flat, two Damascus faces, two honed bevels meeting at the edge."""
    secs = []
    z = Vector((0, 0, 1))
    for i in range(n):
        t = i / (n - 1)
        _, inward = blade_frame(spine, t, side)
        p = spine(t) + inward * notch(t)
        w, h = width(t) - notch(t), thick(t)
        m, e = p + inward * w * (1 - BEVEL), p + inward * w
        secs.append([tuple(p + z * h), tuple(m + z * h * 0.55), tuple(e), tuple(m - z * h * 0.55), tuple(p - z * h)])
    strip(part, secs, ["Damascus", "SteelEdge", "SteelEdge", "Damascus", "Strap"], "Iron")


def face_z(across, w, h):
    """Height of the front face at `across` from the spine (the wedge falls from h to 0.55h at the bevel)."""
    f = min(1.0, across / max(1e-6, w * (1 - BEVEL)))
    return h * (1 - 0.45 * f)


# Original angular glyphs (ours, not any real script): strokes in a unit cell, x along the blade, y across it.
GLYPHS = [
    [((-.3, -.5), (-.3, .5)), ((-.3, .15), (.3, .5)), ((-.3, .15), (.3, -.3))],
    [((0, -.5), (0, .5)), ((-.35, .25), (.35, -.25)), ((-.35, -.25), (0, -.5))],
    [((-.3, -.5), (.3, .5)), ((.3, -.5), (-.3, .5)), ((-.38, 0), (.38, 0))],
    [((-.3, .5), (.3, .5)), ((.3, .5), (-.3, -.5)), ((-.3, -.5), (.3, -.5))],
    [((-.25, -.5), (-.25, .5)), ((.25, -.5), (.25, .5)), ((-.25, .5), (.25, -.1))],
    [((0, .5), (-.35, -.1)), ((0, .5), (.35, -.1)), ((0, -.5), (0, .1))],
    [((-.35, -.4), (.35, -.4)), ((0, -.4), (0, .5)), ((-.3, .2), (.3, .2))],
    [((-.3, -.5), (-.3, .3)), ((-.3, .3), (.3, .5)), ((.3, .5), (.3, -.3)), ((.3, -.3), (-.3, -.5))],
]


def rails(part, spine, width, thick, side, across, half, t0, t1, n=70):
    """Round 3: two raised iron lines on each face, `half` either side of the rune band, the reference's engraved spine band."""
    for zsign in (1, -1):
        for off in (-half, half):
            secs = []
            for t in np.linspace(t0, t1, n):
                d, inward = blade_frame(spine, t, side)
                p0, w, h = spine(t), width(t), thick(t)
                a = across * w + off * (1 - 0.45 * t)
                lo, hi = zsign * (face_z(a, w, h) - 0.004), zsign * (face_z(a, w, h) + 0.008)
                c, e = p0 + inward * a, inward * 0.012
                secs.append([tuple(c + e + Vector((0, 0, lo))), tuple(c - e + Vector((0, 0, lo))),
                             tuple(c - e + Vector((0, 0, hi))), tuple(c + e + Vector((0, 0, hi)))])
            part.rings(secs, "Iron", smooth=False)


def runes(part, spine, width, thick, side, ts, across, size):
    """Raised rune strokes on both faces of a blade, along the band `across` (fraction of width) from the spine."""
    for g, t in enumerate(ts):
        d, inward = blade_frame(spine, t, side)
        p0, w, h = spine(t), width(t), thick(t)
        s = size * (1 - 0.45 * t)
        for zsign in (1, -1):
            for (ax, ay), (bx, by) in GLYPHS[(g * 3 + (zsign > 0)) % len(GLYPHS)]:
                ends = []
                for gx, gy in ((ax, ay), (bx, by)):
                    a = across * w + gy * s
                    ends.append((p0 + d * gx * s + inward * a, a))
                (pa, aa), (pb, ab) = ends
                along = pb - pa
                if along.length < 1e-4:
                    continue
                perp = Vector((-along.y, along.x, 0)).normalized() * 0.075 * s
                ext = along.normalized() * 0.11 * s  # stroke ends overlap at the corners
                sec = []
                for p, a in ((pa - ext, aa), (pb + ext, ab)):
                    zf = face_z(a, w, h)
                    lo, hi = zsign * (zf - 0.004), zsign * (zf + 0.007)
                    sec.append([tuple(p + perp + Vector((0, 0, lo))), tuple(p - perp + Vector((0, 0, lo))),
                                tuple(p - perp + Vector((0, 0, hi))), tuple(p + perp + Vector((0, 0, hi)))])
                part.rings(sec, "Rune", smooth=False)


# ---------------------------------------------------------------- the weapon
MAIN = bezier((0.12, 3.72, 0), (2.70, 4.50, 0), (4.60, 2.90, 0))      # spine: up and out, then the long fall to the tip
BEARD = bezier((-0.12, 3.70, 0), (-1.05, 4.00, 0), (-1.42, 2.90, 0))  # the back hook


def main_width(t):
    # narrow where it leaves the collar (clear of the ribs), full width a fifth of the way out, then the long taper
    # round 3: 1.25x broader and full width by t 0.12, the reference's heavy crescent (round 2 read as a slender sickle)
    w = 0.012 + 1.00 * (1 - t) ** 0.85 * (0.33 + 0.67 * min(1, t / 0.12)) * (1 + 0.25 * math.sin(math.pi * min(1, t * 1.6)))
    return w


def main_notch(t):
    """Round 3: the reference's stepped notch in the spine, about 38% out: a sheer step down, then a slope back up."""
    if 0.34 < t < 0.44:
        return 0.06 * min(1, (t - 0.34) / 0.008) * (1 - (t - 0.34) / 0.10)
    return 0.0


def main_thick(t):
    return 0.004 + 0.058 * (1 - 0.8 * t)


def beard_width(t):
    w = 0.010 + 0.70 * (1 - t) ** 0.9 * (0.75 + 0.25 * min(1, t / 0.25))  # round 3: ~0.55 deep at the root, an axe-like counter-blade
    if 0.12 < t < 0.52:  # round 4: the creator's serrated beard is four clean V teeth on the hook (seven on the main edge read as feathers)
        f = ((t - 0.12) / 0.40 * 4) % 1
        w -= 0.07 * (1 - abs(2 * f - 1))
    return w


def beard_thick(t):
    return 0.004 + 0.048 * (1 - 0.8 * t)


def build():
    haft = jian.Part("Haft")
    ys = [Y0 + (2.45 - Y0) * k / 160 for k in range(161)]
    haft.rings([ring(y, bone_r(y), 20, 0, 0.05) for y in ys], "Bone")
    # Leather grip over the middle of the bone, between two iron bands.
    haft.rings([ring(y, 0.112, 20) for y in (-0.80, 0.40)], "Leather")
    for turns, lift in ((4.5, 0.014), (-4.5, 0.024)):  # round 3: two crossed diagonal wraps (round 2 read as horizontal ribbing)
        ribbon(haft, -0.78, 0.38, turns, 0.0, 0.075, lift, "Leather", 180, lambda y: 0.112)
    for y in (-0.82, 0.42):
        band(haft, y, 0.128, "Iron", 0.04)
    # Two blackened iron straps wind the bone above and below the grip.
    for y0, y1 in ((-3.40, -0.86), (0.46, 2.40)):
        for ph in (0.0, math.pi):
            ribbon(haft, y0, y1, 2.25, ph, 0.080, 0.032, "Strap", 190, bone_r)
    # Black diamond studs: four round each knuckle, and a pair set between the straps in each bone (round 3, the reference's gems).
    for k in KNUCKLES:
        for a in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4):
            rad = (math.cos(a), 0, math.sin(a))
            r = bone_r(k)
            gem(haft, (cx(k) + rad[0] * r, k, rad[2] * r), rad, 0.046, 0.085)
    for y in (-3.05, -1.85, -1.10, 0.75, 1.55, 2.25):
        for a in (math.pi / 2 + 0.6 * y, 3 * math.pi / 2 + 0.6 * y):
            rad = (math.cos(a), 0, math.sin(a))
            r = bone_r(y)
            gem(haft, (cx(y) + rad[0] * r, y, rad[2] * r), rad, 0.040, 0.060, long=3.0)  # long diamonds, as the reference

    pommel = jian.Part("PommelSpike")
    # Round 3: a long eight-sided ferrule sleeved over the bone, then a flanged spearhead flat to the blade's plane.
    pommel.rings([ring(y, r, 8, math.pi / 8) for y, r in ((-3.18, 0.118), (-3.24, 0.140), (-3.42, 0.132), (-3.50, 0.150),
                                                           (-3.60, 0.146), (-3.68, 0.120), (-3.72, 0.092))], "Iron", smooth=False)
    for y in (-3.27, -3.55):
        band(pommel, y, 0.158, "Strap", 0.028, 16)
    pommel.rings([[(rx * math.cos(a), y, rz * math.sin(a)) for a in (k * math.pi / 2 for k in range(4))]
                  for y, rx, rz in ((-3.72, 0.090, 0.090), (-3.80, 0.200, 0.085), (-3.92, 0.215, 0.070), (-4.06, 0.120, 0.050),
                                    (-4.25, 0.004, 0.003))], "Iron", smooth=False)
    for k in range(4):  # four swept-back barbs: the butt can thrust and hook
        a = k * math.pi / 2
        dvec = Vector((math.cos(a), 0, math.sin(a)))
        base = Vector((0, -3.66, 0)) + dvec * 0.10
        gw.sweep(pommel, [tuple(base), tuple(base + dvec * 0.10 + Vector((0, -0.10, 0))), tuple(base + dvec * 0.15 + Vector((0, -0.30, 0)))],
                 [(0.05, 0.014), (0.035, 0.010), (0.004, 0.003)], "Iron", 4, math.pi / 4, up=(0, 1, 0))

    collar = jian.Part("Collar")
    collar.rings([ring(y, r, 24) for y, r in ((2.40, 0.120), (2.48, 0.142), (2.62, 0.150), (2.70, 0.136), (3.40, 0.146),
                                               (3.50, 0.170), (3.66, 0.200), (3.74, 0.176), (3.80, 0.120))], "Iron")
    for y, r in ((2.55, 0.160), (3.58, 0.214)):
        band(collar, y, r, "Strap", 0.035, 24)
    # Ribcage cradling the socket under the skull: cast iron ribs from a spine at the back, curving round to the front.
    for i in range(6):  # round 4: flat ribs that droop forward and down, barrel-shaped, gapped at the sternum (round 3 read as a coil)
        yb = 2.90 - 0.085 * i
        R = 0.22 + 0.07 * math.sin(math.pi * (i + 1) / 7)
        for sgn in (-1, 1):
            pts, rad = [], []
            for n in range(17):
                f = n / 16
                phi = 0.74 * math.pi * f
                pts.append((sgn * R * math.sin(phi), yb - 0.17 * f ** 1.4, -R * math.cos(phi)))
                rad.append((0.032 * (1 - 0.4 * f), 0.013 * (1 - 0.4 * f)))
            gw.sweep(collar, pts, rad, "Bone", 6, 0, up=(0, 1, 0))  # round 3: bone, not iron, as the reference's ribcage
    spine_pts = [(0, y, -0.205) for y in np.linspace(2.42, 2.94, 13)]
    gw.sweep(collar, spine_pts, [(0.045, 0.045) if k % 2 else (0.032, 0.032) for k in range(13)], "Bone", 8, 0, up=(0, 0, 1))
    gw.sweep(collar, [(0, y, 0.235 - 0.05 * (2.88 - y)) for y in np.linspace(2.88, 2.40, 8)], [(0.040, 0.020)] * 8, "Bone", 6, 0,
             up=(0, 0, 1))  # the sternum, closing the cage in front
    # Round 3: the reference's spiked iron hoop, flat to the blade's plane, framing the skull and ribcage; thorns radiate from it,
    # none where the blade (upper right), the hook (upper left) or the haft (bottom) meet it.
    HC, HR = Vector((0, 2.96, -0.02)), 0.62
    hoop = [tuple(HC + Vector((HR * math.cos(a), HR * math.sin(a), 0))) for a in np.linspace(0, math.tau, 49)]
    gw.sweep(collar, hoop, [(0.036, 0.030)] * 49, "Iron", 6, 0, up=(0, 0, 1))
    for n, a in enumerate(np.radians([0, 345, 325, 305, 235, 215, 195, 180, 160, 120, 100])):
        rad = Vector((math.cos(a), math.sin(a), 0.25 * (-1) ** n))
        base = HC + Vector((math.cos(a), math.sin(a), 0)) * HR
        cone(collar, tuple(base), tuple(base + rad.normalized() * (0.20 if n % 2 else 0.15)), 0.030, up=(0, 0, 1))
    # Round 2: a caged housing instead of a bare post. Eight iron ribs bow out round the socket between the bands,
    # riveted at both ends; none at +X or -X, where the blade and the hook enter.
    for k in range(8):
        a = math.pi / 8 + k * math.pi / 4
        d = Vector((math.cos(a), 0, math.sin(a)))
        ys = np.linspace(2.70, 3.42, 12)
        pts = [tuple(Vector((cx(y), y, 0)) + d * (0.150 + 0.045 * math.sin(math.pi * (y - 2.70) / 0.72))) for y in ys]
        gw.sweep(collar, pts, [(0.024, 0.016)] * 12, "Iron", 6, 0, up=tuple(d))
        for y in (2.72, 3.40):
            gem(collar, tuple(Vector((cx(y), y, 0)) + d * 0.152), tuple(d), 0.030, 0.034, "Iron")
    # Thorns round the crown and the throat; none along the blade or the hook (+X, -X).
    for a, y, ln in ((0.9, 3.64, 0.30), (2.25, 3.64, 0.30), (4.05, 3.64, 0.26), (5.4, 3.64, 0.26), (1.57, 2.60, 0.20), (4.71, 2.60, 0.20),
                     (2.6, 3.0, 0.18), (0.55, 3.0, 0.18)):
        d = Vector((math.cos(a), 0.25, math.sin(a))).normalized()
        base = Vector((0, y, 0)) + Vector((math.cos(a), 0, math.sin(a))) * 0.17
        cone(collar, tuple(base), tuple(base + d * ln), 0.034)
    cone(collar, (0, 3.78, 0), (0, HALF, 0), 0.085, sides=4, up=(0, 0, 1))  # the crown spike
    for sgn in (-1, 1):  # two horns sweeping up from the back of the crown
        base = Vector((sgn * 0.12, 3.62, -0.14))
        fs = np.linspace(0, 1, 10)
        gw.sweep(collar, [tuple(base + Vector((sgn * 0.12 * f, 0.36 * f * f + 0.08 * f, -0.18 * f))) for f in fs],
                 [(0.045 * (1 - f) + 0.003, 0.040 * (1 - f) + 0.003) for f in fs], "Iron", 6, 0, up=(0, 1, 0))
    # Round 3: the skull bound into the head by two crossed riveted straps, crown to jaw-hinge and across the brow.
    _, spts = skull_points()
    sc = sum(spts, Vector()) / len(spts)
    skull_strap(collar, ((0, 0, 1), (0, 1, 0)), sc, 0.25, math.pi / 2 + 0.9)       # over the crown, front to back
    skull_strap(collar, ((1, 0, 0), (0, 0, 1)), sc + Vector((0, 0.10, 0)), 0.15, math.pi - 0.15)  # round the brow
    # Iron clamps where the blade and the hook enter the collar.
    # Round 4: a round ferrule on each root, then tapering riveted langets clasping both faces (round 3's boxes read as blocks).
    for spine, width, thick, side, t1 in ((MAIN, main_width, main_thick, +1, 0.10), (BEARD, beard_width, beard_thick, -1, 0.15)):
        root = spine(0)
        gw.sweep(collar, [tuple(root - (spine(0.02) - root) * 2), tuple(spine(0.02))], [(0.12, 0.10), (0.09, 0.075)], "Strap", 12, 0,
                 up=(0, 0, 1))
        for zs in (-1, 1):
            pts, rad = [], []
            for t in np.linspace(0.0, t1, 9):
                _, inward = blade_frame(spine, t, side)
                half = 0.5 * width(t) * (0.85 - 0.45 * t / t1)
                pts.append(tuple(spine(t) + inward * half + Vector((0, 0, zs * (thick(t) + 0.012)))))
                rad.append((0.012 * (1 - 0.4 * t / t1) + 0.004, half))
            gw.sweep(collar, pts, rad, "Strap", 8, 0, up=(0, 0, 1))
            for t in (0.3 * t1, 0.7 * t1):
                _, inward = blade_frame(spine, t, side)
                c = spine(t) + inward * 0.5 * width(t) * 0.8 + Vector((0, 0, zs * (thick(t) + 0.026)))
                gem(collar, tuple(c), (0, 0, zs), 0.026, 0.028, "Iron")

    blades = jian.Part("Blade")
    blade(blades, MAIN, main_width, main_thick, +1, 260, main_notch)
    blade(blades, BEARD, beard_width, beard_thick, -1, 170)
    rails(blades, MAIN, main_width, main_thick, +1, 0.24, 0.125, 0.14, 0.86)
    glyphs = jian.Part("Runes")
    runes(glyphs, MAIN, main_width, main_thick, +1, np.linspace(0.19, 0.81, 12), 0.24, 0.17)
    runes(glyphs, BEARD, beard_width, beard_thick, -1, (0.22, 0.42), 0.28, 0.14)
    return [haft, pommel, collar, blades, glyphs]


# ---------------------------------------------------------------- maps
def atlas(directory):
    colors, orm, normals = (np.zeros((SIDE, SIDE, 3), dtype=np.uint8) for _ in range(3))
    rng = np.random.default_rng(1212)
    for name, (x, y, w, h) in TILES.items():
        base, metal, rough = FINISHES[name]
        u, v = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h))
        low, grain = gw.blob(rng, h, w, 6), rng.normal(0, 1, (h, w)) * 0.15
        tint = np.zeros((h, w, 3))
        rough_f = np.zeros((h, w))
        if name == "Bone":  # u along the haft, v round it: lengthwise fibres, pores, hairline cracks
            cracks = np.exp(-(gw.blob(rng, h, w, 18) / 0.025) ** 2)
            field = 0.45 * low + 0.18 * np.sin(260 * v + 3 * low) - 1.4 * cracks - 0.9 * np.maximum(0, gw.blob(rng, h, w, 70) - 0.6)
            tint += (-26 * cracks)[..., None] * np.array([1.0, 1.0, 1.1])
            tint -= (20 * np.clip(low, 0, None))[..., None]  # round 4: patchy age grime, the reference's dark bone
        elif name == "Damascus":  # u along the blade, v across a face: folded layers, dark bell-bronze between the steel
            warp = 1.5 * np.sin(math.tau * 2.0 * u + 1.8 * low) + 0.9 * gw.blob(rng, h, w, 9)
            bands = np.sin(math.tau * (9 * v + warp))
            field = 0.35 * bands + 0.2 * low
            bronze = np.clip(bands, 0, 1) ** 3
            tint += bands[..., None] * 30 + bronze[..., None] * np.array([18.0, 4.0, -14.0])
            rough_f += -0.10 * bands
        elif name in {"Iron", "Strap"}:
            pits = np.maximum(0, gw.blob(rng, h, w, 60) - 0.5) * 3
            field = 0.6 * low - pits + 0.2 * gw.blob(rng, h, w, 25)
            rough_f += 0.12 * pits
        elif name == "SteelEdge":
            field = 0.3 * low + 0.10 * np.sin(700 * v)
        elif name == "Leather":
            field = 0.5 * low + 0.5 * np.sin(380 * u + 30 * v) * np.sin(270 * v - 20 * u)
        else:  # Onyx, Rune
            field = 0.3 * low
        field = field + grain
        tile = np.s_[y:y + h, x:x + w]
        colors[tile] = np.clip(np.array(base)[None, None, :] + field[..., None] * 12 + tint, 0, 255)
        orm[tile] = np.stack([np.full_like(field, 255), np.clip(255 * (rough + rough_f) + 12 * field, 0, 255), np.full_like(field, 255 * metal)], -1)
        dy, dx = np.gradient(field)
        n = np.stack([-dx * 0.25, dy * 0.25, np.ones_like(field)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        normals[tile] = np.rint(np.clip(n * 0.5 + 0.5, 0, 1) * 255)
    for name, data in (("Color", colors), ("MetalRough", orm), ("Normal", normals)):
        jian.png(directory / f"MidnightScythe_{name}.png", data)


def textured(name, files, uv_map):
    """Principled material from Color / Normal and either MetalRough (G rough, B metal) or Roughness maps."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    coords = nodes.new("ShaderNodeUVMap")
    coords.uv_map = uv_map
    for kind, path in files.items():
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(path))
        tex.image.colorspace_settings.name = "sRGB" if kind == "Color" else "Non-Color"
        tex.image.pack()
        links.new(coords.outputs["UV"], tex.inputs["Vector"])
        if kind == "Color":
            links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        elif kind == "Normal":
            nm = nodes.new("ShaderNodeNormalMap")
            nm.uv_map = uv_map
            links.new(tex.outputs["Color"], nm.inputs["Color"])
            links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        elif kind == "Roughness":
            links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
        else:
            split = nodes.new("ShaderNodeSeparateColor")
            links.new(tex.outputs["Color"], split.inputs["Color"])
            links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
            links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    return mat


def rune_glow(mat):
    """Review only: the runes burn crimson (in Roblox the Runes part is Neon, pulsed by the aura script)."""
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Color"].default_value = (0.85, 0.015, 0.07, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.5  # round 2: 9, then 2.6, read pink/salmon under AgX


# ---------------------------------------------------------------- the skull (CC0 scan, already reduced and baked for Frostmere)
SKULL_H = 0.54  # round 1: 0.40 read as a trinket beside the collar
SKULL_TINT = (0.50, 0.44, 0.35)  # round 3: ash-dark bone (bright ivory read as a sticker); in Roblox, SurfaceAppearance.Color
SKULL_OFFSET_Y = 2.90


def skull_points():
    src = ROOT / "assets/source/overworld/frostmere"
    data = json.loads((src / "parts/oss_skull.json").read_text())["variants"]["Skull"]
    # Its frame: base on z 0, cranium 1 tall, face toward -Y. Ours: up is +Y (the haft), face toward +Z.
    rot = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    pts = [rot @ (Vector(v) * SKULL_H) for v in data["verts"]]
    back = min(p.z for p in pts)
    offset = Vector((0, SKULL_OFFSET_Y, 0.10 - back))  # its back sits into the socket's front, its crown under the blade clamp
    return data, [p + offset for p in pts]


def skull_strap(part, plane, centre, a0, a1, n=17):
    """An iron strap hugging the cranium: in `plane` (axes u, v) round `centre`, at each angle the farthest skull point, pushed out."""
    _, pts = skull_points()
    u, v = (Vector(a) for a in plane)
    normal = u.cross(v)
    near = [p for p in pts if abs((p - centre).dot(normal)) < 0.025]
    path = []
    for a in np.linspace(a0, a1, n):
        d = u * math.cos(a) + v * math.sin(a)
        r = max(((p - centre).dot(d) for p in near if (p - centre).normalized().dot(d) > 0.97), default=0.2)
        path.append(tuple(centre + d * (r + 0.014)))
    gw.sweep(part, path, [(0.050, 0.012)] * n, "Strap", 4, math.pi / 4, up=tuple(normal))
    for q in (path[0], path[n // 2], path[-1]):
        gem(part, q, tuple(Vector(q) - centre), 0.022, 0.026, "Iron")


def skull(collection):
    src = ROOT / "assets/source/overworld/frostmere"
    data, pts = skull_points()
    mesh = bpy.data.meshes.new(f"SM_{WHICH}_Skull")
    mesh.from_pydata([tuple(p) for p in pts], [], data["tris"])
    uv = mesh.uv_layers.new(name="FinishAtlas")
    for poly, coords in zip(mesh.polygons, data["uvs"], strict=True):
        poly.use_smooth = True
        for loop, c in zip(poly.loop_indices, coords, strict=True):
            uv.data[loop].uv = c
    mesh.update()
    maps = src / "maps"
    mat = textured(f"{WHICH}_Skull", {"Color": maps / "Oss_SkullJaw_Color.png", "Normal": maps / "Oss_SkullJaw_Normal.png",
                                       "Roughness": maps / "Oss_SkullJaw_Roughness.png"}, "FinishAtlas")
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    tex = bsdf.inputs["Base Color"].links[0].from_node
    mul = nodes.new("ShaderNodeMix")
    mul.data_type, mul.blend_type = "RGBA", "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    mul.inputs["B"].default_value = (*SKULL_TINT, 1)
    links.new(tex.outputs["Color"], mul.inputs["A"])
    links.new(mul.outputs["Result"], bsdf.inputs["Base Color"])
    obj = bpy.data.objects.new("Skull", mesh)
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    return obj


# ---------------------------------------------------------------- review
def setup_review():
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Charcoal")
    scene.world.use_nodes = True
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.030, 0.034, 0.040, 1), 0.5
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "JPEG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = -0.4
    jian.panel("LGT_Key", (-4.0, 7.5, 7.0), (0.8, 2.2, 0), 2600, (0.92, 0.95, 1.0), 6.0, 4.0)
    jian.panel("LGT_Fill", (6.0, -2.0, 5.0), (1.0, 1.0, 0), 700, (0.80, 0.86, 1.0), 6.0, 6.0)
    jian.panel("LGT_Rim", (2.0, 6.0, -6.0), (1.5, 3.2, 0), 1800, (1.0, 0.30, 0.40), 5.0, 2.0)
    return scene


def main():
    base = Path(os.environ.get("ASURA_SIG_SOURCE", ROOT / "assets/source/signature"))
    source, maps = base / WHICH, base / WHICH / "Maps"
    review = Path(os.environ.get("ASURA_SIG_REVIEW", ROOT / "outputs/signature-weapons-2026-12"))
    for d in (source, maps, review):
        d.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    collection = bpy.data.collections.new(f"COL_{WHICH}")
    bpy.context.scene.collection.children.link(collection)
    atlas(maps)
    atlas_files = {k: maps / f"MidnightScythe_{k}.png" for k in ("Color", "MetalRough", "Normal")}
    mat = textured(f"{WHICH}_Atlas", atlas_files, "FinishAtlas")
    objs = []
    for p in build():
        m = mat
        if p.name == "Runes":
            m = textured(f"{WHICH}_Runes", atlas_files, "FinishAtlas")
            rune_glow(m)
        o = p.object(m, collection)
        if p.name in {"Blade", "PommelSpike", "Runes"}:
            o.data.set_sharp_from_angle(angle=math.radians(30))
        objs.append(o)
    objs.append(skull(collection))
    for o in objs:
        o.data.name = f"SM_{WHICH}_{o.name}"
        o.data.calc_loop_triangles()
        assert len(o.data.loop_triangles) < 18_000, (o.name, len(o.data.loop_triangles))
    root = bpy.data.objects.new(ASSET, None)
    collection.objects.link(root)
    for o in objs:
        o.parent = root

    def gltf(v):
        return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]

    grip, grip2 = Vector((0, -3.10, 0)), Vector((cx(-0.2), -0.20, 0))  # rear hand above the ferrule, lead hand on the leather
    tip = MAIN(1.0)
    # Mass by part from closed-mesh volumes (g/cm3: iron and steel 7.8, the strapped bone haft about 2.6, skull bone 1.9).
    import bmesh
    density = {"Haft": 2.6, "PommelSpike": 7.8, "Collar": 7.8, "Blade": 7.8, "Runes": 7.8, "Skull": 1.9}
    mass, moment = {}, Vector()
    for o in objs:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        mass[o.name] = abs(bm.calc_volume()) * density[o.name]
        bm.free()
        moment += sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices) * mass[o.name]
    com = moment / sum(mass.values())
    head = sum(m for k, m in mass.items() if k in {"Collar", "Blade", "Runes", "Skull"}) / sum(mass.values())
    pts = [gltf(o.matrix_world @ v.co) for o in objs for v in o.data.vertices]
    lo, hi = [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]
    info = {
        "asset": ASSET, "display_name": "Unrung Midnight", "kind": "Scythe (new; see docs/design/SIGNATURE_WEAPONS.md)",
        "unit": "stud", "origin": "haft centre", "axes": "glTF/Roblox: reach -Z (Blender +Y), hand end +Z; blade toward +X",
        "grip_gltf": gltf(grip), "grip2_gltf": gltf(grip2), "tip_gltf": gltf(tip),
        "blade_base_gltf": gltf(MAIN(0.08)), "blade_mid_gltf": gltf(MAIN(0.5)), "collar_gltf": gltf((0, 3.55, 0.2)),
        "length": round(hi[2] - lo[2], 3), "blade_reach_from_haft": round(tip.x, 3),
        "gltf_bounds": [[round(a, 3) for a in lo], [round(a, 3) for a in hi]],
        "head_mass_share": round(head, 3), "centre_of_mass_gltf": gltf(com), "com_from_rear_hand": round((com - grip).length, 3),
        "parts_triangles": {o.name: len(o.data.loop_triangles) for o in objs}, "texture_dimensions": [SIDE, SIDE],
        "maps": "Maps/MidnightScythe_Color|MetalRough|Normal.png; Skull: frostmere/maps/Oss_SkullJaw_*.png",
        "skull_tint": [round(c * 255) for c in SKULL_TINT],
        "source": "Original procedural geometry and maps (tools/blender/signature/midnight_scythe.py); skull CC0 (assets/CREDITS.md)",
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
    scene = setup_review()
    centre = (0.31, 0.74, 0)  # the rotated silhouette's own centre, so the frame is balanced
    # fight40: about 20 px a stud, what a 1080p screen shows at 40 studs. Hero: the reference's product shot, blade flat to the camera, haft running lower right to upper left.
    hero = jian.camera("CAM_Hero", centre, (0.31, 0.74, 30), 9.8, -0.62, axis=(1, 0, 0))
    head = jian.camera("CAM_Head", (0.4, 3.35, 0.1), (0.4 + 7, 3.35 + 2.5, 18), 2.6, -0.10, axis=(1, 0, 0))
    back = jian.camera("CAM_Back", (0.0, 3.3, 0), (-12, 3.8, -18), 3.0, 0, axis=(-1, 0, 0))
    for cam, name, w, h in ((hero, "hero", 1200, 1600), (head, "collar", 1600, 1000), (back, "back", 1000, 1000), (hero, "fight40", 150, 200)):
        scene.camera = cam
        scene.render.resolution_x, scene.render.resolution_y = w, h
        scene.render.filepath = str(review / f"{WHICH}-{name}.jpg")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
