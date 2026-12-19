"""Hester's lacquered mask: shape only (pure Python, no bpy), shared by build_masks.py (Blender) and check_fit.py (numpy).

Frame is glTF (x her left, y up, z forward), rig units. From the forward ray grid over the P1 glb (10 Dec): visible face
skin x 0.02..0.09, chin y 0.59, nose tip z 0.14 at y 0.62, fringe z 0.12-0.13, bead strings z 0.17-0.18 down to y 0.60.
Phase 2 (Vow Unmade, P2 glb): no hat or beads; her face is hair standing out to z 0.18-0.21, with a red mouth
(canon) recessed at x -0.03..0.02, y 0.63-0.66, z 0.14-0.16. The mask breaks at the transform (orchestrator, 10 Dec):
P2's face shows only a red mouth in the parted hair (y 0.63-0.66), higher on the head than P1's; P2 wears the upper
remnant (brow and eyes) on its own shell, raised to that face and proud of the hair, broken off above the mouth.
u, v run -1..1 across the mask's half-width and half-height."""
import math
import os

FITS = {  # centre, half-sizes, and the ellipsoid shell (front at AXIS_Z + RZ on the centre line)
    "p1": dict(FACE_X=0.055, CY=0.645, HALF_W=0.050, HALF_H=0.072, AXIS_Z=0.0992, RX=0.062, RY=0.115, RZ=0.056),
    "p2": dict(FACE_X=-0.005, CY=0.681, HALF_W=0.050, HALF_H=0.072, AXIS_Z=0.168, RX=0.062, RY=0.115, RZ=0.060),   # AXIS_Z +5 mm: hair crossed the remnant's right edge (approved 20 Dec)
}
FIT = "p1"
FACE_X, CY, HALF_W, HALF_H, AXIS_Z, RX, RY, RZ = (FITS["p1"][k] for k in ("FACE_X", "CY", "HALF_W", "HALF_H", "AXIS_Z", "RX", "RY", "RZ"))
THICK = 0.005


def use_fit(name):
    """Rebind the module's fit (p1: the whole mask under the beads; p2: the broken remnant)."""
    global FIT
    FIT = name
    globals().update(FITS[name])


def kept(u, v):
    """P2 keeps the part of the mask above a jagged break that runs over the mouth and drops down her right cheek
    (glTF x < 0): about two fifths of it. P1 keeps everything."""
    if FIT == "p1":
        return True
    line = 0.02 + 0.45 * u + 0.07 * math.sin(u * 13.0) + 0.04 * math.sin(u * 31.0 + 1.3)
    return v > line
RINGS, SPOKES = 70, 240          # polar grid for the design renders (the shipped mesh bakes the relief to a normal map)
DESIGNS = ("A", "B", "C")
DETAIL = ("A2",)                 # A's detail pass (orchestrator, 11 Dec: the picks read as smooth ovals close up)
RES = {"A": (140, 480), "A2": (140, 480)}   # finer grid: the 1 mm crack seam and A2's fret strokes need about two samples each
if os.environ.get("WU_LOD") == "game":     # the upload mesh: the proof grid's relief bakes onto this coarser one
    RES = {k: (32, 120) for k in RES}   # 32 x 120 keeps the mask, both faces, under one 17.5k sub-mesh


def g(x, s):
    return math.exp(-(x / s) ** 2)


def outline(u, v):
    """> 0 inside the face oval: a broad brow, a narrower chin."""
    k = 2.0 if v >= 0 else 2.0 + 0.9 * (-v)
    return 1 - (abs(u) ** k + abs(v) ** 2.2)


def rim_radius(a):
    """Distance from the centre to the outline along angle a (u = r cos a, v = r sin a)."""
    lo, hi = 0.0, 1.5
    for _ in range(30):
        mid = (lo + hi) / 2
        if outline(mid * math.cos(a), mid * math.sin(a)) > 0:
            lo = mid
        else:
            hi = mid
    return lo


