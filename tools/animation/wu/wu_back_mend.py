"""Mend the cracks on Hester's back that wu_split_staff.py's 8 Dec cut left (19 Dec).

The cut blanked every arm-to-torso triangle that stretched in a clip. On her back that took a whole seam where the
sleeve drapes meet the cape (L_Sleeve2/RobeLeft1, R_Sleeve2/RobeRight1, ...), and the blank strip read as torn mesh
(agy's blind read, 19 Dec). The uncut sculpt is a continuous cape there.

This restores those triangles from the uncut glb (back half only, z < BACK_Z, never one touching the staff) and spreads
the change of bone across the seam: within RINGS edge rings of the restored triangles, each vertex's weights are relaxed
toward its neighbours' (a harmonic blend, the outer ring held fixed), so no one triangle carries the whole pull of the arm.
Positions, normals, UVs and maps are untouched; only index, joint and weight bytes change, top 4 influences kept.

    python tools/animation/wu/wu_back_mend.py CUT.glb UNCUT.glb OUT.glb
Then: python tools/animation/wu/wu_split_staff.py --check OUT.glb BAKE_DIR   (must report 0 clips over the limits)
"""
import collections
import json
import os
import struct
import sys

import numpy as np

BACK_Z, ITERS = -0.02, 200
RINGS = int(os.environ.get("WU_MEND_RINGS", 8))   # edge rings the seam weights are blended over
STAFF = {"Staff", "StaffOrb"}


def load(path):
    b = bytearray(open(path, "rb").read())
    jl = struct.unpack_from("<I", b, 12)[0]
    return b, json.loads(bytes(b[20:20 + jl])), 20 + jl + 8


def view(b, js, binoff, i):
    a = js["accessors"][i]
    bv = js["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    dt = np.dtype({5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]])
    assert bv.get("byteStride", n * dt.itemsize) == n * dt.itemsize, "strided accessor"
    start = binoff + bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    return start, np.frombuffer(bytes(b[start:start + n * dt.itemsize * a["count"]]), dtype=dt).reshape(-1, n).copy()


def prims(js):
    return [(node["name"], pr) for node in js["nodes"] if "mesh" in node for pr in js["meshes"][node["mesh"]]["primitives"]]


def degenerate(T):
    return (T[:, 0] == T[:, 1]) & (T[:, 1] == T[:, 2])


def main(cut_path, uncut_path, out_path):
    b, js, off = load(cut_path)
    bu, ju, offu = load(uncut_path)
    names = [js["nodes"][k]["name"] for k in js["skins"][0]["joints"]]
    staff_ids = [names.index(s) for s in STAFF]
    P, J, W, I, restore = [], [], [], [], []
    for (_, pr), (_, pu) in zip(prims(js), prims(ju)):
        A = pr["attributes"]
        P.append(view(b, js, off, A["POSITION"])[1].astype(float))
        J.append(view(b, js, off, A["JOINTS_0"])[1])
        W.append(view(b, js, off, A["WEIGHTS_0"])[1])
        Ic, Iu = view(b, js, off, pr["indices"])[1], view(bu, ju, offu, pu["indices"])[1]
        assert Ic.shape == Iu.shape, "the two glbs must share a layout"
        Ic, Iu = Ic.reshape(-1, 3).astype(np.int64), Iu.reshape(-1, 3).astype(np.int64)
        dom = J[-1][np.arange(len(J[-1])), W[-1].argmax(1)]
        r = degenerate(Ic) & ~degenerate(Iu) & (P[-1][Iu].mean(1)[:, 2] < BACK_Z) & ~np.isin(dom[Iu], staff_ids).any(1)
        Ic[r] = Iu[r]
        I.append(Ic)
        restore.append(r)
    # one id per position across every chunk, so the copies at chunk and UV seams keep matching weights
    _, gid = np.unique(np.round(np.vstack(P) / 2e-5).astype(np.int64), axis=0, return_inverse=True)
    gid = gid.ravel()
    base = np.cumsum([0] + [len(p) for p in P])
    G = [gid[base[k]:base[k + 1]] for k in range(len(P))]
    ng = gid.max() + 1
    Wd = np.zeros((ng, len(names)))
    for k in range(len(P)):
        for c in range(4):
            Wd[G[k], J[k][:, c].astype(int)] = W[k][:, c]
    nbr = collections.defaultdict(set)
    for k in range(len(P)):
        T = G[k][I[k][~degenerate(I[k])]]
        for a, c in ((0, 1), (1, 2), (2, 0)):
            for u, v in zip(T[:, a].tolist(), T[:, c].tolist()):
                nbr[u].add(v)
                nbr[v].add(u)
    seed = set(np.concatenate([G[k][I[k][restore[k]]].ravel() for k in range(len(P))]).tolist())
    band, ring = set(seed), set(seed)
    for _ in range(RINGS):
        ring = {v for u in ring for v in nbr[u]} - band
        band |= ring
    band = np.array(sorted(band))
    rows = np.concatenate([[i] * len(nbr[v]) for i, v in enumerate(band)]).astype(int)
    cols = np.concatenate([sorted(nbr[v]) for v in band]).astype(int)
    deg = np.bincount(rows, minlength=len(band))[:, None]
    for _ in range(ITERS):     # Jacobi relaxation; the ring just outside the band stays fixed
        acc = np.zeros((len(band), Wd.shape[1]))
        np.add.at(acc, rows, Wd[cols])
        Wd[band] = acc / deg
    top = np.argsort(-Wd[band], 1)[:, :4]
    tw = np.take_along_axis(Wd[band], top, 1)
    tw /= tw.sum(1, keepdims=True)
    newJ, newW = np.zeros((ng, 4), np.uint8), np.zeros((ng, 4), np.float32)
    newJ[band], newW[band] = top, tw
    inband = np.zeros(ng, bool)
    inband[band] = True
    for k, (name, pr) in enumerate(prims(js)):
        m = inband[G[k]]
        if not m.any() and not restore[k].any():
            continue
        J[k][m], W[k][m] = newJ[G[k][m]], newW[G[k][m]]
        A = pr["attributes"]
        for acc_i, arr in ((A["JOINTS_0"], J[k]), (A["WEIGHTS_0"], W[k]), (pr["indices"], I[k])):
            s, old = view(b, js, off, acc_i)
            raw = arr.astype(old.dtype).tobytes()
            assert len(raw) == old.nbytes
            b[s:s + len(raw)] = raw
        print("%s: restored %d triangles, reweighted %d vertices" % (name, int(restore[k].sum()), int(m.sum())))
    open(out_path, "wb").write(bytes(b))
    print("band %d vertices over %d rings from %d seam vertices -> %s" % (len(band), RINGS, len(seed), out_path))


if __name__ == "__main__":
    main(*sys.argv[1:4]) if len(sys.argv) == 4 else sys.exit(__doc__)
