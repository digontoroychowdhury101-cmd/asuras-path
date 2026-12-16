"""A1 Pilgrim Shelter and bell cairn (MAP_GREYBOX_AUDIT section 5, A1): halfway up the Snow Refuge > White Pass road, the
main road's longest empty run (70 s). Offline build 3 for the orchestrator's 16 Dec card; nothing uploaded.

  work/bin/luau/luau.exe work/win-134/a1/a1_site.luau -a A1_PilgrimShelter -80 -80 41 41 > assets/source/aqueduct/parts/a1_site.json
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/pilgrim_shelter.py
  A1_BLOCKOUT=1 builds the primary masses only (silhouette check); AMBER_NORENDER=1 skips renders.

Build 1 (agy 3/10) read as a sealed crate in desert stone. Build 2, on the orchestrator's ruling: a gabled refuge with deep eaves
and a wide dark opening on the road, a lamp inside that shows from the road, its east bay's roof slid off the broken east wall; a
battered dry-stone cairn carrying a roofed bell-house. Frostmere's cold stone, dark stone and snow (snow on the roof slabs and
drifted on the windward west), the Ossuary's dark bronze for the bell (no green), the Amber timber and glow.
Build 3 (agy 5/10 on build 2: collapse stiff, alcove cramped, grey stone flat on snow): the east bay fails slab by slab, sagging
more the further east it goes, with gaps that show its rafters (one snapped, one fallen out over the stub wall), a cracked
ridge stone, and slabs and rubble lying in the snow; the refuge is wider and its eaves higher, so the opening is 18.5 wide and
9.4 tall over thinner walls; the walls wear a darker stone, a damp dark base course, a drift line at their foot and icicles
under the eaves, so they separate from the snow.
Build 4 (agy 5/10 on build 3: collapse still tidy, frame cheap, lamp dim), the last: the whole bays' ridge and slabs sag toward
the failed bay, one long slab hangs from the broken front corner into the snow, the rubble lies half-buried in an old drift;
the opening stands between two rough quoined jambs under one heavy lintel cracked through near its middle; the brazier throws
warm light on the inner walls, the bench and the threshold snow (the render's point light; in game the site placer adds a
PointLight there, see PARTS_LIST).
SHELVED after build 4 (16 Dec, the orchestrator's last-build rule: under 6 stops). agy scored it 5/10 blind, as for builds 2
and 3. What works: the lamp reads from 90 studs, stone separates from snow, and the silhouette beats the grey block at 250
and 90. Why it still fails: the east collapse reads as placed slabs and a clean diagonal cut rather than a debris pile;
walls are flat planes with no batter or relief; the west snow wedge and roof snow read as hard polygons; the rope reads as
a rod; the alcove is a bare box. The next attempt needs sculpted or simulated rubble and drift forms, not more placed
boxes. Nothing was uploaded.
Modelled in the fix's own frame (MapGreybox A1_PilgrimShelter boxes): Blender X = box x, Y = -box z, Z = 0 at the art frame;
the road passes on Blender -Y. Renders pair each camera with the grey block, under a dusk sun on snow.
"""
import os
import bpy
from pathlib import Path

_fort_src = (Path(__file__).resolve().parent / "toll_fort.py").read_text(encoding="utf-8")
exec(compile(_fort_src.split("\nprep()\n")[0], "toll_fort.py", "exec"), globals())  # its helpers only, not its run
BLOCKOUT = os.environ.get("A1_BLOCKOUT") == "1"
FAMILY = "pilgrim_shelter"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}
NAME = "Shelter_Pilgrim_A1"
SITE = json.loads((PARTS / "a1_site.json").read_text(encoding="utf-8"))  # gnd / surf read these globals
SURF = SITE["surface"]
BOX = {b["i"]: b for b in SITE["boxes"]}
_G = SITE["grid"]
PARTS_LIST = {NAME: {"size_xyz": [57.0, 32.0, 51.0], "note": "refuge 31 x 19 under a 24-deep roof, cairn and bell-house to about 44 over the ground; "
                                                            "build 3's failed bay throws slabs, a rafter and rubble 7 to 8 studs east of the refuge; "
                                                            "lamp: the site placer adds a warm PointLight (1, 0.56, 0.24), Range 28, Brightness 2, "
                                                            "at the brazier (-2, back wall - 4, floor + 3.6 in this frame)"}}
