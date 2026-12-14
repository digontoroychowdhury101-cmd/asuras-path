"""Aqueduct kit, main-line family (outputs/claude-open-world-2026-11-14/aqueduct-kit/KIT_SPEC.md section 2, draft 2).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/aqueduct_main.py
  env AMBER_ONLY=Name1,Name2 builds a subset; AMBER_NORENDER=1 skips renders.

Supersedes nothing. Linked from KIT_SPEC.md. New file because the foothills aqueduct is its own kit at 2.5x the Amberfall spans'
size; it reuses amberfall_common.py and amberfall_aqueduct_lib.py (exec'd, as amberfall_built.py does) so the courses, UV scale and
materials match the uploaded Amber_Aqueduct pieces, whose maps these meshes wear.

1 BU = 1 stud. Blender X runs along the line, Y across, Z up; base centre at the origin (glTF export makes it Y up).
Stacking contract with src/shared/AqueductKit.luau: a pier shaft is 22 x 26 x 24; a bay top's base is 12 below the pier top and its
top is the deck top (36 above its base); piers sit at x = +-30 of a bay top, half of each inside it.
"""
import json
from pathlib import Path

FAMILY = "aq_main"
_here = Path(__file__).resolve().parent
_ow = _here.parent / "overworld"
_mine = __file__
__file__ = str(_ow / "amberfall_common.py")  # the helpers find slice_kit.py and ROOT from their own path
exec(compile((_ow / "amberfall_common.py").read_text(encoding="utf-8"), "amberfall_common.py", "exec"), globals())
__file__ = _mine
exec(compile((_ow / "amberfall_aqueduct_lib.py").read_text(encoding="utf-8"), "amberfall_aqueduct_lib.py", "exec"), globals())

# own outputs (amberfall_common's functions read these globals at call time)
OUT = ROOT / "assets/source/aqueduct"
UP = OUT / "upload"
CAP = ROOT / "outputs/claude-open-world-2026-11-14/aqueduct-kit/renders"
NOTE = ROOT / "outputs/claude-open-world-2026-11-14/aqueduct-kit/BUILD_LOG.md"
PARTS = OUT / "parts"
REGISTRY = "assets/AQUEDUCT_KIT_UPLOADED.json"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}

PIER_W, PIER_D, SHAFT_H = 22.0, 26.0, 24.0
PITCH, DECK_D = 60.0, 28.0
BASE_TO_PIER_TOP, DECK_UNDER, DECK_TOP = 12.0, 24.0, 36.0
R_IN, THICK = 19.0, 2.6  # 38 clear between 22-wide piers on a 60 pitch
SPRING = DECK_UNDER - 0.5 - R_IN - THICK  # extrados crown just under the cornice

# Parts list (0XKENSE1 checklist item 3): written before any geometry and checked against the built bounding sizes.
PARTS_LIST = {
    "Aq_Main_PierFoot": {"size_xyz": [28, 32, 12], "pivot": "base centre"},
    "Aq_Main_PierShaft_24": {"size_xyz": [22, 26, 24], "pivot": "base centre"},
    "Aq_Main_PierShaft_24_Cutwater": {"size_xyz": [22, 36, 24], "pivot": "base centre"},
    "Aq_Main_BeltCourse": {"size_xyz": [26, 30, 3], "pivot": "base centre"},
    "Aq_Main_BayTop_A": {"size_xyz": [60, 31.6, 36.8], "pivot": "base centre, 12 below the pier top"},
    "Aq_Main_BayTop_B": {"size_xyz": [60, 31.6, 36.8], "pivot": "base centre, 12 below the pier top"},
    "Aq_Main_EndRun": {"size_xyz": [19, 31.6, 36.8], "pivot": "base centre; the end pier's centre line is at x = -9.5, +x runs outward"},
    "Aq_Main_DeckRun": {"size_xyz": [30, 31.6, 16.8], "pivot": "base centre, 16 below the deck top"},
}


def shaft(P, rr, z0, z1, x0=-PIER_W / 2, x1=PIER_W / 2):
    pier(P, rr, (x0 + x1) / 2, 0.0, x1 - x0, PIER_D, z0, z1, ch=2.0)
    bx(P, (x0 + x1) / 2, 0.0, z0, x1 - x0 - 0.6, PIER_D - 0.6, z1 - z0, bev=0.0)  # hidden core: no sky through the course joints


