"""Hester phase 2 skin, pass 5b settle (Wu 70951281, 20 Dec): pass 5's weights made tear-free against the live skin.

    python wu_p2_settle.py <live.npz with mats> <rule.npz> <out 5b.npz>

live.npz is skin_dump.py on the .pre_wfix rig with the P2 bakes; rule.npz is skin_dump.py on a copy of that rig after
wu_p2_staff_weights.py --apply. Of the rule's changes it keeps:
  - the shaft: vertices it put on Staff/StaffOrb (the gold-bar fix), as the rule left them;
  - robe strays it took off the staff, re-solved as the harmonic blend of the body rim they touch in their island (an
    exact Laplace solve), or as one rigid weight set (their mean) where a piece has no body rim;
and puts every other change back to live. Then any island that edge_proof.py still finds tearing (an edge newly over 1.5x
its rest length where live is not) or carrying a small piece off its surface goes back to live whole, and the proof runs
again until clean. Exits non-zero if five sweeps do not reach zero."""
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy.sparse import coo_matrix, csr_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import spsolve

LIVE, RULE, OUT = sys.argv[1:4]
PROOF = os.path.join(os.path.dirname(os.path.abspath(__file__)), "edge_proof.py")
L, R = np.load(LIVE), np.load(RULE)
bones = list(L["bones"])
B = len(bones)
ST = [bones.index("Staff"), bones.index("StaffOrb")]


def dense(z, k):
    n = len(L["co%d" % k])
    return csr_matrix(coo_matrix((z["ww%d" % k], (z["wv%d" % k], z["wb%d" % k].astype(np.int64))), shape=(n, B))).toarray()


def islands(k):
    n, ed = len(L["co%d" % k]), L["ed%d" % k]
    return connected_components(coo_matrix((np.ones(len(ed)), (ed[:, 0], ed[:, 1])), shape=(n, n)), directed=False)[1]


def clean(X):
    X[X < 1e-3] = 0
    for r in range(len(X)):
        X[r, np.argsort(-X[r])[4:]] = 0
    return X / X.sum(1, keepdims=True)


def settle(k):
    n, ed = len(L["co%d" % k]), L["ed%d" % k]
    W0, W1 = dense(L, k), dense(R, k)
    ch = np.abs(W0 - W1).max(1) > 1e-4
    s0, s1 = W0[:, ST].sum(1), W1[:, ST].sum(1)
    shaft, free = ch & (s1 > 0.5), ch & (s0 > 0.5) & (s1 < 0.5)
    W = W0.copy()
    W[shaft] = W1[shaft]
    if free.any():
        keep = (W[:, ST].sum(1) < 0.5) | free            # never blend from a vertex still riding the staff
        e = ed[(free[ed[:, 0]] | free[ed[:, 1]]) & keep[ed[:, 0]] & keep[ed[:, 1]]]
        A = csr_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(n, n))
        fi, ri = np.where(free)[0], np.where(~free)[0]
        Aff = A[fi][:, fi]
        nc, lab = connected_components(Aff, directed=False)
        has_rim = np.zeros(nc, bool)
        np.logical_or.at(has_rim, lab, np.asarray(A[fi][:, ri].sum(1)).ravel() > 0)
        X = W1[fi].copy()
        g = np.where(has_rim[lab])[0]
        if len(g):
            M = (diags(np.asarray(A[fi[g]].sum(1)).ravel()) - Aff[g][:, g]).tocsc()
            rhs = A[fi[g]][:, ri] @ W[ri]
            X[g] = np.column_stack([spsolve(M, rhs[:, j]) if rhs[:, j].any() else np.zeros(len(g)) for j in range(B)])
        for c in np.unique(lab[~has_rim[lab]]):
            X[lab == c] = W1[fi[lab == c]].mean(0)
        W[fi] = clean(X)
    return W


def save(path, Ws):
    out = {f: R[f] for f in R.files}
    for k, W in Ws.items():
        v, b = np.nonzero(W > 1e-6)
        out["wv%d" % k], out["wb%d" % k], out["ww%d" % k] = v.astype(np.int32), b.astype(np.int16), W[v, b].astype(np.float32)
    np.savez_compressed(path, **out)


def proof(path, tmp, tag):
    nf, df = os.path.join(tmp, "new_%s.npy" % tag), os.path.join(tmp, "drift_%s.npy" % tag)
    r = subprocess.run([sys.executable, PROOF, LIVE, path, tag, nf, df], capture_output=True, text=True, check=True)
    print("\n".join(x for x in r.stdout.splitlines() if x.startswith("==")))
    return np.load(nf), np.load(df)


Ws = {k: settle(k) for k in range(len(L["meshes"]))}
with tempfile.TemporaryDirectory() as tmp:
    for sweep in range(6):
        cand = os.path.join(tmp, "c%d.npz" % sweep)
        save(cand, Ws)
        new, drift = proof(cand, tmp, "sweep%d" % sweep)
        if not len(new) and not len(drift):
            save(OUT, Ws)
            print("SETTLE clean after %d revert sweep(s): %s" % (sweep, OUT))
            break
        if sweep == 5:
            sys.exit("SETTLE not clean after five sweeps")
        back = 0
        for k in sorted(set(new[:, 0].astype(int)) | set(drift[:, 0].astype(int))):
            lab = islands(k)
            hit = np.r_[new[new[:, 0] == k, 1], drift[drift[:, 0] == k, 1]].astype(int)
            mem = np.isin(lab, lab[hit])
            W0 = dense(L, k)
            back += int((np.abs(Ws[k][mem] - W0[mem]).max(1) > 1e-4).sum())
            Ws[k][mem] = W0[mem]
        print("SETTLE sweep %d: %d vertices in tearing islands back to live" % (sweep + 1, back))
