"""Cut Wu's arms and staff free of her robe where the supplied sculpt fused them (8 Dec 2026).

The sculpt fuses the staff to the robe and the sleeves to the hips and robe. The rig binds each side
to its own bone, so when an authored clip moves the arm or staff, the triangles that bridge the two
stretch into visible "rungs": up to 1.3 glb units (about 4 studs at the template's scale 3.2) in P2's
BloodflameRitual. This script degenerates those triangles in place: all three indices are set to the
first vertex, so they draw nothing. Byte layout, vertices, UVs and maps stay the same, and the same
uploaded maps still fit.

A triangle is cut when it joins an arm-chain vertex to a torso vertex (hips, spine, robe, collar,
root, neutral) and stretches over any frame of the baked clips by more than a limit. The limit is
CUT_DISTAL glb units for the forearm, hand and sleeves, which never meet the chest in a real garment.
For the upper arm it is CUT_UPPER, so the shoulder seam stays whole. A staff or orb triangle joined to anything but the hand is cut at
any stretch. Each vertex belongs to the bone with its largest weight. Robe-to-robe seams and the
shoulder are never touched.

    python tools/animation/wu/wu_split_staff.py IN.glb BAKE_DIR OUT.glb
    python tools/animation/wu/wu_split_staff.py --check LIVE.glb BAKE_DIR     (writes nothing; one line per clip)
"""
import glob, json, os, struct, sys
import numpy as np

CUT_DISTAL, CUT_UPPER = 0.08, 0.30
STAFF = {"Staff", "StaffOrb"}
ARM = {s + n for s in ("L_", "R_") for n in ("UpperArm", "Forearm", "Hand", "Sleeve1", "Sleeve2")} | STAFF
TORSO_PREFIX = ("Hips", "Spine", "Robe", "Collar", "Root", "neutral")


def load(path):
    b = bytearray(open(path, "rb").read())
    jl = struct.unpack_from("<I", b, 12)[0]
    js = json.loads(bytes(b[20:20 + jl]))
    return b, js, 20 + jl + 8   # bin chunk data starts after its 8-byte header


