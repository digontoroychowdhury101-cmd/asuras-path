"""Frostmere landmark: the Ruined Observatory (LANDMARK-BUILD-SPEC section 4), Sovereign Wu's observatory kit under snow and ice.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender" -b --python tools/blender/landmarks/frostmere_observatory.py

Wu's six pieces (tools/blender/landmarks/starless_observatory.py, GLBs in assets/source/landmarks/starless_observatory_kit) come in as
they are: their Stone and Bronze sub-meshes and maps are not touched, so an upload can reuse Wu's mesh assets. Each Frost_Obs_<Name>
adds two sub-meshes in the same frame:
  Snow: every up-facing face open to the sky, lifted and thickened into a soft cap (thicker on broad ledges, rolled at the rim),
        plus drifts round the feet of the grounded pieces.
  Ice:  icicles under down-facing faces with clear air below (abacus, bands, rib undersides, rails), lengths never equal.
Snow reuses Frost_Snow, ice reuses Frost_Ice (frostmere_common). Kit frame: 1 BU = 1 stud, Z up, Wu's pivots.
Env: FROST_ONLY=Frost_Obs_Pier,... builds a subset; FROST_NORENDER=1 skips renders.
"""
from pathlib import Path
from mathutils.bvhtree import BVHTree

FAMILY = "observatory"
__file__ = str(Path(__file__).resolve().parents[1] / "overworld" / "frostmere_common.py")  # the kit helpers resolve their siblings and ROOT from __file__
exec(compile(Path(__file__).read_text(encoding="utf-8"), "frostmere_common.py", "exec"), globals())

WU = ROOT / "assets/source/landmarks/starless_observatory_kit"
SUB_CAP = 17500
# name: (icicle max length, icicle count per 100 sq studs of open underside, foot drift radius or 0)
SPEC = {
    "Pier": (9.0, 10.0, 19.0),
    "PierSnapped": (7.5, 9.0, 21.0),
    "Rib": (9.0, 3.2, 0.0),
    "RibBroken": (8.0, 3.2, 0.0),
    "Armillary": (4.5, 5.0, 0.0),
    "Balustrade": (2.6, 9.0, 0.0),
}


def wire_maps(m):
    """Wu's GLBs carry flat colours; the 2048 maps sit beside them as <material>_Color/_Normal/_Roughness/_Metal.png."""
    if m.get("wired"):
        return
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for suf, sock, data in (("Color", "Base Color", False), ("Roughness", "Roughness", True), ("Metal", "Metallic", True), ("Normal", None, True)):
        p = WU / "maps" / f"{m.name}_{suf}.png"
        if not p.exists():
            continue
        im = bpy.data.images.load(str(p), check_existing=True)
        im.name = f"{m.name}_{suf}"
        if data:
            im.colorspace_settings.name = "Non-Color"
        tx = nt.nodes.new("ShaderNodeTexImage")
        tx.image = im
        if sock:
            nt.links.new(tx.outputs["Color"], bsdf.inputs[sock])
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(tx.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    m["wired"] = True


def import_wu(name, piece):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(WU / f"Observatory_{name}.glb"))
    new = [o for o in bpy.data.objects if o not in before]
    out = []
    for o in [o for o in new if o.type == "MESH"]:
        mw = o.matrix_world.copy()
        o.parent = None
        o.data.transform(mw)
        o.matrix_world = Matrix.Identity(4)
        for m in o.data.materials:
            wire_maps(m)
        sub =o.data.name.split("__")[-1].split(".")[0]
        o.name = o.data.name = f"{piece}__{sub}"
        o.data.calc_loop_triangles()
        tris = len(o.data.loop_triangles)
        assert tris < SUB_CAP, (o.name, tris)
        PIECES.setdefault(piece, []).append(o)
        manifest["pieces"].setdefault(piece, {"sub_meshes": {}})["sub_meshes"][o.name] = tris
        out.append(o)
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    assert out, name
    return out


def scene_bvh(objs):
    bm = bmesh.new()
    for o in objs:
        bm.from_mesh(o.data)
    bm.normal_update()
    t = BVHTree.FromBMesh(bm)
    return t, bm


def planar_uv(bm, k=8.0):
    uvl = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for lp in f.loops:
            co = lp.vert.co
            lp[uvl].uv = (co.x / k + 0.37 * co.z / k, co.y / k)


