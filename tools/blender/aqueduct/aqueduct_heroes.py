"""Aqueduct kit, third family (KIT_SPEC.md section 2, "Third family"): the road arches, heroes and stops, the buttressed branch
ground wall and the arched branch deck run.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/aqueduct_heroes.py
  env AMBER_ONLY=Name1,Name2 builds a subset; AMBER_NORENDER=1 skips renders.

New file beside aqueduct_branch.py (linked from KIT_SPEC.md); it exec's aqueduct_main.py and aqueduct_branch.py's builders.
A hero is modelled in its fix's own frame (MapGreybox box coordinates): Blender X = box x, Blender Z = box y (up), Blender Y = -box z,
so the planner places it at the fix origin with the fix yaw. z = 0 is the fix base; piers carry on below it as buried skirts.
"""
from pathlib import Path

AQ_AS_LIB = True
_branch_src = (Path(__file__).resolve().parent / "aqueduct_branch.py").read_text(encoding="utf-8")  # it exec's aqueduct_main.py
exec(compile(_branch_src.split("\nprep()\n")[0], "aqueduct_branch.py", "exec"), globals())  # its builders only, not its run
FAMILY = "aq_heroes"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}
SKIRT = 16.0  # how far hero piers run below the fix base, buried in uneven ground

# Parts list (0XKENSE1 checklist item 3), written before any geometry; checked against the built bounds within 1.2.
PARTS_LIST = {
    "Aq_Branch_ChannelWall": {"size_xyz": [60, 23.2, 24.6], "pivot": "base centre; buttresses 1.8 proud of the plinth each face"},
    "Aq_Branch_DeckRun_Arch": {"size_xyz": [30, 19.2, 18.6], "pivot": "base centre of the 14-high box; the springers dip 4 below it"},
    "Aq_RoadArch_Rim": {"size_xyz": [96, 32, 112.8], "pivot": "E4 fix origin at its base; piers run 16 below"},
    "Aq_PassFootArch": {"size_xyz": [88, 24, 68.2], "pivot": "E10 fix origin at its base; piers run 12 below"},
    "Aq_Hero_BankTower": {"size_xyz": [56, 40, 133.8], "pivot": "E5 fix origin at its base; plinth 16 below"},
    "Aq_Hero_TheFall": {"size_xyz": [113, 34, 111.6], "pivot": "E6 fix origin at its base"},
    "Aq_Hero_KnollTower": {"size_xyz": [36, 52, 93.8], "pivot": "E8 fix origin at its base"},
    "Aq_Hero_Castellum": {"size_xyz": [187, 62, 93.4], "pivot": "E9 fix origin at its base"},
    "Aq_Hero_RimTower": {"size_xyz": [172, 30, 78.6], "pivot": "E12 fix origin at its base"},
    "Aq_Stop_SpringHouse_E1": {"size_xyz": [56, 24, 34.6], "pivot": "E1 fix origin at its base"},
    "Aq_Stop_GallerySpring_E2": {"size_xyz": [57, 44, 74], "pivot": "E2 fix origin at its base"},
    "Aq_Stop_DivideHouse": {"size_xyz": [28, 28, 57.1], "pivot": "E3 fix origin at its base"},
    "Aq_Stop_KilnTank": {"size_xyz": [86, 30, 83.6], "pivot": "E11 fix origin at its base"},
}


def tablet(P, cx, face_y, sg, z0, w, h, fw=0.8):
    """A raised panel on a wall face at y = face_y (outward sign sg): a moulded frame 0.6 proud round a field 0.2 proud."""
    yf, yi = face_y + sg * 0.3, face_y + sg * 0.1
    for zz in (z0, z0 + h - fw):  # frame rails
        bx(P, cx, yf, zz, w, 0.6, fw, bev=0.12)
    for xx in (cx - w / 2 + fw / 2, cx + w / 2 - fw / 2):  # frame stiles
        bx(P, xx, yf, z0 + fw, fw, 0.6, h - 2 * fw, bev=0.12)
    bx(P, cx, yi, z0 + fw, w - 2 * fw, 0.2, h - 2 * fw, bev=0.06)


