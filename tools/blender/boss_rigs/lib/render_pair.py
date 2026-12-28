"""Draw the posed old and new files from shots.py in Blender, same light and camera.
blender -b --factory-startup --python render_pair.py -- SHOTS_DIR TAG live|new MAPS.json OUT_DIR [shot names]
MAPS.json: {"live": {"": {d, n, r[, m, e]}}, "new": {"": {...}, "Tongue": {...}}}; the longest key found in a piece's name wins
abspath: on the cloud a path of this PC only leads somewhere from the working folder, and Blender does not look there by itself"""
import bpy, json, math, os, sys, numpy as np
from mathutils import Matrix, Vector
D, TAG, WHICH, MAPS, OUT = sys.argv[sys.argv.index("--") + 1:][:5]; only = sys.argv[sys.argv.index("--") + 6:]; court = "light=frostmere2" in only; only = [o for o in only if not o.startswith("light=")]; os.makedirs(OUT, exist_ok=True); J = json.load(open(os.path.join(D, TAG + ".json"))); Q = np.load(os.path.join(D, "%s_%s.npz" % (TAG, WHICH))); sets = json.load(open(MAPS))[WHICH]; keys = sorted(sets, key=len)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
sc = bpy.context.scene
def mat(name, maps):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs["Metallic"].default_value = 0
    def img(p, data): n = t.nodes.new("ShaderNodeTexImage"); n.image = bpy.data.images.load(os.path.abspath(p)); n.image.colorspace_settings.name = "Non-Color" if data else "sRGB"; return n.outputs[0]
    t.links.new(img(maps["d"], False), b.inputs["Base Color"]); t.links.new(img(maps["r"], True), b.inputs["Roughness"]); nm = t.nodes.new("ShaderNodeNormalMap"); t.links.new(img(maps["n"], True), nm.inputs["Color"]); t.links.new(nm.outputs[0], b.inputs["Normal"])
    if "g" in maps: t.links.new(img(maps["g"], False), b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = maps.get("gs", 1.2)
    if "m" in maps: t.links.new(img(maps["m"], True), b.inputs["Metallic"])
    return m
T, UV = Q["T"], Q["UV"]; me = bpy.data.meshes.new("boss"); me.vertices.add(len(Q["P0"])); me.loops.add(3 * len(T)); me.polygons.add(len(T)); me.loops.foreach_set("vertex_index", T.reshape(-1).astype(np.int32)); me.polygons.foreach_set("loop_start", np.arange(0, 3 * len(T), 3, dtype=np.int32)); me.polygons.foreach_set("use_smooth", np.ones(len(T), bool))
uv = UV[T.reshape(-1)].copy(); uv[:, 1] = 1 - uv[:, 1]; me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.reshape(-1).astype(np.float32)); [me.materials.append(mat("m_" + k, sets[k])) for k in keys]; parts, back = np.unique(Q["part"], return_inverse=True); own = np.array([max(i for i, k in enumerate(keys) if k in str(p)) for p in parts], np.int32); me.polygons.foreach_set("material_index", own[back]); me.update(calc_edges=True); ob = bpy.data.objects.new("boss", me); sc.collection.objects.link(ob); assert len(me.polygons) == len(T)
for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try: sc.render.engine = e; break
    except TypeError: pass
sc.render.resolution_x, sc.render.resolution_y = 960, 720; sc.eevee.taa_render_samples = 32; sc.view_settings.view_transform = "Standard"; w = bpy.data.worlds.new("w"); w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.36, .40, .47, 1); bg.inputs[1].default_value = .75; 
if court:   # the sky he is lit by, and a darker one behind him so the picture is not a pink wall
    t = w.node_tree; bg.inputs[0].default_value, bg.inputs[1].default_value = (.50, .385, .445, 1), .85; b2 = t.nodes.new("ShaderNodeBackground"); b2.inputs[0].default_value = (.085, .085, .105, 1); lp, mx = t.nodes.new("ShaderNodeLightPath"), t.nodes.new("ShaderNodeMixShader"); t.links.new(lp.outputs["Is Camera Ray"], mx.inputs[0]); t.links.new(bg.outputs[0], mx.inputs[1]); t.links.new(b2.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], next(n for n in t.nodes if n.type == "OUTPUT_WORLD").inputs[0])
