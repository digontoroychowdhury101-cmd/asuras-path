"""Aqueduct kit, second family (KIT_SPEC.md section 2): branch arcade, towers, basins, stumps, the ravine lower tier, ground walls
and fallen deck. Every piece AqueductKit.plan emits except the eleven heroes and stops (their own script).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/aqueduct_branch.py

New file beside aqueduct_main.py (linked from KIT_SPEC.md), which it exec's for its helpers (AQ_AS_LIB stops that file's own build).
Sizes are the planner's: a piece's footprint and height are the box AqueductKit gives it; base centre at the origin, X along the line.
"""
from pathlib import Path

AQ_AS_LIB = True
exec(compile((Path(__file__).resolve().parent / "aqueduct_main.py").read_text(encoding="utf-8"), "aqueduct_main.py", "exec"), globals())
FAMILY = "aq_branch"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}

BP_W, BP_D, BSHAFT_H = 16.0, 20.0, 20.0  # branch pier
B_PITCH, B_DECK_D, B_DECK_H = 32.0, 18.0, 10.0
B_RIN, B_THICK = 8.0, 1.6
B_TOP_H = 20.0  # a branch bay top: 10 under the deck underside + the 10 deck

PARTS_LIST = {
    "Aq_Branch_PierFoot": {"size_xyz": [20, 24, 10]},
    "Aq_Branch_PierShaft_20": {"size_xyz": [16, 20, 20]},
    "Aq_Branch_BayTop": {"size_xyz": [32, 20.1, 20.6]},
    "Aq_Branch_BayBroken": {"size_xyz": [14, 20.1, 20.6], "pivot": "base centre of its bounds; the pier centre is at x = -7, the gap at +x"},
    "Aq_Branch_Stump": {"size_xyz": [16, 20, 12]},
    "Aq_Branch_ChannelWall": {"size_xyz": [60, 20.4, 24.6]},
    "Aq_Branch_DeckRun": {"size_xyz": [30, 19.3, 14.6]},
    "Aq_Main_PierStump": {"size_xyz": [22, 26, 12]},
    "Aq_Main_LowerTier": {"size_xyz": [40, 26, 10]},
    "Aq_Main_ChannelWall": {"size_xyz": [30, 22, 20]},
    "Aq_Tower_Shaft_16": {"size_xyz": [16, 16, 24]},
    "Aq_Tower_Shaft_22": {"size_xyz": [22, 22, 24]},
    "Aq_Tower_Top_16": {"size_xyz": [19, 19, 14]},
    "Aq_Tower_Top_22": {"size_xyz": [25, 25, 14]},
    "Aq_Tower_Top_22_Inlet": {"size_xyz": [23.2, 23.2, 14]},
    "Aq_Tower_Stump_24": {"size_xyz": [24, 24, 24]},
    "Aq_Basin_18": {"size_xyz": [20, 18.4, 16], "pivot": "bounds centre; the spout lip adds 2 on +x"},
    "Aq_Basin_26": {"size_xyz": [28, 26.4, 16], "pivot": "bounds centre; the spout lip adds 2 on +x"},
    "Aq_Ruin_FallenDeck": {"size_xyz": [23.6, 15, 5.8]},
}


def core(bm, cx, cy, z0, sx, sy, sz):
    bx(bm, cx, cy, z0, sx - 0.6, sy - 0.6, sz, bev=0.0)  # hidden core: no sky through the course joints


def ragged_top(P, rr, w, d, z0, z1, n=5):
    """Courses whose last few lose stones toward one corner: a broken top, not a sawn one."""
    z = z0
    k = 0
    while z < z1 - 0.05:
        h = min(2.0 * rr.uniform(0.94, 1.08), z1 - z)
        lost = max(0.0, (z - (z1 - 2.0 * n)) / (2.0 * n))  # 0 below the broken band, 1 at the top
        lost = min(1.0, lost * rr.uniform(0.55, 1.35)) if lost > 0 else 0.0  # uneven: a collapse, not a stair
        x1 = w / 2 - lost * w * rr.uniform(0.35, 0.7)
        y1 = d / 2 - lost * d * rr.uniform(0.0, 0.45)
        brick_h(P, -w / 2, x1, z, z + h, (y1 - d / 2) / 2, d - (d / 2 - y1), rr, bw=(2.0, 3.6), jag=0.18 * lost)
        z += h
        k += 1
    core(P, 0.0, 0.0, z0, w, d, (z1 - z0) - 2.0 * n)


