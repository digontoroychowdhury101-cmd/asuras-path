"""Venerable Baize, crimson phase 2: remove the mirrored second tail the sculpt was generated with (creator, 3 Dec 2026:
repair it to one tail and three dorsal blades, as the brief describes).

    Blender -b --factory-startup --python tools/blender/boss_import/baize_p2_repair.py -- MODE OUTDIR
    MODE: preview  paint the faces the rules select and render top, rear and side views (nothing is removed)
          tail     remove the selected tail, close its root, export OUTDIR/Venerable-Baize-Phase-2-Crimson-OneTail.glb and render

The sculpt is mirror-symmetric, so its rear carries one tail sweeping out to each side. The kept tail is the +X one, the
side phase 1's tail leans to. The -X tail is found by a flood fill from its tip inside a region measured on the sculpt
(survey of 3 Dec, glTF units, +Y up, -Z toward the tail):
  - beyond a plane across the tail root, through (x -0.38, z -0.50) with the tail's run (-0.844, -0.537) as normal;
  - never low and inward, where the hind leg stands: y below -0.15 with x above -0.575 is excluded.
Coordinates here are glTF's; Blender's importer maps glTF (x, y, z) to Blender (x, -z, y).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
MODE, OUT = argv[0], os.path.abspath(argv[1])
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
SRC = os.path.join(ROOT, "work/boss_inputs/glb/Venerable-Baize-Phase-2-Crimson-PBR.glb")
os.makedirs(OUT, exist_ok=True)

PLUME_POINT = (-0.38, -0.50)  # glTF (x, z): beyond this the tail is clear of the hip
HIP_POINT = (-0.30, -0.45)  # glTF (x, z): where the tail's stub leaves the side of the hip
RUN = (-0.844, -0.537)  # glTF (x, z) unit direction from root to tip
STUB_Y = (-0.12, 0.03)  # glTF y band of the stub between HIP_POINT and PLUME_POINT; the haunch sits above it
LEG_Y, LEG_X = -0.15, -0.575  # the hind-leg column: below LEG_Y and inward of LEG_X


def gltf(v):
    return v.x, v.z, -v.y


def beyond(point, x, z):
    return (x - point[0]) * RUN[0] + (z - point[1]) * RUN[1] > 0


def in_region(v, side=1):
    """side 1 reads the rules as measured on the -X tail; side -1 mirrors them onto the kept +X tail."""
    x, y, z = gltf(v)
    x *= side
    if not beyond(HIP_POINT, x, z):
        return False
    if not beyond(PLUME_POINT, x, z) and not (STUB_Y[0] <= y <= STUB_Y[1]):
        return False
    return not (y < LEG_Y and x > LEG_X)


def weld_key(co):
    return (round(co.x * 1e5), round(co.y * 1e5), round(co.z * 1e5))


def tail_faces(bm, side=1):
    """Flood from the tip through faces that share a welded position: the importer splits vertices at UV seams, so edge
    adjacency alone stops at every seam."""
    tip = min(bm.verts, key=lambda v: side * v.co.x)
    region = {f for f in bm.faces if all(in_region(v.co, side) for v in f.verts)}
    by_key = {}
    for f in region:
        for v in f.verts:
            by_key.setdefault(weld_key(v.co), []).append(f)
    start = next(f for f in tip.link_faces if f in region)
    seen, stack = {start}, [start]
    while stack:
        f = stack.pop()
        for v in f.verts:
            for g in by_key.get(weld_key(v.co), ()):
                if g not in seen:
                    seen.add(g)
                    stack.append(g)
    return seen


def report(faces):
    pts = [gltf(v.co) for f in faces for v in f.verts]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TAIL faces %d  x[%+.3f,%+.3f] y[%+.3f,%+.3f] z[%+.3f,%+.3f]" % (len(faces), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))


def stage():
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    sc.render.resolution_x = sc.render.resolution_y = 1000
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.5, 0.5, 0.52, 1)
    sc.world = w
    for rot, energy in (((40, 0, 30), 3.0), ((60, 0, 200), 1.5)):
        light = bpy.data.lights.new("sun", "SUN")
        light.energy = energy
        ob = bpy.data.objects.new("sun", light)
        ob.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(ob)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = 2.1
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return sc, co


def render(prefix):
    sc, co = stage()
    for name, loc, rot in (("top", (0, 0, 5), (0, 0, 0)), ("rear", (0, 5, 0), (math.radians(90), 0, math.radians(180))),
                           ("side", (5, 0, 0), (math.radians(90), 0, math.radians(90))),
                           ("q1", (3.5, -3.5, 1.2), None)):
        co.location = loc
        if rot is None:
            co.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        else:
            co.rotation_euler = rot
        sc.render.filepath = os.path.join(OUT, f"{prefix}_{name}.png")
        bpy.ops.render.render(write_still=True)


def edge_key(e):
    a, b = weld_key(e.verts[0].co), weld_key(e.verts[1].co)
    return (a, b) if a < b else (b, a)


def open_keys(bm):
    """Welded edges used by exactly one face. The importer splits every UV seam into two edges with one face each, so
    bmesh's is_boundary is true along every seam; counting faces per welded position pair sees through the split."""
    count = {}
    for e in bm.edges:
        if e.link_faces:
            k = edge_key(e)
            count[k] = count.get(k, 0) + len(e.link_faces)
    return {k for k, n in count.items() if n == 1}


