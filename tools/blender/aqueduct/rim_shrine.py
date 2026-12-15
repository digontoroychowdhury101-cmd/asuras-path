"""B1 North Rim Shrine (MAP_GREYBOX_AUDIT section 5, A4): the pilgrim shrine halfway along the North Rim road, its destination.

  work/bin/luau/luau.exe tools/blender/aqueduct/fort_site.luau -a B1_NorthRimShrine -240 -240 121 121 > assets/source/aqueduct/parts/b1_site.json
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/rim_shrine.py
  AMBER_NORENDER=1 skips renders.

It exec's toll_fort.py's helpers (calm coursed ashlar, battered plinths, the kungura crown, inscribed tablets) and wears the same
Amber stone. Modelled in the fix's own frame (MapGreybox B1_NorthRimShrine boxes): Blender X = box x, Y = -box z, Z = 0 at the art
frame; b1_site.json gives the colliders and the ground relative to it. The road passes on the box +z side (Blender -Y).

The story (design round 2, the orchestrator's points 1 and 4 for A4 applied from the start; build 2 after agy found build 1 read as
a watchtower): the shrine stands on a spur of the rim where the ground falls 25 away south and east. A terrace on battered walls
holds it over the drop, coursed like the toll fort but with plain copings, not merlons; a gate and stair climb to it from the road
between two pilgrim posts. The tower rises in two tiers: an aedicule round its stele on the road face and a doorway on the west, then a set-back
upper tier, tapering, with a corbelled offering shelf under a hooded niche on every face, and a tall open pavilion with deep
eaves, a steep stepped roof and a finial, a lit brazier hanging on its chain inside, so the road's destination reads from the
valley below. The terrace walls stand on a foundation stepping down the slope in three benches (build 4). One stretch of the south wall has
fallen down the slope; the rest is whole.
"""
from pathlib import Path

_fort_src = (Path(__file__).resolve().parent / "toll_fort.py").read_text(encoding="utf-8")
exec(compile(_fort_src.split("\nprep()\n")[0], "toll_fort.py", "exec"), globals())  # its helpers only, not its run
FAMILY = "rim_shrine"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}
NAME = "Shrine_NorthRim_B1"

SITE = json.loads((PARTS / "b1_site.json").read_text(encoding="utf-8"))  # gnd / surf read these globals
SURF = SITE["surface"]
BOX = {b["i"]: b for b in SITE["boxes"]}
_G = SITE["grid"]
T = BOX[6]["y1"]  # the terrace floor

PARTS_LIST = {
    NAME: {"size_xyz": [54.9, 67.1, 80.6], "pivot": "B1 art frame (the tower's seat); the foundation runs 3 under the lowest ground"},
}


Z_TIERS = (T - 5.5, T - 10.0, T - 14.5)  # the retaining foundation's tier tops (build 4)