# ------------------------------------------------------------------------------------------------------------- branch ground wall
def b_channel_wall_buttressed():
    """60-long leat ground run (box 60 x 24 x 20, placed by its top): plinth and top band at full face, the bays between buttresses
    set back 1.0 as panels, dark-stone buttresses every 15 (2.8 proud at the foot, two set-offs to 1.2) up to the deck, the branch
    deck (its two-course corbelled cornice) on top. Round 1 had 1.6-proud same-stone buttresses that did not read at all."""
    rr = random.Random(3301)
    P, Bt, D = bmesh.new(), bmesh.new(), bmesh.new()
    pier(P, rr, 0.0, 0.0, 60.0, BP_D + 1.2, 0.0, 1.4, ch=1.4)  # plinth course, 0.6 proud
    pier(P, rr, 0.0, 0.0, 60.0, BP_D - 2.0, 1.4, 11.8, ch=1.8)  # recessed panel band
    pier(P, rr, 0.0, 0.0, 60.0, BP_D, 11.8, 14.0, ch=2.2)  # top band, flush with the wall face
    core(P, 0.0, 0.0, 0.0, 60.0, BP_D - 2.0, 14.0)
    face = BP_D / 2 - 1.0  # the panel face the buttresses stand on
    for xb in (-22.5, -7.5, 7.5, 22.5):
        for sg in (-1, 1):
            z, k = 1.4, 0
            while z < 14.0 - 0.05:
                proj = 2.8 if z < 6.0 else (2.0 if z < 10.4 else 1.2)  # two set-offs: a buttress, not a pilaster
                h = min(1.8 * rr.uniform(0.95, 1.06), 14.0 - z)
                if 14.0 - (z + h) < 0.8:
                    h = 14.0 - z
                w = 3.6 if k % 2 == 0 else 3.0  # alternate long and short faces, a bonded quoin
                bx(Bt, xb + rr.uniform(-0.08, 0.08), sg * (face - 0.4 + (proj + 0.4) / 2), z, w, proj + 0.4, h - 0.04, bev=0.14)
                z += h
                k += 1
    branch_deck(D, rr, -30.0, 30.0, oz=14.0)
    obj("Aq_Branch_ChannelWall", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Branch_ChannelWall", "Buttress", Bt, MATS["Amb_StoneDark"])
    obj("Aq_Branch_ChannelWall", "Deck", D, MATS["Amb_Stone"])


# ---------------------------------------------------------------------------------------------------- arched branch deck run
def b_deck_run_arch():
    """A branch deck run over open air (box 30 x 14 x 18): a segmental ring springing 4 below the box at both ends (rise 6.2), the
    spandrel courses over it and the branch deck at 4. The planner scales it along X to the gap; the springers stay at the ends."""
    rr = random.Random(3302)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    rise, thick, z_spring = 6.2, 1.8, -4.0
    half = 15.0
    for _ in range(30):  # intrados half-chord such that the extrados ends at the tile ends (x = +-15): nothing pokes into a neighbour
        R = (half * half + rise * rise) / (2 * rise)
        half = 15.0 * R / (R + thick)
    R = (half * half + rise * rise) / (2 * rise)
    zc = z_spring + rise - R
    a0 = math.asin((R - rise) / R)
    arch(A, 0.0, 0.0, zc, R, thick, B_DECK_D - 0.8, n=13, a0=a0, a1=math.pi - a0)  # ring 0.4 proud of the spandrel faces
    arch(A, 0.0, 0.0, zc, R + 0.2, thick - 0.4, B_DECK_D - 2.4, n=13, a0=a0, a1=math.pi - a0, gap=0.0)  # soffit behind the joints
    spandrel(P, rr, 0.0, 30.0, R + thick, zc, 4.0, 0.0, B_DECK_D - 1.6, ch=1.7)
    branch_deck(D, rr, -15.0, 15.0, oz=4.0)
    obj("Aq_Branch_DeckRun_Arch", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Branch_DeckRun_Arch", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Branch_DeckRun_Arch", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------------- E4 road arch
def road_arch_rim():
    """E4: the North Rim road passes under one 68-pitch span of the bank arcade (fix boxes: piers 22 x 26 at x = +-34, imposts,
    the main deck 84.01 to 96.01). A 46-clear round arch on impost mouldings, a keyed ring with an archivolt, a raised tablet over
    the crown on both faces, the main channel deck on top. Piers run 16 below the base for uneven ground."""
    rr = random.Random(3303)
    PW, E, A, D, S = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    deck_under = 84.01
    r_in, thick = 23.0, 2.8
    spring = 76.0 - r_in - thick  # extrados crown at 76: 8 left under the deck for the tablet
    for px, P in ((-34.0, PW), (34.0, E)):
        bx(P, px, 0.0, -SKIRT, PIER_W + 6.0, PIER_D + 6.0, SKIRT + 1.6, bev=0.18, jag=0.12)  # buried plinth to 1.6 over the base  # plinth to the base, then the shaft
        pier(P, rr, px, 0.0, PIER_W, PIER_D, 1.6, 12.0, bw_=2.6, bd=2.6, ch=2.0)  # battered foot, as Aq_Main_PierFoot
        shaft(P, rr, 12.0, spring - 1.6, px - PIER_W / 2, px + PIER_W / 2)
        bx(S, px, 0.0, spring - 1.6, PIER_W + 2.4, PIER_D + 2.4, 1.6, bev=0.14)  # impost moulding round the pier
        shaft(P, rr, spring, deck_under, px - PIER_W / 2, px + PIER_W / 2)
        bx(P, px, 0.0, 1.6, PIER_W - 0.6, PIER_D - 0.6, 10.4, bev=0.0)  # core inside the battered foot
    arch(A, 0.0, 0.0, spring, r_in, thick, PIER_D + 1.2, n=21)
    arch(A, 0.0, 0.0, spring, r_in + 0.2, thick - 0.4, PIER_D - 1.0, n=21, gap=0.0)
    arch(A, 0.0, 0.0, spring, r_in + thick, 0.9, PIER_D + 2.4, n=29, gap=0.05)  # archivolt: the span reads from the road
    bx(A, 0.0, 0.0, spring + r_in - 0.3, 3.0, PIER_D + 1.8, thick + 1.6, bev=0.14)  # keystone, proud of ring and archivolt
    spandrel(S, rr, 0.0, 46.0, r_in + thick + 0.9, spring, deck_under, 0.0, PIER_D, ch=1.9)
    for sg in (-1, 1):
        tablet(S, 0.0, sg * PIER_D / 2, sg, 77.6, 22.0, 6.0)  # clear of the keystone (to 77.3) and under the deck (84.01)
    channel_deck(D, rr, -45.0, 45.0, oz=deck_under - DECK_UNDER)
    obj("Aq_RoadArch_Rim", "PierW", PW, MATS["Amb_Stone"])
    obj("Aq_RoadArch_Rim", "PierE", E, MATS["Amb_Stone"])
    obj("Aq_RoadArch_Rim", "Spandrel", S, MATS["Amb_Stone"])
    obj("Aq_RoadArch_Rim", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_RoadArch_Rim", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------------ E10 road arch
def pass_foot_arch():
    """E10: the Kiln leat crosses the Kiln Works road on one 68-pitch span (fix boxes: piers 16 x 20 at x = +-34, the branch deck
    36.21 to 46.21, an attic split into two parapets at z = +-9, 44 long, 10 high). A 52-clear round arch on impost mouldings, the
    branch deck, then the attic: two coursed parapets on a corbel table, coped, each with a raised tablet facing the road, pilaster
    ends, and the 14-wide channel open between them."""
    rr = random.Random(3304)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    deck_under, skirt = 36.21, 12.0
    r_in, thick = 26.0, 2.0
    spring = deck_under - 0.4 - r_in - thick
    for px in (-34.0, 34.0):
        bx(P, px, 0.0, -skirt, BP_W + 4.0, BP_D + 4.0, skirt + 1.4, bev=0.16, jag=0.1)
        pier(P, rr, px, 0.0, BP_W, BP_D, 1.4, spring - 1.4, bw_=1.0, bd=1.0, ch=1.8)
        bx(P, px, 0.0, spring - 1.4, BP_W + 2.0, BP_D + 2.0, 1.4, bev=0.14)  # impost moulding
        pier(P, rr, px, 0.0, BP_W, BP_D, spring, deck_under, ch=1.8)
        core(P, px, 0.0, 1.4, BP_W, BP_D, deck_under - 1.4)
    arch(A, 0.0, 0.0, spring, r_in, thick, BP_D + 0.8, n=21)
    arch(A, 0.0, 0.0, spring, r_in + 0.2, thick - 0.4, BP_D - 1.0, n=21, gap=0.0)
    bx(A, 0.0, 0.0, spring + r_in - 0.2, 2.4, BP_D + 1.2, thick + 1.0, bev=0.12)  # keystone
    spandrel(P, rr, 0.0, 52.0, r_in + thick, spring, deck_under, 0.0, BP_D, ch=1.7)
    branch_deck(D, rr, -42.0, 42.0, oz=deck_under)
    top = deck_under + 10.0  # the deck top, 46.21: the attic stands on it
    for sg in (-1, 1):
        yc = sg * 9.0
        for k in range(3):  # corbel table: three courses stepping out from the deck face to carry the parapet's overhang
            y1 = 9.6 + 0.5 * (k + 1)
            bx(D, 0.0, sg * (8.4 + y1) / 2, top - 2.4 + 0.8 * k, 44.0, y1 - 8.4, 0.8, bev=0.1)
        z = top
        while z < top + 9.0 - 0.05:
            h = min(1.8 * rr.uniform(0.95, 1.06), top + 9.0 - z)
            brick_h(D, -21.0, 21.0, z, z + h, yc, 3.6, rr, bw=(2.4, 4.0))
            z += h
        bx(D, 0.0, yc, top + 1.0, 41.4, 3.0, 7.8, bev=0.0)  # core: no daylight through the parapet joints
        for xe in (-21.5, 21.5):  # pilaster ends, a little proud and taller than the run
            bx(D, xe, yc, top, 3.0, 4.4, 9.4, bev=0.14)
        bx(D, 0.0, yc, top + 9.0, 44.8, 4.4, 1.0, bev=0.2)  # coping
        tablet(D, 0.0, yc + sg * 1.8, sg, top + 1.8, 18.0, 5.6)
    obj("Aq_PassFootArch", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_PassFootArch", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_PassFootArch", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------- shared hero builders
def merge(dst, src):
    """Append src's geometry to dst (the to_mesh / from_mesh route tower_top_inlet uses)."""
    me = bpy.data.meshes.new("_hero_tmp")
    src.to_mesh(me)
    src.free()
    dst.from_mesh(me)
    bpy.data.meshes.remove(me)


def moved(bm, dx, dy, dz=0.0, turn=0.0):
    """Turn bm about the origin by `turn` (radians, about Z), then move it."""
    if turn:
        bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(turn, 3, "Z"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((dx, dy, dz)))
    return bm


def four_faces(bm, cx, cy):
    """Face detail built on a square tower's -y face, copied a quarter turn at a time onto the other three."""
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    for k in (1, 2, 3):
        ret = bmesh.ops.duplicate(bm, geom=geom)
        vs = [e for e in ret["geom"] if isinstance(e, bmesh.types.BMVert)]
        bmesh.ops.rotate(bm, verts=vs, cent=Vector((cx, cy, 0)), matrix=Matrix.Rotation(k * math.pi / 2, 3, "Z"))


def blind_arch(A, cx, face_y, z0, spring, r_in, ring=1.0):
    """A blind arch on the -y face at y = face_y: a dark recessed field, jambs and a ring 0.6 proud, a sill under it."""
    yp = face_y - 0.3
    bx(A, cx, face_y - 0.08, z0, 2 * r_in, 0.16, spring + r_in - z0 - 0.4, bev=0.0)  # the field, a shade darker
    for sg in (-1, 1):
        bx(A, cx + sg * (r_in + ring / 2), yp, z0, ring, 0.6, spring - z0, bev=0.1)
    arch(A, cx, yp, spring, r_in, ring, 0.6, n=9)
    bx(A, cx, face_y - 0.4, z0 - 0.6, 2 * (r_in + ring) + 0.8, 0.8, 0.6, bev=0.1)  # sill


def tower_body(P, rr, cx, cy, w, d, z1, belts=(), skirt=SKIRT, batter=1.4):
    """A coursed tower or tank from a buried plinth (to 1.6), a battered foot (to 10) and a hidden core. Returns its belt courses
    (1.0 proud, 1.6 tall) as their own bmesh for the dark stone: same-stone 0.7 belts did not read (agy, 15 Dec)."""
    bx(P, cx, cy, -skirt, w + 4.0, d + 4.0, skirt + 1.6, bev=0.18, jag=0.12)
    pier(P, rr, cx, cy, w, d, 1.6, 10.0, bw_=batter, bd=batter, ch=2.0)
    pier(P, rr, cx, cy, w, d, 10.0, z1, ch=2.0)
    bx(P, cx, cy, 1.6, w - 0.6, d - 0.6, z1 - 1.6, bev=0.0)
    Bl = bmesh.new()
    for zb in belts:
        bx(Bl, cx, cy, zb, w + 2.0, d + 2.0, 1.6, bev=0.16)
    return Bl


def corbel_cap(D, rr, cx, cy, w, cap_w, z0, z1, d=None, cap_d=None):
    """A cap box from z0 to z1: three corbelled courses stepping out from w x d to cap_w x cap_d, then a paved slab, edges chamfered."""
    d, cap_d = d or w, cap_d or cap_w
    step = (z1 - z0) * 0.25
    for k in range(3):
        cw, cd = w + (cap_w - w) * (k + 1) / 3, d + (cap_d - d) * (k + 1) / 3
        brick_h(D, cx - cw / 2, cx + cw / 2, z0 + step * k, z0 + step * (k + 1), cy, cd, rr, bw=(3.0, 4.6))
    bx(D, cx, cy, z0 + 3 * step, cap_w, cap_d, z1 - z0 - 3 * step, bev=0.4)


def cornice_top(D, rr, cx, cy, w, z_body, z_top):
    """A tower top with no cap box: two cornice courses 0.8 and 1.5 proud, then a paved top inside the box, walkable."""
    for k, proj in enumerate((0.8, 1.5)):
        brick_h(D, cx - w / 2 - proj, cx + w / 2 + proj, z_body + 1.5 * k, z_body + 1.5 * (k + 1), cy, w + 2 * proj, rr, bw=(3.0, 4.6))
    bx(D, cx, cy, z_body + 3.0, w, w, z_top - z_body - 3.0, bev=0.5)


def tank(P, A, D, rr, cx, cy, sx, sy, h, wall=2.0):
    """An open stone tank from a buried skirt: walls `wall` thick to h, a coping 0.4 proud, the water floor 3 under the coping."""
    bx(P, cx, cy, -8.0, sx + 2.0, sy + 2.0, 8.0, bev=0.16, jag=0.15)
    bx(P, cx, cy, 0.0, sx - 0.6, sy - 0.6, h - 3.0, bev=0.0)
    bx(A, cx, cy, h - 3.0, sx - 2 * wall, sy - 2 * wall, 0.2, bev=0.0)  # dark floor where the water stands
    for sg in (-1, 1):
        pier(P, rr, cx, cy + sg * (sy / 2 - wall / 2), sx, wall, 0.0, h - 0.8, ch=1.7)
        pier(P, rr, cx + sg * (sx / 2 - wall / 2), cy, wall, sy - 2 * wall, 0.0, h - 0.8, ch=1.7)
        bx(D, cx, cy + sg * (sy / 2 - wall / 2), h - 0.8, sx + 0.8, wall + 0.8, 0.8, bev=0.2)
        bx(D, cx + sg * (sx / 2 - wall / 2), cy, h - 0.8, wall + 0.8, sy - 2 * wall, 0.8, bev=0.2)


def door_wall(P, A, rr, cx, y, w, h, door_w=4.4, door_h=7.4):
    """A 1.6-thick front wall along x at y with a door: jambs either side, a lintel, a dark leaf set back."""
    for x0, x1 in ((cx - w / 2, cx - door_w / 2), (cx + door_w / 2, cx + w / 2)):
        pier(P, rr, (x0 + x1) / 2, y, x1 - x0, 1.6, 0.0, h, ch=1.6)
    bx(P, cx, y, door_h, door_w + 1.2, 1.9, 1.2, bev=0.12)
    pier(P, rr, cx, y, door_w, 1.6, door_h + 1.2, h, ch=1.6)
    bx(A, cx, y + 0.8, 0.0, door_w, 0.2, door_h, bev=0.0)


def stump_at(name, sub, rr, x, y, w, d, h, n=5):
    """A ruined pier stump of the last fall, ragged top, on an 8-deep buried skirt, as its own sub-mesh."""
    T = bmesh.new()
    bx(T, 0.0, 0.0, -8.0, w + 2.0, d + 2.0, 8.0, bev=0.16, jag=0.2)
    ragged_top(T, rr, w, d, 0.0, h, n=n)
    obj(name, sub, moved(T, x, y), MATS["Amb_Stone"])


# --------------------------------------------------------------------------------------------------------- E5 bank tower
def bank_tower():
    """E5: the main line turns and drops a level here (fix: tower 34 to 111.8, a spur buttress x 17..35 on the +x / box z -10
    side to 30, cap 40 to 117.8). Two belts, a blind arcade of two arches a face under the corbelled cap, the spur in three set-offs."""
    rr = random.Random(3401)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    Bl = tower_body(P, rr, 0.0, 0.0, 34.0, 34.0, 111.8, belts=(38.0, 76.0))
    bx(P, 26.0, 10.0, -SKIRT, 20.0, 16.0, SKIRT, bev=0.18, jag=0.12)
    for x1, z0, z1 in ((35.0, 0.0, 12.0), (31.0, 12.0, 21.0), (27.0, 21.0, 30.0)):
        pier(P, rr, (17.0 + x1) / 2, 10.0, x1 - 17.0, 14.0, z0, z1, ch=2.0)
        bx(P, 17.0 + (x1 - 17.0) / 2, 10.0, z1 - 0.6, x1 - 17.0 + 0.8, 14.8, 0.6, bev=0.2)  # weathering course on each set-off
    for cx in (-8.0, 8.0):
        blind_arch(A, cx, -17.0, 84.0, 94.0, 4.4)
    four_faces(A, 0.0, 0.0)
    corbel_cap(D, rr, 0.0, 0.0, 34.0, 40.0, 111.8, 117.8)
    merge(A, Bl)
    obj("Aq_Hero_BankTower", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Hero_BankTower", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Hero_BankTower", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------------ E6 the Fall
def the_fall():
    """E6: the drop tower on the scarp lip (30 to 95.6) and three cascade steps down the +x side (26 x 24 to 62, 48 and 36).
    Each step is a coursed block with kerbed sides 0.8 over its top and a dark wet streak down the face it spills over."""
    rr = random.Random(3402)
    P, A, D, S = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    Bl = tower_body(P, rr, 0.0, 0.0, 30.0, 30.0, 89.6, belts=(32.0, 64.0))
    cornice_top(D, rr, 0.0, 0.0, 30.0, 89.6, 95.6)
    blind_arch(A, 0.0, -15.0, 54.0, 66.0, 7.0, ring=1.4)
    four_faces(A, 0.0, 0.0)
    for x0, x1, top in ((15.0, 43.0, 62.0), (43.0, 69.0, 48.0), (69.0, 95.0, 36.0)):
        cx = (x0 + x1) / 2
        bx(S, cx, 0.0, -8.0, x1 - x0 + 2.0, 26.0, 8.0, bev=0.16, jag=0.15)
        pier(S, rr, cx, 0.0, x1 - x0, 24.0, 0.0, top, ch=2.0)
        bx(S, cx, 0.0, 0.0, x1 - x0 - 0.6, 23.4, top, bev=0.0)
        for sg in (-1, 1):  # kerbs along the chute
            brick_h(S, x0, x1, top, top + 0.8, sg * 11.3, 1.4, rr, bw=(2.2, 3.4), jag=0.06)
        bx(A, cx, 0.0, top - 1.6, x1 - x0 + 0.4, 25.6, 1.0, bev=0.14)  # a dark cornice round each step
        bx(A, x1 + 0.7, 0.0, top - 0.6, 1.8, 9.0, 0.6, bev=0.12)  # spill lip over the drop
        if x1 < 95.0:
            nxt = top - 14.0 if top > 50 else top - 12.0
            bx(A, x1 + 0.15, 0.0, nxt, 0.3, 8.0, top - nxt - 1.6, bev=0.0)  # wet streak where it spills onto the next step
    bx(A, 95.15, 0.0, 0.0, 0.3, 8.0, 34.4, bev=0.0)
    merge(A, Bl)
    obj("Aq_Hero_TheFall", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Hero_TheFall", "Steps", S, MATS["Amb_Stone"])
    obj("Aq_Hero_TheFall", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Hero_TheFall", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------- E8 knoll tower
def knoll_tower():
    """E8: the knoll tower (30 to 71.8, cap 36 to 77.8) with the keeper's lean-to on its box z +25 face (Blender -y): stone walls,
    a door with a lintel, a stone-slab roof falling from 20 at the tower to 14 at the eaves."""
    rr = random.Random(3403)
    P, A, D, L = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    Bl = tower_body(P, rr, 0.0, 0.0, 30.0, 30.0, 71.8, belts=(36.0,))
    blind_arch(A, 0.0, -15.0, 44.0, 54.0, 5.0)
    four_faces(A, 0.0, 0.0)
    corbel_cap(D, rr, 0.0, 0.0, 30.0, 36.0, 71.8, 77.8)
    bx(L, 0.0, -24.0, -6.0, 22.0, 20.0, 6.0, bev=0.16, jag=0.15)  # footing
    W = bmesh.new()  # side walls, coursed along x then turned to run along y
    for sg in (-1, 1):
        pier(W, rr, 0.0, sg * 9.2, 18.0, 1.6, 0.0, 14.0, ch=1.6)
        for z in (14.0, 15.5, 17.0, 18.5):  # the gable courses, cut back under the roof's fall (3 along per 1 down)
            x0 = -9.0 + (z + 0.75 - 14.0) * 3.0
            pier(W, rr, (x0 + 9.0) / 2, sg * 9.2, 9.0 - x0, 1.6, z, z + 1.5, ch=1.5)
    merge(L, moved(W, 0.0, -24.0, turn=math.pi / 2))
    for x0, x1 in ((-10.0, -2.2), (2.2, 10.0)):  # front wall either side of the door
        pier(L, rr, (x0 + x1) / 2, -32.2, x1 - x0, 1.6, 0.0, 14.0, ch=1.6)
    bx(L, 0.0, -32.2, 7.4, 5.6, 1.9, 1.2, bev=0.12)  # lintel
    pier(L, rr, 0.0, -32.2, 4.4, 1.6, 8.6, 14.0, ch=1.6)
    bx(A, 0.0, -31.4, 0.0, 4.4, 0.2, 7.4, bev=0.0)  # dark door leaf, set back
    R = bmesh.new()  # roof slabs laid flat on a 19-long slope, then tilted to fall 6 over 18
    for i in range(6):
        for j in range(7):
            bx(R, -9.75 + 3.25 * j + rr.uniform(-0.1, 0.1), -8.25 + 3.3 * i, 0.0, 3.1, 3.6, 0.7, rz=rr.uniform(-0.02, 0.02), bev=0.1, jag=0.05)
    bmesh.ops.rotate(R, verts=R.verts, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.atan2(6.0, 18.0), 3, "X"))
    merge(A, moved(R, 0.0, -24.5, 17.0))
    merge(A, Bl)
    obj("Aq_Hero_KnollTower", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Hero_KnollTower", "LeanTo", L, MATS["Amb_Stone"])
    obj("Aq_Hero_KnollTower", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Hero_KnollTower", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------------ E9 castellum
def castellum():
    """E9: the end tank on the Cistern rim (40 to 71.4, rim 46 to 77.4), its outfall block on +x (26 x 30 to 30) with an arched
    spout face, and two ruined pier stumps of the last fall (x 80, box z 14, 40 high; x 152, box z 26, 22 high)."""
    rr = random.Random(3404)
    P, A, D, O = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    Bl = tower_body(P, rr, 0.0, 0.0, 40.0, 40.0, 71.4, belts=(24.0, 48.0))
    for cx in (-12.0, 0.0, 12.0):
        blind_arch(A, cx, -20.0, 54.0, 62.0, 3.4)
    four_faces(A, 0.0, 0.0)
    corbel_cap(D, rr, 0.0, 0.0, 40.0, 46.0, 71.4, 77.4)
    bx(O, 34.0, 0.0, -10.0, 28.0, 32.0, 10.0, bev=0.16, jag=0.15)
    pier(O, rr, 34.0, 0.0, 26.0, 30.0, 0.0, 28.6, ch=2.0)
    bx(O, 34.0, 0.0, 0.0, 25.4, 29.4, 28.6, bev=0.0)
    bx(O, 34.0, 0.0, 28.6, 27.2, 31.2, 1.4, bev=0.2)  # coping
    Sp = bmesh.new()  # the spout face, built on -y and turned to face +x
    blind_arch(Sp, 0.0, -13.0, 8.0, 16.0, 5.0, ring=1.2)
    bx(Sp, 0.0, -14.2, 10.6, 3.0, 2.6, 0.8, bev=0.1)  # spout lip
    merge(A, moved(Sp, 34.0, 0.0, turn=math.pi / 2))
    stump_at("Aq_Hero_Castellum", "Stump1", rr, 80.0, -14.0, 22.0, 26.0, 40.0, n=6)
    stump_at("Aq_Hero_Castellum", "Stump2", rr, 152.0, -26.0, 22.0, 26.0, 22.0, n=5)
    merge(A, Bl)
    obj("Aq_Hero_Castellum", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Hero_Castellum", "Outfall", O, MATS["Amb_Stone"])
    obj("Aq_Hero_Castellum", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Hero_Castellum", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------------ E12 rim tower
def rim_tower():
    """E12: the branch's last drop (tower 22 to 56.6, cap 30 to 62.6) and the low stumps stepping down to the rim span
    (x 75, 12 x 14, 16.2 high; x 150, 25.7 high)."""
    rr = random.Random(3405)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    Bl = tower_body(P, rr, 0.0, 0.0, 22.0, 22.0, 56.6, belts=(28.0,))
    blind_arch(A, 0.0, -11.0, 34.0, 41.0, 3.6)
    four_faces(A, 0.0, 0.0)
    corbel_cap(D, rr, 0.0, 0.0, 22.0, 30.0, 56.6, 62.6)
    stump_at("Aq_Hero_RimTower", "Stump1", rr, 75.0, 0.0, 12.0, 14.0, 16.2, n=6)
    stump_at("Aq_Hero_RimTower", "Stump2", rr, 150.0, 0.0, 12.0, 14.0, 25.7, n=8)
    merge(A, Bl)
    obj("Aq_Hero_RimTower", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Hero_RimTower", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Hero_RimTower", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------- E1 spring house
def spring_house():
    """E1: the east source. A spring house (x -31..-15, 20 deep) with a door and a stone-slab gabled roof to 26, the intake tank
    (30 x 22 to 10) and the outlet trough (8 x 8 to 7) where the water stair starts. All three stand on the ground."""
    rr = random.Random(3501)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    hx = -23.0
    bx(P, hx, 0.0, -8.0, 18.0, 22.0, 8.0, bev=0.16, jag=0.15)
    bx(P, hx, 0.0, 0.0, 14.8, 18.8, 17.0, bev=0.0)
    door_wall(P, A, rr, hx, -9.2, 16.0, 17.0)
    pier(P, rr, hx, 9.2, 16.0, 1.6, 0.0, 17.0, ch=1.7)
    for sg in (-1, 1):
        pier(P, rr, hx + sg * 7.2, 0.0, 1.6, 15.2, 0.0, 17.0, ch=1.7)
        z = 17.0
        while z < 25.9:  # gable courses on the front and back walls
            half = 8.0 * (1.0 - (z + 0.75 - 17.0) / 9.0)
            if half > 0.6:
                pier(P, rr, hx, sg * 9.2, 2 * half, 1.6, z, z + 1.5, ch=1.5)
            z += 1.5
    for sg in (-1, 1):  # two slab planes falling to the +x and -x eaves
        R = bmesh.new()
        for i in range(4):
            for j in range(7):
                bx(R, -4.7 + 3.15 * i, -9.75 + 3.25 * j + rr.uniform(-0.1, 0.1), 0.0, 3.0, 3.1, 0.7, rz=rr.uniform(-0.02, 0.02), bev=0.1, jag=0.05)
        bmesh.ops.rotate(R, verts=R.verts, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(sg * math.atan2(9.0, 8.8), 3, "Y"))
        merge(A, moved(R, hx + sg * 4.4, 0.0, 21.4))
    bx(A, hx, 0.0, 25.6, 1.8, 22.0, 1.0, bev=0.2)  # ridge
    tank(P, A, D, rr, 0.0, 0.0, 30.0, 22.0, 10.0)
    bx(P, 19.0, 0.0, -6.0, 10.0, 10.0, 6.0, bev=0.16, jag=0.15)  # outlet trough
    pier(P, rr, 19.0, 0.0, 8.0, 8.0, 0.0, 6.2, ch=1.6)
    for sg in (-1, 1):
        bx(D, 19.0, sg * 3.0, 6.2, 8.4, 2.0, 0.8, bev=0.2)
    bx(A, 19.0, 0.0, 6.0, 8.0, 4.0, 0.2, bev=0.0)
    obj("Aq_Stop_SpringHouse_E1", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Stop_SpringHouse_E1", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Stop_SpringHouse_E1", "Deck", D, MATS["Amb_Stone"])


# ----------------------------------------------------------------------------------------------------- E2 gallery spring
def gallery_spring():
    """E2: the west source under the cliff galleries. A spring house (30 x 40 to 22) under a corbelled slab roof (34 x 44 to 28),
    three blind gallery arches and a door on its front, and the intake tower (22 x 22 to 58) against its +x side."""
    rr = random.Random(3502)
    P, A, D, T = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    bx(P, 0.0, 0.0, -8.0, 32.0, 42.0, 8.0, bev=0.16, jag=0.15)
    pier(P, rr, 0.0, 0.0, 30.0, 40.0, 0.0, 22.0, ch=2.0)
    bx(P, 0.0, 0.0, 0.0, 29.4, 39.4, 22.0, bev=0.0)
    for cx in (-9.0, 9.0):
        blind_arch(A, cx, -20.0, 4.0, 12.0, 3.2)
    bx(A, 0.0, -20.08, 0.0, 4.4, 0.16, 8.0, bev=0.0)  # the door, dark
    bx(P, 0.0, -20.3, 8.0, 5.6, 0.6, 1.2, bev=0.12)  # its lintel
    corbel_cap(D, rr, 0.0, 0.0, 30.0, 34.0, 22.0, 28.0, d=40.0, cap_d=44.0)
    Bl = tower_body(T, rr, 27.0, 0.0, 22.0, 22.0, 52.0, belts=(30.0,))
    cornice_top(D, rr, 27.0, 0.0, 22.0, 52.0, 58.0)
    B = bmesh.new()
    blind_arch(B, 27.0, -11.0, 36.0, 44.0, 3.4)
    four_faces(B, 27.0, 0.0)
    merge(A, B)
    merge(A, Bl)
    obj("Aq_Stop_GallerySpring_E2", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Stop_GallerySpring_E2", "Tower", T, MATS["Amb_Stone"])
    obj("Aq_Stop_GallerySpring_E2", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Stop_GallerySpring_E2", "Deck", D, MATS["Amb_Stone"])


# ------------------------------------------------------------------------------------------------------- E3 divide house
def divide_house():
    """E3: the sluice house where the two sources meet (24 x 24 to 19.1) with a sluice gate arch on each face, and the sluice
    standard (8 x 8, 19.1 to 41.1) rising from its roof."""
    rr = random.Random(3503)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    Bl = tower_body(P, rr, 0.0, 0.0, 24.0, 24.0, 14.0, batter=0.8)
    blind_arch(A, 0.0, -12.0, 1.6, 6.0, 3.6, ring=1.2)
    four_faces(A, 0.0, 0.0)
    corbel_cap(D, rr, 0.0, 0.0, 24.0, 26.0, 14.0, 19.1)
    pier(P, rr, 0.0, 0.0, 13.0, 13.0, 19.1, 24.0, ch=1.6)  # stepped base: the gear housing, so the standard is not a chimney
    bx(A, 0.0, 0.0, 24.0, 14.0, 14.0, 1.0, bev=0.16)
    pier(P, rr, 0.0, 0.0, 10.4, 10.4, 25.0, 29.0, ch=1.6)
    bx(A, 0.0, 0.0, 29.0, 11.4, 11.4, 0.8, bev=0.14)
    pier(P, rr, 0.0, 0.0, 8.0, 8.0, 29.8, 39.0, ch=1.8)
    bx(P, 0.0, 0.0, 19.1, 7.4, 7.4, 19.9, bev=0.0)
    bx(D, 0.0, 0.0, 39.0, 9.6, 9.6, 2.1, bev=0.3)
    merge(A, Bl)
    obj("Aq_Stop_DivideHouse", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Stop_DivideHouse", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Stop_DivideHouse", "Deck", D, MATS["Amb_Stone"])


# ---------------------------------------------------------------------------------------------------------- E11 kiln tank
def kiln_tank():
    """E11: where the Kiln leat ends. The delivery tower (18 x 18 to 67.6), the settling tank (36 x 28 to 12), the sluice gate
    frame (two 3 x 3 posts at box z +-7, a lintel to 29.22) and the trough toward the kiln stacks (box z -10)."""
    rr = random.Random(3504)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    Bl = tower_body(P, rr, 0.0, 0.0, 18.0, 18.0, 61.6, belts=(32.0,))
    cornice_top(D, rr, 0.0, 0.0, 18.0, 61.6, 67.6)
    B = bmesh.new()
    blind_arch(B, 0.0, -9.0, 44.0, 50.0, 2.8)
    four_faces(B, 0.0, 0.0)
    merge(A, B)
    tank(P, A, D, rr, 30.0, 0.0, 36.0, 28.0, 12.0)
    for sg in (-1, 1):
        bx(P, 52.0, sg * 7.5, -4.0, 6.4, 6.4, 6.0, bev=0.16, jag=0.1)  # post footing, 2 over the ground
        pier(P, rr, 52.0, sg * 7.5, 4.2, 4.2, 2.0, 26.2, ch=1.8)
    bx(D, 52.0, 0.0, 26.2, 3.6, 20.0, 3.0, bev=0.2)
    bx(A, 52.0, 0.0, 0.0, 0.4, 11.0, 6.0, bev=0.0)  # the gate leaf, dropped
    bx(P, 66.0, 10.0, -4.0, 18.0, 10.0, 4.0, bev=0.16, jag=0.15)  # trough
    pier(P, rr, 66.0, 10.0, 16.0, 8.0, 0.0, 5.2, ch=1.7)
    for sg in (-1, 1):
        bx(D, 66.0, 10.0 + sg * 3.0, 5.2, 16.4, 2.0, 0.8, bev=0.2)
    bx(A, 66.0, 10.0, 5.0, 16.0, 4.0, 0.2, bev=0.0)
    merge(A, Bl)
    obj("Aq_Stop_KilnTank", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Stop_KilnTank", "Arches", A, MATS["Amb_StoneDark"])
    obj("Aq_Stop_KilnTank", "Deck", D, MATS["Amb_Stone"])


BUILD = [
    ("Aq_Branch_ChannelWall", b_channel_wall_buttressed),
    ("Aq_Branch_DeckRun_Arch", b_deck_run_arch),
    ("Aq_RoadArch_Rim", road_arch_rim),
    ("Aq_PassFootArch", pass_foot_arch),
    ("Aq_Hero_BankTower", bank_tower),
    ("Aq_Hero_TheFall", the_fall),
    ("Aq_Hero_KnollTower", knoll_tower),
    ("Aq_Hero_Castellum", castellum),
    ("Aq_Hero_RimTower", rim_tower),
    ("Aq_Stop_SpringHouse_E1", spring_house),
    ("Aq_Stop_GallerySpring_E2", gallery_spring),
    ("Aq_Stop_DivideHouse", divide_house),
    ("Aq_Stop_KilnTank", kiln_tank),
]


def vignette_heroes():
    """Each new piece with the 5.5-stud figure: the road arches with the figure on the road, the wall beside an arched run."""
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    ground.scale = (1200, 1200, 1)
    fig.hide_render = False
    shots = [
        ([("Aq_RoadArch_Rim", 0, 0, 0)], (0.0, -20.0), Vector((-70.0, -200.0, 14.0)), Vector((0.0, 0.0, 50.0)), 32.0, "hero_E4_road_arch_3q.png"),
        ([("Aq_RoadArch_Rim", 0, 0, 0)], (0.0, -20.0), Vector((0.0, -300.0, 40.0)), Vector((0.0, 0.0, 50.0)), 40.0, "hero_E4_road_arch_elevation.png"),
        ([("Aq_PassFootArch", 0, 0, 0)], (0.0, -16.0), Vector((-60.0, -140.0, 10.0)), Vector((0.0, 0.0, 28.0)), 30.0, "hero_E10_passfoot_arch_3q.png"),
        ([("Aq_PassFootArch", 0, 0, 0)], (0.0, -16.0), Vector((30.0, -40.0, 70.0)), Vector((0.0, 0.0, 48.0)), 24.0, "hero_E10_passfoot_attic.png"),
        ([("Aq_Branch_ChannelWall", 0, 0, 0), ("Aq_Branch_DeckRun_Arch", 45, 0, 10)], (-20.0, -16.0), Vector((-40.0, -110.0, 8.0)), Vector((15.0, 0.0, 14.0)), 30.0, "hero_wall_and_arched_run_3q.png"),
        ([("Aq_Hero_BankTower", 0, 0, 0)], (0.0, -24.0), Vector((-120.0, -230.0, 20.0)), Vector((5.0, 0.0, 58.0)), 32.0, "hero_E5_bank_tower_3q.png"),
        ([("Aq_Hero_TheFall", 0, 0, 0)], (100.0, -16.0), Vector((-60.0, -260.0, 30.0)), Vector((40.0, 0.0, 45.0)), 32.0, "hero_E6_the_fall_3q.png"),
        ([("Aq_Hero_KnollTower", 0, 0, 0)], (6.0, -40.0), Vector((-80.0, -160.0, 14.0)), Vector((0.0, -10.0, 38.0)), 32.0, "hero_E8_knoll_tower_3q.png"),
        ([("Aq_Hero_Castellum", 0, 0, 0)], (60.0, -30.0), Vector((-90.0, -300.0, 40.0)), Vector((70.0, 0.0, 34.0)), 32.0, "hero_E9_castellum_3q.png"),
        ([("Aq_Hero_RimTower", 0, 0, 0)], (30.0, -14.0), Vector((-60.0, -230.0, 20.0)), Vector((70.0, 0.0, 26.0)), 32.0, "hero_E12_rim_tower_3q.png"),
        ([("Aq_Stop_SpringHouse_E1", 0, 0, 0)], (2.0, -16.0), Vector((-70.0, -100.0, 20.0)), Vector((-4.0, 0.0, 9.0)), 32.0, "hero_E1_spring_house_3q.png"),
        ([("Aq_Stop_GallerySpring_E2", 0, 0, 0)], (0.0, -26.0), Vector((-60.0, -130.0, 16.0)), Vector((10.0, 0.0, 24.0)), 32.0, "hero_E2_gallery_spring_3q.png"),
        ([("Aq_Stop_DivideHouse", 0, 0, 0)], (8.0, -18.0), Vector((-50.0, -80.0, 14.0)), Vector((0.0, 0.0, 18.0)), 32.0, "hero_E3_divide_house_3q.png"),
        ([("Aq_Stop_KilnTank", 0, 0, 0)], (30.0, -20.0), Vector((-50.0, -140.0, 24.0)), Vector((30.0, 0.0, 22.0)), 32.0, "hero_E11_kiln_tank_3q.png"),
        ([("Aq_Branch_ChannelWall", 0, 0, 0)], (-20.0, -16.0), Vector((-75.0, -40.0, 6.0)), Vector((0.0, 0.0, 10.0)), 30.0, "hero_channel_wall_raking.png"),
    ]
    for placed, (fx, fy), eye, aim, lens, out in shots:
        if not all(n in PIECES for n, *_ in placed):
            continue
        clear_put()
        for o in [o for os_ in PIECES.values() for o in os_]:
            o.hide_render = True
        for n, x, y, z in placed:
            put(n, x, y, z)
        fig.location = (fx, fy, 0)
        shoot(sc, cam, eye, aim, lens, CAP / out, res=(1280, 720))


prep()
for d in (OUT, UP, CAP, PARTS):
    d.mkdir(parents=True, exist_ok=True)
built_mats()
(PARTS / "aq_heroes_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
bad = check_parts()
if not NORENDER:
    vignette_heroes()
print("AQ_PARTS_BAD", bad, flush=True)
