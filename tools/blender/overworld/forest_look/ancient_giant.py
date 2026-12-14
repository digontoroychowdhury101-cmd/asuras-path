"""Ancient Giant. Importing the layout and manifest code needs only Python."""
import argparse
import json
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[3] / "assets/source/overworld/forest_look"
REGISTRY = "assets/BELLWOOD_KIT_UPLOADED.json"
SIZE = 2048
CAP = 18000
SPECS = {
    "Ancient_Giant_A": dict(seed=317, height=238, base=156, width=112, diameter=27,
                            flare=44, lean=3.2, seat=3.5, roots=8, limbs=5, strands=34),
    "Ancient_Giant_B": dict(seed=853, height=251, base=164, width=122, diameter=28,
                            flare=45.5, lean=4.3, seat=3.8, roots=9, limbs=6, strands=41),
}
# Circumferential sides and intervals between rings. Both ends get triangle fans.
TUBES = dict(trunk=(160, 54), root=(20, 28), fork=(10, 14),
             limb=(24, 30), branch=(12, 16))
CLUSTERS, CARDS, DROPS = 48, 48, 10
ROLES = ("Trunk", "Roots", "Limbs", "Crown_1", "Crown_2", "MossHang")
PARENTS = ("Ground", "Trunk", "Trunk", "Limbs", "Limbs", "Limbs")
FURROWS, DEPTH = 40, 1.24


def layout(s):
    rng = random.Random(s["seed"])
    phase = rng.uniform(0, math.tau)
    roots = [dict(angle=phase + math.tau * (i + rng.uniform(-.16, .16)) / s["roots"],
                  reach=rng.uniform(43, 59), start=rng.uniform(7, 11.5),
                  diameter=rng.uniform(6.4, 7.8), bend=rng.uniform(-5, 5),
                  arch=i % 3 == 0, forks=rng.randint(1, 2)) for i in range(s["roots"])]
    limbs = [dict(angle=phase + i * 2.4 + rng.uniform(-.2, .2),
                  start=123 + 8 * i + rng.uniform(0, 5), reach=rng.uniform(35, 47))
             for i in range(s["limbs"])]
    return dict(roots=roots, limbs=limbs, lean_angle=phase + 1.8,
                drops=[rng.uniform(6, 20) for _ in range(s["strands"])])


def budgets(plan):
    def tube(kind):
        sides, segments = TUBES[kind]
        return 2 * sides * (segments + 1)

    return dict(Trunk=tube("trunk"),
                Roots=sum(tube("root") + r["forks"] * tube("fork") for r in plan["roots"]),
                Limbs=len(plan["limbs"]) * (tube("limb") + 3 * tube("branch")),
                Crown_1=CLUSTERS * CARDS * 4, Crown_2=CLUSTERS * CARDS * 4,
                MossHang=len(plan["drops"]) * DROPS * 4)


def material_name(name, role):
    if role.startswith("Crown"):
        return "Ancient_Giant_Leaf"
    if role == "MossHang":
        return "Ancient_Giant_MossHang"
    return name + "_Bark_" + role


def maps(material):
    kinds = ["Color"]
    if not material.endswith("_MossHang"):
        kinds.append("Normal")
    if "_Bark_" in material:
        kinds.append("Roughness")
    return {k + "Map": dict(file=f"maps/{material}_{k}.png", size_px=[SIZE, SIZE]) for k in kinds}


def piece(name, counts, bounds, byte_count):
    subs = {name + "__" + r: counts[r] for r in ROLES}
    mats = {name + "__" + r: material_name(name, r) for r in ROLES}
    lo, hi = ([op(bounds[r][i][j] for r in ROLES) for j in range(3)]
              for i, op in enumerate((min, max)))
    parts = {}
    for role, parent in zip(ROLES, PARENTS):
        key = name + "__" + role
        a, b = bounds[role]
        parts[key] = dict(parent="Ground" if parent == "Ground" else name + "__" + parent,
                          tris=counts[role], size_studs_xyz_roblox=[y-x for x, y in zip(a, b)],
                          centre_studs_xyz_roblox=[(x+y)/2 for x, y in zip(a, b)], maps=maps(mats[key]))
    return dict(name=name, file=name + ".glb", sub_meshes=subs, sub_mesh_materials=mats,
                tris_total=sum(subs.values()), file_size_bytes=byte_count, parts=parts,
                size_studs_xyz_roblox=[y-x for x, y in zip(lo, hi)],
                pivot="base centre at origin (Y up)", pivot_studs=[0, 0, 0],
                studio_target="ServerStorage/BellwoodKit/" + name, registry_file=REGISTRY,
                maps_per_material={m: maps(m) for m in sorted(set(mats.values()))})