def terrace_wall(P, D, rr, along_x, c, a0, a1, out, gaps=(), breach=None, east_end=None):
    """A battered retaining wall on the terrace edge c (along x or y), from 3 under the ground to the floor T: coursed ashlar whose
    courses start where the ground falls away under them and step out 1 in 4 toward the foot; a dark cordon under the floor line;
    a low parapet with a chamfered coping (no merlons: a shrine, not a fort; agy, build 1), open at gaps. breach = (b0, b1, depth):
    a V-shaped bite out of the wall top where it fell, the rubble below it."""
    pt = (lambda a, o=0.0: (a, c + o)) if along_x else (lambda a, o=0.0: (c + o, a))
    samples = [a0 + i * 0.5 for i in range(int((a1 - a0) / 0.5) + 1)]
    foot = min(surf(*pt(a, out * 6.0)) for a in samples)  # the batter's toe stands up to ~6 out, where the slope is lower
    for z, h, k in courses(max(foot - 3.0, Z_TIERS[0] - 0.6), T - 0.9, 2.2):  # below Z_TIERS[0] the foundation stands
        p = 0.25 * (T - (z + h / 2))
        vis = [a for a in samples if surf(*pt(a, out * (p + 0.5))) - 0.4 < z + h]  # tested at this course's own face
        if not vis:
            continue
        s, e = max(a0, min(vis) - 2.0) - p, min(a1, max(vis) + 2.0) + p
        cut = None
        if breach and z + h > T - breach[2]:
            j = (T - (z + h)) / breach[2] * (breach[1] - breach[0]) / 2 * 0.85
            cut = (breach[0] + j + rr.uniform(-1.5, 1.0), breach[1] - j + rr.uniform(-1.0, 1.5))  # each side ragged on its own
            if east_end is not None:  # build 6: the east side steps down into the breach from the parapet's end, a course at a time
                n = round((T - (z + h)) / 2.2)
                cut = (cut[0], max(cut[0] + 1.2, east_end - 1.0 - 1.15 * n + rr.uniform(-0.3, 0.3)))
        for s_, e_ in (((s, cut[0]), (cut[1], e)) if cut and cut[1] > cut[0] + 1.0 else ((s, e),)):
            if e_ - s_ > 0.5:
                course(P, rr, s_, e_, c + out * (p - 1.5), 3.0, z, h, k, L=5.0, along_x=along_x, jag=0.4 if cut else 0.0)
    for s_, e_ in (((a0, breach[0] - 1.3), (east_end - 0.4 if east_end is not None else breach[1] + 0.9, a1)) if breach else ((a0, a1),)):
        m, L = (s_ + e_) / 2, e_ - s_
        if along_x:
            bx(D, m, c + out * 0.2, T - 0.9, L + 0.4, 3.4, 0.9, bev=0.14)
        else:
            bx(D, c + out * 0.2, m, T - 0.9, 3.4, L + 0.4, 0.9, bev=0.14)
    spans, s0 = [], a0
    for g0, g1 in sorted(gaps):
        spans.append((s0, g0))
        s0 = g1
    spans.append((s0, a1))
    for s, e in spans:
        if e - s > 1.5:
            parapet(P, rr, s, e, c - out * 0.6, T, along_x=along_x, crown=False)
            if along_x:
                bx(P, (s + e) / 2, c - out * 0.6, T + 2.4, e - s, 1.8, 0.5, bev=0.18)
            else:
                bx(P, c - out * 0.6, (s + e) / 2, T + 2.4, 1.8, e - s, 0.5, bev=0.18)


def foundation(Fd, D, rr, along_x, c, a0, a1, out):
    """The terrace wall's retaining foundation (orchestrator, build 4: the underside read as a wedge hanging over the slope): three
    tiers stepping out 1.8 each and down to the ground in level benches, each two or three courses under a dark chamfered ledge,
    the lowest buried 3 under the ground at its own face; a tier runs only where the ground at its face lies below its top, and
    wraps the corner by its own projection. The only scree is the talus under the breach (build 5)."""
    pt = (lambda a, o=0.0: (a, c + o)) if along_x else (lambda a, o=0.0: (c + o, a))
    samples = [a0 + i * 0.5 for i in range(int((a1 - a0) / 0.5) + 1)]
    for t, zt in enumerate(Z_TIERS):
        face = 1.25 + 1.8 * (t + 1)  # out from the wall line c
        vis = [a for a in samples if surf(*pt(a, out * face)) < zt + 0.3]
        if not vis:
            continue
        s, e = max(a0 - face, min(vis) - 3.0), min(a1 + face, max(vis) + 3.0)
        nxt = Z_TIERS[t + 1] if t + 1 < len(Z_TIERS) else None
        zb = nxt - 0.6 if nxt is not None else min(surf(*pt(a, out * face)) for a in vis) - 3.0
        d = face + 2.5  # back under the terrace, so the tier is solid
        for z, h, k in courses(zb, zt - 0.6, 2.2):
            course(Fd, rr, s, e, c + out * (face - d / 2), d, z, h, k + t, L=5.6, along_x=along_x)
        if along_x:
            bx(D, (s + e) / 2, c + out * (face - d / 2 + 0.3), zt - 0.6, e - s + 0.6, d + 0.6, 0.6, bev=0.2)
        else:
            bx(D, c + out * (face - d / 2 + 0.3), (s + e) / 2, zt - 0.6, d + 0.6, e - s + 0.6, 0.6, bev=0.2)