def snow_cap(src, bvh, seed):
    """Copy the sky-open up-facing faces, then extrude them into a cap: thickness follows a noise field, the cap's rim rolls down."""
    R = random.Random(seed)
    ox = R.uniform(0, 100)
    bm = bmesh.new()
    vmap = {}
    keep = []
    for f in src.faces:
        n = f.normal
        if n.z < 0.62:
            continue
        c = f.calc_center_median()
        if bvh.ray_cast(c + n * 0.08, Vector((0, 0, 1)), 400.0)[0] is not None:
            continue
        keep.append(f)
    for f in keep:
        vs = []
        for v in f.verts:
            nv = vmap.get(v.index)
            if nv is None:
                nv = bm.verts.new(v.co + Vector((0, 0, 0.12)))
                vmap[v.index] = nv
            vs.append(nv)
        try:
            bm.faces.new(vs)
        except ValueError:
            pass
    if not bm.faces:
        bm.free()
        return None
    bm.normal_update()
    rim = {v for e in bm.edges if e.is_boundary for v in e.verts}
    ret = bmesh.ops.extrude_face_region(bm, geom=bm.faces[:])
    top = [g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)]
    for v in top:
        t = 0.55 + 0.9 * (0.5 + 0.5 * noise.noise(Vector((v.co.x / 9 + ox, v.co.y / 9, v.co.z / 9))))
        v.co.z += t
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=top, factor=0.6, use_axis_x=False, use_axis_y=False, use_axis_z=True)
    top_set = set(top)
    for v in top:
        if any(x in rim for e in v.link_edges for x in e.verts if x not in top_set):
            v.co.z -= 0.35  # the cap rolls over its edge instead of ending square
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    planar_uv(bm)
    return bm


def icicle(bm, x, y, z_root, L, r):
    cyl(bm, x, y, z_root - L, 0.04, r, L, seg=6, uvs=6.0)


def icicles(bm, src, bvh, lmax, density, seed):
    R = random.Random(seed)
    under = []
    for f in src.faces:
        if f.normal.z > -0.55:
            continue
        c = f.calc_center_median()
        hit = bvh.ray_cast(c + Vector((0, 0, -0.08)), Vector((0, 0, -1)), 60.0)
        clear = hit[3] if hit[0] is not None else 60.0
        if clear > 2.0:
            under.append((f.calc_area(), c, clear))
    if not under:
        return 0
    cum, acc = [], 0.0
    for a, _, _ in under:
        acc += a
        cum.append(acc)
    count = int(acc / 100.0 * density)
    made = 0
    for _ in range(count):
        u = R.random() * acc
        i = next(k for k, s in enumerate(cum) if s >= u)
        _, c, clear = under[i]
        L = min((R.uniform(0.15, 1.0) ** 1.7) * lmax + 0.8, clear - 0.6)
        if L < 0.7:
            continue
        r = R.uniform(0.18, 0.32) * (0.6 + L / lmax)
        icicle(bm, c.x + R.uniform(-0.4, 0.4), c.y + R.uniform(-0.4, 0.4), c.z + 0.25, L, r)
        made += 1
        if R.random() < 0.35:  # a short one beside it
            icicle(bm, c.x + R.uniform(-0.9, 0.9), c.y + R.uniform(-0.9, 0.9), c.z + 0.25, L * R.uniform(0.3, 0.6), r * 0.7)
    return made


def frost(name):
    piece = f"Frost_Obs_{name}"
    lmax, dens, drift = SPEC[name]
    base = import_wu(name, piece)
    bvh, src = scene_bvh(base)
    seed = 8100 + list(SPEC).index(name) * 17
    snow = snow_cap(src, bvh, seed)
    if drift > 0:
        snow = snow or bmesh.new()
        rr = random.Random(seed + 3)
        skirt(snow, Vector((0, 0, 0.0)), drift, 3.4, 1.0, 5, rr.uniform(0, 6), rr=rr)
    if snow:
        obj(piece, "Snow", snow, MATS["Frost_Snow"], smooth=True)
    ice = bmesh.new()
    made = icicles(ice, src, bvh, lmax, dens, seed + 1)
    print("OBS_ICE", piece, made, flush=True)
    if made:
        obj(piece, "Ice", ice, MATS["Frost_Ice"])
    else:
        ice.free()
    src.free()


prep()
snow_mat()
ice_mat()
run_family([(f"Frost_Obs_{n}", (lambda n=n: frost(n))) for n in SPEC])
print("OBS_OK", flush=True)