def manifest(pieces):
    return dict(format="GLB (glTF 2.0, textures embedded; same maps also loose in maps/)",
                units="1 stud = 1 unit, Y up after import", tri_cap_per_sub_mesh=CAP,
                registry_file=REGISTRY, no_ids_yet=True,
                registry_shape={"pieces": {"<Piece>": {"<Piece>__<Sub>": dict(
                    MeshId="rbxassetid://...", ColorMap="", NormalMap="", RoughnessMap="")}}},
                studio_import_notes=["Scale 1. Keep the ground pivot.",
                                     "Set DoubleSided and SurfaceAppearance AlphaMode Transparency on crowns and hanging moss."],
                pieces=pieces, materials={m: v for p in pieces.values() for m, v in p["maps_per_material"].items()})


def radial(a):
    return np.array([math.cos(a), math.sin(a), 0.])


def spine(s, plan, z):
    h = max(0, z)
    return (radial(plan["lean_angle"]) * h * math.tan(math.radians(s["lean"]))
            + radial(.038*h) * (1.7 * math.sin(h*.043)) + [0, 0, z])


def skeleton(s, plan):
    top = s["height"] - 12
    zs = np.r_[-s["seat"], 0, 2, 4, 6, np.linspace(8, 40, 17),
               np.linspace(40, top, TUBES["trunk"][1] - 20)[1:]]
    radii = np.interp(zs, [0, 6, 40, 120, 166, top], [s["diameter"]/2]*2 + [12, 9, 6, .7])
    wood = dict(Trunk=[("trunk", np.array([spine(s, plan, z) for z in zs]), radii)], Roots=[], Limbs=[])

    def grow(kind, ctrl, r, tip):
        p, t, _, _ = oak.FG.spline(ctrl, TUBES[kind][1]+1)
        group = "Roots" if kind in ("root", "fork") else "Limbs"
        wood[group].append((kind, p, r + (tip-r)*t**.9))
        return p

    for root in plan["roots"]:
        a, reach, bend = root["angle"], root["reach"], root["bend"]
        axis, side = radial(a), radial(a+math.pi/2)
        ctrl = [axis*(10+(reach-10)*t) + side*bend*math.sin(7*t) + [0, 0, z]
                for t, z in zip((0, .19, .38, .59, .77, .9, 1),
                                (root["start"], 7 if root["arch"] else 3.3,
                                 6 if root["arch"] else 1.5, .55, 1.05, .2, -1.8))]
        p = grow("root", ctrl, root["diameter"]/2, .5)
        for j in range(root["forks"]):
            q = p[13+5*j]
            d = radial(a + (.73 if j else -.65))
            grow("fork", [q, q+d*5+[0, 0, .5-q[2]*.5],
                          q+d*11+side*1.3+[0, 0, .6-q[2]], q+d*17+[0, 0, -1.4-q[2]]], 1.45, .35)
    anchors = []
    for i, limb in enumerate(plan["limbs"]):
        a, z = limb["angle"], limb["start"]
        origin = spine(s, plan, z)
        axis, side = radial(a), radial(a+math.pi/2)
        rise = s["base"] + 25 + i*4 - z
        p = grow("limb", [origin + axis*limb["reach"]*t + side*4*math.sin(7*t)
                          + [0, 0, rise*u] for t, u in zip((0, .32, .61, .83, 1), (0, .21, .34, .7, 1))],
                 5.2-.28*i, .55)
        anchors.extend(p[10:25:2])
        for j, idx in enumerate((12, 18, 23)):
            q = p[idx]
            d = radial(a + (1.2 if j == 1 else -1.1))
            b = grow("branch", [q, q+d*8+[0, 0, 6], q+d*13+side*2+[0, 0, 14],
                                q+d*15+[0, 0, 24]], 1.95-.35*j, .28)
            anchors.append(b[8])
    return wood, anchors