def post(P, A, rr, x, y, top):
    """A pilgrim post: a battered footing, a coursed 3.2 shaft, two dark bands, a glyph on its road face, a cap and a stepped finial."""
    g = surf(x, y)
    plinth_sq(P, rr, x, y, 3.2, 3.2, g - 2.5, g + 1.2, batter=0.6)
    for z, h, k in courses(g + 1.2, top - 2.6, 1.6):
        n0 = len(P.faces)
        bx(P, x, y, z, 3.2 - GAP, 3.2 - GAP, h - GAP, bev=0.08)
        calm_uv(P, n0, rr)
    for f in (0.45, 0.62):
        bx(A, x, y, g + (top - g) * f, 3.6, 3.6, 0.6, bev=0.08)
    inscribed(P, A, rr, x, y - 1.6, -1, g + (top - g) * 0.7, 2.6, 2.4, 1, gh=1.3)
    bx(P, x, y, top - 2.6, 4.2, 4.2, 0.8, bev=0.14)
    bx(P, x, y, top - 1.8, 2.8, 2.8, 0.7, bev=0.12)
    cyl(P, x, y, top - 1.1, 0.9, 0.15, 2.2, seg=8)


def cairn(P, rr, x, y):
    """A pilgrims' cairn: flat stones stacked smaller as they rise."""
    z = T
    for k in range(rr.randint(4, 6)):
        s = 1.6 - 0.22 * k
        tumble(P, rr, x + rr.uniform(-0.15, 0.15), y + rr.uniform(-0.15, 0.15), z + 0.25 * s, s, s * 0.9, 0.5 * s, bev=0.12, jag=0.1)
        z += 0.5 * s