def channel_deck(D, rr, x0, x1, worn=False, oz=0.0):
    """Specus walls to the cornice, a 3-stud corbelled cornice, cover slabs flush with the collider top (36) and low kerbs (<=0.8)."""
    z = DECK_UNDER + oz
    while z < 30.9 + oz:  # channel walls, through-courses the deck's full width
        h = min(2.0 * rr.uniform(0.94, 1.08), 31.0 + oz - z)
        brick_h(D, x0, x1, z, z + h, 0.0, DECK_D - 2.0, rr, bw=(3.0, 5.2))
        z += h
    bx(D, (x0 + x1) / 2, 0.0, DECK_UNDER + oz, x1 - x0 - 0.2, DECK_D - 2.6, 12.0, bev=0.0)  # hidden core under the courses and slabs
    for k, proj in enumerate((0.9, 1.8, 2.7)):  # corbelled cornice, each course stepping out further (2.7 proud: reads at 300 studs)
        brick_h(D, x0, x1, 31.0 + oz + k, 32.0 + oz + k, 0.0, DECK_D - 2.0 + 2 * proj, rr, bw=(3.6, 5.6))
    x = x0
    while x < x1 - 0.05:  # cover slabs across the channel
        w = min(rr.uniform(3.4, 5.0), x1 - x)
        if x1 - (x + w) < 1.2:
            w = x1 - x
        tilt = rr.uniform(-0.012, 0.012) if worn else 0.0
        bx(D, x + w / 2, 0.0, 34.0 + oz, w - 0.08, DECK_D - 1.0, 1.9 + (rr.uniform(-0.25, 0.0) if worn else 0.0), rz=tilt, bev=0.16, jag=0.12 if worn else 0.0)
        x += w
    for sg in (-1, 1):  # kerbs on the slab edges, at most 0.8 proud so the walk on the collider top still reads right
        brick_h(D, x0, x1, 35.9 + oz, 36.7 + oz, sg * (DECK_D / 2 - 0.9), 1.2, rr, bw=(2.4, 4.0), jag=0.1 if worn else 0.0)


def end_run():
    """The outer half of an end pier's impost zone: half shaft to the face, the impost over-sailing 8 beyond it, deck carried on."""
    rr = random.Random(3114)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    shaft(P, rr, 0.0, DECK_UNDER, -9.5, 1.5)
    for k in range(6):  # the impost over-sail as a corbel: six 2-stud courses, each stepping 1.33 further out under the deck
        z = BASE_TO_PIER_TOP + 2.0 * k
        brick_h(P, 1.5, 1.5 + 1.333 * (k + 1), z, z + 2.0, 0.0, PIER_D, rr, bw=(1.2, 3.0), bev=0.14)
    bx(A, -4.0, 0.0, SPRING - 1.6, 11.0, PIER_D + 2.4, 1.6, bev=0.14)  # the impost course carried round the end pier
    channel_deck(D, rr, -9.5, 9.5)
    three("Aq_Main_EndRun", P, A, D)


def deck_run():
    """Deck with no arch under it: a 4-stud rough skirt that runs into towers and hillsides, then the channel deck."""
    rr = random.Random(3115)
    P, D = bmesh.new(), bmesh.new()
    z = 0.0
    while z < 3.95:
        h = min(2.0 * rr.uniform(0.94, 1.08), 4.0 - z)
        brick_h(P, -15.0, 15.0, z, z + h, 0.0, DECK_D - 2.4, rr, bw=(2.8, 5.0), jag=0.12)
        z += h
    channel_deck(D, rr, -15.0, 15.0, oz=4.0 - DECK_UNDER)
    obj("Aq_Main_DeckRun", "Piers", P, MATS["Amb_Stone"])
    obj("Aq_Main_DeckRun", "Deck", D, MATS["Amb_Stone"])


