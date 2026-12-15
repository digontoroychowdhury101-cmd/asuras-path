"""Re-render a road stop's review views from its exported upload GLB, not from the built scene, so the sheet shows exactly what
would upload (orchestrator, 15 Dec).

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b -P tools/blender/aqueduct/render_export.py -- toll_fort
  ... -- rim_shrine

It exec's the piece script's definitions (its site, helpers and vignette), imports assets/source/aqueduct/upload/<piece>.glb into a
fresh scene with the materials the GLB carries, and shoots the same views over the same site ground.
"""
import sys
from pathlib import Path

FAM = sys.argv[sys.argv.index("--") + 1]
_src = (Path(__file__).resolve().parent / f"{FAM}.py").read_text(encoding="utf-8")
exec(compile(_src.split("\nprep()\n")[0], f"{FAM}.py", "exec"), globals())  # definitions only, not its build

prep()
render_setup()
before = set(bpy.data.objects)
glb = UP / f"{NAME}.glb"
bpy.ops.import_scene.gltf(filepath=str(glb))
objs = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
for o in objs:  # bake the import's object transforms into the meshes, so put() places them as the build did
    o.data.transform(o.matrix_world)
    o.parent = None
    o.matrix_world = Matrix.Identity(4)
    o.hide_render = True
PIECES[NAME] = objs
mins = [min(Vector(c)[i] for o in objs for c in o.bound_box) for i in range(3)]
maxs = [max(Vector(c)[i] for o in objs for c in o.bound_box) for i in range(3)]
for o in objs:
    o.data.calc_loop_triangles()
print("EXPORT_RENDER", NAME, glb.name, "meshes", len(objs), "tris", sum(len(o.data.loop_triangles) for o in objs),
      "min", [round(v, 2) for v in mins], "max", [round(v, 2) for v in maxs], flush=True)
(vignette_fort if FAM == "toll_fort" else vignette_shrine)()
print("EXPORT_RENDER_DONE", NAME, flush=True)