def rim_shrine():
    rr = random.Random(5502)
    W, F, P, C, Gt, Po, A, Gl, Tm, Fd = (bmesh.new() for _ in range(10))

    # ---- The terrace: battered walls on the brink, east and south over the drop, low on the uphill west, the gate on the road side.
    x0, x1, y0, y1 = -22.0, 22.0, -14.0, 22.0
    terrace_wall(W, A, rr, True, y1, x0, x1, 1, gaps=((8.2, 20.6),), breach=(10.0, 18.5, 5.5), east_end=20.6)  # south: the fallen stretch
    terrace_wall(W, A, rr, False, x1, y0, y1, 1)
    terrace_wall(W, A, rr, False, x0, y0, y1, -1)
    terrace_wall(W, A, rr, True, y0, x0, x1, -1, gaps=((-7.8, 7.8),))
    bx(W, 0.0, (y0 + y1) / 2, Z_TIERS[2] - 4.0, x1 - x0 - 5.0, y1 - y0 - 5.0, T - 0.65 - (Z_TIERS[2] - 4.0), bev=0.0)  # the terrace's
    # hidden fill under the floor (build 6: it was walls and a floor only, and daylight showed through the breach)
    foundation(Fd, A, rr, True, y1, x0, x1, 1)
    foundation(Fd, A, rr, False, x1, y0, y1, 1)
    foundation(Fd, A, rr, False, x0, y0, y1, -1)
    foundation(Fd, A, rr, True, y0, x0, x1, -1)
    # the talus under the breach: a mound of the lost courses against the foundation's foot, blocks on it and spilling downhill
    mound(Fd, rr, 6.0, 23.0, 28.0, 40.0, lambda x, y: 2.6 * max(0.0, 1.0 - ((x - 14.5) / 8.0) ** 2 - ((y - 30.0) / 9.0) ** 2))
    debris(W, rr, 18, 14.5, 31.0, 11.0, 8.0)
    debris(W, rr, 8, 16.0, 39.0, 9.0, 7.0, s=(0.4, 0.75))
    for i in range(12):  # flagstones on the floor
        for j in range(10):
            x, y = x0 + 1.4 + i * 3.6, y0 + 1.4 + j * 3.6
            if abs(x) < 12.5 and abs(y) < 12.5:
                continue  # under the plinth
            n0 = len(F.faces)
            bx(F, x, y, T - 0.6 + rr.uniform(-0.05, 0.05), 3.6 - GAP, 3.6 - GAP, 0.6, bev=0.06)
            calm_uv(F, n0, rr)

    # ---- The gate and stair: two coursed piers with a lintel and its tablet, a kungura crest; treads down to the road.
    for sg in (-1, 1):
        for z, h, k in courses(T, T + 9.0, 2.2):
            ring(Gt, rr, sg * 6.4, y0, 2.8, 3.4, z, h, k, t=1.4, L=3.4, q=0.2)
        bx(Gt, sg * 6.4, y0, T, 2.5, 3.1, 9.0, bev=0.0)  # hidden core: no light through a joint (agy, build 4)
        bx(Gt, sg * 6.4, y0, T + 9.0, 3.6, 4.0, 0.6, bev=0.12)
    bx(Gt, 0.0, y0, T + 9.6, 16.4, 3.6, 2.4, bev=0.14)
    inscribed(Gt, A, rr, 0.0, y0 - 1.8, -1, T + 9.75, 9.0, 2.1, 4, gh=1.3)
    bx(A, 0.0, y0, T + 12.0, 17.2, 4.2, 0.6, bev=0.12)
    bx(Gt, 0.0, y0, T + 12.6, 12.0, 3.0, 0.9, bev=0.14)  # a stepped crest over the tablet
    bx(Gt, 0.0, y0, T + 13.5, 6.4, 2.4, 0.9, bev=0.14)
    cyl(Gt, 0.0, y0, T + 14.4, 1.0, 0.2, 2.4, seg=8)
    foot_y = -23.0
    s0 = surf(0.0, foot_y)
    n = max(3, round((T - s0) / 0.5))
    run = (y0 - foot_y) / n
    for i in range(n):
        top = s0 + (T - s0) * (i + 1) / n
        ya = foot_y + run * i
        n0 = len(Gt.faces)
        bx(Gt, 0.0, ya + (y0 - ya) / 2, surf(0.0, ya) - 1.2, 10.0, y0 - ya - GAP, top - surf(0.0, ya) + 1.2, bev=0.08)
        calm_uv(Gt, n0, rr)
    for sg in (-1, 1):  # cheek walls
        course(Gt, rr, foot_y, y0, sg * 5.6, 1.2, s0 - 1.0, T - s0 + 1.0, 0, L=4.0, along_x=False)
    post(Po, A, rr, 7.0, -21.0, BOX[4]["y1"])
    post(Po, A, rr, -7.0, -21.0, BOX[5]["y1"])

    # ---- The plinth: three square steps from the floor to 6.
    hs = (6.0 - T) / 3
    for k, w in enumerate((24.0, 21.0, 18.0)):
        ring(P, rr, 0.0, 0.0, w, w, T + hs * k, hs, k, t=1.5, L=4.4, q=0.0)
    bx(P, 0.0, 0.0, T - 0.6, 16.0, 16.0, 6.6 - T, bev=0.0)

    # ---- The tower in two tiers (orchestrator, round 2 build 3: the plain banded shaft still read as a watchtower). Lower: a battered
    # foot, quoined 12 x 12 to 20, the aedicule on the road face, a doorway on the west face the road arrives from. A dark string
    # course and a set-back to 10.4; upper: tapering, a hooded niche over a corbelled shelf and a votive on every face, to 34.
    plinth_sq(P, rr, 0.0, 0.0, 12.0, 12.0, 5.4, 9.0, batter=0.9)
    shell(P, rr, 0.0, 0.0, 12.0, 12.0, 9.0, 20.0)
    bx(A, 0.0, 0.0, 20.0, 13.4, 13.4, 1.0, bev=0.14)
    tw = lambda z: 10.4 - 0.08 * (z - 21.0)  # the upper tier tapers 10.4 to 9.36 (build 4)
    for z, h, k in courses(21.0, 34.0, 2.2):
        ring(P, rr, 0.0, 0.0, tw(z + h / 2), tw(z + h / 2), z, h, k, t=2.0, L=5.0, q=0.2)
    bx(P, 0.0, 0.0, 21.0, 6.5, 6.5, 13.0, bev=0.0)  # hidden core
    Nb, Nd = bmesh.new(), bmesh.new()  # one upper niche on the -y face, copied round
    fy2 = -tw(25.0) / 2
    bx(Nb, 0.0, fy2 - 0.8, 24.4, 5.4, 1.6, 0.6, bev=0.12)  # offering shelf, 1.6 proud
    for sg in (-1, 1):  # two stepped corbels under it
        bx(Nb, sg * 1.7, fy2 - 0.55, 23.6, 1.0, 1.1, 0.8, bev=0.1)
        bx(Nb, sg * 1.7, fy2 - 0.35, 22.9, 0.8, 0.7, 0.7, bev=0.1)
    bx(Nd, 0.0, fy2 + 0.3, 25.0, 3.0, 0.8, 5.6, bev=0.0)  # the niche's dark field, set into the taper
    for sg in (-1, 1):
        bx(Nb, sg * 1.9, fy2 - 0.3, 25.0, 0.8, 0.6, 4.4, bev=0.08)
    arch(Nb, 0.0, fy2 - 0.3, 29.4, 1.5, 0.7, 0.6, n=9)
    arch(Nd, 0.0, fy2 - 0.55, 29.4, 2.25, 0.45, 1.1, n=9)  # the hood moulding
    for sg in (-1, 1):
        bx(Nd, sg * 2.47, fy2 - 0.55, 28.7, 0.7, 1.1, 0.7, bev=0.1)  # its label stops
    bx(Nb, 0.0, fy2 - 0.5, 25.0, 1.0, 0.6, 1.3, bev=0.12)  # a votive stone on the shelf
    bx(Nb, 0.0, fy2 - 0.5, 26.3, 0.6, 0.4, 0.5, bev=0.08)
    four_faces(Nb, 0.0, 0.0)
    four_faces(Nd, 0.0, 0.0)
    merge(P, Nb)
    merge(A, Nd)
    Dp, Dd, Dt = bmesh.new(), bmesh.new(), bmesh.new()  # the doorway, built on the -y face and turned to the -x face
    for sg in (-1, 1):
        for z, h, k in courses(6.0, 13.2, 2.4):
            n0 = len(Dp.faces)
            bx(Dp, sg * 2.4, -7.3, z, 1.2 - GAP, 2.6, h - GAP, bev=0.1)
            calm_uv(Dp, n0, rr)
    bx(Dp, 0.0, -7.3, 13.2, 6.4, 2.8, 1.4, bev=0.14)  # lintel
    bx(Dd, 0.0, -7.3, 14.6, 6.8, 3.0, 0.5, bev=0.12)  # its dark hood moulding
    bx(Dp, 0.0, -8.6, 5.4, 4.8, 1.6, 0.6, bev=0.12)  # threshold
    bx(Dd, 0.0, -7.0, 6.0, 3.6, 0.2, 7.2, bev=0.0)  # the dark reveal behind the leaves
    for sg in (-1, 1):
        bx(Dt, sg * 0.88, -7.2, 6.0, 1.72, 0.25, 7.0, mode="timber", bev=0.05)  # door leaves
    merge(P, moved(Dp, 0.0, 0.0, 0.0, turn=-math.pi / 2))
    merge(A, moved(Dd, 0.0, 0.0, 0.0, turn=-math.pi / 2))
    merge(Tm, moved(Dt, 0.0, 0.0, 0.0, turn=-math.pi / 2))
    fy = -6.25  # the quoins stand 0.25 proud
    bx(P, 0.0, fy - 1.1, 6.0, 7.6, 2.2, 1.0, bev=0.14)  # offering table
    bx(A, 0.0, fy - 0.08, 7.0, 6.0, 0.16, 10.6, bev=0.0)  # the niche's dark back
    for sg in (-1, 1):
        for z, h, k in courses(7.0, 15.0, 2.2):
            n0 = len(P.faces)
            bx(P, sg * 3.6, fy - 0.8, z, 1.2 - GAP, 1.6, h - GAP, bev=0.08)
            calm_uv(P, n0, rr)
        bx(P, sg * 3.6, fy - 0.8, 15.0, 1.6, 2.0, 0.5, bev=0.08)  # imposts
    arch(P, 0.0, fy - 1.1, 15.5, 3.0, 1.2, 2.2, n=11)
    bx(P, 0.0, fy - 0.9, 19.5, 9.6, 1.8, 0.7, bev=0.14)  # cornice
    kungura(P, 0.0, fy - 0.9, 20.2, w=8.0, h=3.4, t=1.6)
    bx(P, 0.0, fy - 0.9, 7.0, 3.6, 1.6, 1.2, bev=0.14)  # the stele on its own base, filling the niche
    bx(P, 0.0, fy - 0.9, 8.2, 2.6, 1.0, 6.4, bev=0.12)
    bx(P, 0.0, fy - 0.9, 14.6, 1.8, 1.0, 0.9, bev=0.12)
    inscribed(P, A, rr, 0.0, fy - 1.4, -1, 9.4, 2.4, 4.2, 1, gh=1.8)

    # ---- The pavilion (build 4: the corbelled lantern wider than the shaft read as a watchtower from the road; change the outline):
    # no overhang under it, a thin moulded cornice on the tapered shaft; four slender piers rising 10 open bays to arches, deep eaves
    # 3.4 out, a steep stepped roof to a tall finial; a brazier hangs on a chain from the roof's centre, seen against the sky.
    bx(C, 0.0, 0.0, 34.0, 9.9, 9.9, 0.7, bev=0.16)
    bx(C, 0.0, 0.0, 34.7, 10.8, 10.8, 0.7, bev=0.2)  # the pavilion floor
    wp, pw = 10.4, 2.0
    r_in, th, spring = 3.2, 0.8, 44.6
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = sx * (wp / 2 - pw / 2), sy * (wp / 2 - pw / 2)
            bx(C, px, py, 35.4, pw + 0.6, pw + 0.6, 0.8, bev=0.14)  # pier base
            for z, h, k in courses(36.2, spring, 1.4):
                n0 = len(C.faces)
                bx(C, px, py, z, pw - GAP, pw - GAP, h - GAP, bev=0.08)
                calm_uv(C, n0, rr)
            bx(C, px, py, spring - 0.4, pw + 0.5, pw + 0.5, 0.4, bev=0.1)  # imposts
    Fc = bmesh.new()  # one face (-y), copied round
    arch(Fc, 0.0, -wp / 2 + 0.6, spring, r_in, th, 1.2, n=11)
    for z, h, k in courses(spring, 49.0, 1.2):
        dz = z + h - spring
        xo = math.sqrt(max((r_in + th) ** 2 - dz ** 2, 0.0)) if dz < r_in + th else 0.0
        for a0, a1 in (((-wp / 2, -xo), (xo, wp / 2)) if xo > 0 else ((-wp / 2, wp / 2),)):
            if a1 - a0 > 0.4:
                course(Fc, rr, a0, a1, -wp / 2 + 0.6, 1.2, z, h, k, L=2.6)
    four_faces(Fc, 0.0, 0.0)
    merge(C, Fc)
    bx(A, 0.0, 0.0, 49.0, 11.2, 11.2, 0.6, bev=0.14)  # dark band
    bx(C, 0.0, 0.0, 49.6, 17.2, 17.2, 0.6, bev=0.22)  # the deep eave
    bx(C, 0.0, 0.0, 50.2, 15.6, 15.6, 0.6, bev=0.22)
    for k, w in enumerate((13.2, 10.6, 8.2, 6.0, 4.0)):
        bx(C, 0.0, 0.0, 50.8 + 1.1 * k, w, w, 1.1, bev=0.22)
    bx(C, 0.0, 0.0, 56.3, 2.2, 2.2, 0.8, bev=0.18)
    cyl(C, 0.0, 0.0, 57.1, 0.9, 0.08, 5.5, seg=10)  # finial
    for i in range(9):  # the chain, links alternating a quarter turn, from the roof's underside to the brazier
        bx(A, 0.0, 0.0, 48.9 - 0.75 * (i + 1), 0.55, 0.14, 0.8, rz=(math.pi / 2) * (i % 2), bev=0.04)
    for a in range(3):  # three short chains from the ring to the bowl's rim
        ang = a * 2 * math.pi / 3
        bx(A, 0.9 * math.cos(ang), 0.9 * math.sin(ang), 40.4, 0.16, 0.16, 2.0, bev=0.03)
    bx(A, 0.0, 0.0, 42.1, 2.2, 2.2, 0.3, bev=0.05)  # the ring
    cyl(A, 0.0, 0.0, 39.3, 0.5, 1.3, 1.1, seg=12)  # the bowl
    bx(Gl, 0.0, 0.0, 40.3, 1.9, 1.9, 1.1, bev=0.25, jag=0.35)  # its fire
    bx(A, 0.0, 0.0, 35.4, 8.0, 8.0, 0.1, bev=0.0)  # the pavilion's floor, dark under the fire

    # ---- Pilgrims' marks on the floor: cairns along the south parapet and by the west wall.
    for x, y in ((-16.5, 18.5), (-12.0, 19.5), (5.0, 19.0), (-18.5, 4.0)):
        cairn(F, rr, x, y)

    for bm in (W, F, P, C, Gt, Po, Fd):  # one world projection per mesh: wall fields read as one stone, joints from the geometry
        bm.normal_update()  # tumbled blocks were turned after bx set their normals
        calm_uv(bm, 0, rr)
    obj(NAME, "Terrace", W, MATS["Amb_Stone"])
    obj(NAME, "Floor", F, MATS["Amb_Stone"])
    obj(NAME, "Tower", P, MATS["Amb_Stone"])
    obj(NAME, "Cap", C, MATS["Amb_Stone"])
    obj(NAME, "Gate", Gt, MATS["Amb_Stone"])
    obj(NAME, "Posts", Po, MATS["Amb_Stone"])
    obj(NAME, "Arches", A, MATS["Amb_StoneDark"])
    obj(NAME, "Glow", Gl, MATS["Amb_Glow"])
    obj(NAME, "Timber", Tm, MATS["Amb_Timber"])
    obj(NAME, "Footing", Fd, MATS["Amb_Stone"])


