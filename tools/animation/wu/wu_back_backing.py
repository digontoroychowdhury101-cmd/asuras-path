"""Back the sleeve-seam triangles the stretch cut still blanks on Hester's back, so no hole shows from behind (20 Dec 2026).

wu_back_mend.py restores the cape the 8 Dec cut took, but wu_split_staff.py must still blank the triangles that stretch
past its limits in a clip (on the proposal, 19: 14 behind her and 5 on the side edge, where the sleeve drapes meet the cape: the "rungs" may not return). Each
blanked back triangle gets a backing: a copy of its uncut triangle, grown GROW times about its centre so it tucks under its
neighbours, set BACK_IN glb units inside the cloth, and skinned wholly to the cape side (all three corners take the
weights of the corner that belongs to the torso), so it never stretches with the arm. UVs and normals are copied, so it
samples the same cape texture. Nothing else changes.

    python tools/animation/wu/wu_back_backing.py CUT.glb UNCUT.glb OUT.glb
Prints how many blanked back triangles were backed.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import wu_even_strands as E  # noqa: E402  (dense glb load/save)

BACK_Z, BACK_IN, GROW = -0.02, 0.003, 1.6   # any corner behind BACK_Z: the 5 side-edge holes a side camera finds count too (20 Dec)
TORSO_PREFIX = ("Hips", "Spine", "Robe", "Collar", "Root", "neutral")
STAFF = {"Staff", "StaffOrb"}


def main(cut, uncut, out):
    j, A = E.load(cut)
    ju, Au = E.load(uncut)
    names = [j["nodes"][k]["name"] for k in j["skins"][0]["joints"]]
    torso = np.array([n.startswith(TORSO_PREFIX) for n in names])
    staff = [names.index(s) for s in STAFF]
    prims = [pr for node in j["nodes"] if "mesh" in node for pr in j["meshes"][node["mesh"]]["primitives"]]
    primsu = [pr for node in ju["nodes"] if "mesh" in node for pr in ju["meshes"][node["mesh"]]["primitives"]]
    get = lambda AA, pr, k: AA[pr["attributes"][k]]
    deg = lambda T: (T[:, 0] == T[:, 1]) & (T[:, 1] == T[:, 2])
    backed = 0
    for pr, pu in zip(prims, primsu):
        I = A[pr["indices"]].reshape(-1, 3).astype(np.int64)
        Iu = Au[pu["indices"]].reshape(-1, 3).astype(np.int64)
        if I.shape != Iu.shape:   # a chunk wu_even_strands rewrote (the bead strands, at the front): no back cape there
            continue
        P, J, W = (get(Au, pu, k) for k in ("POSITION", "JOINTS_0", "WEIGHTS_0"))
        dom = J[np.arange(len(J)), W.argmax(1)]
        holes = np.where(deg(I) & ~deg(Iu) & (P[Iu][:, :, 2].min(1) < BACK_Z) & ~np.isin(dom[Iu], staff).any(1))[0]
        if not len(holes):
            continue
        T = Iu[holes]
        anchor = np.array([next((v for v in t if torso[dom[v]]), t[0]) for t in T])   # the corner on the cape side
        assert torso[dom[anchor]].all(), "a hole with no cape-side corner"
        new = {k: get(Au, pu, k)[T.ravel()].copy() for k in E.ATTRS}
        c = P[T].mean(1, keepdims=True)
        pos = (c + (P[T] - c) * GROW).reshape(-1, 3)
        new["POSITION"] = pos - BACK_IN * new["NORMAL"]
        new["JOINTS_0"] = np.repeat(J[anchor], 3, 0)
        new["WEIGHTS_0"] = np.repeat(W[anchor], 3, 0)
        n0 = len(get(A, pr, "POSITION"))
        for k in E.ATTRS:
            A[pr["attributes"][k]] = np.vstack([get(A, pr, k), new[k].astype(get(A, pr, k).dtype)])
        K = np.vstack([I, n0 + np.arange(3 * len(T)).reshape(-1, 3)])
        assert K.max() < 65536 and len(K) <= E.TRI_CAP, (len(K), K.max())
        A[pr["indices"]] = K.reshape(-1, 1).astype(A[pr["indices"]].dtype)
        backed += len(T)
    size = E.save(out, j, A)
    print("backed %d blanked back triangles; %.2f MiB -> %s" % (backed, size / 2 ** 20, out))
    assert backed and size <= 20 * 2 ** 20


if __name__ == "__main__":
    main(*sys.argv[1:4]) if len(sys.argv) == 4 else sys.exit(__doc__)