def shell_z(x, y):
    u, v = (x - FACE_X) / RX, (y - CY) / RY
    return AXIS_Z + RZ * math.sqrt(max(1 - u * u - v * v, 0.0))


def almond(u, v, cx, cy, w, h, tilt=0.0):
    """> 0 inside an almond (eye shape), 1 at its middle."""
    du = u - cx
    t = du / w
    if abs(t) >= 1:
        return -1.0
    half = h * (1 - t * t) ** 0.9
    return 1 - abs(v - cy - tilt * du) / half if half > 1e-6 else -1.0


def anatomy(u, v):
    """The carved face every design shares, in rig units off the shell: brow ridge, sockets, nose, cheekbones, lips, chin."""
    h = 0.0
    for s in (-1, 1):
        h += 0.0040 * g(v - 0.30 - 0.10 * (abs(u) - 0.35), 0.07) * g(u - 0.36 * s, 0.30)   # brow ridge
        h -= 0.0050 * g(u - 0.36 * s, 0.17) * g(v - 0.10, 0.11)                              # eye socket
        h += 0.0030 * g(u - 0.50 * s, 0.16) * g(v + 0.18, 0.14)                              # cheekbone
        h += 0.0018 * g(u - 0.13 * s, 0.05) * g(v + 0.25, 0.05)                              # nostril wing
    nose = max(0.0, min(1.0, (0.28 - v) / 0.50))                                             # bridge to tip
    h += 0.0125 * nose ** 1.6 * g(u, 0.07 + 0.04 * nose) * (1 if v > -0.24 else g(v + 0.24, 0.05))
    h += 0.0035 * g(u, 0.22) * g(v + 0.47, 0.045) + 0.0040 * g(u, 0.20) * g(v + 0.58, 0.05)  # upper, lower lip
    h -= 0.0020 * g(u, 0.20) * g(v + 0.525, 0.012)                                           # the line between
    h += 0.0030 * g(u, 0.25) * g(v + 0.80, 0.10)                                             # chin
    return h


def anatomy2(u, v):
    """A2's carving, cut deeper and crisper than anatomy(): carved cinnabar reads by its shadows, so the brow overhangs
    the socket, the lids sit in it, and the mouth has a bow, a philtrum, pressed corners and a shadow under the lip."""
    h = 0.0020 * g(u, 0.5) * g(v - 0.70, 0.25)                                               # forehead dome
    for s in (-1, 1):
        h += 0.0065 * g(v - 0.30 - 0.10 * (abs(u) - 0.35), 0.06) * g(u - 0.36 * s, 0.30)   # brow ridge
        h -= 0.0085 * g(u - 0.36 * s, 0.16) * g(v - 0.10, 0.10)                              # eye socket
        h += 0.0040 * g(u - 0.50 * s, 0.15) * g(v + 0.18, 0.13)                              # cheekbone
        h -= 0.0020 * g(u - 0.80 * s, 0.15) * g(v - 0.20, 0.20)                              # temple hollow
        h += 0.0026 * g(u - 0.13 * s, 0.045) * g(v + 0.25, 0.045)                            # nostril wing
        h -= 0.0020 * g(u - 0.07 * s, 0.025) * g(v + 0.29, 0.020)                            # nostril
        h -= 0.0012 * g(segment_dist(u, v, 0.17 * s, -0.28, 0.27 * s, -0.54), 0.025)          # nasolabial fold
        h -= 0.0016 * g(u - 0.24 * s, 0.04) * g(v + 0.53, 0.04)                              # pressed mouth corner
        h += 0.0010 * g(u - 0.04 * s, 0.012) * g(v + 0.37, 0.06)                             # philtrum ridge
    nose = max(0.0, min(1.0, (0.28 - v) / 0.50))                                             # bridge to tip
    h += 0.0135 * nose ** 1.6 * g(u, 0.06 + 0.04 * nose) * (1 if v > -0.24 else g(v + 0.24, 0.05))
    bow = 0.025 * (g(u - 0.07, 0.04) + g(u + 0.07, 0.04))                                    # Cupid's bow
    h += 0.0055 * g(u, 0.21) * g(v + 0.47 - bow, 0.040) + 0.0062 * g(u, 0.18) * g(v + 0.585, 0.05)  # upper, lower lip
    h -= 0.0030 * g(u, 0.21) * g(v + 0.525, 0.010)                                           # the line between
    h -= 0.0018 * g(u, 0.18) * g(v + 0.67, 0.03)                                             # shadow under the lip
    h += 0.0045 * g(u, 0.24) * g(v + 0.80, 0.10)                                             # chin
    return h


