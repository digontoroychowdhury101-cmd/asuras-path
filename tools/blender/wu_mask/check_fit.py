"""Does the mask fit Hester's head? Casts rays along her forward axis (glTF +z) through the rig glb's head meshes at
points across the mask and reports, per design: the gap from the mask's back to the nearest surface behind it (face,
fringe), the gap from its front to the nearest surface in front (the bead strings) and any surface caught between.

    python tools/blender/wu_mask/check_fit.py work/boss_import/wu/rig_p1/SovereignWuPhase1_rig.glb [more.glb]

Rest pose only; the clips' extremes are checked in Blender once a design is chosen."""
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import mask_shape as M  # noqa: E402

CT = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def head_tris(path):
    b = Path(path).read_bytes()
    jl = struct.unpack_from("<I", b, 12)[0]
    js = json.loads(b[20:20 + jl])
    bin0 = 20 + jl + 8

    def acc(i):
        a = js["accessors"][i]
        v = js["bufferViews"][a["bufferView"]]
        n = a["count"] * NC[a["type"]]
        return np.frombuffer(b, CT[a["componentType"]], n, bin0 + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(a["count"], -1)

    out = []
    for n in js["nodes"]:   # skinned meshes sit in the armature's rest frame: no node transform applies
        if "mesh" not in n:
            continue
        for p in js["meshes"][n["mesh"]]["primitives"]:
            P = acc(p["attributes"]["POSITION"]).astype(float)
            T = P[acc(p["indices"]).reshape(-1, 3)]
            keep = (T[:, :, 1].max(1) > M.CY - 0.12) & (T[:, :, 1].min(1) < M.CY + 0.12) & (np.abs(T[:, :, 0] - M.FACE_X).min(1) < 0.09)
            out.append(T[keep])
    return np.concatenate(out)


def hits_along_z(T, x, y):
    """z of every triangle crossed by the vertical-in-z line through (x, y)."""
    a, b, c = T[:, 0, :2], T[:, 1, :2], T[:, 2, :2]
    p = np.array([x, y])
    d = (b[:, 1] - c[:, 1]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 1] - c[:, 1])
    ok = np.abs(d) > 1e-14
    d = np.where(ok, d, 1)
    l1 = ((b[:, 1] - c[:, 1]) * (p[0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (p[1] - c[:, 1])) / d
    l2 = ((c[:, 1] - a[:, 1]) * (p[0] - c[:, 0]) + (a[:, 0] - c[:, 0]) * (p[1] - c[:, 1])) / d
    l3 = 1 - l1 - l2
    inside = ok & (l1 >= 0) & (l2 >= 0) & (l3 >= 0)
    return (l1 * T[:, 0, 2] + l2 * T[:, 1, 2] + l3 * T[:, 2, 2])[inside]


def fit(T, kind, step=6):
    pts = M.grid(kind)
    back_gap, front_gap, clash = 1.0, 1.0, []
    for row in pts[::step]:
        for q in row[::step]:
            if q is None:   # broken away (the P2 remnant)
                continue
            (x, y, zf), (_, _, zb), _ = q
            z = hits_along_z(T, x, y)
            behind, ahead = z[z < zb], z[z > zf]
            between = z[(z >= zb) & (z <= zf)]
            if behind.size:
                back_gap = min(back_gap, zb - behind.max())
            if ahead.size:
                front_gap = min(front_gap, ahead.min() - zf)
            if between.size:
                clash.append((round(x, 3), round(y, 3), round(float(between.max() - zb), 4)))
    return back_gap, front_gap, clash


if __name__ == "__main__":
    bad = 0
    for glb in sys.argv[1:]:
        M.use_fit("p2" if "Phase2" in Path(glb).stem else "p1")
        T = head_tris(glb)
        for k in M.DESIGNS + M.DETAIL:
            bg, fg, clash = fit(T, k)
            bad += len(clash)
            print("%s %s back gap %.4f front gap %.4f clashes %d %s" % (Path(glb).stem, k, bg, fg, len(clash), clash[:4]))
    sys.exit(1 if bad else 0)