BELL_PROF = [(0.45, 4.5), (0.75, 4.35), (1.2, 4.0), (1.65, 3.5), (2.0, 2.5), (2.4, 1.2), (2.85, 0.25), (3.05, 0.0), (2.6, 0.0),
             (2.2, 1.0), (1.8, 2.3), (1.4, 3.2), (0.7, 3.7), (0.3, 3.9)]  # bellwood_built_a's profile, hook at 4.5
FROST = ROOT / "assets/source/overworld/upload/frostmere/maps"
OSS = ROOT / "assets/source/overworld/frostmere/maps"

# The refuge's frame: front wall on the road side, back wall cut into the slope, a gable ridge along X.
X0, X1, YF, YB, TW = -17.0, 14.0, -8.0, 11.0, 2.6  # outer walls, wall thickness
E_H, RIDGE_H, DAMP = 11.2, 20.5, 2.2  # eave and ridge over the floor; the damp base course's top over the floor
BAY = 5.6  # the east bay (x > BAY) has failed
FZ = None  # floor level, set from the ground once the site is loaded
RIDGE_Y, EAVE_F, EAVE_B = 1.0, -11.0, 13.0  # ridge line and the eaves' reach front and back
CX, CY = 24.0, 4.0  # the bell cairn


def frost_mats():
    def load(d, n, k, data):
        p = d / f"{n}_{k}.png"
        if not p.exists():
            return None
        i = bpy.data.images.load(str(p))
        if data:
            i.colorspace_settings.name = "Non-Color"
        return i
    for d, n in ((FROST, "Frost_Stone"), (FROST, "Frost_StoneDark"), (FROST, "Frost_Snow"), (OSS, "Oss_Bronze")):
        MATS[n] = material(n, load(d, n, "Color", False), load(d, n, "Roughness", True), load(d, n, "Normal", True),
                           load(d, n, "Metal", True))
    # the walls' stone, 0.72 of Frost_Stone's value: build 2's mid grey went flat against lavender snow at dusk
    src = load(FROST, "Frost_Stone", "Color", False)
    im = bpy.data.images.new("Frost_StoneWall_Color", *src.size, alpha=False)
    px = np.array(src.pixels[:], np.float32).reshape(-1, 4)
    px[:, :3] *= 0.72
    im.pixels.foreach_set(px.ravel())
    im.pack()
    MATS["Frost_StoneWall"] = material("Frost_StoneWall", im, load(FROST, "Frost_Stone", "Roughness", True),
                                       load(FROST, "Frost_Stone", "Normal", True), load(FROST, "Frost_Stone", "Metal", True))


def wall(W, rr, along_x, c, a0, a1, d, z0, z1, L=4.2, jag=0.0):
    """A coursed wall (a plain block in blockout)."""
    if BLOCKOUT:
        if along_x:
            bx(W, (a0 + a1) / 2, c, z0, a1 - a0, d, z1 - z0, bev=0.0)
        else:
            bx(W, c, (a0 + a1) / 2, z0, d, a1 - a0, z1 - z0, bev=0.0)
        return
    for z, h, k in courses(z0, z1, 2.2):
        course(W, rr, a0, a1, c, d, z, h, k, L, along_x=along_x, jag=jag)


def slab(dst, rr, x, y, z, sx, sy, sz, rot, jag=0.06):
    S = bmesh.new()
    bx(S, 0.0, 0.0, -sz / 2, sx, sy, sz, bev=0.0 if BLOCKOUT else 0.12, jag=0.0 if BLOCKOUT else jag)
    placed_piece(dst, S, x, y, z, rot)


def roof_plane(R, Sn, rr, x0, x1, front, drop=0.0, slide=0.0, tip=0.0, snow=True, sag=0.0):
    """One pitch of the slab roof from the ridge to its eave, rows of overlapping slabs; snow on top. drop/slide/tip move a
    slipped bay down, toward the road and over (radians) as one."""
    ridge, eave_z = FZ + RIDGE_H, FZ + E_H
    ye = EAVE_F if front else EAVE_B
    run, rise = abs(RIDGE_Y - ye), ridge - eave_z
    a = math.atan2(rise, run)
    L = math.hypot(run, rise)
    sg = -1 if front else 1
    rows = 1 if BLOCKOUT else 5
    for r in range(rows):
        t0, t1 = r / rows, (r + 1) / rows
        tm = (t0 + t1) / 2
        y = RIDGE_Y + sg * run * tm + slide
        z = ridge - rise * tm - drop
        xs = [(x0 + x1) / 2] if BLOCKOUT else [x0 + 1.8 + 3.6 * i + (1.8 if r % 2 else 0.0) for i in range(int((x1 - x0) / 3.6))]
        w = (x1 - x0) if BLOCKOUT else 3.6 - GAP
        for x in xs:
            if x + w / 2 > x1 + 0.6:
                continue
            k = max(0.0, (x - (x1 - 9.0)) / 9.0) ** 2 * sag  # sag: the bays nearest the failed one have lost their support
            rot = (sg * -a + tip * 0.4, tip - 0.09 * k, rr.uniform(-0.02, 0.02) if not BLOCKOUT else 0.0)
            slab(R, rr, x, y, z + 0.45 - k * (1.0 - 0.5 * tm), w, L / rows + 0.9, 0.9, rot)
            if snow:
                slab(Sn, rr, x, y + sg * 0.05, z + 1.25 - k * (1.0 - 0.5 * tm), w - 0.2, L / rows + 0.6, 0.55, rot, jag=0.12)