# a key-fret (huiwen) cell, 5 x 5: 1 stands proud, 0 is carved ground; cells repeat across the forehead band
FRET = ("11111", "10000", "10111", "10101", "11101")


def crack_u(v):
    """The mended crack's line: down from the brow, skirting her left eye, wandering as a real fracture does."""
    return 0.20 + 0.05 * math.sin(v * 9) + 0.018 * math.sin(v * 23 + 0.7) + 0.008 * math.sin(v * 57)


def mended_crack(u, v, h, tag):
    """The crack and the branch it threw off: a V cut through the lacquer layers, its black walls showing, mended with a gilt seam sunk in the cut."""
    d = min(abs(u - crack_u(v)) if -0.15 < v < 0.95 else 9.0, segment_dist(u, v, crack_u(0.55), 0.55, 0.46, 0.76))
    if d < 0.026 and almond(u, v, 0.36, 0.08, 0.30, 0.16) < 0:
        h -= 0.0034 * (1 - d / 0.026)     # a real V through the lacquer (orchestrator 19 Dec: the crack needs depth)
        if d < 0.008:                      # the gilt fill, sunk below the surface so the cut walls frame it
            h, tag = h + 0.0016 * math.sqrt(1 - (d / 0.008) ** 2), "repair"
        elif d < 0.018:
            tag = "under"                  # the black under-layers exposed in the cut walls
    return h, tag


def detail_a2(u, v):
    """A2 = A's design on anatomy2, with the carving that makes it carved lacquer and not a painted oval."""
    h, tag = anatomy2(u, v), "lacquer"
    if almond(u, v, 0, -0.525, 0.22, 0.10) > 0:
        tag = "lip"
    for s in (-1, 1):
        dh, e = lids(u, v, s, 0.0055, -0.18)
        if e > 0:
            h += dh
            if v < 0.08 - 0.18 * s * (u - 0.36 * s) - 0.04 * e:
                h, tag = h - 0.0008, "eye"            # the lash crescent: black lacquer inlaid in a cut channel
        elif e > -0.18 and v < 0.08 - 0.18 * s * (u - 0.36 * s):
            tag = "gilt"
        elif -0.30 < e < -0.06 and v > 0.08:
            h -= 0.0012 * math.sin(math.pi * (e + 0.30) / 0.24)   # the upper-lid crease
        b = almond(u, v, 0.38 * s, 0.33 - 0.10 * (abs(u) - 0.38) ** 2 * 4, 0.30, 0.040, tilt=-0.12 * s)
        if b > 0:   # raised brows, cut with fine hair strokes that run outward and down
            h, tag = h + 0.0016 - (0.0004 if math.sin(u * s * 120 + v * 40) > 0.6 else 0.0), "brow"
    o = outline(u, v)
    if 0.64 < v < 0.86 and abs(u) < 0.62 and o > 0.14:     # the fret band across the forehead
        cu, cv = int(math.floor((u + 0.62) / 0.11 * 5)) % 5, int(math.floor((v - 0.64) / 0.11 * 5)) % 5
        if FRET[cv][cu] == "0":
            h -= 0.0007
    elif 0.10 <= o < 0.17:                                  # a scalloped cloud border just inside the gilt bead
        a = math.atan2(v, u)
        h += 0.0010 * max(0.0, math.sin(a * 36)) ** 0.5 * math.sin(math.pi * (o - 0.10) / 0.07)
    h, tag = mended_crack(u, v, h, tag)
    a = math.atan2(v - 0.42, u - 0.27)
    if math.hypot(u - 0.27, v - 0.42) < 0.05 * (1 + 0.3 * math.sin(a * 5)) and tag != "repair":
        h, tag = h - 0.0010, "under"                        # a flake lost beside the crack: the black under-layer shows
    if o < 0.07:                                            # the turned rim: a half-round black lacquer bead
        h += 0.0024 * max(0.0, math.sin(math.pi * o / 0.07)) ** 0.5
        tag = "edge"
    elif o < 0.10:                                          # a round gilt cord just inside it
        h += 0.0010 * math.sin(math.pi * (o - 0.07) / 0.03)
        tag = "gilt"
    return h, tag