def tube_mesh(acc, path, s, plan, high, seed):
    kind, points, radii = path
    sides, segments = TUBES[kind]
    trunk = kind == "trunk"
    if high:
        sides *= 4 if trunk else 6
        segments *= 16 if trunk else 8
    x = np.linspace(0, len(points)-1, segments+1)
    def interp(v):
        return np.interp(x, np.arange(len(v)), v)

    c = np.stack([interp(v) for v in points.T], axis=1)
    r = interp(radii)[:, None]
    dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))][:, None]
    a = np.arange(sides)[None, :] * math.tau/sides
    z = c[:, 2:3]
    if trunk:
        n, b = np.array([[1., 0, 0]]), np.array([[0., 1, 0]])
        a = a + .004*z + .012*np.sin(z*.22 + 5*a)
    else:
        _, n, b = oak.ptframes(c)
    dirs = n[:, None]*np.cos(a)[..., None] + b[:, None]*np.sin(a)[..., None]
    noise = oak.circ_noise(np.broadcast_to(a, (len(c), sides)), dist/5, 3, seed)
    radius = r*(1 + .042*noise)
    if trunk:
        lobes = np.maximum.reduce([np.exp(-((np.sin((a-root["angle"])/2)/.104)**2))
                                   for root in plan["roots"]])
        radius += (s["flare"]-s["diameter"])/2 * (.39+.61*lobes)*np.clip(1-z/6, 0, 1)**1.6
        radius += .45*lobes*np.clip(1-z/32, 0, 1)
        phase = a-.004*z
        groove = (.5+.5*np.cos(FURROWS*phase+.48*noise))**2
        # Extra channels split off across the wider skirt.
        skirt = (.5+.5*np.cos(56*phase+.48*noise))**2
        groove += (skirt-groove)*np.clip(1-z/4, 0, 1)
        strength = np.minimum(1, r/6) if high else np.clip((48-z)/8, 0, 1)
        radius += DEPTH*(.34-groove)*strength
    if high:
        phi = np.broadcast_to(a, radius.shape)
        grain = oak.circ_noise(phi, dist/.94, float(r.max())*2.7, seed+1)
        radius += np.minimum(.19, .12*r)*(.38-np.exp(-35*(grain+.24*noise)**2))
    v = c[:, None] + dirs*radius[..., None]
    base = acc.n
    acc.V.extend([v.reshape(-1, 3), c[[0, -1]]])
    acc.n += v.size//3 + 2
    j = np.arange(sides)
    i = np.arange(segments)[:, None]
    k = base+i*sides+j
    nxt = base+i*sides+(j+1)%sides
    acc.Q.append(np.stack([k, nxt, nxt+sides, k+sides], -1).reshape(-1, 4))
    u = np.arange(sides+1)*math.tau*r.max()/sides
    uv = np.stack(np.broadcast_arrays(u, dist), -1)
    acc.QU.append(uv[i[..., None]+[0, 0, 1, 1], j[:, None]+[0, 1, 1, 0]].reshape(-1, 4, 2))
    for end in (0, 1):
        ring = base + end*segments*sides
        idx = j if end else j[::-1]
        acc.T.append(np.stack([ring+idx, ring+np.roll(idx, -1), np.full(sides, acc.n-2+end)], 1))
        circle = dirs[-1 if end else 0, idx] @ np.stack([n[-1 if end else 0], b[-1 if end else 0]], 1)
        acc.TU.append(np.stack([circle, np.roll(circle, -1, 0), circle*0], 1)*r[-1 if end else 0]+[-50-50*end, 0])

def bark_hi_material():
    mat = bpy.data.materials.new("Furrow source")
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    geo = nodes.new("ShaderNodeNewGeometry")
    pack = nodes.new("ShaderNodeCombineXYZ")
    # One emission pass carries slope, height and patch breakup without scene lighting.
    for i, (source, low, high) in enumerate((("Normal", -1, 1), ("Position", 0, 35))):
        sep = nodes.new("ShaderNodeSeparateXYZ")
        remap = nodes.new("ShaderNodeMapRange")
        remap.inputs["From Min"].default_value = low
        remap.inputs["From Max"].default_value = high
        nt.links.new(geo.outputs[source], sep.inputs[0])
        nt.links.new(sep.outputs["Z"], remap.inputs[0])
        nt.links.new(remap.outputs[0], pack.inputs[i])
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = .48
    noise.inputs["Detail"].default_value = 6
    nt.links.new(geo.outputs["Position"], noise.inputs[0])
    nt.links.new(noise.outputs["Fac"], pack.inputs[2])
    emit = nodes.new("ShaderNodeEmission")
    nt.links.new(pack.outputs[0], emit.inputs[0])
    nt.links.new(emit.outputs[0], next(n for n in nodes if n.type == "OUTPUT_MATERIAL").inputs[0])
    return mat