def branch_deck(D, rr, x0, x1, oz=0.0, worn=False):
    """The branch channel deck, 10 thick: walls 0-5, a 2-course corbelled cornice 5-7.4, cover slabs 8.2-10 (flush with the collider top), kerbs to 10.6."""
    bx(D, (x0 + x1) / 2, 0.0, oz, x1 - x0 - 0.2, B_DECK_D - 2.6, 9.8, bev=0.0)  # core to 0.2 under the slab tops
    z = oz
    while z < oz + 4.95:
        h = min(1.7 * rr.uniform(0.94, 1.08), oz + 5.0 - z)
        brick_h(D, x0, x1, z, z + h, 0.0, B_DECK_D - 1.6, rr, bw=(2.4, 4.2))
        z += h
    for k, proj in enumerate((0.7, 1.4)):
        brick_h(D, x0, x1, oz + 5.0 + 1.2 * k, oz + 6.2 + 1.2 * k, 0.0, B_DECK_D - 1.6 + 2 * proj, rr, bw=(3.0, 4.6))
    x = x0
    while x < x1 - 0.05:
        w = min(rr.uniform(2.8, 4.2), x1 - x)
        if x1 - (x + w) < 1.0:
            w = x1 - x
        bx(D, x + w / 2, 0.0, oz + 8.2, w - 0.08, B_DECK_D - 0.8, 1.8 - (rr.uniform(0.0, 0.25) if worn else 0.0), bev=0.14, jag=0.1 if worn else 0.0)
        x += w
    for sg in (-1, 1):
        brick_h(D, x0, x1, oz + 9.9, oz + 10.6, sg * (B_DECK_D / 2 - 0.7), 1.0, rr, bw=(2.0, 3.4), jag=0.08)


def b_pier_foot():
    rr = random.Random(3201)
    P = bmesh.new()
    bx(P, 0.0, 0.0, 0.0, 20.0, 24.0, 1.4, bev=0.16, jag=0.1)
    pier(P, rr, 0.0, 0.0, BP_W, BP_D, 1.4, 10.0, bw_=1.6, bd=1.6, ch=1.8)
    core(P, 0.0, 0.0, 1.4, BP_W, BP_D, 8.6)
    obj("Aq_Branch_PierFoot", "Piers", P, MATS["Amb_Stone"])


def b_pier_shaft():
    rr = random.Random(3202)
    P = bmesh.new()
    pier(P, rr, 0.0, 0.0, BP_W, BP_D, 0.0, BSHAFT_H, ch=1.8)
    core(P, 0.0, 0.0, 0.0, BP_W, BP_D, BSHAFT_H)
    obj("Aq_Branch_PierShaft_20", "Piers", P, MATS["Amb_Stone"])