sc.world = w
# frostmere2: his own court in his second form, EnvironmentProfiles.luau: noon sun over snow, sky and sun turned halfway to its crimson (201, 152, 177) and (255, 205, 220), since the settings tint the light and are not its colour, a brazier low from one side
for rot, en, col in (((30, 0, 34), 3.0, (1, .84, .88)), ((80, 0, -110), .8, (1, .43, .16)), ((112, 0, 168), .8, (.60, .46, .53))) if court else (((48, 0, 32), 3.6, (1, .95, .88)), ((68, 0, -75), 1.1, (.75, .84, 1)), ((115, 0, 168), 1.7, (.85, .92, 1))): l = bpy.data.lights.new("sun", "SUN"); l.energy, l.color = en, col; o = bpy.data.objects.new("sun", l); o.rotation_euler = [math.radians(a) for a in rot]; sc.collection.objects.link(o)
gm = bpy.data.materials.new("ground"); gm.use_nodes = True; next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs[0].default_value = (.20, .21, .23, 1); bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, J["floor"])); ground = bpy.context.object; ground.data.materials.append(gm)
def lay_court():   # what lies round him in the still beside the sister (drust/coat/court.py), and the snow that has settled on him
    c = np.load(os.path.join(D, "court.npz")); w = bpy.data.meshes.new("court"); w.from_pydata(turn(c["V"]).tolist(), [], c["F"].tolist()); w.polygons.foreach_set("use_smooth", np.ones(len(c["F"]), bool)); a = w.color_attributes.new("col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.c_[c["C"], np.ones(len(c["C"]))].astype(np.float32).ravel()); w.update()
    n = np.zeros(3 * len(w.vertices), np.float32); w.vertices.foreach_get("normal", n); n[2::3].mean() < 0 and w.flip_normals(); m = bpy.data.materials.new("court"); m.use_nodes = True; t = m.node_tree; b = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED"); v = t.nodes.new("ShaderNodeAttribute"); v.attribute_name = "col"; t.links.new(v.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .85; w.materials.append(m); sc.collection.objects.link(bpy.data.objects.new("court", w))
    me.attributes.new("dust", "FLOAT", "POINT").data.foreach_set("value", c["dust"].astype(np.float32))
    for m in me.materials:
        t = m.node_tree; b = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED"); a = t.nodes.new("ShaderNodeAttribute"); a.attribute_name = "dust"; no = t.nodes.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 26; no.inputs["Detail"].default_value = 8; co_ = t.nodes.new("ShaderNodeTexCoord"); t.links.new(co_.outputs["Object"], no.inputs["Vector"]); r = t.nodes.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = .50, .64; t.links.new(no.outputs[0], r.inputs["Value"]); x = t.nodes.new("ShaderNodeMath"); x.operation = "MULTIPLY"; t.links.new(a.outputs["Fac"], x.inputs[0]); t.links.new(r.outputs[0], x.inputs[1])
        old = b.inputs["Base Color"].links[0].from_socket; inv = t.nodes.new("ShaderNodeMath"); inv.operation = "SUBTRACT"; inv.inputs[0].default_value = 1; t.links.new(x.outputs[0], inv.inputs[1]); p, q, s_ = (t.nodes.new("ShaderNodeVectorMath") for _ in range(3)); p.operation = q.operation = "SCALE"; s_.operation = "ADD"; t.links.new(old, p.inputs[0]); t.links.new(inv.outputs[0], p.inputs["Scale"]); q.inputs[0].default_value = (.80, .81, .86); t.links.new(x.outputs[0], q.inputs["Scale"]); t.links.new(p.outputs[0], s_.inputs[0]); t.links.new(q.outputs[0], s_.inputs[1]); t.links.new(s_.outputs[0], b.inputs["Base Color"])
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; cam.clip_start = .01; g = lambda v: Vector((v[0], -v[2], v[1])); turn = lambda X: np.stack([X[:, 0], -X[:, 2], X[:, 1]], 1)
for k, s in enumerate(J["shots"]):
    if only and s["name"] not in only: continue
    if "_sister" in s["name"]:
        if WHICH == "live": continue   # today's file has no such pose
        if s["name"].endswith("_sister"): lay_court()
    me.vertices.foreach_set("co", turn(Q["P%d" % k]).reshape(-1)); me.update(); me.normals_split_custom_set_from_vertices(turn(Q["N%d" % k]).tolist()); me.update(); ground.hide_render = not s["ground"]; d = g(s["dir"]).normalized(); at = g(s["at"]); up = g(s["up"])
    if s["span"]: cam.type, cam.ortho_scale = "ORTHO", s["span"]; loc = at + d * 4
    else: cam.type = "PERSP"; cam.sensor_fit = "VERTICAL"; cam.angle = math.radians(70); loc = at + d * s["dist"]
    x = up.cross(d).normalized(); co.matrix_world = Matrix.LocRotScale(loc, Matrix((x, d.cross(x), d)).transposed(), None); sc.render.filepath = os.path.join(OUT, "%s_%s.png" % (s["name"], WHICH)); bpy.ops.render.render(write_still=True)
print("PAIR done", TAG, WHICH, len(T))
