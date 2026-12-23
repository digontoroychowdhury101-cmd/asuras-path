"""Hester phase 2 skin: take robe and sleeve vertices off the staff and right-hand bones (orchestrator 20 Dec, stage 1).

    blender -b work/boss_import/wu/rig_p2/SovereignWuPhase2_rig.blend --python wu_p2_staff_weights.py -- <out dir> [--apply]

The census (20 Dec) found the "ladder" the other way round from the first guess: patches of the staff's own shaft carried
body weights, so when the staff swung they stayed with her and stretched into straight gold bars; a few robe pieces carried
Staff weight; and a fan-crown piece and robe flaps carried R_Hand weight far from the hand. The live Phase 2 idle keeps the
staff within 3 degrees of rest, so none of it showed until the stage 1 clips swung it.

The rule, rerunnable:
  - The shaft is a polyline through the centroids, per 4 cm of height, of the islands wholly on Staff/StaffOrb. An island is
    the staff's when every vertex lies within R_SHAFT of it (R_ORB at the orb head) and, below the orb head, is no wider than THIN, and carries at least MIN_ISLAND_W staff weight on average (MIN_WOOD_W when its texture is the shaft's
    wood: red under WOOD_R_MAX, red above blue by WOOD_RB; skin, cloth and the blood beads fail that); every
    other island is the body's.
  - A staff vertex is wholly the staff's: its Staff/StaffOrb split is kept, body bones dropped (none at all: Staff 1.0).
  - A body vertex on Staff/StaffOrb, or on R_Hand further than HAND_FAR from the hand bone, is a stray. It takes the weight set
    of the nearest clean body vertex, in its own island when it has any, else in the same mesh, watched bones dropped. No
    smoothing across parts; at most four influences; normalised.

Writes before/after renders (the fight camera and a close view; rest, then the staff swung 30 and 50 degrees inward, the swing
the stage 1 clips make), the stray count and the worst edge stretch for each pose. With --apply it saves the blend after
writing a .pre_wfix backup beside it; without --apply it changes nothing on disk except the renders.

Pass 5b (20 Dec): this rule's output is not installed as it stands. wu_p2_settle.py keeps its shaft fix, re-solves the
robe strays it took off the staff and puts back every island that the posed edge-stretch proof finds tearing; then
--weights <5b.npz> --apply writes that set into the rig (work/wu_anim/stage1/rev8/wfix5b.sh runs the chain).
"""
import math
import os
import shutil
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, APPLY, DIAG_ONLY = argv[0], "--apply" in argv, "--diag-only" in argv
STRETCH_ONLY = "--stretch-only" in argv
WEIGHTS = argv[argv.index("--weights") + 1] if "--weights" in argv else None
os.makedirs(OUT, exist_ok=True)
WATCH = ("Staff", "StaffOrb", "R_Hand")
R_SHAFT, R_ORB, ORB_Z, ZBIN, HAND_FAR, MIN_W, THIN = 0.12, 0.17, 0.53, 0.04, 0.15, 0.02, 0.14
DIAG = False
ARM_TEST = ("R_Forearm", "R_Hand")
SPECK_N = 150
MIN_EDGE = 0.001
MIN_ISLAND_W = 0.3
WOOD_R_MAX, WOOD_RB, MIN_WOOD_W = 0.5, 0.065, 0.1

arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
mw = arm.matrix_world
meshes = [o for o in bpy.data.objects if o.type == "MESH" and not o.hide_render
          and any(m.type == "ARMATURE" and m.object == arm for m in o.modifiers)]


def bone_seg(name):
    b = arm.data.bones[name]
    return mw @ b.head_local, mw @ b.tail_local


def seg_dist(p, a, b, lo=0.0, hi=1.0):
    ab = b - a
    f = max(lo, min(hi, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * f)).length