def failed_bay(R, Sn, Tm, Fb, rr):
    """The east bay, failed: each slab sits where it slumped, sagging more the further east it is; some are gone (on the snow
    below), so the rafters show. One rafter is whole, one snapped mid-span and hanging, one fallen out over the stub wall."""
    ridge, eave_z = FZ + RIDGE_H, FZ + E_H
    x1 = X1 + 1.0
    for front in (True, False):
        ye = EAVE_F if front else EAVE_B
        run, rise = abs(RIDGE_Y - ye), ridge - eave_z
        a, L, sg, rows = math.atan2(rise, run), math.hypot(run, rise), (-1 if front else 1), 5
        for r in range(rows):
            tm = (r + 0.5) / rows
            for i in range(int((x1 - BAY) / 3.6)):
                x = BAY + 1.8 + 3.6 * i + (1.8 if r % 2 else 0.0)
                if x + 1.8 > x1 + 0.6:
                    continue
                f = min(max((x - BAY) / (x1 - BAY), 0.0), 1.0) * (1.0 if front else 1.3)  # the back pitch fell harder
                if f > 0.5 and rr.random() < 0.3 + 0.3 * tm:  # gone: it lies on the snow by the east wall
                    gx, gy = X1 + rr.uniform(1.5, 7.0), rr.uniform(-12.0, 6.0)
                    slab(Fb, rr, gx, gy, surf(gx, gy) + 0.3, 3.4, L / rows + 0.6, 0.9,
                         (rr.uniform(-0.25, 0.25), rr.uniform(-0.3, 0.3), rr.uniform(0, math.pi)), jag=0.1)
                    continue
                drop = f ** 1.4 * (2.5 + 5.0 * tm) + rr.uniform(0.0, 0.5)
                y = RIDGE_Y + sg * run * tm - f * (1.2 + 1.6 * tm)  # slumped toward the road
                z = ridge - rise * tm - drop
                rot = (sg * -(a + f * rr.uniform(0.15, 0.45)), -f * rr.uniform(0.1, 0.45), rr.uniform(-0.15, 0.15) * (0.3 + f))
                slab(R, rr, x, y, z + 0.45, 3.6 - GAP, L / rows + 0.9, 0.9, rot)
                if f < 0.55:  # snow stays only where a slab still rests near its pitch
                    slab(Sn, rr, x, y + sg * 0.05, z + 1.25, 3.2, L / rows + 0.4, 0.5, rot, jag=0.14)
    # rafters: whole at the bay's west edge, snapped and hanging mid-bay, fallen out over the east stub
    top = Vector((0.0, RIDGE_Y, ridge - 1.1))
    for x in (BAY + 0.9,):
        for ye in (EAVE_F + 1.0, EAVE_B - 1.0):
            tube(Tm, [top + Vector((x, 0, 0)), Vector((x, ye, eave_z - 0.2))], [0.42, 0.42], sides=6)
    xm = BAY + 4.4
    mid = Vector((xm, (RIDGE_Y + EAVE_F) / 2 + 0.6, (ridge + eave_z) / 2 - 1.6))
    tube(Tm, [top + Vector((xm, 0, -0.8)), mid], [0.42, 0.38], sides=6)  # the upper half, sagged
    tube(Tm, [mid + Vector((0.3, -0.2, -0.5)), Vector((xm + 0.8, YF + 1.2, FZ + 5.4))], [0.36, 0.42], sides=6)  # the lower half, hanging
    tube(Tm, [Vector((X1 - 1.0, 4.0, FZ + 7.6)), Vector((X1 + 6.5, -3.0, surf(X1 + 6.5, -3.0) + 0.4))], [0.42, 0.42], sides=6)  # fallen out
    # the ridge stone over the bay, cracked in two, the east half tipped down onto the slumped slabs
    placed_piece(R, _box(4.6, 1.2, 1.0), BAY + 2.4, RIDGE_Y - 0.2, ridge - 0.6, (0.05, -0.12, 0.04))
    placed_piece(R, _box(4.4, 1.2, 1.0), BAY + 6.9, RIDGE_Y - 1.4, ridge - 3.4, (0.3, -0.42, 0.12))