def close_root(bm, rim_keys):
    """Cap each loop of the cut rim as its own patch on welded positions, coincident with the rim (the export splits
    vertices anyway). The patch faces out along the tail's run and takes the UV of the nearest surviving vertex, so it
    carries the rump's fur."""
    uv = bm.loops.layers.uv.active
    kd = KDTree(len(bm.verts))
    for v in bm.verts:
        kd.insert(v.co, v.index)
    kd.balance()
    vert_uv, vert_face = {}, {}
    for f in bm.faces:
        for loop in f.loops:
            vert_uv.setdefault(loop.vert.index, loop[uv].uv.copy())
            vert_face.setdefault(loop.vert.index, f)

    def density(centre):
        """UV length per world length on the surviving faces around centre."""
        num = den = 0.0
        for _, idx, _ in kd.find_n(centre, 40):
            f = vert_face.get(idx)
            if not f:
                continue
            for a, b in zip(f.loops, list(f.loops[1:]) + [f.loops[0]]):
                num += (a[uv].uv - b[uv].uv).length
                den += (a.vert.co - b.vert.co).length
        return num / den if den else 0.0

    pos = {}
    for e in bm.edges:
        for v in e.verts:
            pos.setdefault(weld_key(v.co), v.co.copy())
    links = {}
    for a, b in rim_keys:
        links.setdefault(a, set()).add(b)
        links.setdefault(b, set()).add(a)
    seen, loops = set(), []
    for start in links:
        if start in seen:
            continue
        comp, stack = [], [start]
        seen.add(start)
        while stack:
            k = stack.pop()
            comp.append(k)
            for n in links[k]:
                if n not in seen:
                    seen.add(n)
                    stack.append(n)
        loops.append(comp)
    near = {}  # surviving faces on each rim position: their normals say which way the patch must face
    for f in bm.faces:
        for v in f.verts:
            k = weld_key(v.co)
            if k in links:
                near.setdefault(k, []).append(f)
    cap = []
    for comp in loops:
        members = set(comp)
        out = Vector((0, 0, 0))
        for k in comp:
            for f in near.get(k, ()):
                out += f.normal
        out.normalize()
        made = {k: bm.verts.new(pos[k]) for k in comp}
        edges = [bm.edges.new((made[a], made[b])) for a, b in rim_keys if a in members and b in members]
        faces = [g for g in bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges)["geom"]
                 if isinstance(g, bmesh.types.BMFace)]
        centre = sum((pos[k] for k in comp), Vector()) / len(comp)
        # a flat fill reads as a sliced-off facet on a round haunch: grow interior vertices, relax them with the rim
        # fixed, then dome them out along the surface normal
        rim_verts = set(made.values())
        # two pokes then a beauty pass: subdivide_edges with grid fill on this fan destroyed the rim vertices (probe, 3 Dec)
        poked = bmesh.ops.poke(bm, faces=bmesh.ops.poke(bm, faces=faces)["faces"])["faces"]
        bmesh.ops.beautify_fill(bm, faces=poked, edges=list({e for f in poked for e in f.edges
                                                               if not (e.verts[0] in rim_verts and e.verts[1] in rim_verts)}))
        # the cap is its own island (its rim vertices are new), so a flood from the rim finds exactly its vertices
        island, frontier = set(rim_verts), list(rim_verts)
        while frontier:
            v = frontier.pop()
            for e in v.link_edges:
                o = e.other_vert(v)
                if o not in island:
                    island.add(o)
                    frontier.append(o)
        grown = island - rim_verts
        faces = list({f for v in island for f in v.link_faces})
        r = sum((pos[k] - centre).length for k in comp) / len(comp)
        for _ in range(30):
            new = {v: sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges) for v in grown}
            for v, c in new.items():
                v.co = c
        for v in grown:
            d = (v.co - centre) - out * (v.co - centre).dot(out)
            v.co += out * r * 0.3 * max(0.0, 1.0 - (d.length / r) ** 2)
        # one planar UV patch per cap, centred on the fur nearest the cap's middle: per-vertex nearest UVs straddled
        # several atlas islands across one triangle and drew streaks
        _, idx0, _ = kd.find(centre)
        uv0 = vert_uv.get(idx0)
        scale = density(centre) * 0.6  # a little under true density keeps the patch inside its island
        axis_u = out.orthogonal().normalized()
        axis_v = out.cross(axis_u)
        for f in faces:
            f.normal_update()
            if f.normal.dot(out) < 0:
                f.normal_flip()
            for loop in f.loops:
                d = loop.vert.co - centre
                if uv0 is not None:
                    loop[uv].uv = (uv0.x + d.dot(axis_u) * scale, uv0.y + d.dot(axis_v) * scale)
        print("RIM loop: %d edges, %d cap faces" % (len(edges), len(faces)))
        cap += faces
    return cap