BUILD = [(NAME, rim_shrine)]


def vignette_shrine():
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    ground.scale, ground.location = (1200, 1200, 1), Vector((0, 0, -30.0))  # far plain under the site ground
    terrain(ground)
    fig.hide_render = False
    shots = [
        ((0.0, -27.0), Vector((-72.0, -100.0, 26.0)), Vector((0.0, 0.0, 16.0)), 28.0, "shrine_B1_3q.png"),
        ((0.0, -27.0), Vector((-86.0, -31.0, surf(-86.0, -31.0) + 5.0)), Vector((0.0, 0.0, 18.0)), 14.6, "shrine_B1_road.png"),
        ((0.0, -27.0), Vector((0.0, -44.0, surf(0.0, -44.0) + 5.0)), Vector((0.0, 0.0, 14.0)), 16.0, "shrine_B1_niche.png"),
        ((0.0, -27.0), Vector((330.0, 500.0, 0.0)), Vector((0.0, 0.0, 14.0)), 50.0, "shrine_B1_600.png"),
        ((14.0, 32.0), Vector((70.0, 95.0, 4.0)), Vector((0.0, 4.0, 14.0)), 26.0, "shrine_B1_brink.png"),
        ((0.0, -27.0), Vector((34.0, -38.0, 62.0)), Vector((0.0, 0.0, 46.0)), 28.0, "shrine_B1_lantern.png"),
        ((14.0, 32.0), Vector((60.0, 170.0, surf(60.0, 170.0) + 5.0)), Vector((0.0, 0.0, 12.0)), 22.0, "shrine_B1_valley.png"),
        ((-30.0, -12.0), Vector((-60.0, -8.0, surf(-60.0, -8.0) + 5.0)), Vector((0.0, 0.0, 16.0)), 20.0, "shrine_B1_door.png"),
    ]
    for (fx, fy), eye, aim, lens, out in shots:
        clear_put()
        put(NAME, 0, 0, 0)
        fig.location = (fx, fy, surf(fx, fy))
        shoot(sc, cam, eye, aim, lens, CAP / out, res=(1280, 720))


prep()
for d in (OUT, UP, CAP, PARTS):
    d.mkdir(parents=True, exist_ok=True)
built_mats()
(PARTS / f"{FAMILY}_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
bad = check_parts()
if not NORENDER:
    vignette_shrine()
print("AQ_PARTS_BAD", bad, flush=True)