def bay_top(name, seed, variant="A", tail=0.0):
    rr = random.Random(seed)
    P, A, D = bmesh.new(), bmesh.new(), bmesh.new()
    lo, hi = -PITCH / 2, PITCH / 2
    # the half piers at both ends: shaft section continued from the stack below, an impost moulding at the springline
    for px in (lo, hi):
        sx0, sx1 = max(px - PIER_W / 2, lo), min(px + PIER_W / 2, hi)
        shaft(P, rr, 0.0, SPRING - 1.6, sx0, sx1)
        ix0, ix1 = (sx0 - 1.2 if sx0 > lo else sx0), (sx1 + 1.2 if sx1 < hi else sx1)
        bx(P, (ix0 + ix1) / 2, 0.0, SPRING - 1.6, ix1 - ix0, PIER_D + 2.4, 1.6, bev=0.14)  # impost course
        shaft(P, rr, SPRING, DECK_UNDER, sx0, sx1)
    arch(A, 0.0, 0.0, SPRING, R_IN, THICK, PIER_D + 1.2, n=17)  # the ring stands 0.6 proud of the face so it reads as a ring
    arch(A, 0.0, 0.0, SPRING, R_IN + 0.2, THICK - 0.4, PIER_D - 1.0, n=17, gap=0.0)  # solid soffit behind the voussoir joints
    spandrel(P, rr, 0.0, PITCH - PIER_W, R_IN + THICK, SPRING, DECK_UNDER, 0.0, PIER_D)  # pier stone: only the ring is the dark stone
    if variant == "B":
        bx(A, 0.0, 0.0, SPRING + R_IN - 0.2, 2.6, PIER_D + 1.6, THICK + 1.4, bev=0.14)  # proud keystone
        arch(A, 0.0, 0.0, SPRING, R_IN + THICK, 0.9, PIER_D + 2.4, n=25, gap=0.05)  # archivolt over the ring: B's line at distance
        for px in (lo + 5.5, hi - 5.5):  # scaffold corbels left proud at the springline and halfway up the spandrel
            for sg in (-1, 1):
                for zz in (SPRING - 0.9 - 1.6, SPRING + 9.0):
                    bx(P, px, sg * (PIER_D / 2 + 0.45), zz, 1.2, 0.9, 1.1, bev=0.1, jag=0.08)
    channel_deck(D, rr, lo, hi, worn=(variant == "B"))
    if tail:  # solid run on into an off-square tower: wall, cornice and cover carried on
        pier(P, rr, hi + tail / 2, 0.0, tail, PIER_D, 0.0, DECK_UNDER, ch=2.0)
        channel_deck(D, rr, hi, hi + tail)
    three(name, P, A, D)


def pier_foot():
    rr = random.Random(3101)
    P = bmesh.new()
    bx(P, 0.0, 0.0, 0.0, 28.0, 32.0, 1.6, bev=0.18, jag=0.12)  # projecting plinth course
    pier(P, rr, 0.0, 0.0, PIER_W, PIER_D, 1.6, 12.0, bw_=2.6, bd=2.6, ch=2.0)  # battered to the shaft section at its top
    obj("Aq_Main_PierFoot", "Piers", P, MATS["Amb_Stone"])


def pier_shaft():
    rr = random.Random(3102)
    P = bmesh.new()
    shaft(P, rr, 0.0, SHAFT_H)
    obj("Aq_Main_PierShaft_24", "Piers", P, MATS["Amb_Stone"])


def _moved(P, n0, dy):
    P.faces.ensure_lookup_table()
    vs = list({v for f in P.faces[n0:] for v in f.verts})
    bmesh.ops.translate(P, verts=vs, vec=Vector((0.0, dy, 0.0)))


def pier_shaft_cutwater():
    rr = random.Random(3103)
    P = bmesh.new()
    shaft(P, rr, 0.0, SHAFT_H)
    for sg in (-1, 1):  # stepped triangular cutwaters on both elevation faces, rising 18 and capped with shrinking courses
        z = 0.0
        while z < 18.0 - 0.05:
            h = min(2.0 * rr.uniform(0.94, 1.08), 18.0 - z)
            n0 = len(P.faces)
            bx(P, 0.0, 0.0, z, 7.0, 7.0, h - 0.05, rz=math.pi / 4, bev=0.12)
            _moved(P, n0, sg * PIER_D / 2)
            z += h
        for k, s in enumerate((5.6, 4.0, 2.4)):
            n0 = len(P.faces)
            bx(P, 0.0, 0.0, 18.0 + 1.6 * k, s, s, 1.55, rz=math.pi / 4, bev=0.12)
            _moved(P, n0, sg * (PIER_D / 2 - (7.0 - s) * 0.35))
    obj("Aq_Main_PierShaft_24_Cutwater", "Piers", P, MATS["Amb_Stone"])


def belt_course():
    rr = random.Random(3104)
    P = bmesh.new()
    for sg in (-1, 1):  # long stones on the elevation faces, shorter returns on the ends; 2 proud of the shaft all round
        brick_h(P, -13.0, 13.0, 0.0, 3.0, sg * 13.5, 3.0, rr, bw=(4.0, 6.0), bev=0.16)
    for sg in (-1, 1):
        for yy in (-8.0, 0.0, 8.0):
            bx(P, sg * 12.0, yy, 0.0, 2.0, 7.9, 3.0, bev=0.16)
    obj("Aq_Main_BeltCourse", "Piers", P, MATS["Amb_Stone"])


def three(name, P, A, D, mp="Amb_Stone", ma="Amb_StoneDark", md="Amb_Stone"):
    obj(name, "Piers", P, MATS[mp])
    obj(name, "Arches", A, MATS[ma])
    obj(name, "Deck", D, MATS[md])