def _box(sx, sy, sz):
    T = bmesh.new()
    bx(T, 0.0, 0.0, -sz / 2, sx, sy, sz, bev=0.0 if BLOCKOUT else 0.12, jag=0.0 if BLOCKOUT else 0.06)
    return T


def bell_house(Cn, Tm, Sn, Br, rr, top):
    """Four coursed posts on the cairn's cap, a timber frame, a pitched slab roof with snow, the bell on its beam."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            wall(Cn, rr, True, CY + sy * 2.9, CX + sx * 2.9 - 1.2, CX + sx * 2.9 + 1.2, 2.4, top, top + 10.0, L=2.4)
            bx(Cn, CX + sx * 2.9, CY + sy * 2.9, top + 10.0, 3.0, 3.0, 0.7, bev=0.1)
    for sy in (-1, 1):  # the beams the bell hangs from and the roof sits on
        bx(Tm, CX, CY + sy * 2.9, top + 10.7, 8.4, 1.0, 1.0, mode="timber", bev=0.08)
    bx(Tm, CX, CY, top + 10.7, 1.1, 6.8, 1.1, mode="timber", bev=0.08)  # the bell beam across
    ridge = top + 16.0
    for sg in (-1, 1):  # two pitches falling to the road and to the slope, eaves out 2.4
        run, rise = 5.4, ridge - (top + 11.7)
        a = math.atan2(rise, run)
        y, z = CY + sg * run / 2, ridge - rise / 2
        slab(Cn, rr, CX, y, z + 0.4, 9.6, math.hypot(run, rise) + 0.6, 0.8, (-sg * a, 0.0, 0.0))
        slab(Sn, rr, CX, y + sg * 0.05, z + 1.1, 9.2, math.hypot(run, rise) + 0.2, 0.5, (-sg * a, 0.0, 0.0), jag=0.12)
    bx(Cn, CX, CY, ridge - 0.1, 9.8, 1.0, 0.9, bev=0.12)  # the ridge stone
    k = 1.55
    lathe(Br, [(r * k, z * k) for r, z in BELL_PROF], x=CX, y=CY, z0=top + 10.7 - 4.5 * k, seg=28, turns=3, uvs=2.0)
    cyl(Br, CX, CY, top + 10.7 - 4.5 * k + 1.2, 0.5, 0.42, 1.2, seg=10)  # the clapper's head in the mouth


def pilgrim_shelter():
    global FZ
    rr = random.Random(1106)
    W, Dk, R, Sn, Cn, Fl, Fb, Gl, Tm, Br, Bs, Ic, Fr = (bmesh.new() for _ in range(13))
    damp = None  # set below once FZ is known

    def wall2(along_x, c, a0, a1, d, z0, z1, **kw):
        """A wall with its damp base course split off (dark, wet stone up to DAMP over the floor)."""
        if z0 < damp:
            wall(Bs, rr, along_x, c, a0, a1, d, z0, min(z1, damp), **kw)
        if z1 > damp:
            wall(W, rr, along_x, c, a0, a1, d, max(z0, damp), z1, **kw)
    FZ = surf(-2.0, YF - 2.0) + 0.3  # the floor meets the road side's ground; the back is dug into the slope
    zb = min(surf(x, y) for x in (X0, X1) for y in (YF, YB)) - 2.5
    E = FZ + E_H  # the eave line
    damp = FZ + DAMP
    # ---- Walls: back and west whole (the west gable to the ridge), the front pierced by the opening, the east broken low.
    wall2(True, YB - TW / 2, X0, X1, TW, zb, E)
    wall2(False, X0 + TW / 2, YF, YB, TW, zb, E)
    for i in range(6):  # the west gable, stepped to the roof pitch
        y0, y1 = EAVE_F + 3.6 + i * 1.7, EAVE_B - 3.6 - i * 1.7
        wall(W, rr, False, X0 + TW / 2, max(YF, y0), min(YB, y1), TW, E + i * 1.55, E + (i + 1) * 1.55, L=3.0)
    OPEN0, OPEN1, OH = -11.5, 7.0, 9.4  # the road opening and its height
    wall2(True, YF + TW / 2, X0, OPEN0, TW, zb, E)
    wall2(True, YF + TW / 2, OPEN1, X1 - 3.0, TW, zb, FZ + 6.0, jag=0.05)  # the front's east end, broken
    wall2(False, X1 - TW / 2, YF + 3.0, YB, TW, zb, FZ + 4.0, jag=0.05)  # the east wall, fallen to a stub
    wall2(False, X1 - TW / 2, 3.0, YB, TW, FZ + 4.0, FZ + 7.0, jag=0.08)  # its back half stands higher
    wall(Bs, rr, True, YF + TW / 2, OPEN0, OPEN1, TW, zb, FZ - 0.3)  # under the threshold
    # the opening: two rough jambs of big quoins, long and short in turn, under one heavy lintel cracked through near its
    # middle (each half dropped a little toward the crack), the wall laid on up to the eave over it
    LH = 2.6  # the lintel's depth
    for xj, sd in ((OPEN0, -1), (OPEN1, 1)):
        z, i = FZ - 0.3, 0
        while z < FZ + OH - 0.05:
            h = min(rr.uniform(1.3, 1.9), FZ + OH - z)
            wq = (2.6 if i % 2 else 1.7) + rr.uniform(-0.2, 0.2)
            bx(Fr, xj + sd * (wq / 2 - 0.35), YF + TW / 2 + rr.uniform(-0.12, 0.12), z, wq, TW + 0.5 + rr.uniform(0.0, 0.3), h - 0.06,
               rz=rr.uniform(-0.03, 0.03), bev=0.0 if BLOCKOUT else 0.16, jag=0.0 if BLOCKOUT else 0.12)
            z, i = z + h, i + 1
    crack = OPEN0 + (OPEN1 - OPEN0) * 0.56
    for a0, a1, sd in ((OPEN0 - 2.4, crack - 0.25, 1), (crack + 0.25, OPEN1 + 2.4, -1)):
        T = bmesh.new()
        bx(T, 0.0, 0.0, 0.0, a1 - a0, TW + 1.5, LH, bev=0.0 if BLOCKOUT else 0.18, jag=0.0 if BLOCKOUT else 0.1)
        placed_piece(Fr, T, (a0 + a1) / 2, YF + TW / 2, FZ + OH - (0.22 if sd > 0 else 0.4), (0.0, sd * 0.04, 0.0))
    wall(W, rr, True, YF + TW / 2, OPEN0 - 2.4, OPEN1 + 2.4, TW, FZ + OH + LH, E)
    # The dark inside: lining on the inner faces and the floor, so the opening reads as shadow from the road.
    bx(Dk, (X0 + X1) / 2, YB - TW - 0.1, FZ, X1 - X0 - 2 * TW, 0.2, E - FZ, bev=0.0)
    bx(Dk, X0 + TW + 0.1, (YF + YB) / 2, FZ, 0.2, YB - YF - 2 * TW, E - FZ, bev=0.0)
    bx(Dk, (X0 + X1) / 2, (YF + YB) / 2, E - 0.2, X1 - X0 - 2 * TW, YB - YF - 2 * TW, 0.2, bev=0.0)  # the ceiling under the slabs
    bx(Fl, (X0 + X1) / 2, (YF + YB) / 2, zb, X1 - X0 - 1.0, YB - YF - 1.0, FZ - zb, bev=0.0)  # floor fill, no light under it
    # ---- Roof: the west bays whole under snow; the east bay slid toward the road and down onto the broken wall.
    SAG = 0.0 if BLOCKOUT else 2.6
    roof_plane(R, Sn, rr, X0 - 1.6, BAY, True, sag=SAG)
    roof_plane(R, Sn, rr, X0 - 1.6, BAY, False, sag=SAG)
    failed_bay(R, Sn, Tm, Fb, rr)
    x, n = X0 - 1.6, 0  # the ridge stone over the whole bays in lengths, each one lower and more tipped toward the failed bay
    while x < BAY - 0.1:
        Lr = min(4.6, BAY - x)
        k = max(0.0, (x + Lr / 2 - (BAY - 9.0)) / 9.0) ** 2 * SAG
        placed_piece(R, _box(Lr - 0.08, 1.2, 1.0), x + Lr / 2, RIDGE_Y, FZ + RIDGE_H + 0.4 - k, (0.0, 0.11 * k, 0.0))
        x, n = x + Lr, n + 1
    # ---- Snow: drifted on the windward west, banked against the back.
    gw = surf(X0 - 4.0, 1.0)  # one wedge of drift against the west gable, falling away from the wall
    slab(Sn, rr, X0 - 3.6, 0.5, gw + 1.6, 10.0, YB - YF + 4.0, 3.0, (0.0, math.radians(-28), 0.0), jag=0.25)
    bx(Sn, -3.0, YB + 1.6, surf(-3.0, YB + 1.6) - 1.0, X1 - X0 - 2.0, 3.0, 4.0, bev=0.6, jag=0.25)
    if not BLOCKOUT:  # the drift line at the walls' foot (a white edge against the dark base course) and icicles under the eaves
        for a0, a1 in ((X0 - 0.6, OPEN0 - 0.4), (OPEN1 + 0.4, X1 - 2.0)):
            n = max(1, int((a1 - a0) / 3.0))
            for i in range(n):
                x = a0 + (i + 0.5) * (a1 - a0) / n
                slab(Sn, rr, x, YF - 0.9, surf(x, YF - 0.9) + 0.5 + rr.uniform(0.0, 0.5), (a1 - a0) / n + 0.6, 2.2, 1.6,
                     (math.radians(rr.uniform(-28, -18)), rr.uniform(-0.05, 0.05), 0.0), jag=0.25)
        for ye in (EAVE_F + 0.4, EAVE_B - 0.4):
            x = X0 - 1.0
            while x < BAY - 0.5:  # in uneven clusters, mostly short, a few long: not a row of teeth
                for _ in range(rr.choice((1, 2, 3))):
                    h = rr.uniform(1.2, 2.2) if rr.random() < 0.2 else rr.uniform(0.3, 0.9)
                    cyl(Ic, x + rr.uniform(-0.3, 0.3), ye, FZ + E_H + 0.05 - h, 0.02, rr.uniform(0.07, 0.15), h, seg=5)
                x += rr.uniform(1.6, 4.5)
    # ---- The lamp inside: a brazier hung from the back wall, seen through the opening.
    if not BLOCKOUT:
        bx(Tm, -2.0, YB - TW - 1.0, FZ + 7.2, 0.5, 2.2, 0.5, mode="timber", bev=0.04)  # its bracket
        tube(Tm, [Vector((-2.0, YB - TW - 2.0, FZ + 7.2)), Vector((-2.0, YB - TW - 2.0, FZ + 5.6))], [0.08, 0.08], sides=5)
    cyl(Gl, -2.0, YB - TW - 2.0, FZ + 3.8, 0.9, 0.6, 1.8, seg=10)
    if not BLOCKOUT:
        cyl(Cn, -2.0, YB - TW - 2.0, FZ + 3.4, 1.2, 1.0, 0.5, seg=10)  # the brazier's bowl
        bx(Fl, -2.0, YB - TW - 1.0, FZ, 20.0, 2.0, 1.5, bev=0.12)  # the bench under it, along the back wall
        for i in range(7):  # flags
            for j in range(4):
                n0 = len(Fl.faces)
                bx(Fl, X0 + TW + 1.7 + i * 3.6, YF + TW + 1.6 + j * 3.4, FZ - 0.5, 3.6 - GAP, 3.4 - GAP, 0.5, bev=0.06)
                calm_uv(Fl, n0, rr)
        # ---- The fall: the east wall's and the slid bay's lost stones by the road, two snow-dusted slab ends.
        debris(Fb, rr, 26, X1 + 3.5, -3.0, 8.0, 16.0)
        # one long slab caught on the broken front corner, its far end in the snow below
        p0 = Vector((X1 - 3.4, YF + TW / 2, FZ + 6.6))
        p1 = Vector((X1 + 4.6, YF - 5.5, surf(X1 + 4.6, YF - 5.5) + 0.2))
        d = p1 - p0
        pitch, yaw = math.atan2(-d.z, d.xy.length), math.atan2(d.y, d.x)
        T = bmesh.new()
        bx(T, 0.0, 0.0, -0.45, d.length + 1.6, 3.4, 0.9, bev=0.12, jag=0.08)
        placed_piece(R, T, (p0.x + p1.x) / 2, (p0.y + p1.y) / 2, (p0.z + p1.z) / 2 + 0.5, (0.12, pitch, yaw))
        # an old drift over the fall: the rubble and the shed slabs half under it, so they read as years down, not today
        for x, y, sx, sy in ((X1 + 4.0, -2.0, 11.0, 9.0), (X1 + 3.0, -9.0, 9.0, 7.0), (X1 + 6.5, 4.5, 8.0, 7.0), (X1 + 1.5, -13.5, 7.0, 5.0)):
            slab(Sn, rr, x, y, surf(x, y) + 0.55, sx, sy, 1.5, (rr.uniform(-0.08, 0.08), rr.uniform(-0.08, 0.08), rr.uniform(0, 3.1)), jag=0.3)
        for x, y in ((X1 + 2.0, -12.0), (X1 - 1.0, -14.0)):
            tumble(Fb, rr, x, y, surf(x, y) + 0.3, 3.4, 7.0, 0.9, bev=0.12, jag=0.08)
        inscribed(Fr, Dk, rr, (OPEN0 + OPEN1) / 2, YF - 0.3, -1, FZ + OH + 0.1, 9.0, 1.3, 3, gh=1.0)  # pilgrims' marks on the lintel
    # ---- The bell cairn: dry-stone rings battered from 11 wide to 7, the roofed bell-house on its cap, the pull rope.
    g = surf(CX, CY)
    top = g + 24.0
    if BLOCKOUT:
        bx(Cn, CX, CY, g - 2.0, 10.0, 10.0, top - g + 2.0, bev=0.0)
    else:
        z, k = g - 2.0, 0
        while z < top - 0.3:
            w = 11.0 - 4.0 * max((z - g) / (top - g), 0.0)
            h = min(rr.uniform(1.0, 1.5), top - z)
            for a in range(4):
                ang = a * math.pi / 2 + 0.4 * (k % 2)
                n0 = len(Cn.faces)
                bx(Cn, CX + 0.3 * w * math.cos(ang), CY + 0.3 * w * math.sin(ang), z, 0.62 * w, 0.42 * w, h - 0.06,
                   rz=ang + rr.uniform(-0.12, 0.12), bev=0.14, jag=0.1)
                calm_uv(Cn, n0, rr)
            bx(Cn, CX, CY, z, 0.55 * w, 0.55 * w, h, bev=0.0)  # hidden core
            z += h
            k += 1
        inscribed(Cn, Dk, rr, CX, CY - 4.6, -1, g + 6.0, 3.6, 2.8, 1, gh=1.5)  # the refuge glyph toward the road
        pull = [Vector((CX + 0.3, CY - 1.0, top + 6.0)), Vector((CX + 0.6, CY - 3.0, top + 2.0)),
                Vector((CX + 1.6, CY - 5.6, top - 8.0)), Vector((CX + 2.0, CY - 6.8, g + 4.0))]
        tube(Tm, pull, [0.28] * 4, sides=7)  # the pull rope, down the road face to a hand's reach
        bx(Tm, CX + 2.0, CY - 6.8, g + 2.8, 0.8, 0.8, 1.2, mode="timber", bev=0.1)
        for x, y in ((-18.5, -12.0), (-12.0, -12.8)):  # two pilgrims' cairns by the road
            zz = surf(x, y)
            for k in range(5):
                s = 1.5 - 0.2 * k
                tumble(Cn, rr, x + rr.uniform(-0.15, 0.15), y + rr.uniform(-0.15, 0.15), zz + 0.25 * s, s, s * 0.9, 0.5 * s,
                       bev=0.12, jag=0.1)
                zz += 0.5 * s
    bx(Cn, CX, CY, top - 0.4, 8.4, 8.4, 0.9, bev=0.0 if BLOCKOUT else 0.25)  # the cap slab
    bell_house(Cn, Tm, Sn, Br, rr, top + 0.5)
    for bm in (W, R, Cn, Fl, Fb, Sn, Bs, Fr):
        bm.normal_update()
        calm_uv(bm, 0, rr)
    obj(NAME, "Walls", W, MATS["Frost_StoneWall"])
    obj(NAME, "Base", Bs, MATS["Frost_StoneDark"])
    obj(NAME, "Frame", Fr, MATS["Frost_Stone"])
    if len(Ic.faces):
        obj(NAME, "Ice", Ic, MATS["Frost_Snow"], smooth=True)
    obj(NAME, "Roof", R, MATS["Frost_StoneDark"])
    obj(NAME, "Cairn", Cn, MATS["Frost_Stone"])
    obj(NAME, "Floor", Fl, MATS["Frost_StoneDark"])
    if not BLOCKOUT:
        obj(NAME, "Fallen", Fb, MATS["Frost_Stone"])
    obj(NAME, "Dark", Dk, MATS["Frost_StoneDark"])  # dark stone that takes the lamp's warm light
    obj(NAME, "Snow", Sn, MATS["Frost_Snow"])
    obj(NAME, "Glow", Gl, MATS["Amb_Glow"])
    if len(Tm.faces):
        obj(NAME, "Timber", Tm, MATS["Amb_Timber"])
    obj(NAME, "Bronze", Br, MATS["Oss_Bronze"], smooth=True)


BUILD = [(NAME, pilgrim_shelter)]


def grey_block():
    """The live grey block from the site's placed boxes, for matched before/after pairs."""
    bm = bmesh.new()
    for b in SITE["boxes"]:
        G = bmesh.new()
        bx(G, 0.0, 0.0, 0.0, b["sx"], b["sz"], b["y1"] - b["y0"], bev=0.0)
        placed_piece(bm, G, b["x"], -b["z"], b["y0"], (math.radians(b.get("tilt", 0)), 0.0, 0.0))
    m = bpy.data.materials.new("Grey")
    m.use_nodes = True
    next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.42, 0.42, 0.42, 1)
    me = bpy.data.meshes.new("GreyBlock")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new("GreyBlock", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def dusk():
    """The Snowfields profile at dusk: cool sky fill (its OutdoorAmbient), a low warm sun; snow underfoot."""
    sc = bpy.context.scene
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.55, 0.50, 0.58, 1)
    bg.inputs["Strength"].default_value = 0.6
    sun = next(o for o in sc.objects if o.type == "LIGHT")
    sun.data.color, sun.data.energy = (1.0, 0.62, 0.36), 4.6
    sun.rotation_euler = (math.radians(76), 0.0, math.radians(-125))  # 14 deg up, from the south-west over the road