def paths(material):
    return {k[:-3]: OUT/v["file"] for k, v in maps(material).items()}


def bake(name, role, low, high):
    oak.FG.weighted_normals(low)
    vb.unwrap(low, margin=.006, keep_existing=True)
    high.data.materials.append(bark_hi_material())
    tmp = bpy.data.materials.new("Bake target")
    tmp.use_nodes = True
    low.data.materials.append(tmp)
    tex = tmp.node_tree.nodes.new("ShaderNodeTexImage")
    tmp.node_tree.nodes.active = tex
    settings = vb.cycles(2).render.bake
    settings.margin, settings.margin_type = 8, "EXTEND"
    settings.cage_extrusion, settings.max_ray_distance = (1., 2.5) if role == "Trunk" else (.35, .9)
    settings.normal_space = "TANGENT"
    settings.normal_r, settings.normal_g, settings.normal_b = "POS_X", "POS_Y", "POS_Z"
    material = material_name(name, role)
    files = paths(material)
    for mode in ("NORMAL", "EMIT"):
        im = vb._new_img("BakeBuffer", SIZE)
        tex.image = im
        vb._only([high, low], low)
        status = bpy.ops.object.bake(type=mode, use_selected_to_active=True)
        assert "FINISHED" in status
        pixels = vb._pix(im)[..., :3]
        bpy.data.images.remove(im)
        if mode == "NORMAL":
            pixels[pixels[..., 2] <= 0] = (.5, .5, 1)
            vb.save_png(files["Normal"], pixels, False)
    up, height, patch = pixels.transpose(2, 0, 1)
    assert patch.max() > .4, "Empty bark bake"
    grain = np.clip((patch-.5)*4, -1, 1)
    moss = oak.sst(.33, .78, (up*2-1)*.84 + (1-height)*.65 + grain*.65)
    col = np.array([58, 51, 46], np.float32) + grain[..., None]*10
    col += moss[..., None]*np.array([17, 39, 4], np.float32)
    vb.save_png(files["Color"], col/255, True)
    vb.save_png(files["Roughness"], .79 + .13*moss - .06*grain, False)
    low.data.materials.clear()
    low.data.materials.append(vb.low_material(material, files))
    bpy.data.objects.remove(high, do_unlink=True)