def relief_attrs(kind, u, v, e=0.012):
    """Slope and curvature of the carving at (u, v): the builder turns them into lacquer layer lines on cut walls,
    darker cavities and polished high points (baked into the 2048 maps later)."""
    h0 = design(kind, u, v)[0]
    hx1, hx0 = design(kind, u + e, v)[0], design(kind, u - e, v)[0]
    hy1, hy0 = design(kind, u, v + e)[0], design(kind, u, v - e)[0]
    slope = math.hypot(hx1 - hx0, hy1 - hy0) / (2 * e)
    lap = (hx1 + hx0 + hy1 + hy0 - 4 * h0) / (e * e)
    return h0, slope, lap


def lids(u, v, s, amp, tilt):
    """A closed, domed eyelid inside the socket, downcast: its height and the almond's inside-ness."""
    e = almond(u, v, 0.36 * s, 0.08, 0.24, 0.10, tilt=tilt * s)
    return (amp * e ** 0.5 if e > 0 else 0.0), e


def segment_dist(u, v, a0, b0, a1, b1):
    du, dv = a1 - a0, b1 - b0
    t = max(0.0, min(1.0, ((u - a0) * du + (v - b0) * dv) / (du * du + dv * dv)))
    return math.hypot(u - a0 - t * du, v - b0 - t * dv)