def islands(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    parent = list(range(len(bm.verts)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for e in bm.edges:
        x, y = find(e.verts[0].index), find(e.verts[1].index)
        if x != y:
            parent[x] = y
    bm.free()
    return [find(i) for i in range(len(parent))]


def gather(o):
    """Positions, islands, and per vertex the weight on Staff+StaffOrb and on R_Hand."""
    gi = {g.name: g.index for g in o.vertex_groups}
    sid = {gi[n] for n in ("Staff", "StaffOrb") if n in gi}
    hid = gi.get("R_Hand", -1)
    vs = o.data.vertices
    pos = [o.matrix_world @ v.co for v in vs]
    sw = [sum(g.weight for g in v.groups if g.group in sid) for v in vs]
    hw = [sum(g.weight for g in v.groups if g.group == hid) for v in vs]
    return {"pos": pos, "isl": islands(o.data), "sw": sw, "hw": hw, "sid": sid, "hid": hid, "gi": gi, "rgb": texel_rgb(o)}


_PX = None


def texel_rgb(o):
    """Per vertex, the base-colour texel under one of its loops (None for loose vertices): wood, skin and cloth differ."""
    global _PX
    if _PX is None:
        import numpy as np
        mat = o.data.materials[0]
        img = next(n.image for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image
                   and n.image.colorspace_settings.name.lower().startswith("srgb"))
        w, h = img.size
        _PX = (np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4), w, h)
    px, w, h = _PX
    me = o.data
    out = [None] * len(me.vertices)
    if not me.uv_layers:
        return out
    uv = me.uv_layers.active.data
    for li, lp in enumerate(me.loops):
        u, v = uv[li].uv
        out[lp.vertex_index] = px[min(h - 1, max(0, int(v * h))), min(w - 1, max(0, int(u * w)))][:3]
    return out


def staff_line(data):
    """The shaft as a polyline: the centroid, per 4 cm of height, of the islands that are wholly on Staff/StaffOrb (the
    census, 20 Dec: those are the shaft, grip and orb pieces; the gnarled shaft is not one straight line)."""
    bins = {}
    for d in data.values():
        full = {}
        for i, r in enumerate(d["isl"]):
            full[r] = full.get(r, True) and d["sw"][i] > 0.99
        for i, r in enumerate(d["isl"]):
            if full[r]:
                p = d["pos"][i]
                bins.setdefault(int(math.floor(p.z / ZBIN)), []).append(p)
    return {k: sum(v, Vector()) / len(v) for k, v in bins.items()}


def staff_dist(line, p):
    k = int(math.floor(p.z / ZBIN))
    c = [line[j] for j in (k - 1, k, k + 1) if j in line]
    if not c:
        return 9.0
    return min(math.hypot(p.x - q.x, p.y - q.y) for q in c)


def classify(o, d, line, ha, hb):
    """'staff' islands lie wholly inside the shaft's reach (wider at the orb head); everything else is 'body'. Strays:
    body vertices on Staff/StaffOrb; body vertices on R_Hand far from the hand; staff vertices not wholly on the staff."""
    pos, isl = d["pos"], d["isl"]
    out, box, near, dmax = {}, {}, {}, {}
    for i, p in enumerate(pos):
        r = isl[i]
        dist = staff_dist(line, p)
        out[r] = out.get(r, False) or dist > (R_ORB if p.z >= ORB_Z else R_SHAFT)
        near[r] = near.get(r, False) or dist < 0.08
        dmax[r] = max(dmax.get(r, 0.0), dist)
        if p.z < ORB_Z:
            b = box.setdefault(r, [p.x, p.x, p.y, p.y])
            b[0], b[1], b[2], b[3] = min(b[0], p.x), max(b[1], p.x), min(b[2], p.y), max(b[3], p.y)
    # and it is already mostly the staff's (wdiag 20 Dec: by distance alone, hundreds of hand, finger, sleeve and bead pieces
    # with no staff weight at all counted as staff)
    ssum, scnt = {}, {}
    for i, r in enumerate(isl):
        ssum[r] = ssum.get(r, 0.0) + d["sw"][i]
        scnt[r] = scnt.get(r, 0) + 1
    csum = {}
    for i, r in enumerate(isl):
        c = d["rgb"][i]
        if c is not None:
            t = csum.setdefault(r, [0.0, 0.0, 0])
            t[0] += float(c[0]); t[1] += float(c[2]); t[2] += 1
    for r in out:
        mw_ = ssum[r] / scnt[r]
        t = csum.get(r)
        wood = t is not None and t[2] and t[0] / t[2] < WOOD_R_MAX and (t[0] - t[1]) / t[2] >= WOOD_RB
        if mw_ < MIN_ISLAND_W and not (wood and mw_ >= MIN_WOOD_W):
            out[r] = True
    # the shaft is thin: below the orb head a staff island is no wider than THIN across (wfix1: the robe flaps are 0.2+)
    for r, b in box.items():
        if max(b[1] - b[0], b[3] - b[2]) > THIN:
            out[r] = True
    if False:
        rows = sorted(((dmax[r], r) for r in out if out[r] and near[r]), reverse=True)
        cnt = {}
        for r in isl:
            cnt[r] = cnt.get(r, 0) + 1
        for dm, r in rows[:12]:
            b = box.get(r, [0, 0, 0, 0])
            ws = [d["sw"][i] for i in range(len(pos)) if isl[i] == r]
            print("WFIX diag %s body island near shaft n=%d meanw=%.2f width=%.3fx%.3f maxdist=%.3f"
                  % (o.name, cnt[r], sum(ws) / len(ws), b[1] - b[0], b[3] - b[2], dm))
    if DIAG:
        # every island taken as staff that was not already mostly on the staff: its size, weight and dominant bones
        gname = {g.index: g.name for g in o.vertex_groups}
        members = {}
        for i, r in enumerate(isl):
            if not out[r]:
                members.setdefault(r, []).append(i)
        vs = o.data.vertices
        for r, m in sorted(members.items(), key=lambda kv: -len(kv[1])):
            mw_ = sum(d["sw"][i] for i in m) / len(m)
            if True:
                continue
            tot = {}
            for i in m:
                for g in vs[i].groups:
                    tot[gname[g.group]] = tot.get(gname[g.group], 0.0) + g.weight
            top = sorted(tot.items(), key=lambda kv: -kv[1])[:3]
            zs = [pos[i].z for i in m]
            print("WFIX diag %s staff island n=%d meanw=%.2f z %.2f..%.2f bones %s"
                  % (o.name, len(m), mw_, min(zs), max(zs), [(k, round(v / len(m), 2)) for k, v in top]))
    if DIAG:
        # body islands that hug the shaft: candidates for a shaft piece the rule misses (wfix3: a band stub stayed behind)
        gname = {g.index: g.name for g in o.vertex_groups}
        mem = {}
        for i, r in enumerate(isl):
            if out[r]:
                mem.setdefault(r, []).append(i)
        vs = o.data.vertices
        for r, m in mem.items():
            hug = sum(1 for i in m if staff_dist(line, pos[i]) < 0.06) / len(m)
            if hug < 0.5 or len(m) > 3000:
                continue
            tot = {}
            for i in m:
                for g in vs[i].groups:
                    tot[gname[g.group]] = tot.get(gname[g.group], 0.0) + g.weight
            top = sorted(tot.items(), key=lambda kv: -kv[1])[:3]
            zs = [pos[i].z for i in m]
            b4 = box.get(r, [0, 0, 0, 0])
            print("WFIX hug %s n=%d hug=%.2f meanw=%.2f width=%.3fx%.3f maxdist=%.3f z %.2f..%.2f bones %s"
                  % (o.name, len(m), hug, ssum[r] / scnt[r], b4[1] - b4[0], b4[3] - b4[2], dmax[r], min(zs), max(zs),
                     [(k, round(v / len(m), 2)) for k, v in top]))
    kind = ["body" if out[isl[i]] else "staff" for i in range(len(pos))]
    body_staff = [i for i in range(len(pos)) if kind[i] == "body" and d["sw"][i] > MIN_W]
    body_hand = [i for i in range(len(pos)) if kind[i] == "body" and d["hw"][i] > MIN_W and seg_dist(pos[i], ha, hb) > HAND_FAR]
    staff_loose = [i for i in range(len(pos)) if kind[i] == "staff" and d["sw"][i] < 0.999]
    return kind, sorted(set(body_staff) | set(body_hand)), staff_loose, (len(body_staff), len(body_hand))


def fix(o, d, kind, stray, loose):
    vs = o.data.vertices
    pos, isl, sid, hid = d["pos"], d["isl"], d["sid"], d["hid"]
    wid = sid | {hid}
    ss = set(stray)
    clean = [i for i in range(len(pos)) if kind[i] == "body" and i not in ss]
    plan = []
    if stray and clean:
        kd_all = KDTree(len(clean))
        for i in clean:
            kd_all.insert(pos[i], i)
        kd_all.balance()
        by_isl, trees = {}, {}
        for i in clean:
            by_isl.setdefault(isl[i], []).append(i)
        for i in stray:
            r = isl[i]
            if r in by_isl:
                if r not in trees:
                    t = KDTree(len(by_isl[r]))
                    for j in by_isl[r]:
                        t.insert(pos[j], j)
                    t.balance()
                    trees[r] = t
                _, j, _ = trees[r].find(pos[i])
            else:
                _, j, _ = kd_all.find(pos[i])
            src = sorted(((g.group, g.weight) for g in vs[j].groups if g.weight > 1e-4 and g.group not in wid),
                         key=lambda x: -x[1])[:4]
            plan.append((i, src))
    # a staff vertex is wholly the staff's: keep its Staff/StaffOrb split, drop the body bones; none at all -> Staff 1.0
    staff_gi = d["gi"]["Staff"]
    for i in loose:
        src = [(g.group, g.weight) for g in vs[i].groups if g.group in sid and g.weight > 1e-4]
        plan.append((i, src or [(staff_gi, 1.0)]))
    for i, src in plan:                      # read every source first, then write
        tot = sum(w for _, w in src) or 1.0
        for g in list(vs[i].groups):
            o.vertex_groups[g.group].remove([i])
        for g, w in src:
            o.vertex_groups[g].add([i], w / tot, "REPLACE")
    return len(plan)


def max_influences(o):
    return max((sum(1 for g in v.groups if g.weight > 1e-4) for v in o.data.vertices), default=0)


def pose_staff(deg):
    """Swing the staff `deg` degrees inward about the hand, as the stage 1 clips do (the top toward her centre, the foot out)."""
    reset_arm()
    pb = arm.pose.bones["R_Hand"]
    if not deg:
        return
    sa, sb = bone_seg("Staff")
    d = (sb - sa).normalized()
    axis = d.cross(Vector((1, 0, 0))).normalized()       # her centre lies toward +X from her right hand
    R = Matrix.Rotation(math.radians(deg), 4, mw.to_3x3().inverted() @ axis)
    head = pb.head.copy()
    pb.matrix = Matrix.Translation(head) @ R @ Matrix.Translation(-head) @ pb.matrix
    bpy.context.view_layer.update()


def reset_arm():
    for n in ARM_TEST:
        pb = arm.pose.bones[n]
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1, 0, 0, 0)
    bpy.context.view_layer.update()


def pose_arm(deg):
    """The held-staff test (orchestrator, 20 Dec): the same swing made by the elbow and wrist, half each, the staff following
    the hand. The fist must stay closed around a whole shaft."""
    reset_arm()
    if not deg:
        return
    sa, sb = bone_seg("Staff")
    axis = (sb - sa).normalized().cross(Vector((1, 0, 0))).normalized()
    R = Matrix.Rotation(math.radians(deg / 2), 4, mw.to_3x3().inverted() @ axis)
    for n in ARM_TEST:
        pb = arm.pose.bones[n]
        head = pb.head.copy()
        pb.matrix = Matrix.Translation(head) @ R @ Matrix.Translation(-head) @ pb.matrix
        bpy.context.view_layer.update()


def moved_bits(objs, deg):
    """Small body islands that travel more than 3 cm under a wrist turn: the flying specks."""
    pose_staff(deg)
    dg = bpy.context.evaluated_depsgraph_get()
    for o, kind in objs:
        if not len(o.data.polygons):
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        isl = islands(o.data)
        agg = {}
        for i, v in enumerate(o.data.vertices):
            if kind[i] != "body":
                continue
            a = agg.setdefault(isl[i], [0, Vector(), Vector()])
            a[0] += 1; a[1] += v.co; a[2] += me.vertices[i].co
        for r, (n, c0, c1) in agg.items():
            dmv = ((c1 - c0) / n).length * o.matrix_world.to_scale().x
            if n <= SPECK_N and dmv > 0.03:
                print("WFIX speck %s n=%d moved %.3f at %s" % (o.name, n, dmv, tuple(round(x, 3) for x in o.matrix_world @ (c0 / n))))
        ev.to_mesh_clear()
    pose_staff(0)


def shaft_gaps(objs):
    """1 cm bins along the shaft below the orb head with no staff vertex in any drawn mesh: a shaft in two pieces."""
    zs = set()
    for o, kind in objs:
        if not len(o.data.polygons):
            continue
        used = {v for p in o.data.polygons for v in p.vertices}
        for i in used:
            if kind[i] == "staff":
                zs.add(int(math.floor((o.matrix_world @ o.data.vertices[i].co).z / 0.01)))
    lo, hi = min(zs), int(ORB_Z / 0.01)
    return [z / 100 for z in range(lo, hi) if z not in zs]


def edge_stretch(objs):
    """Worst posed/rest edge-length ratio on body (non-staff) edges, as 'ratio mesh @ (x,y,z) bone': the ladder bars
    showed as stretch. Edges under 1 mm are skipped: a hair-thin edge at an arm/hand seam reads as a huge ratio."""
    dg = bpy.context.evaluated_depsgraph_get()
    worst = (1.0, "", Vector(), "")
    for o, kind in objs:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        rest = o.data
        for e in rest.edges:
            a, b = e.vertices
            if kind[a] != "body" or kind[b] != "body":
                continue
            l0 = (rest.vertices[a].co - rest.vertices[b].co).length
            if l0 < MIN_EDGE:
                continue
            r = (me.vertices[a].co - me.vertices[b].co).length / l0
            if r > worst[0]:
                g = max(rest.vertices[a].groups, key=lambda g: g.weight, default=None)
                worst = (r, o.name, o.matrix_world @ rest.vertices[a].co, o.vertex_groups[g.group].name if g else "-")
        ev.to_mesh_clear()
    r, name, p, bone = worst
    return "%.2f %s @ (%.2f,%.2f,%.2f) %s" % (r, name, p.x, p.y, p.z, bone)


def setup_views():
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.62, 0.72, 1)
    bg.inputs[1].default_value = 0.6
    sc.world = w
    for rot, energy in (((50, 0, 200), 3.0), ((70, 0, -60), 1.0), ((120, 0, 30), 1.4)):
        lt = bpy.data.lights.new("sun", "SUN")
        lt.energy = energy
        ob = bpy.data.objects.new("LGT_sun", lt)
        ob.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(ob)
    H, cen = 1.777, Vector((-0.02, 0.04, 0.04))          # her extent from fight_review (wufight4-6)
    ha, hb = bone_seg("R_Hand")
    cams = {}
    for name, dist, target, fov, res in (("fight", H / (0.46 * 2 * math.tan(math.radians(35))), cen, 70, (952, 400)),
                                         ("close", 1.1, Vector((ha.x * 0.6, 0, cen.z - 0.25)), 50, (800, 800)),
                                         ("hand", 0.5, (ha + hb) / 2, 50, (600, 600))):
        cam = bpy.data.cameras.new("CAM_" + name)
        cam.sensor_fit = "VERTICAL"
        cam.angle_y = math.radians(fov)
        cam.clip_start = 0.01
        co = bpy.data.objects.new("CAM_" + name, cam)
        sc.collection.objects.link(co)
        e = math.radians(9)
        co.location = target + Vector((0, -math.cos(e), math.sin(e))) * dist
        co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
        cams[name] = (co, res)
    return sc, cams