CREST_Y = 0.18  # glTF y: crystal above this height over the back is crest, not flank or forearm armour


def base_color(obj):
    """The base-colour map as a numpy (h, w, 4) array, found through the link into the Principled BSDF."""
    import numpy as np
    nodes = obj.active_material.node_tree
    bsdf = next(n for n in nodes.nodes if n.type == "BSDF_PRINCIPLED")
    link = next(l for l in nodes.links if l.to_socket == bsdf.inputs["Base Color"])
    node = link.from_node
    while node.type != "TEX_IMAGE":
        node = node.inputs[0].links[0].from_node
    img = node.image
    px = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(img.size[1], img.size[0], 4)


def centre_tail(bm):
    """The kept tail leaves from the side of the +X hip and curls out sideways, so the beast reads lopsided. Phase 1's
    tail rises from the rump midline and curls in the side plane. Detach the kept tail at its root, swing it about the
    root so its run points straight back, and set its root into the rump on the midline, sunk by half its own radius
    so no seam shows. Both openings are capped later with the other rims."""
    kept = tail_faces(bm, -1)
    report(kept)
    count = {}
    for f in kept:
        for e in f.edges:
            k = edge_key(e)
            count[k] = count.get(k, 0) + 1
    root_keys = {p for k, n in count.items() if n == 1 for p in k}
    root = [Vector(k) / 1e5 for k in root_keys]
    R = sum(root, Vector()) / len(root)
    radius = max((p - R).length for p in root)
    body = set(bm.faces) - kept
    cut = bmesh.ops.split(bm, geom=list(kept), use_only_faces=False)
    tail = {g for g in cut["geom"] if isinstance(g, bmesh.types.BMVert)}
    away = sum(((v.co - R) for v in tail), Vector()) / len(tail)
    turn = math.atan2(away.x, away.y)  # Blender +Y is glTF -Z, straight back from the rump
    rot = Matrix.Rotation(turn, 3, "Z")
    band = [v.co for f in body for v in f.verts if abs(v.co.x) < 0.03 and abs(v.co.z - R.z) < 0.05]
    target = Vector((0.0, max(c.y for c in band) - radius * 0.5, R.z))
    for v in tail:
        v.co = rot @ (v.co - R) + target
    print("CENTRE root (%.3f,%.3f,%.3f) radius %.3f turned %.1f deg to (%.3f,%.3f,%.3f), %d verts" % (
        *R, radius, math.degrees(turn), *target, len(tail)))