def design(kind, u, v):
    """Height off the shell and a region tag for one point of the front."""
    if kind == "A2":
        return detail_a2(u, v)
    h, tag = anatomy(u, v), "lacquer"
    if almond(u, v, 0, -0.525, 0.22, 0.10) > 0:
        tag = "lip"
    for s in (-1, 1):
        if kind == "A":     # Sealed Seer: carved cinnabar; lids closed and calm, a black lacquer lash crescent along each,
            dh, e = lids(u, v, s, 0.0035, -0.18)  # gilt-edged; brows that fall softly at the outer end (grief, not anger)
            if e > 0:
                h += dh
                if v < 0.08 - 0.18 * s * (u - 0.36 * s) - 0.04 * e:
                    tag = "eye"
            elif e > -0.18 and v < 0.08 - 0.18 * s * (u - 0.36 * s):
                tag = "gilt"
            b = almond(u, v, 0.38 * s, 0.33 - 0.10 * (abs(u) - 0.38) ** 2 * 4, 0.30, 0.040, tilt=-0.12 * s)
            if b > 0:
                h, tag = h + 0.0010, "brow"
        elif kind == "B":   # Starless Gaze: black lacquer; wide blind eyes of polished bone in gilt rims; gilt star
            e = almond(u, v, 0.36 * s, 0.09, 0.27, 0.12, tilt=-0.10 * s)  # lines down the cheeks, ending at bone studs
            if e > 0:
                h, tag = h - 0.0015 + 0.0028 * e ** 0.6, "bone"
            elif almond(u, v, 0.36 * s, 0.09, 0.31, 0.155, tilt=-0.10 * s) > 0:
                h, tag = h - 0.0008, "gilt"
            if min(segment_dist(u, v, 0.30 * s, -0.12, 0.46 * s, -0.42), segment_dist(u, v, 0.46 * s, -0.42, 0.70 * s, -0.30)) < 0.016:
                h, tag = h - 0.0006, "gilt"
            if math.hypot(u - 0.46 * s, v + 0.42) < 0.035:
                tag = "bone"
        else:               # C: pale lacquer; a cinnabar wash over closed eyes, gilt lash lines, cinnabar tear lines
            dh, e = lids(u, v, s, 0.0030, -0.10)
            if e > 0:
                h += dh
            if almond(u, v, 0.37 * s, 0.11, 0.30, 0.13, tilt=0.08 * s) > 0 and e <= 0.0:
                tag = "wash"   # a thin cinnabar shadow round each lid, as on a carved temple mask, not a painted mask
            if -0.15 < e <= 0 and v < 0.10:
                tag = "gilt"
            if abs(u - 0.33 * s) < 0.010 and -0.32 < v < -0.02:
                h, tag = h - 0.0006, "tear"
    if kind == "C":         # the broken wheel on the brow: rim, eight spokes, hub; one arc of it missing
        r = math.hypot(u, v - 0.62) / 0.16
        if r < 1.0:
            a = math.atan2(v - 0.62, u)
            spoke = abs(((a * 8 / (2 * math.pi)) % 1) - 0.5) > 0.40
            if (r > 0.80 or (spoke and r < 0.8) or r < 0.20) and not (-0.4 < a < 0.6):
                h, tag = h + 0.0015, "gilt"
    if kind == "A":                     # the old crack skirting the left eye: cut and gilt-mended, so it reads in raking light
        h, tag = mended_crack(u, v, h, tag)
    if outline(u, v) < 0.07:            # the turned rim: a black lacquer lip with a gilt bead just inside it
        h += 0.0012
        tag = "edge"
    elif outline(u, v) < 0.10:
        tag = "gilt"
    return h, tag


def grid(kind):
    """Polar grid: rows of (front xyz, back xyz, tag) or None where broken away; rings + 1 rings of spokes points."""
    rings, spokes = RES.get(kind, (RINGS, SPOKES))
    pts = []
    for i in range(rings + 1):
        row = []
        for j in range(spokes):
            a = 2 * math.pi * j / spokes
            r = rim_radius(a) * (i / rings) * 0.999
            u, v = r * math.cos(a), r * math.sin(a)
            x, y = FACE_X + u * HALF_W, CY + v * HALF_H
            z = shell_z(x, y)
            dh, tag = design(kind, u, v)
            row.append(((x, y, z + dh), (x, y, z - THICK), tag) if kept(u, v) else None)
        pts.append(row)
    return pts


if __name__ == "__main__":  # self-check: relief inside its budget, every design has its regions
    for k in DESIGNS + DETAIL:
        for fit in FITS:
            use_fit(fit)
            p = [q for row in grid(k) for q in row if q]
            hs = [f[2] - shell_z(f[0], f[1]) for f, _, _ in p]
            tags = {}
            for _, _, t in p:
                tags[t] = tags.get(t, 0) + 1
            assert max(hs) < 0.02 and min(hs) > -0.01, (k, max(hs), min(hs))
            assert "edge" in tags and ("lip" in tags) == (fit == "p1"), (k, fit, tags)   # P2's remnant shows no second mouth
            assert k != "A2" or {"repair", "under", "brow", "eye"} <= set(tags), (k, fit, tags)
            share = len(p) / sum(len(r) for r in grid(k))
            assert (fit == "p1" and share == 1) or 0.3 < share < 0.6, (k, fit, share)
            print(k, fit, "kept %.2f relief %.4f..%.4f" % (share, min(hs), max(hs)), tags)
