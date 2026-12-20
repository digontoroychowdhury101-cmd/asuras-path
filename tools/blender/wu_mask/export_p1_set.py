"""Hester (Sovereign Wu) phase 1 upload set, written to a scratch folder (orchestrator, 20 Dec: the proof rounds are over).

The rebuilt pieces (crown 1 and the fan from build_regalia.py, mask A and its cords from build_masks.py, the stone bead
strands from bead_stone.py) are proof builds: their carving is geometry and their finish is procedural. Two runs make the
upload set, both on the P1 rig blend after the cut-skin swap (swap_glb.py, WU_GLB = the cut-skin rig glb) and the builders (WU_CROWN=1,
mask A, WU_MASK_ONLY=1):

    WU_LOD=proof blender -b RIG --python swap_glb.py --python bead_stone.py --python build_regalia.py \
        --python build_masks.py --python export_p1_set.py -- SET A p1 high
    WU_LOD=game  (the same scripts) ... --python export_p1_set.py -- SET A p1 game

"high" saves the proof pieces, modifiers applied, to SET/high.blend. "game" rebuilds them on the game grid (the rim's
scrolls and the mask's fine relief are left to the maps), joins them into two groups (Regalia: crown and fan; Mask: mask,
cords and beads), lays one atlas per group and bakes the proof pieces onto it: colour, roughness and metalness through an
emission pass, the normal from the proof surface with its bump. Each group is cut into sub-meshes under BUDGET triangles
(the beads keep their own, SM_SovereignWuPhase1_Beads), skinned rigidly (fan to Collar, the rest to Head, the beads as
bead_stone weighted them) and exported with the rig's chunks as one geometry-only glb, as export_upload.py does.
SET then holds SovereignWuP1_Rig_Geo.glb, the unchanged body maps T_SovereignWuP1_* and the new
T_SovereignWuP1{Regalia,Mask}_{diffuse,normal,roughness,metalness}.png at 2048. Prints SET lines with every count.
"""
import math
import os
import re
import shutil
import sys

import bmesh
import bpy
from mathutils import Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, MODE = os.path.abspath(argv[0]), argv[3]
os.makedirs(OUT, exist_ok=True)
HIGH = os.path.join(OUT, "high.blend")
BODY_MAPS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "work", "boss_import", "wu", "upload_p1_fix")
CHUNK = re.compile(r"SM_SovereignWuPhase1_\d+$")
BEADS = "SM_SovereignWuPhase1_Beads"
BUDGET, SIZE, LIMIT = 17500, 2048, 20 * 1024 * 1024
sc = bpy.context.scene


def group(name):
    return "Regalia" if name.startswith(("SM_Crown_", "SM_Fan_")) else "Mask"


def bone(name):
    return "Collar" if name.startswith("SM_Fan_") else "Head"   # the old fan's faces were Collar's, the crown's Head's


