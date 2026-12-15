"""A4 Toll Fort (MAP_GREYBOX_AUDIT section 5, B1): the broken toll gate across the Kiln Works to Pass Foot road, one hero mesh.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/toll_fort.py
  AMBER_NORENDER=1 skips renders.

It exec's aqueduct_heroes.py's builders (which exec aqueduct_branch.py and aqueduct_main.py) and wears the same uploaded Amber stone,
so the upload is meshes only. Modelled in the fix's own frame (MapGreybox A4_TollFort boxes): Blender X = box x, Z = box y, Y = -box z;
the road runs along Y between the towers. The story: the toll gate was sacked; the west tower stands crowned, the east tower's top
came down in a heap on the road's south side, and the gate arch between them held.
"""
from pathlib import Path

from mathutils import Euler

_heroes_src = (Path(__file__).resolve().parent / "aqueduct_heroes.py").read_text(encoding="utf-8")
exec(compile(_heroes_src.split("\nprep()\n")[0], "aqueduct_heroes.py", "exec"), globals())  # builders only, not its run
FAMILY = "toll_fort"
PART_FILE = PARTS / f"{FAMILY}.json"
PACK = {}
NAME = "Fort_TollGate_A4"
TS = 12.0  # tower skirt below the base

PARTS_LIST = {
    NAME: {"size_xyz": [102, 36, 82], "pivot": "A4 fix origin at its base; towers run 12 below, curtain stubs 8 (Y was 34 until round 3's 22 crown and mound)"},
}