BUILD = [
    ("Aq_Main_PierFoot", pier_foot),
    ("Aq_Main_PierShaft_24", pier_shaft),
    ("Aq_Main_PierShaft_24_Cutwater", pier_shaft_cutwater),
    ("Aq_Main_BeltCourse", belt_course),
    ("Aq_Main_BayTop_A", lambda: bay_top("Aq_Main_BayTop_A", 3111, "A")),
    ("Aq_Main_BayTop_B", lambda: bay_top("Aq_Main_BayTop_B", 3112, "B")),
    ("Aq_Main_EndRun", end_run),
    ("Aq_Main_DeckRun", deck_run),
]


def check_parts():
    """Built bounding sizes against the parts list (item 7), within 1.2 studs (bevels, jag, scaffold corbels)."""
    bad = []
    for name, spec in PARTS_LIST.items():
        if name not in PIECES:
            continue
        lo, hi = bbox(PIECES[name])
        got = [round(hi[i] - lo[i], 2) for i in range(3)]
        if any(abs(g - s) > 1.2 for g, s in zip(got, spec["size_xyz"])):
            bad.append((name, got, spec["size_xyz"]))
        print("AQ_SIZE", name, got, "want", spec["size_xyz"], flush=True)
    return bad


def vignette():
    """Four bays on stacked piers at ravine heights, stacked the way AqueductKit hangs them from the impost (shafts alternate 180 deg)."""
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    for o in [o for os_ in PIECES.values() for o in os_]:
        o.hide_render = True
    deck = 130.0
    grounds = [62.0, 30.0, 0.0, 18.0, 46.0]  # ground under each pier, a ravine falling to 0 under the middle one
    for i, g in enumerate(grounds):
        x = i * PITCH
        z = deck - DECK_TOP  # the bay tops' base: 12 below the pier tops
        k = 0
        while z > g + 6.0:
            z -= SHAFT_H
            low = z < g + 12.0 and deck - g > 100
            put("Aq_Main_PierShaft_24_Cutwater" if low else "Aq_Main_PierShaft_24", x, 0, z, rz=math.pi * (k % 2))
            k += 1
        put("Aq_Main_PierFoot", x, 0, g - 2.0)
        if deck - g > 100:
            put("Aq_Main_BeltCourse", x, 0, g + 48.0)
    for i in range(4):
        put("Aq_Main_BayTop_B" if i == 2 else "Aq_Main_BayTop_A", i * PITCH + PITCH / 2, 0, deck - DECK_TOP)
    put("Aq_Main_EndRun", -9.5, 0, deck - DECK_TOP, rz=math.pi)  # the run's left end, as the planner turns it
    put("Aq_Main_DeckRun", -34.0, 0, deck - 16.0)
    # stepped ground blocks standing in for the ravine floor under each pier
    gm = ground.data.materials[0]
    for i, g in enumerate(grounds):
        if g > 0:
            me = bpy.data.meshes.new(f"G{i}")
            bmg = bmesh.new()
            bx(bmg, i * PITCH, 0, 0, PITCH, 160, g, bev=0.0)
            bmg.to_mesh(me)
            bmg.free()
            me.materials.append(gm)
            o = bpy.data.objects.new(f"G{i}", me)
            sc.collection.objects.link(o)
    ground.scale, ground.location = (1200, 1200, 1), Vector((120, 0, 0))
    fig.location = (120.0, -18.0, 0)
    fig.hide_render = False
    shoot(sc, cam, Vector((-140.0, -300.0, 20.0)), Vector((120.0, 0.0, 70.0)), 30.0, CAP / "vignette_main_run_3q.png", res=(1280, 720))
    shoot(sc, cam, Vector((150.0, -60.0, 6.0)), Vector((120.0, 0.0, 90.0)), 20.0, CAP / "vignette_main_run_under.png", res=(1280, 720))
    shoot(sc, cam, Vector((120.0, -420.0, 60.0)), Vector((120.0, 0.0, 70.0)), 40.0, CAP / "vignette_main_run_elevation.png", res=(1280, 720))


if not globals().get("AQ_AS_LIB"):  # another family script exec's this file for its helpers only

    prep()
    for d in (OUT, UP, CAP, PARTS):
        d.mkdir(parents=True, exist_ok=True)
    built_mats()
    (PARTS / "aq_main_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
    run_family(BUILD)
    bad = check_parts()
    if not NORENDER:
        vignette()
    print("AQ_PARTS_BAD", bad, flush=True)