def b_bay(name, seed, broken=False):
    """Arch and spandrel between two pier faces (filled 1.5 into each pier so a 1.1 stretch leaves no slit), the deck on top.
    Broken: one side of a standing pier facing a fallen bay (+x): the springer voussoirs and a ragged deck stub from the pier
    centre to 6 past its face; the planner turns it toward the gap, one piece per broken side."""
    rr = random.Random(seed)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    spring = 10.0 - 0.4 - B_RIN - B_THICK
    if not broken:
        arch(A, 0.0, 0.0, spring, B_RIN, B_THICK, BP_D + 0.8, n=11)
        arch(A, 0.0, 0.0, spring, B_RIN + 0.2, B_THICK - 0.4, BP_D - 1.0, n=11, gap=0.0)
        spandrel(P, rr, 0.0, 19.0, B_RIN + B_THICK, spring, 10.0, 0.0, BP_D, ch=1.7)
        branch_deck(D, rr, -16.0, 16.0, oz=10.0)
    else:  # built about the pier centre at x = 0, then shifted -7 so the bounds centre is the origin
        arch(A, B_PITCH / 2, 0.0, spring, B_RIN, B_THICK, BP_D + 0.8, n=4, a0=math.pi * 0.66, a1=math.pi)
        z = spring
        while z < 9.95:  # spandrel from the pier face (8) out to the springer's back, broken off at the stub's end (14)
            h = min(1.7 * rr.uniform(0.94, 1.08), 10.0 - z)
            dz = z + h - spring
            xb = min(14.0, B_PITCH / 2 - math.sqrt(max(0.0, (B_RIN + B_THICK) ** 2 - dz * dz))) if dz < B_RIN + B_THICK else 14.0
            if xb - 8.0 > 0.3:
                brick_h(P, 8.0, xb, z, z + h, 0.0, BP_D, rr, bw=(1.6, 3.0), jag=0.15)
            z += h
        branch_deck(D, rr, 0.0, 14.0, oz=10.0, worn=True)
        for bm in (P, A, D):
            bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((-7.0, 0.0, 0.0)))
    obj(name, "Piers", P, MATS["Amb_Stone"])
    obj(name, "Arches", A, MATS["Amb_StoneDark"])
    obj(name, "Deck", D, MATS["Amb_Stone"])


def b_stump():
    rr = random.Random(3205)
    P = bmesh.new()
    ragged_top(P, rr, BP_W, BP_D, 0.0, 12.0, n=3)
    obj("Aq_Branch_Stump", "Piers", P, MATS["Amb_Stone"])