def crenel(bm, cx, cy, w, d, z0, z1, t=1.4, merlon=2.6, gap=1.6):
    """A parapet round a w x d top: a solid band to z0 + 1.4, then merlons with gaps along each side."""
    zb = z0 + 1.4
    for sx, sy, cxs, cys in ((w, t, cx, cy - d / 2 + t / 2), (w, t, cx, cy + d / 2 - t / 2),
                             (t, d - 2 * t, cx - w / 2 + t / 2, cy), (t, d - 2 * t, cx + w / 2 - t / 2, cy)):
        bx(bm, cxs, cys, z0, sx, sy, 1.4, bev=0.12)
        run = sx if sx > sy else sy
        n = max(2, int((run + gap) // (merlon + gap)))
        step = (run - merlon) / (n - 1)
        for k in range(n):
            o = -run / 2 + merlon / 2 + k * step
            if sx > sy:
                bx(bm, cxs + o, cys, zb, merlon, t, z1 - zb, bev=0.14, jag=0.06)
            else:
                bx(bm, cxs, cys + o, zb, t, merlon, z1 - zb, bev=0.14, jag=0.06)


def slits(A, cx, face_y, zs):
    """Arrow slits on the -y face: a dark recess 1.0 wide with a splayed sill."""
    for z in zs:
        bx(A, cx, face_y - 0.08, z, 1.0, 0.16, 5.0, bev=0.0)
        bx(A, cx, face_y - 0.35, z - 0.5, 2.4, 0.7, 0.5, bev=0.08)


def tumble(dst, rr, x, y, z, sx, sy, sz):
    """One fallen block, tipped at random, merged into dst."""
    T = bmesh.new()
    bx(T, 0.0, 0.0, -sz / 2, sx, sy, sz, bev=0.18, jag=0.14)
    rot = Euler((rr.uniform(-0.5, 0.5), rr.uniform(-0.5, 0.5), rr.uniform(0, math.pi)), "XYZ").to_matrix()
    bmesh.ops.rotate(T, verts=T.verts, cent=Vector((0, 0, 0)), matrix=rot)
    merge(dst, moved(T, x, y, z))


def toll_fort():
    rr = random.Random(4401)
    W, E, G, A, C, R = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()

    # West tower: whole, 70 to the merlon tops. Belts at 22 and 44, slits between, a corbelled machicolation and a crenel crown.
    Bw = tower_body(W, rr, -24.0, 0.0, 16.0, 16.0, 62.0, belts=(22.0, 44.0), skirt=TS)
    Sl = bmesh.new()
    slits(Sl, -24.0, -8.0, (30.0, 50.0))
    four_faces(Sl, -24.0, 0.0)
    merge(A, Sl)
    merge(A, Bw)
    corbel_cap(W, rr, -24.0, 0.0, 16.0, 22.0, 60.0, 66.0)  # round 3: bolder machicolation (agy, 15 Dec)
    crenel(W, -24.0, 0.0, 22.0, 22.0, 66.0, 70.0)

    # East tower: courses to 36, then a collapse to 58, losing stones toward its outer (+x) and south (road heap) side. Round 1
    # broke only the top 12 and read as a sawn top from the road.
    Be = tower_body(E, rr, 24.0, 0.0, 16.0, 16.0, 36.0, belts=(22.0,), skirt=TS)
    Sl = bmesh.new()
    slits(Sl, 24.0, -8.0, (30.0,))
    four_faces(Sl, 24.0, 0.0)
    merge(A, Sl)
    merge(A, Be)
    T = bmesh.new()
    ragged_top(T, rr, 16.0, 16.0, 36.0, 58.0, n=10)
    merge(E, moved(T, 24.0, 0.0, 0.0, turn=math.pi))  # the lost corner falls to +x, -y: over the heap

    # Gate: a round arch springing at 26 (intrados crown 42, over the 40 clear), its ring the passage vault, an archivolt, a
    # keystone, spandrels to 50, the toll tablet over the crown on both faces, a coping and a crenel walk on top.
    r_in, thick, depth, spring = 16.0, 2.4, 16.0, 26.0  # round 3: flush with the towers, a gatehouse block, not a screen
    arch(A, 0.0, 0.0, spring, r_in, thick, depth, n=19)
    arch(A, 0.0, 0.0, spring, r_in + thick, 0.9, depth + 1.2, n=25, gap=0.05)
    bx(A, 0.0, 0.0, spring + r_in - 0.3, 2.6, depth + 1.6, thick + 1.4, bev=0.14)
    for sg in (-1, 1):
        bx(A, sg * 15.7, 0.0, 0.0, 0.8, 1.8, spring, bev=0.0)  # portcullis grooves in the tower faces
        bx(A, sg * 16.6, 0.0, spring - 1.4, 1.6, depth + 1.0, 1.4, bev=0.12)  # impost blocks
    spandrel(G, rr, 0.0, 32.0, r_in + thick + 0.9, spring, 50.0, 0.0, depth, ch=1.9)
    for sg in (-1, 1):
        tablet(G, 0.0, sg * depth / 2, sg, 45.8, 14.0, 3.8)
    bx(G, 0.0, 0.0, 50.0, 33.0, depth + 1.4, 1.0, bev=0.14)  # coping
    crenel(G, -5.0, 0.0, 22.0, depth + 1.4, 51.0, 54.0)  # the east third of the walk went down with the tower
    for x, h in ((7.6, 1.6), (10.4, 0.9)):  # its broken stub: the band's last stones
        bx(G, x, -depth / 2 - 0.7 + 1.4 / 2, 51.0, 2.4, 1.4, h, bev=0.14, jag=0.16)

    # Curtain wall stubs off the towers' outer faces, both broken.
    for cx, w, h, n in ((-42.0, 20.0, 18.0, 5), (40.0, 16.0, 14.0, 4)):
        T = bmesh.new()
        bx(T, 0.0, 0.0, -8.0, w + 2.0, 8.0, 8.0, bev=0.16, jag=0.2)
        ragged_top(T, rr, w, 6.0, 0.0, h, n=n)
        merge(C, moved(T, cx, 0.0, 0.0, turn=math.pi if cx > 0 else 0.0))

    # The heap south of the road edge under the east tower: tumbled blocks, two fallen merlons and a slab of three courses.
    for _ in range(46):
        x, y = rr.uniform(18.0, 42.0), rr.uniform(-24.0, -7.0)
        s = rr.uniform(0.9, 1.7)
        tumble(R, rr, x, y, rr.uniform(0.4, 1.6), 3.2 * s, 1.9 * s, 2.0 * s)
    for _ in range(6):  # a few on the road's edge
        tumble(R, rr, rr.uniform(13.0, 17.0), rr.uniform(-16.0, -4.0), 0.5, 2.4, 1.6, 1.6)
    for k in range(5):  # round 3: a mound core under the blocks, highest against the tower
        bx(R, 28.0 + k * 1.2, -12.0 - k * 0.8, 0.0, 16.0 - k * 3.0, 12.0 - k * 2.0, 1.4, bev=0.2, jag=0.5)
    M = bmesh.new()  # one fallen merlon with its piece of band, on the road shoulder
    bx(M, 0.0, 0.0, 0.0, 4.6, 1.4, 1.4, bev=0.14, jag=0.08)
    bx(M, 0.0, 0.0, 1.4, 2.6, 1.4, 2.6, bev=0.14, jag=0.08)
    bmesh.ops.rotate(M, verts=M.verts, cent=Vector((0, 0, 0)), matrix=Euler((1.25, 0.2, 0.7), "XYZ").to_matrix())
    merge(R, moved(M, 19.0, -18.0, 1.2))
    T = bmesh.new()
    for k in range(3):
        brick_h(T, -4.0, 4.0, 2.0 * k, 2.0 * k + 2.0, 0.0, 2.4, rr, bw=(2.0, 3.4), jag=0.12)
    bmesh.ops.rotate(T, verts=T.verts, cent=Vector((0, 0, 0)), matrix=Euler((0.0, 1.15, 0.5), "XYZ").to_matrix())
    merge(R, moved(T, 29.0, -13.0, 1.8))

    obj(NAME, "TowerW", W, MATS["Amb_Stone"])
    obj(NAME, "TowerE", E, MATS["Amb_Stone"])
    obj(NAME, "Gate", G, MATS["Amb_Stone"])
    obj(NAME, "Arches", A, MATS["Amb_StoneDark"])
    obj(NAME, "Walls", C, MATS["Amb_Stone"])
    obj(NAME, "Rubble", R, MATS["Amb_Stone"])


BUILD = [(NAME, toll_fort)]


def vignette_fort():
    sc, cam = bpy.context.scene, bpy.context.scene.camera
    ground, fig = bpy.data.objects["Ground"], bpy.data.objects["Ref_Figure_5.5studs"]
    ground.scale = (1200, 1200, 1)
    fig.hide_render = False
    shots = [
        ((2.0, -30.0), Vector((-90.0, -210.0, 16.0)), Vector((0.0, 0.0, 34.0)), 32.0, "fort_A4_3q.png"),
        ((2.0, -30.0), Vector((0.0, -260.0, 12.0)), Vector((0.0, 0.0, 32.0)), 32.0, "fort_A4_road.png"),
        ((2.0, -30.0), Vector((-120.0, -590.0, 20.0)), Vector((0.0, 0.0, 34.0)), 60.0, "fort_A4_600.png"),
        ((22.0, -26.0), Vector((70.0, -75.0, 12.0)), Vector((26.0, -10.0, 16.0)), 30.0, "fort_A4_heap.png"),
        ((0.0, -2.0), Vector((6.0, -46.0, 6.0)), Vector((0.0, 0.0, 30.0)), 22.0, "fort_A4_passage.png"),
    ]
    for (fx, fy), eye, aim, lens, out in shots:
        clear_put()
        put(NAME, 0, 0, 0)
        fig.location = (fx, fy, 0)
        shoot(sc, cam, eye, aim, lens, CAP / out, res=(1280, 720))


prep()
for d in (OUT, UP, CAP, PARTS):
    d.mkdir(parents=True, exist_ok=True)
built_mats()
(PARTS / f"{FAMILY}_parts_list.json").write_text(json.dumps(PARTS_LIST, indent=2) + "\n")
run_family(BUILD)
bad = check_parts()
if not NORENDER:
    vignette_fort()
print("AQ_PARTS_BAD", bad, flush=True)