def main(src, bake, dst=None):
    b, js, binoff = load(src)
    CT = {5121: ("B", 1, np.uint8), 5123: ("H", 2, np.uint16), 5125: ("I", 4, np.uint32), 5126: ("f", 4, np.float32)}

    def view(i):
        a = js["accessors"][i]; bv = js["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        _, sz, dt = CT[a["componentType"]]
        assert bv.get("byteStride", n * sz) == n * sz, "strided accessor"
        start = binoff + bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        return start, np.frombuffer(bytes(b[start:start + n * sz * a["count"]]), dtype=dt).reshape(-1, n), dt

    def acc(i):
        a = js["accessors"][i]; v = view(i)[1].astype(float)
        if a.get("normalized") and a["componentType"] != 5126:
            v /= 255.0 if a["componentType"] == 5121 else 65535.0
        return v

    def qm(q):
        w, x, y, z = q
        return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])

    def local(n):
        if "matrix" in n:
            return np.array(n["matrix"]).reshape(4, 4).T
        M = np.eye(4); r = n.get("rotation", [0, 0, 0, 1])
        M[:3, :3] = qm([r[3], r[0], r[1], r[2]]) * np.array(n.get("scale", [1, 1, 1]))
        M[:3, 3] = n.get("translation", [0, 0, 0])
        return M

    parent = {c: i for i, n in enumerate(js["nodes"]) for c in n.get("children", [])}
    skin = js["skins"][0]
    names = np.array([js["nodes"][j]["name"] for j in skin["joints"]])
    IBM = acc(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)

    def joints(Q):
        cache = {}
        def world(i):
            if i in cache: return cache[i]
            n = js["nodes"][i]; L = local(n)
            if n.get("name") in Q:
                R = np.eye(4); R[:3, :3] = qm(Q[n["name"]]); L = L @ R
            cache[i] = (world(parent[i]) if i in parent else np.eye(4)) @ L
            return cache[i]
        return np.array([world(j) @ IBM[k] for k, j in enumerate(skin["joints"])])

    def scan(mats, live_only=False):
      for node in js["nodes"]:
          if "mesh" not in node: continue
          for pr in js["meshes"][node["mesh"]]["primitives"]:
              A = pr["attributes"]
              if "JOINTS_0" not in A: continue
              P = acc(A["POSITION"]); J = acc(A["JOINTS_0"]).astype(int); W = acc(A["WEIGHTS_0"])
              W = W / W.sum(1, keepdims=True)
              start, I, dt = view(pr["indices"]); I = I.reshape(-1, 3).astype(np.int64)
              dom = names[J[np.arange(len(J)), W.argmax(1)]]
              arm = np.isin(dom, list(ARM)); staff = np.isin(dom, list(STAFF))
              torso = np.array([d.startswith(TORSO_PREFIX) for d in dom])
              hand_ok = np.isin(dom, list(STAFF | {"R_Hand"}))
              cand_arm = arm[I].any(1) & torso[I].any(1)
              cand_staff = staff[I].any(1) & ~hand_ok[I].all(1)
              if live_only:  # the check also catches a robe triangle partly bound to the staff, and skips cut (degenerate) ones
                  ws = np.zeros(len(J))
                  for i in range(4):
                      ws += np.where(np.isin(names[J[:, i]], list(STAFF)), W[:, i], 0.0)
                  cand_staff = (cand_staff | ((ws[I] >= 0.25).any(1) & (ws[I] < 0.25).any(1))) & (I[:, 0] != I[:, 1]) & (I[:, 1] != I[:, 2])
                  cand_arm = cand_arm & (I[:, 0] != I[:, 1]) & (I[:, 1] != I[:, 2])
              cand = np.nonzero(cand_arm | cand_staff)[0]
              if len(cand) == 0: continue
              sub = I[cand]; verts = np.unique(sub)
              remap = {v: k for k, v in enumerate(verts)}
              Ph = np.c_[P[verts], np.ones(len(verts))]; Jv, Wv = J[verts], W[verts]
              rest = np.max([np.linalg.norm(P[sub[:, a]] - P[sub[:, c]], axis=1) for a, c in ((0, 1), (1, 2), (0, 2))], axis=0)
              loc = np.vectorize(remap.get)(sub)
              worst = np.zeros(len(cand))
              for JM in mats:
                  V = np.zeros((len(verts), 4))
                  for i in range(4):
                      V += Wv[:, i:i + 1] * np.einsum("nij,nj->ni", JM[Jv[:, i]], Ph)
                  e = np.max([np.linalg.norm(V[loc[:, a], :3] - V[loc[:, c], :3], axis=1) for a, c in ((0, 1), (1, 2), (0, 2))], axis=0)
                  worst = np.maximum(worst, e - rest)
              distal = (arm & ~np.isin(dom, ["L_UpperArm", "R_UpperArm"]))[sub].any(1)
              yield node, pr, I, start, dt, cand, cand_staff, worst, distal

    clips = {os.path.basename(path)[:-5]: [joints(f["q"]) for f in json.load(open(path))["frames"]]
             for path in sorted(glob.glob(os.path.join(bake, "*.json")))}
    if dst is None:
        return check(clips, scan)
    frames = [m for ms in clips.values() for m in ms]
    total = cut_staff = cut_arm = 0
    for node, pr, I, start, dt, cand, cand_staff, worst, distal in scan(frames):
        kill = cand[(cand_staff[cand]) | (worst > np.where(distal, CUT_DISTAL, CUT_UPPER))]
        cut_staff += int(cand_staff[kill].sum()); cut_arm += int((~cand_staff[kill]).sum())
        if len(kill):
            I[kill] = I[kill][:, :1]
            b[start:start + I.size * np.dtype(dt).itemsize] = I.astype(dt).tobytes()
        total += len(kill)
        print("%s: cut %d of %d triangles (staff %d), worst kept stretch %.3f"
              % (node["name"], len(kill), len(I), int(cand_staff[kill].sum()),
                 float(worst[~np.isin(cand, kill)].max()) if len(cand) > len(kill) else 0.0))
    open(dst, "wb").write(bytes(b))
    print("cut %d triangles (%d staff, %d arm) over %d clip frames -> %s" % (total, cut_staff, cut_arm, len(frames), dst))


def check(clips, scan):
    """--check: the cut mesh must hold in every clip (orchestrator, 18 Dec: staff-to-robe "rungs" must not return). Measures,
    without writing, the triangles still drawn that join a staff or arm vertex to the torso or robe, and also those mixing a
    vertex bound mostly to the staff with one that is not; a staff one stretching past CUT_DISTAL, or an arm one past the cut
    limits, fails its clip."""
    bad = 0
    for name, mats in clips.items():
        n_staff = n_arm = 0; worst_staff = worst_arm = 0.0
        for node, pr, I, start, dt, cand, cand_staff, worst, distal in scan(mats, live_only=True):
            over = worst > np.where(cand_staff[cand], CUT_DISTAL, np.where(distal, CUT_DISTAL, CUT_UPPER))
            s = cand_staff[cand]
            n_staff += int((over & s).sum()); n_arm += int((over & ~s).sum())
            worst_staff = max(worst_staff, float(worst[s].max()) if s.any() else 0.0)
            worst_arm = max(worst_arm, float(worst[~s].max()) if (~s).any() else 0.0)
        flag = "FAIL" if n_staff or n_arm else "ok  "
        bad += flag == "FAIL"
        print("%s %-28s staff-robe over %d (worst %.3f)  arm-torso over %d (worst %.3f)" % (flag, name, n_staff, worst_staff, n_arm, worst_arm))
    print("%d of %d clips stretch past the cut limits" % (bad, len(clips)))
    return bad


if __name__ == "__main__":
    if sys.argv[1] == "--check":  # python wu_split_staff.py --check LIVE.glb BAKE_DIR: report only, exit 1 on any clip over
        sys.exit(1 if main(sys.argv[2], sys.argv[3]) else 0)
    main(*sys.argv[1:4])