def render_set(sc, cams, tag):
    for deg in (0, 30, 50):
        for pose, names, suffix in ((pose_staff, cams, ""), (pose_arm, ("hand",), "arm")):
            pose(deg)
            for name in names:
                co, res = cams[name]
                sc.camera = co
                sc.render.resolution_x, sc.render.resolution_y = res
                sc.render.filepath = os.path.join(OUT, "%s_%s%s_%02d.png" % (tag, name, suffix, deg))
                bpy.ops.render.render(write_still=True)
    pose_staff(0)


def save_blend(keep, keep_arm, sc):
    """Put the scene back as it was and save: only the vertex weights change in the saved file."""
    for ob in [o for o in bpy.data.objects if o not in keep[8]]:
        bpy.data.objects.remove(ob)
    for coll, old in ((bpy.data.worlds, keep[9]), (bpy.data.lights, keep[10]), (bpy.data.cameras, keep[11])):
        for d in [d for d in coll if d not in old]:
            coll.remove(d)
    sc.world, sc.render.engine, sc.render.resolution_x, sc.render.resolution_y, sc.camera = keep[:5]
    for n, (mode, q, e) in keep_arm.items():
        pb = arm.pose.bones[n]
        pb.rotation_mode = mode
        pb.rotation_quaternion, pb.rotation_euler = q, e
    src = bpy.data.filepath
    bak = src.replace(".blend", ".pre_wfix.blend")
    if not os.path.exists(bak):
        shutil.copy2(src, bak)
    bpy.ops.wm.save_as_mainfile(filepath=src)
    print("WFIX saved %s (backup %s)" % (src, bak))