def vignette_shelter():
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    ground.scale, ground.location = (1200, 1200, 1), Vector((0, 0, -30.0))
    ground.data.materials[0] = MATS["Frost_Snow"]
    terrain(ground)
    dusk()
    grey = grey_block()
    fig.hide_render = False
    tag = "blk4" if BLOCKOUT else "b4"
    if not BLOCKOUT:  # the brazier's light (in game: a PointLight the site placer adds at the same spot)
        ld = bpy.data.lights.new("Lamp", "POINT")
        ld.color, ld.energy, ld.shadow_soft_size = (1.0, 0.5, 0.2), 11000.0, 0.8
        lamp = bpy.data.objects.new("Lamp", ld)
        lamp.location = (-2.0, YB - TW - 4.0, FZ + 3.6)
        sc.collection.objects.link(lamp)
    shots = [  # (figure, eye, aim, lens, name, grey pair?)
        ((-4.0, -14.0), Vector((-150.0, -200.0, surf(-150.0, -200.0) + 8.0)), Vector((4.0, 0.0, 16.0)), 50.0, "250", True),
        ((-4.0, -14.0), Vector((-56.0, -68.0, surf(-56.0, -68.0) + 5.0)), Vector((4.0, 0.0, 14.0)), 24.0, "90", True),
        ((-4.0, -14.0), Vector((-30.0, -46.0, surf(-30.0, -46.0) + 5.0)), Vector((2.0, 0.0, 12.0)), 18.0, "3q", True),
        ((-2.0, -4.0), Vector((-2.0, -30.0, surf(-2.0, -30.0) + 5.0)), Vector((-2.0, 6.0, FZ + 5.0)), 18.0, "front", False),
        ((-2.0, -14.0), Vector((40.0, -34.0, surf(40.0, -34.0) + 6.0)), Vector((8.0, 0.0, FZ + 9.0)), 24.0, "collapse", False),
        ((21.0, -6.0), Vector((44.0, -40.0, surf(44.0, -40.0) + 5.0)), Vector((CX, CY, FZ + 30.0)), 18.0, "bell", False),
    ]
    for (fx, fy), eye, aim, lens, out, pair in shots:
        fig.location = (fx, fy, surf(fx, fy))
        for show_grey in ((True, False) if pair else (False,)):
            grey.hide_render = not show_grey
            for o in PIECES[NAME]:  # the built piece stands at its frame; hidden for the grey frame
                o.hide_render = show_grey
            shoot(sc, cam, eye, aim, lens, CAP / f"shelter_A1_{tag}_{out}_{'grey' if show_grey else 'built'}.png", res=(1280, 720))


prep()
for d in (OUT, UP, CAP, PARTS):
    d.mkdir(parents=True, exist_ok=True)
built_mats()
frost_mats()
(PARTS / f"{FAMILY}_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
bad = check_parts()
if not NORENDER:
    vignette_shelter()
print("AQ_PARTS_BAD", bad, flush=True)
