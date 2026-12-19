"""Run before another script (blender -b RIG.blend --python swap_tex.py --python X.py): points every material's Base Color
image at $JAW_DIFFUSE (the live lifted diffuse, or its mouth-darkened copy) so proof renders show the skin that ships."""
import os
import bpy
p = os.environ.get("JAW_DIFFUSE")
if p:
    img = bpy.data.images.load(p, check_existing=True)
    n = 0
    for m in bpy.data.materials:
        if not m.use_nodes: continue
        b = next((x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
        l = b and b.inputs["Base Color"].links
        if l and l[0].from_node.type == "TEX_IMAGE":
            l[0].from_node.image = img; n += 1
    print("SWAP_TEX %d materials -> %s" % (n, p))