def b_channel_wall():
    """A 60-long ground run: the deck on a solid wall, rough skirt below 14."""
    rr = random.Random(3206)
    P, D = bmesh.new(), bmesh.new()
    pier(P, rr, 0.0, 0.0, 60.0, BP_D, 0.0, 14.0, ch=1.8)
    core(P, 0.0, 0.0, 0.0, 60.0, BP_D, 14.0)
    branch_deck(D, rr, -30.0, 30.0, oz=14.0)
    obj("Aq_Branch_ChannelWall", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Branch_ChannelWall", "Deck", D, MATS["Amb_Stone"])


def b_deck_run():
    rr = random.Random(3207)
    P, D = bmesh.new(), bmesh.new()
    pier(P, rr, 0.0, 0.0, 30.0, B_DECK_D - 2.0, 0.0, 4.0, ch=2.0)
    branch_deck(D, rr, -15.0, 15.0, oz=4.0)
    obj("Aq_Branch_DeckRun", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Branch_DeckRun", "Deck", D, MATS["Amb_Stone"])


def m_stump():
    rr = random.Random(3208)
    P = bmesh.new()
    ragged_top(P, rr, PIER_W, PIER_D, 0.0, 12.0, n=4)
    for _ in range(3):  # spilled voussoirs on the broken top
        bx(P, rr.uniform(-6, 4), rr.uniform(-6, 6), 12.0 - rr.uniform(3.0, 5.0), 2.6, 3.4, 1.6, rz=rr.uniform(-0.6, 0.6), bev=0.12, jag=0.15)
    obj("Aq_Main_PierStump", "Piers", P, MATS["Amb_Stone"])


def m_lower_tier():
    """The ravine arcade's lower tier: a segmental tie arch, 38 clear, rise 6, filled level to 10 (1 into each pier)."""
    rr = random.Random(3209)
    P, A = bmesh.new(), bmesh.new()
    rise, half = 6.0, 19.0
    R = (half * half + rise * rise) / (2 * rise)
    zc = rise - R - 0.0
    a0 = math.asin((R - rise) / R)
    arch(A, 0.0, 0.0, zc, R, 2.4, PIER_D + 0.8, n=17, a0=a0, a1=math.pi - a0)
    spandrel(P, rr, 0.0, 40.0, R + 2.4, zc, 10.0, 0.0, PIER_D, ch=1.8)
    bx(P, 0.0, 0.0, 8.6, 40.0, PIER_D + 0.6, 1.4, bev=0.14)  # string course on top
    obj("Aq_Main_LowerTier", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Main_LowerTier", "Arches", A, MATS["Amb_StoneDark"])


def m_channel_wall():
    rr = random.Random(3210)
    P = bmesh.new()
    pier(P, rr, 0.0, 0.0, 30.0, 22.0, 0.0, 17.6, ch=2.0)
    core(P, 0.0, 0.0, 0.0, 30.0, 22.0, 17.6)
    bx(P, 0.0, 0.0, 17.6, 30.0, 22.0, 2.4, bev=0.2)  # cover course, flush with the box top
    obj("Aq_Main_ChannelWall", "Piers", P, MATS["Amb_Stone"])


def tower_shaft(name, w, seed):
    rr = random.Random(seed)
    P = bmesh.new()
    pier(P, rr, 0.0, 0.0, w, w, 0.0, 24.0, ch=2.0)
    core(P, 0.0, 0.0, 0.0, w, w, 24.0)
    obj(name, "Piers", P, MATS["Amb_Stone"])


def tower_top(name, w, seed):
    """The top 14 of a drop tower: courses to 9, a 1.5-proud cornice of two courses, a paved cap chamfered to the box top."""
    rr = random.Random(seed)
    P, D = bmesh.new(), bmesh.new()
    pier(P, rr, 0.0, 0.0, w, w, 0.0, 9.0, ch=2.0)
    core(P, 0.0, 0.0, 0.0, w, w, 9.0)
    for k, proj in enumerate((0.8, 1.5)):
        brick_h(D, -w / 2 - proj, w / 2 + proj, 9.0 + 1.5 * k, 10.5 + 1.5 * k, 0.0, w + 2 * proj, rr, bw=(3.0, 4.6))
    bx(D, 0.0, 0.0, 12.0, w, w, 2.0, bev=0.5)  # paved cap, edges chamfered; walkable (no fall damage)
    obj(name, "Piers", P, MATS["Amb_Stone"])
    obj(name, "Deck", D, MATS["Amb_Stone"])


def tower_top_inlet(name, w, seed):
    """A drop tower's top where a deck ends at its +x face 6 under the top (the leat towers): the inlet over the channel is
    4 high (KIT_SPEC 1.8: the rise less 2), 5.2 wide, 3 deep, round-headed; a drip course and a thin paved cap above it."""
    rr = random.Random(seed)
    P, D, T = bmesh.new(), bmesh.new(), bmesh.new()
    pier(P, rr, 0.0, 0.0, w, w, 0.0, 8.0, ch=2.0)
    core(P, 0.0, 0.0, 0.0, w, w, 8.0)
    # the inlet band, built with its face at +y, then turned a quarter so the face is +x
    r_in, ring, spring, band = 2.6, 0.9, 9.4, 12.6
    pier(T, rr, 0.0, -1.5, w, w - 3.0, 8.0, band, ch=1.6)  # behind the inlet: its dark back wall
    core(T, 0.0, -1.5, 8.0, w, w - 3.0, band - 8.0)
    for sg in (-1, 1):
        lo_w, hi_w = w / 2 - r_in, w / 2 - (r_in + ring)
        pier(T, rr, sg * (r_in + lo_w / 2), w / 2 - 1.5, lo_w, 3.0, 8.0, spring, ch=1.4)
        pier(T, rr, sg * (r_in + ring + hi_w / 2), w / 2 - 1.5, hi_w, 3.0, spring, band, ch=1.6)
    arch(T, 0.0, w / 2 - 1.5, spring, r_in, ring, 3.0, n=7)
    spandrel(T, rr, 0.0, 2 * (r_in + ring), r_in + ring, spring, band, w / 2 - 1.5, 3.0, ch=1.6)
    bmesh.ops.rotate(T, verts=T.verts, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(-math.pi / 2, 3, "Z"))
    me = bpy.data.meshes.new("_inlet_tmp")
    T.to_mesh(me)
    T.free()
    P.from_mesh(me)
    bpy.data.meshes.remove(me)
    brick_h(D, -w / 2 - 0.6, w / 2 + 0.6, band, band + 0.6, 0.0, w + 1.2, rr, bw=(3.0, 4.6))  # drip course
    bx(D, 0.0, 0.0, band + 0.6, w, w, 14.0 - band - 0.6, bev=0.3)  # paved cap, walkable
    obj(name, "Piers", P, MATS["Amb_Stone"])
    obj(name, "Deck", D, MATS["Amb_Stone"])


def tower_stump():
    rr = random.Random(3215)
    P = bmesh.new()
    ragged_top(P, rr, 24.0, 24.0, 0.0, 24.0, n=6)
    obj("Aq_Tower_Stump_24", "Piers", P, MATS["Amb_Stone"])


def basin(name, w, seed):
    """Placed by its top: an 8-stud rough skirt, then a stone tank, walls 2 thick, floor 3 under the coping, a spout lip on +x."""
    rr = random.Random(seed)
    P, D = bmesh.new(), bmesh.new()
    pier(P, rr, 0.0, 0.0, w, w, 0.0, 8.0, ch=2.0)
    core(P, 0.0, 0.0, 0.0, w, w, 8.0)
    bx(P, 0.0, 0.0, 8.0, w - 3.0, w - 3.0, 5.0, bev=0.0)  # floor block, top 3 below the rim
    for sg in (-1, 1):
        pier(P, rr, 0.0, sg * (w / 2 - 1.0), w, 2.0, 8.0, 15.0, ch=1.75)
    T = bmesh.new()  # the cross walls: courses built along x, turned a quarter
    for sx in (-1, 1):
        pier(T, rr, 0.0, sx * (w / 2 - 1.0), w - 4.0, 2.0, 8.0, 15.0, ch=1.75)
    bmesh.ops.rotate(T, verts=T.verts, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(math.pi / 2, 3, "Z"))
    me = bpy.data.meshes.new("_basin_tmp")
    T.to_mesh(me)
    T.free()
    P.from_mesh(me)
    bpy.data.meshes.remove(me)
    for sg in (-1, 1):  # coping
        bx(D, 0.0, sg * (w / 2 - 1.0), 15.0, w + 0.4, 2.4, 1.0, bev=0.2)
        bx(D, sg * (w / 2 - 1.0), 0.0, 15.0, 2.4, w - 4.0, 1.0, bev=0.2)
    for sg in (-1, 1):  # cores inside the tank walls, so no sky shows through their joints
        bx(P, 0.0, sg * (w / 2 - 1.0), 8.0, w - 0.6, 1.0, 7.0, bev=0.0)
        bx(P, sg * (w / 2 - 1.0), 0.0, 8.0, 1.0, w - 0.6, 7.0, bev=0.0)
    bx(D, w / 2 + 0.8, 0.0, 14.2, 2.2, 3.0, 0.6, bev=0.1)  # spout lip
    obj(name, "Piers", P, MATS["Amb_Stone"])
    obj(name, "Deck", D, MATS["Amb_Stone"])


def fallen_deck():
    """A slab of fallen deck lying canted: cover slabs, a cornice course and a few voussoirs, 24 x 16 x 8, scaled per box."""
    rr = random.Random(3218)
    P, D = bmesh.new(), bmesh.new()
    bx(P, 0.0, 0.0, 0.0, 22.0, 13.0, 4.2, rz=0.04, bev=0.3, jag=0.35)  # the broken channel wall, on its side
    x = -11.0
    while x < 10.0:
        w = min(rr.uniform(3.0, 4.6), 11.0 - x)
        bx(D, x + w / 2, rr.uniform(-0.6, 0.6), 3.9 + rr.uniform(0.0, 0.3), w - 0.3, 14.0, 1.8, rz=rr.uniform(-0.08, 0.08), bev=0.16, jag=0.25)
        x += w
    for _ in range(5):
        bx(P, rr.uniform(-11, 11), rr.uniform(-7, 7), 0.0, 2.4, 3.0, rr.uniform(1.6, 2.4), rz=rr.uniform(-1, 1), bev=0.12, jag=0.2)
    obj("Aq_Ruin_FallenDeck", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Ruin_FallenDeck", "Deck", D, MATS["Amb_Stone"])


BUILD = [
    ("Aq_Branch_PierFoot", b_pier_foot),
    ("Aq_Branch_PierShaft_20", b_pier_shaft),
    ("Aq_Branch_BayTop", lambda: b_bay("Aq_Branch_BayTop", 3203)),
    ("Aq_Branch_BayBroken", lambda: b_bay("Aq_Branch_BayBroken", 3204, broken=True)),
    ("Aq_Branch_Stump", b_stump),
    ("Aq_Branch_ChannelWall", b_channel_wall),
    ("Aq_Branch_DeckRun", b_deck_run),
    ("Aq_Main_PierStump", m_stump),
    ("Aq_Main_LowerTier", m_lower_tier),
    ("Aq_Main_ChannelWall", m_channel_wall),
    ("Aq_Tower_Shaft_16", lambda: tower_shaft("Aq_Tower_Shaft_16", 16.0, 3211)),
    ("Aq_Tower_Shaft_22", lambda: tower_shaft("Aq_Tower_Shaft_22", 22.0, 3212)),
    ("Aq_Tower_Top_16", lambda: tower_top("Aq_Tower_Top_16", 16.0, 3213)),
    ("Aq_Tower_Top_22", lambda: tower_top("Aq_Tower_Top_22", 22.0, 3214)),
    ("Aq_Tower_Top_22_Inlet", lambda: tower_top_inlet("Aq_Tower_Top_22_Inlet", 22.0, 3219)),
    ("Aq_Tower_Stump_24", tower_stump),
    ("Aq_Basin_18", lambda: basin("Aq_Basin_18", 18.0, 3216)),
    ("Aq_Basin_26", lambda: basin("Aq_Basin_26", 26.0, 3217)),
    ("Aq_Ruin_FallenDeck", fallen_deck),
]


def vignette_branch():
    """A branch run as the planner stacks it: four piers on falling ground, three bays and a broken end, a drop tower and basin."""
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    for o in [o for os_ in PIECES.values() for o in os_]:
        o.hide_render = True
    deck_top = 46.0
    under = deck_top - B_DECK_H
    for i in range(4):
        x = i * B_PITCH
        z, k = under, 0
        while z > 6.0:
            z -= BSHAFT_H
            put("Aq_Branch_PierShaft_20", x, 0, z, rz=math.pi * (k % 2))
            k += 1
        put("Aq_Branch_PierFoot", x, 0, -2.0)
    for i in range(3):
        put("Aq_Branch_BayTop", i * B_PITCH + B_PITCH / 2, 0, deck_top - B_TOP_H)
    put("Aq_Branch_BayBroken", 3 * B_PITCH + 7.0, 0, under - 10.0)
    put("Aq_Tower_Top_22", -30.0, 0, deck_top + 8.0 - 14.0)
    for k in range(3):
        put("Aq_Tower_Shaft_22", -30.0, 0, deck_top + 8.0 - 14.0 - 24.0 * (k + 1))
    put("Aq_Basin_26", -30.0, 30.0, -8.0)
    put("Aq_Branch_DeckRun", -12.0, 0, deck_top - 14.0)
    put("Aq_Ruin_FallenDeck", 3 * B_PITCH + 26.0, 14.0, 0.0, rz=0.4)
    put("Aq_Main_PierStump", 3 * B_PITCH + 60.0, 0.0, 0.0)
    ground.scale, ground.location = (1200, 1200, 1), Vector((40, 0, 0))
    fig.location = (B_PITCH / 2, -14.0, 0)
    fig.hide_render = False
    shoot(sc, cam, Vector((-90.0, -170.0, 10.0)), Vector((40.0, 0.0, 24.0)), 30.0, CAP / "vignette_branch_3q.png", res=(1280, 720))
    shoot(sc, cam, Vector((40.0, -240.0, 30.0)), Vector((40.0, 0.0, 26.0)), 40.0, CAP / "vignette_branch_elevation.png", res=(1280, 720))


prep()
for d in (OUT, UP, CAP, PARTS):
    d.mkdir(parents=True, exist_ok=True)
built_mats()
(PARTS / "aq_branch_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
bad = check_parts()
if not NORENDER:
    vignette_branch()
print("AQ_PARTS_BAD", bad, flush=True)