def tris(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def as_mesh(o, prefix):
    """A plain mesh copy of o in world space, modifiers and curve bevels applied, attributes kept."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    me.transform(o.matrix_world)
    me.name = prefix + o.name
    ob = bpy.data.objects.new(prefix + o.name, me)
    ob["src"] = o.name
    return ob


pieces = [o for o in sc.objects if o.type in ("MESH", "CURVE") and (o.name.startswith(("SM_Crown_", "SM_Fan_", "SM_WuMask"))
                                                                   or o.name == BEADS)]
assert any(o.name == BEADS for o in pieces) and any(o.name.startswith("SM_Crown_Rim") for o in pieces), "builders did not run"
print("SET", MODE, "pieces", len(pieces), {g: sum(group(o.name) == g for o in pieces) for g in ("Regalia", "Mask")})

if MODE == "high":
    his = [as_mesh(o, "HI_") for o in pieces]
    bpy.data.libraries.write(HIGH, set(his), fake_user=True)
    print("SET high saved", len(his), "objects", sum(tris(h.data) for h in his), "tris ->", HIGH)
    sys.exit(0)

# ------------------------------------------------------------------------------------------------------------ game mode
assert MODE == "game" and os.environ.get("WU_LOD") == "game", "game mode needs WU_LOD=game builders"
chunks = sorted((o for o in sc.objects if o.type == "MESH" and CHUNK.match(o.name)), key=lambda o: o.name)
arm = chunks[0].parent
assert arm and arm.type == "ARMATURE" and all(c.parent == arm for c in chunks), "chunks are not on one armature"
amod = next(m for m in chunks[0].modifiers if m.type == "ARMATURE")
with bpy.data.libraries.load(HIGH) as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith("HI_")]
high = {"Regalia": [], "Mask": []}
for h in dst.objects:
    sc.collection.objects.link(h)
    high[group(h["src"])].append(h)
print("SET high loaded", {g: (len(v), sum(tris(h.data) for h in v)) for g, v in high.items()})


def low_group(g):
    """The group's game pieces joined into one world-space mesh; face attribute 'piece' records each source."""
    parts, names = [], []
    for o in (o for o in pieces if group(o.name) == g):
        if o.name == BEADS:   # skinned already: keeps its weights; the armature modifier is dropped (rest pose)
            p = o.copy(); p.data = o.data.copy(); p.modifiers.clear(); p.parent = None
            p.data.transform(o.matrix_world); p.matrix_world = Matrix.Identity(4)
        else:
            p = as_mesh(o, "LO_")
            vg = p.vertex_groups.new(name=bone(o.name))
            vg.add(range(len(p.data.vertices)), 1.0, "REPLACE")
        sc.collection.objects.link(p)
        a = p.data.attributes.new("piece", "INT", "FACE")
        a.data.foreach_set("value", [len(names)] * len(p.data.polygons))
        parts.append(p); names.append(o.name)
    low = bpy.data.objects.new("LOW_" + g, bpy.data.meshes.new("LOW_" + g))
    sc.collection.objects.link(low)
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.join()
    bm = bmesh.new(); bm.from_mesh(low.data)
    n0 = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    zero = sum(1 for f in bm.faces if f.calc_area() < 1e-12)
    bm.to_mesh(low.data); bm.free()
    print("SET low", g, "pieces", len(names), "tris", tris(low.data), "merged verts", n0 - len(low.data.vertices), "zero-area faces", zero)
    return low, names


def atlas(low):
    for uv in list(low.data.uv_layers):
        low.data.uv_layers.remove(uv)
    low.data.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003)
    bpy.ops.uv.pack_islands(rotate=True, margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    # hard edges only where the UVs already split: the glb splits a vertex at every sharp edge too, and the flat-shaded
    # relief and boxes doubled Regalia_1 and Mask_2 (glb 58 KB under 20 MiB). The normal bake below absorbs the shading.
    if low.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bm = bmesh.new(); bm.from_mesh(low.data); uv = bm.loops.layers.uv.active
    for e in bm.edges:
        if len(e.link_faces) == 2:
            fa, fb = e.link_faces
            e.smooth = all((next(l[uv].uv for l in fa.loops if l.vert == v) - next(l[uv].uv for l in fb.loops if l.vert == v)).length < 1e-6
                           for v in e.verts)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(low.data); bm.free()


def surface_output(m):
    out = next(n for n in m.node_tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
    return out, (out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None)


ORIG = {}


def reroute(mats, what):
    """Feed each material's BSDF input `what` straight to its output as emission; what=None puts the shaders back."""
    for m in mats:
        nt = m.node_tree
        out = surface_output(m)[0]
        for n in [n for n in nt.nodes if n.name.startswith("_bake_emit")]:
            nt.nodes.remove(n)
        if what is None:
            if ORIG[m.name] is not None:
                nt.links.new(ORIG[m.name], out.inputs["Surface"])
            continue
        b = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        e = nt.nodes.new("ShaderNodeEmission"); e.name = "_bake_emit"
        e.inputs["Strength"].default_value = 1.0
        if b is None:
            e.inputs["Color"].default_value = (0, 0, 0, 1)
            print("SET WARNING no BSDF in", m.name)
        elif b.inputs[what].links:
            nt.links.new(b.inputs[what].links[0].from_socket, e.inputs["Color"])
        else:
            v = b.inputs[what].default_value
            e.inputs["Color"].default_value = tuple(v)[:3] + (1,) if hasattr(v, "__len__") else (v, v, v, 1)
        nt.links.new(e.outputs["Emission"], out.inputs["Surface"])


MAPS = {"diffuse": ("Base Color", "sRGB"), "roughness": ("Roughness", "Non-Color"), "metalness": ("Metallic", "Non-Color"),
        "normal": (None, "Non-Color")}


def bake(g, low):
    his = high[g]
    mats = {m for h in his for m in h.data.materials if m}
    for m in mats:
        ORIG[m.name] = surface_output(m)[1]
    target = bpy.data.materials.new("MAT_Bake_" + g); target.use_nodes = True
    node = target.node_tree.nodes.new("ShaderNodeTexImage")
    target.node_tree.nodes.active = node
    low.data.materials.clear(); low.data.materials.append(target)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    bk = sc.render.bake
    bk.use_selected_to_active, bk.cage_extrusion, bk.max_ray_distance = True, 0.0025, 0.006
    bk.margin, bk.use_clear = 16, True
    bpy.ops.object.select_all(action="DESELECT")
    for h in his:
        h.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    files = {}
    for key, (inp, cs) in MAPS.items():
        img = bpy.data.images.new("T_SovereignWuP1%s_%s" % (g, key), SIZE, SIZE, alpha=False)
        img.colorspace_settings.name = cs
        img.generated_color = (0.5, 0.5, 1.0, 1) if key == "normal" else (0, 0, 0, 1)
        node.image = img
        reroute(mats, inp)
        bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT") if inp is None else bpy.ops.object.bake(type="EMIT")
        f = os.path.join(OUT, img.name + ".png")
        img.filepath_raw, img.file_format = f, "PNG"
        img.save()
        files[key] = f
        print("SET baked", os.path.basename(f))
    reroute(mats, None)
    return files


def split(g, low, names):
    """Bins of whole pieces under BUDGET triangles; the beads keep a sub-mesh of their own."""
    per = [0] * len(names)
    pa = low.data.attributes["piece"].data
    for p in low.data.polygons:
        per[pa[p.index].value] += len(p.vertices) - 2
    big = [(names[i], t) for i, t in enumerate(per) if t > BUDGET]
    assert not big, "a single piece is over budget: %s" % big
    bins = [(BEADS, [names.index(BEADS)])] if BEADS in names else []
    first, loads = len(bins), []
    for i in sorted((i for i in range(len(names)) if names[i] != BEADS), key=lambda i: -per[i]):
        k = next((k for k, t in enumerate(loads) if t + per[i] <= BUDGET), None)
        if k is None:
            loads.append(0); bins.append(("SM_SovereignWuPhase1_%s_%d" % (g, len(loads)), []))
            k = len(loads) - 1
        loads[k] += per[i]
        bins[first + k][1].append(i)
    subs = []
    for name, keep in bins:
        keep = set(keep)
        me = low.data.copy(); me.name = name
        bm = bmesh.new(); bm.from_mesh(me)
        lay = bm.faces.layers.int["piece"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[lay] not in keep], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(me); bm.free()
        drop = [a.name for a in me.attributes if a.name in ("piece", "Relief", "paint", "BeadRand")
                or a.data_type in ("FLOAT_COLOR", "BYTE_COLOR")]
        for a in drop:   # the maps carry these now; left in, the glb would grow colour channels
            me.attributes.remove(me.attributes[a])
        me.transform(chunks[0].matrix_world.inverted())
        ob = low.copy(); ob.data = me; ob.name = name
        ob.modifiers.clear()
        sc.collection.objects.link(ob)
        ob.parent = arm
        ob.matrix_world = chunks[0].matrix_world
        md = ob.modifiers.new("Armature", "ARMATURE"); md.object = arm
        md.use_vertex_groups, md.use_bone_envelopes = amod.use_vertex_groups, amod.use_bone_envelopes
        subs.append(ob)
    return subs


def check(ob):
    """Every vertex on a bone, at most four influences, nothing on the root; loose parts counted."""
    names = {g.index: g.name for g in ob.vertex_groups}
    bones = {b.name for b in arm.data.bones}
    bare = sum(1 for v in ob.data.vertices if not any(names.get(x.group) in bones and x.weight > 0 for x in v.groups))
    most = max((sum(1 for x in v.groups if x.weight > 0) for v in ob.data.vertices), default=0)
    root = sum(1 for v in ob.data.vertices for x in v.groups if names.get(x.group) == "Root" and x.weight > 0)
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.verts.ensure_lookup_table()
    seen, loose = set(), 0
    for v in bm.verts:
        if v.index in seen:
            continue
        loose += 1
        st = [v]
        while st:
            w = st.pop()
            if w.index not in seen:
                seen.add(w.index)
                st.extend(e.other_vert(w) for e in w.link_edges)
    bm.free()
    print("SET sub %-34s tris %6d verts %6d loose parts %4d max influences %d" % (ob.name, tris(ob.data), len(ob.data.vertices), loose, most))
    assert bare == 0 and most <= 4 and root == 0, (ob.name, bare, most, root)


def cap(g, low, most=16, span=0.01):
    """Fill every small open end (tube, cord and bead-neck ends: at most `most` rim vertices, under `span` across) with one
    face. The rim's own UVs, material and piece go on it, so the bake is unaffected and the glb gains no vertex. The crown
    band's two 70-vertex rims stay open: the closed core fills them from inside."""
    bm = bmesh.new(); bm.from_mesh(low.data)
    uv, pc = bm.loops.layers.uv.active, bm.faces.layers.int["piece"]
    rims, seen = [], set()
    for e in bm.edges:
        if not e.is_boundary or e in seen:
            continue
        rim, st = [], [e]
        while st:
            x = st.pop()
            if x in seen:
                continue
            seen.add(x); rim.append(x)
            st += [y for v in x.verts for y in v.link_edges if y.is_boundary and y not in seen]
        co = [v.co for x in rim for v in x.verts]
        ext = max(max(c[i] for c in co) - min(c[i] for c in co) for i in range(3))
        if len(rim) <= most and ext < span:
            rims.append(rim)
    made = bmesh.ops.holes_fill(bm, edges=[x for r in rims for x in r], sides=0)["faces"]
    for f in made:
        near = next(x.face for x in f.loops[0].vert.link_loops if x.face is not f)
        f.material_index, f[pc], f.smooth = near.material_index, near[pc], True
        for l in f.loops:
            l[uv].uv = next(x for x in l.vert.link_loops if x.face is not f and x.face not in made)[uv].uv
    bm.to_mesh(low.data); bm.free()
    print("SET cap", g, "rims", len(rims), "faces", len(made))
    assert len(made) == len(rims), (len(made), len(rims))


subs = []
for g in ("Regalia", "Mask"):
    low, names = low_group(g)
    atlas(low)
    bake(g, low)
    cap(g, low)
    subs += split(g, low, names)
    bpy.data.objects.remove(low)
for o in high["Regalia"] + high["Mask"] + pieces:
    bpy.data.objects.remove(o)
for o in subs:   # the source pieces held these names while the subs were made
    o.name = o.data.name = o.name.split(".")[0]
for o in chunks:   # the cut chunks as bead_stone and build_regalia left them
    print("SET chunk %-34s tris %6d" % (o.name, tris(o.data)))
for o in subs:
    check(o)
dropped = {}
for o in chunks + subs:   # cleanup: vertices with no face
    bm = bmesh.new(); bm.from_mesh(o.data)
    lone = [v for v in bm.verts if not v.link_faces]
    if lone:
        bmesh.ops.delete(bm, geom=lone, context="VERTS"); bm.to_mesh(o.data); dropped[o.name] = len(lone)
    bm.free()
print("SET loose verts dropped", dropped)
if "neutral_bone" in arm.data.bones:   # the cut-skin glb's importer bone: no vertex carries it, so it would ship as a stray joint
    for o in chunks + subs:
        vg = o.vertex_groups.get("neutral_bone")
        if vg:
            assert not any(g.group == vg.index and g.weight > 0 for v in o.data.vertices for g in v.groups), o.name
            o.vertex_groups.remove(vg)
    bpy.ops.object.select_all(action="DESELECT"); arm.hide_set(False); arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT"); arm.data.edit_bones.remove(arm.data.edit_bones["neutral_bone"]); bpy.ops.object.mode_set(mode="OBJECT")
print("SET bones", len(arm.data.bones))

bpy.ops.object.select_all(action="DESELECT")
for o in [arm] + chunks + subs:
    o.select_set(True)
bpy.context.view_layer.objects.active = arm
glb = os.path.join(OUT, "SovereignWuP1_Rig_Geo.glb")
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True, export_skins=True,
                          export_animations=False, export_materials="NONE")
size = os.path.getsize(glb)
# Open Cloud's 20 MB is MiB: the P2 rig went up at 20,233,764 bytes (5 Dec). Keep half a MiB clear of it.
print("SET export %s %d bytes, %.2f MiB, %s (%.2f MiB under the limit); meshes %d, tris %d" % (
    os.path.basename(glb), size, size / 2 ** 20, "OK" if size <= LIMIT - 2 ** 19 else "NO HEADROOM", (LIMIT - size) / 2 ** 20,
    len(chunks) + len(subs), sum(tris(o.data) for o in chunks + subs)))
for f in ("diffuse", "normal", "roughness"):   # the body atlas is unchanged: the chunks keep their UVs
    shutil.copy(os.path.join(BODY_MAPS, "T_SovereignWuP1_%s.png" % f), OUT)
print("SET done", sorted(os.listdir(OUT)))