def atlas(role):
    material = material_name("", role)
    files = paths(material)
    rng = np.random.default_rng(57)
    rgba = np.zeros((SIZE, SIZE, 4), np.float32)
    rgb = rgba[..., :3]
    alpha = rgba[..., 3]
    if role == "MossHang":
        y, x = np.ogrid[0:SIZE, 0:SIZE]
        t = y/SIZE
        rgb[:] = (.47, .54, .41)
        for _ in range(52):
            phase = rng.uniform(0, math.tau)
            centre = rng.uniform(.16, .84)+.063*np.sin(t*15+phase)+.024*np.sin(t*65+phase)
            w = rng.uniform(.008, .034)*(1+.5*np.sin(t*142+phase))
            alpha[(abs(x/SIZE-centre)<w) & (t<rng.uniform(.48, 1.08))] = 1
        rgb *= rng.uniform(.74, 1.18, (SIZE, SIZE, 1))
    else:
        rgb[:] = np.array([40, 55, 35])/255
        relief = np.zeros_like(alpha)
        # Overlapping sprays leave small sky holes between pointed leaves.
        for i in range(32):
            a = i*2.4
            for j in range(19):
                d = (.08+.345*j/19)*SIZE
                cx, cy = SIZE/2+d*math.cos(a), SIZE/2+d*math.sin(a)
                angle = a + (-1 if j%2 else 1)*rng.uniform(.25, 1.25)
                length = rng.uniform(51, 110)
                width = length*rng.uniform(.32, .56)
                ys, xs = slice(int(cy)-116, int(cy)+116), slice(int(cx)-116, int(cx)+116)
                y, x = np.ogrid[ys, xs]
                u = ((x-cx)*math.cos(angle)+(y-cy)*math.sin(angle))/length
                v = ((y-cy)*math.cos(angle)-(x-cx)*math.sin(angle))/width
                shape = 1-u*u-abs(v)**1.35
                inside = shape > 0
                alpha[ys, xs][inside] = 1
                relief[ys, xs][inside] = shape[inside]+.18*(abs(v[inside])<.05)
                rgb[ys, xs][inside] = (np.array([40, 55, 35])/255 * rng.uniform(.68, 1.28)
                                       * (1+.19*shape[inside, None]))
        dy, dx = np.gradient(relief)
        normal = oak.nrm(np.stack([-5*dx, -5*dy, np.ones_like(dx)], -1))
        vb.save_png(files["Normal"], .5+.5*normal, False)
    assert .05 < alpha.mean() < .95
    im = bpy.data.images.new(material, SIZE, SIZE, alpha=True)
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = str(files["Color"])
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)
    mat = vb.low_material(material, files)
    nt = mat.node_tree
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    color = p.inputs["Base Color"].links[0].from_node
    cut = nt.nodes.new("ShaderNodeMath")
    cut.operation = "ROUND"
    nt.links.new(color.outputs["Alpha"], cut.inputs[0])
    nt.links.new(cut.outputs[0], p.inputs["Alpha"])
    p.inputs["Roughness"].default_value = .87
    return mat


def strip(acc, centres, widths):
    n = len(centres)-1
    acc.V.append(np.stack([centres-widths, centres+widths], 1).reshape(-1, 3))
    acc.Q.append(acc.n + np.arange(n)[:, None]*2 + [0, 1, 3, 2])
    acc.n += 2*(n+1)
    uv = np.tile(np.array([[0., 0], [1., 0], [1., 1], [0., 1]]), (n, 1, 1))
    uv[..., 1] = (uv[..., 1] + np.arange(n)[:, None])/n
    acc.QU.append(uv)


def cards(s, plan, anchors):
    rng = np.random.default_rng(s["seed"])
    crowns = [oak.Acc(), oak.Acc()]
    for i in range(CLUSTERS*2):
        a = i*2.4
        h = rng.uniform(-1, 1)
        radius = math.sqrt(1-h*h)*rng.uniform(.25, 1)**.5
        centre = radial(a)*radius*42 + [0, 0, h*31]
        for _ in range(CARDS):
            c = centre + rng.normal(size=3)*[5, 5, 3]
            angle = a + rng.uniform(-2, 2)
            span = radial(angle+math.pi/2)*rng.uniform(3.6, 7.3)
            run = (radial(angle)+[0, 0, rng.uniform(-1.4, 1.4)])*rng.uniform(4, 7)
            strip(crowns[i%2], np.array([c-run, c+[0, 0, 1.3], c+run]), span)
    all_v = np.vstack([v for acc in crowns for v in acc.V])
    mid = spine(s, plan, (s["height"]+s["base"])/2)
    scale = np.array([s["width"], s["width"]*.95, s["height"]-s["base"]])/np.ptp(all_v, axis=0)
    offset = mid - (all_v.min(0)+all_v.max(0))*.5*scale
    for acc in crowns:
        acc.V = [np.vstack(acc.V)*scale+offset]
    moss = oak.Acc()
    rng.shuffle(anchors)
    assert len(anchors) >= len(plan["drops"])
    for origin, length in zip(anchors, plan["drops"]):
        phase = rng.uniform(0, math.tau)
        t = np.linspace(0, 1, DROPS+1)[:, None]
        axis = origin + t*[.5, -.25, -length] + radial(phase)*.35*t*np.sin(7*t+phase)
        w = rng.uniform(.45, .93)*(1-.91*t)
        for turn in (0, math.pi/2):
            strip(moss, axis, np.array([radial(phase+turn+u) for u in t[:, 0]])*w)
    return crowns[0], crowns[1], moss