def crest_pieces(obj, bm, tail):
    """Connected pieces of red crystal standing above the back (outside the removed tail), largest first."""
    tex = base_color(obj)
    h, w = tex.shape[:2]
    uv = bm.loops.layers.uv.active

    def red(f):
        u = sum(l[uv].uv.x for l in f.loops) / 3
        v = sum(l[uv].uv.y for l in f.loops) / 3
        r, g, b, _ = tex[min(h - 1, max(0, int(v * h))), min(w - 1, max(0, int(u * w)))]
        return r > 0.35 and r > 1.8 * g and r > 1.8 * b

    pick = {f for f in bm.faces if f not in tail and gltf(f.calc_center_median())[1] > CREST_Y and red(f)}
    by_key = {}
    for f in pick:
        for v in f.verts:
            by_key.setdefault(weld_key(v.co), []).append(f)
    seen, pieces = set(), []
    for f in pick:
        if f in seen:
            continue
        comp, stack = [], [f]
        seen.add(f)
        while stack:
            g = stack.pop()
            comp.append(g)
            for v in g.verts:
                for n in by_key[weld_key(v.co)]:
                    if n not in seen:
                        seen.add(n)
                        stack.append(n)
        pieces.append(comp)
    pieces.sort(key=len, reverse=True)
    print("CREST faces %d in %d pieces" % (len(pick), len(pieces)))
    return pieces


def hip_spikes(pieces):
    """The paired spikes on the haunches, behind the crest sail: from the side they read as a fourth dorsal spine, where
    the brief has exactly three (tall forward, medium middle, smaller rear), and the sail already carries those three."""
    out = []
    for comp in pieces:
        pts = [gltf(v.co) for f in comp for v in f.verts]
        cx = sum(p[0] for p in pts) / len(pts)
        cz = sum(p[2] for p in pts) / len(pts)
        if 0.14 < abs(cx) < 0.25 and -0.45 < cz < -0.23:
            out.append(comp)
    print("HIP spikes %d, faces %d" % (len(out), sum(len(c) for c in out)))
    return out


def crest_survey(obj, bm, tail):
    """Read-only: list every connected piece of red crystal standing above the back, and paint each a colour by rank."""
    import colorsys
    pieces = crest_pieces(obj, bm, tail)
    for i, comp in enumerate(pieces[:40]):
        pts = [gltf(v.co) for f in comp for v in f.verts]
        lo = [min(p[k] for p in pts) for k in range(3)]
        hi = [max(p[k] for p in pts) for k in range(3)]
        top = max(pts, key=lambda p: p[1])
        print("PIECE %2d faces %6d  x[%+.3f,%+.3f] y[%+.3f,%+.3f] z[%+.3f,%+.3f]  tip (%+.3f,%+.3f,%+.3f)" % (
            i, len(comp), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2], *top))
    for i, comp in enumerate(pieces[:12]):
        m = bpy.data.materials.new("piece%d" % i)
        m.use_nodes = True
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*colorsys.hsv_to_rgb(i / 12, 0.9, 0.95), 1)
        obj.data.materials.append(m)
        slot = len(obj.data.materials) - 1
        for f in comp:
            f.material_index = slot
    bm.to_mesh(obj.data)
    render("crest")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    faces = tail_faces(bm)
    report(faces)
    if MODE == "preview":
        mark = bpy.data.materials.new("Selected")
        mark.use_nodes = True
        bsdf = next(n for n in mark.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (0.1, 0.9, 0.2, 1)
        obj.data.materials.append(mark)
        slot = len(obj.data.materials) - 1
        for f in faces:
            f.material_index = slot
        bm.to_mesh(obj.data)
        render("preview")
        return
    if MODE == "crest":
        crest_survey(obj, bm, faces)
        return
    if MODE != "tail":
        raise SystemExit("unknown mode " + MODE)
    for comp in hip_spikes(crest_pieces(obj, bm, faces)):
        faces |= set(comp)
    already_open = open_keys(bm)
    print("OPEN in source", len(already_open))
    doomed_verts = {v for f in faces for v in f.verts}
    bmesh.ops.delete(bm, geom=list(faces), context="FACES_ONLY")
    loose = [v for v in doomed_verts if v.is_valid and not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    wire = [e for e in bm.edges if not e.link_faces]
    bmesh.ops.delete(bm, geom=wire, context="EDGES")
    centre_tail(bm)
    rim = open_keys(bm) - already_open
    print("RIM edges", len(rim))
    bm.verts.index_update()
    cap = close_root(bm, rim)
    print("CAP faces", len(cap), "OPEN welded edges left", len(open_keys(bm) - already_open))
    bm.to_mesh(obj.data)
    obj.data.update()
    print("TRIS", sum(len(p.vertices) - 2 for p in obj.data.polygons))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "Venerable-Baize-Phase-2-Crimson-OneTail.glb"), export_format="GLB")
    render("onetail")


main()
print("DONE", MODE)