def load_weights(path):
    """Replace every bone-named vertex group weight of the skinned meshes with a skin_dump.py-format npz (pass 5b)."""
    import numpy as np
    z = np.load(path)
    names, bones = [str(x) for x in z["meshes"]], [str(x) for x in z["bones"]]
    for o in meshes:
        k = names.index(o.name)
        n = len(o.data.vertices)
        assert len(z["co%d" % k]) == n, o.name
        groups = {g.name: g for g in o.vertex_groups}
        for b in bones:
            if b in groups:
                groups[b].remove(list(range(n)))
        for v, b, w in zip(z["wv%d" % k].tolist(), z["wb%d" % k].tolist(), z["ww%d" % k].tolist()):
            if bones[b] not in groups:
                groups[bones[b]] = o.vertex_groups.new(name=bones[b])
            groups[bones[b]].add([v], w, "REPLACE")
        print("WFIX weights %s: %d vertices from %s" % (o.name, n, os.path.basename(path)))


def main():
    sc0 = bpy.context.scene
    pb0 = arm.pose.bones["R_Hand"]
    keep_arm = {n: (arm.pose.bones[n].rotation_mode, tuple(arm.pose.bones[n].rotation_quaternion),
                    tuple(arm.pose.bones[n].rotation_euler)) for n in ARM_TEST}
    keep = (sc0.world, sc0.render.engine, sc0.render.resolution_x, sc0.render.resolution_y, sc0.camera, pb0.rotation_mode,
            tuple(pb0.rotation_quaternion), tuple(pb0.rotation_euler), set(bpy.data.objects), set(bpy.data.worlds),
            set(bpy.data.lights), set(bpy.data.cameras))
    ha, hb = bone_seg("R_Hand")
    data = {o.name: gather(o) for o in meshes}
    line = staff_line(data)
    zs = sorted(line)
    print("WFIX shaft line %d bins, z %.2f..%.2f" % (len(zs), zs[0] * ZBIN, (zs[-1] + 1) * ZBIN))
    cls = {}
    for o in meshes:
        cls[o.name] = classify(o, data[o.name], line, ha, hb)
        kind, stray, loose, (nbs, nbh) = cls[o.name]
        if stray or loose:
            print("WFIX before %s: body on staff %d, body on far hand %d, staff verts off staff %d (staff verts %d of %d), max infl %d"
                  % (o.name, nbs, nbh, len(loose), kind.count("staff"), len(kind), max_influences(o)))
    if DIAG_ONLY:
        return
    if WEIGHTS:
        load_weights(WEIGHTS)
        if APPLY:
            save_blend(keep, keep_arm, sc0)
        return
    if STRETCH_ONLY:
        objs = [(o, cls[o.name][0]) for o in meshes]
        for deg in (30, 50):
            pose_staff(deg)
            print("WFIX stretch %d: %s" % (deg, edge_stretch(objs)))
        sc, cams = setup_views()
        render_set(sc, cams, "probe")
        return
    sc, cams = setup_views()
    objs = [(o, cls[o.name][0]) for o in meshes]
    st = {}
    for deg in (30, 50):
        pose_staff(deg)
        st[deg] = edge_stretch(objs)
    pose_staff(0)
    print("WFIX before stretch 30: %s; 50: %s" % (st[30], st[50]))
    render_set(sc, cams, "before")
    moved = sum(fix(o, data[o.name], cls[o.name][0], cls[o.name][1], cls[o.name][2]) for o in meshes)
    print("WFIX shaft gaps (1 cm bins, below the orb head): %s" % (shaft_gaps(objs) or "none"))
    moved_bits(objs, 50)
    left = 0
    for o in meshes:
        d2 = gather(o)
        kind, stray, loose, (nbs, nbh) = classify(o, d2, line, ha, hb)
        left += len(stray) + len(loose)
        if stray or loose or cls[o.name][1] or cls[o.name][2]:
            print("WFIX after %s: body on staff %d, body on far hand %d, staff verts off staff %d, max infl %d"
                  % (o.name, nbs, nbh, len(loose), max_influences(o)))
    for deg in (30, 50):
        pose_staff(deg)
        st[deg] = edge_stretch(objs)
    pose_staff(0)
    print("WFIX after stretch 30: %s; 50: %s" % (st[30], st[50]))
    print("WFIX moved %d, left %d" % (moved, left))
    render_set(sc, cams, "after")
    if APPLY and left == 0:
        save_blend(keep, keep_arm, sc)
    else:
        print("WFIX not saved (apply=%s, left=%d)" % (APPLY, left))


main()