def check_assembly(objects):
    import bmesh
    from mathutils.bvhtree import BVHTree

    surfaces = {}
    for role, parent, obj in zip(ROLES, PARENTS, objects, strict=True):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        if role in ROLES[:3]:
            assert all(e.is_manifold and e.is_contiguous for e in bm.edges), role
        surfaces[role] = BVHTree.FromBMesh(bm)
        bm.free()
        if parent != "Ground":
            assert surfaces[role].overlap(surfaces[parent]), (role, parent, "gap")
            print(role, parent, "surface gap 0 studs", flush=True)


def measure(name, objects, expected):
    counts, bounds = {}, {}
    for obj in objects:
        role = obj.name.removeprefix(name+"__")
        assert role in expected and role not in counts, obj.name
        assert obj.data.materials[0].name == material_name(name, role)
        assert not obj.modifiers and obj.data.uv_layers.active
        assert all(face.area > 0 and face.normal.length > .99 for face in obj.data.polygons)
        counts[role] = vb.tris(obj)
        vertices = np.array([tuple(obj.matrix_world @ v.co) for v in obj.data.vertices])
        xyz = vertices[:, [0, 2, 1]] * [1, 1, -1]
        bounds[role] = (xyz.min(0).tolist(), xyz.max(0).tolist())
    assert counts == expected and max(counts.values()) < CAP, counts
    print(name, counts, sum(counts.values()), bounds, flush=True)
    return counts, bounds


def hero(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = SPECS[name]
    plan = layout(s)
    expected = budgets(plan)
    assert max(expected.values()) < CAP
    print(json.dumps(dict(name=name, spec=s, plan=plan, budgets=expected,
                          parents=dict(zip(ROLES, PARENTS)))), flush=True)
    wood, anchors = skeleton(s, plan)
    objects = []
    for role, branches in wood.items():
        pair = []
        for high in (False, True):
            acc = oak.Acc()
            for i, path in enumerate(branches):
                tube_mesh(acc, path, s, plan, high, s["seed"]+i)
            pair.append(acc.build(("HI_" if high else "")+name+"__"+role))
        bake(name, role, *pair)
        objects.append(pair[0])
    leaf = atlas("Crown_1")
    for role, acc in zip(ROLES[3:], cards(s, plan, anchors), strict=True):
        obj = acc.build(name+"__"+role)
        obj.data.materials.append(leaf if role.startswith("Crown") else atlas(role))
        objects.append(obj)
    bpy.context.view_layer.update()
    check_assembly(objects)
    counts, bounds = measure(name, objects, expected)
    assert abs(max(b[1] for a, b in bounds.values())-s["height"]) < .01
    assert abs(bounds["Trunk"][0][1]+s["seat"]) < .01
    assert abs(max(bounds[r][1][0] for r in ROLES[3:5])-min(bounds[r][0][0] for r in ROLES[3:5])-s["width"]) < .01
    vb._only(objects, objects[0])
    path = OUT/(name+".glb")
    status = bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                                       export_apply=False, export_animations=False, export_yup=True)
    assert "FINISHED" in status
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    imported = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    counts, actual = measure(name, imported, expected)
    for role in ROLES:
        assert np.allclose(actual[role], bounds[role], atol=.001), role
    entry = piece(name, counts, actual, path.stat().st_size)
    entry.update(blender=bpy.app.version_string, spec=s, layout=plan)
    return entry


def variants():
    parser = argparse.ArgumentParser()
    parser.add_argument("--variant", choices=("A", "B", "both"), default="both")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    return [n for n in SPECS if args.variant == "both" or n.endswith(args.variant)]


if __name__ == "__main__":
    sys.path.insert(0, str(HERE.parents[1]/"vesperhold"))
    import bpy
    import numpy as np
    import vesperhold_trees as oak
    import vesp_bake as vb

    print("Blender", bpy.app.version_string, flush=True)
    assert bpy.app.version[0] == 5
    (OUT/"maps").mkdir(parents=True, exist_ok=True)
    target = OUT/"ancient_giant_parts.json"
    pieces = json.loads(target.read_text(encoding="utf-8"))["pieces"] if target.exists() else {}
    for tree in variants():
        pieces[tree] = hero(tree)
        target.write_text(json.dumps(manifest(pieces), indent=2)+"\n", encoding="utf-8")
