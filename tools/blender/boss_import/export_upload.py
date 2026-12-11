"""Upload files for a rigged boss: one geometry-only GLB holding every chunk on its one skeleton, and its maps as PNGs.

    Blender -b RIG.blend --factory-startup --python tools/blender/boss_import/export_upload.py -- OUTDIR STEM

Open Cloud takes a Model file of at most 20 MB. With the 2048 maps embedded a GLB holds only a few chunks, so the model
goes up without materials and the maps go up once as Images (the Baize phase 2 recipe, HANDOFF.md "bone-clip spike").
Writes OUTDIR/STEM_Rig_Geo.glb, T_STEM_diffuse.png, T_STEM_normal.png and T_STEM_roughness.png (the green channel of
glTF's packed metallic-roughness map), and prints the GLB's size so a file over the limit is caught before uploading.
"""
import os
import sys

import bmesh
import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, STEM = os.path.abspath(argv[0]), argv[1]
os.makedirs(OUT, exist_ok=True)
LIMIT = 20 * 1024 * 1024

bones = {b.name for o in bpy.data.objects if o.type == "ARMATURE" for b in o.data.bones}
for o in (o for o in bpy.data.objects if o.type == "MESH"):
    bm = bmesh.new(); bm.from_mesh(o.data)  # faceless leftovers (the Titan split's chunk 00 holds 329k) export nothing but
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")  # would add a neutral_bone joint
    bm.to_mesh(o.data); bm.free()
    gi = {g.index for g in o.vertex_groups if g.name in bones}
    bare = sum(1 for v in o.data.vertices if not any(g.group in gi and g.weight > 0 for g in v.groups))
    if bare:  # glTF would park these on a neutral_bone outside the skeleton, and no clip would move them (Hester P1, 11 Dec)
        raise RuntimeError("%s has %d vertices with no bone weight; not exporting" % (o.name, bare))

bpy.ops.object.select_all(action="DESELECT")
for o in bpy.data.objects:
    if o.type in ("ARMATURE", "MESH"):
        o.select_set(True)
bpy.context.view_layer.objects.active = next(o for o in bpy.data.objects if o.type == "ARMATURE")
glb = os.path.join(OUT, "%s_Rig_Geo.glb" % STEM)
bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True, export_skins=True,
                          export_animations=False, export_materials="NONE")
size = os.path.getsize(glb)
print("EXPORT %s %.1f MB %s" % (os.path.basename(glb), size / 2 ** 20, "OK" if size <= LIMIT else "OVER THE 20 MB LIMIT"))

mesh = next(o for o in bpy.data.objects if o.type == "MESH")
nodes = mesh.data.materials[0].node_tree.nodes
bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")


def source(socket):
    """The image feeding a BSDF input, through a normal-map or separate-colour node if there is one."""
    link = socket.links[0] if socket.links else None
    while link:
        node = link.from_node
        if node.type == "TEX_IMAGE":
            return node.image
        ins = [i for i in node.inputs if i.links]
        link = ins[0].links[0] if ins else None
    return None


def write(img, name, channel=None):
    w, h = img.size
    px = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(px)
    if channel is not None:
        px = px.reshape(-1, 4)
        px[:, 0] = px[:, 1] = px[:, 2] = px[:, channel]
        px[:, 3] = 1
        px = px.ravel()
    out = bpy.data.images.new(name, w, h, alpha=False, float_buffer=False)
    out.colorspace_settings.name = img.colorspace_settings.name
    out.pixels.foreach_set(px)
    out.filepath_raw = os.path.join(OUT, name + ".png")
    out.file_format = "PNG"
    out.save()
    print("MAP", name, w, h, img.colorspace_settings.name)


write(source(bsdf.inputs["Base Color"]), "T_%s_diffuse" % STEM)
write(source(bsdf.inputs["Normal"]), "T_%s_normal" % STEM)
write(source(bsdf.inputs["Roughness"]), "T_%s_roughness" % STEM, channel=1)
print("DONE upload files ->", OUT)
