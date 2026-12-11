"""export_upload.py's weight guard: faceless leftover vertices are stripped (glTF would park them on a neutral_bone
joint), while a vertex on a face with no bone weight still stops the export. Builds two tiny rigs in Blender and exports
them. Skips when Blender is not installed (set BLENDER to its path)."""
import json, os, struct, subprocess, sys, tempfile

BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe")
EXPORT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "blender", "boss_import", "export_upload.py")
BUILD = r'''
import bpy, sys
bare = sys.argv[-1] == "bare"
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
arm = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig")); bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
for name, y in (("Hips", 0), ("Spine", 1)):
    b = arm.data.edit_bones.new(name); b.head = (0, 0, y); b.tail = (0, 0, y + 1)
bpy.ops.object.mode_set(mode="OBJECT")
verts = [(0, 0, 0), (1, 0, 0), (0, 0, 1), (1, 0, 1)] + [(5 + i, 0, 0) for i in range(40)]  # 40 faceless leftovers
me = bpy.data.meshes.new("Body"); me.from_pydata(verts, [], [(0, 1, 3, 2)]); ob = bpy.data.objects.new("Body", me)
bpy.context.scene.collection.objects.link(ob); ob.parent = arm; ob.modifiers.new("Arm", "ARMATURE").object = arm
g = ob.vertex_groups.new(name="Hips"); g.add([0, 1] if bare else [0, 1, 2, 3], 1.0, "REPLACE")  # bare: vertices 2, 3 on the face unweighted
mat = bpy.data.materials.new("M"); mat.use_nodes = True; me.materials.append(mat)
nt = mat.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
img = bpy.data.images.new("T", 4, 4)
for sock in ("Base Color", "Roughness"):
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = img; nt.links.new(t.outputs[0], bsdf.inputs[sock])
nm = nt.nodes.new("ShaderNodeNormalMap"); t = nt.nodes.new("ShaderNodeTexImage"); t.image = img
nt.links.new(t.outputs[0], nm.inputs["Color"]); nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[-2])
'''


def joints(glb):
    with open(glb, "rb") as f:
        f.read(12); n, _ = struct.unpack("<II", f.read(8)); js = json.loads(f.read(n))
    return [js["nodes"][j]["name"] for j in js["skins"][0]["joints"]]


def run(tmp, case):
    blend = os.path.join(tmp, case + ".blend"); src = os.path.join(tmp, "build.py")
    open(src, "w").write(BUILD)
    subprocess.run([BLENDER, "-b", "--factory-startup", "--python", src, "--", blend, case], capture_output=True)
    assert os.path.exists(blend), "test rig build failed"
    out = os.path.join(tmp, case)
    p = subprocess.run([BLENDER, "-b", blend, "--factory-startup", "--python", EXPORT, "--", out, "T"], capture_output=True, text=True)
    return p.returncode, p.stdout + p.stderr, os.path.join(out, "T_Rig_Geo.glb")


if not os.path.exists(BLENDER):
    print("SKIP test_export_upload_guard: no Blender at", BLENDER); sys.exit(0)
with tempfile.TemporaryDirectory() as tmp:
    code, log, glb = run(tmp, "faceless")
    assert code == 0 and os.path.exists(glb), "faceless leftovers should export:\n" + log[-2000:]
    assert sorted(joints(glb)) == ["Hips", "Spine"], "expected the rig's two joints, got %s" % joints(glb)
    code, log, glb = run(tmp, "bare")
    assert "2 vertices with no bone weight" in log and not os.path.exists(glb), "an unweighted vertex on a face must stop the export:\n" + log[-2000:]
print("test_export_upload_guard: faceless leftovers stripped (2 joints, no neutral_bone); unweighted face vertex refused")
