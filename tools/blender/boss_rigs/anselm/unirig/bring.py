"""UniRig's answer put onto our own points. bring(P, N, body, JOB) -> weights (points x joints of `names`), names.
The four runs sample the body at different places, so all samples are pooled; a sample counts only where the cloth faces the same way (the inside of a sleeve is not the arm)."""
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
TURN = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.0]])


def bring(P, N, JOB, body="body_whole", near=24):
    raw = np.load(Path(JOB) / (body + ".npz"), allow_pickle=True); runs = [np.load(Path(JOB) / "out" / ("%s_%d.npz" % (body, i))) for i in range(4)]; a, b = raw["joints"].astype(float), runs[0]["joints"].astype(float); s = np.linalg.norm(b - b.mean(0)) / np.linalg.norm(a - a.mean(0)); t = b.mean(0) - s * a.mean(0); assert np.abs(a * s + t - b).max() < 1e-5, "the joints came back moved"
    X = np.concatenate([r["vertices"] for r in runs]); K = np.concatenate([r["skin"] for r in runs]); on = cKDTree(raw["vertices"] * s + t).query(X)[1]; XN = raw["vertex_normals"][on].astype("f4"); tree = cKDTree(X); Q = P @ TURN.T * s + t; QN = (N @ TURN.T).astype("f4"); W = np.zeros((len(P), K.shape[1]), "f4")
    for i in range(0, len(P), 8000):
        d, j = tree.query(Q[i:i + 8000], near); g = np.clip((XN[j] * QN[i:i + 8000, None]).sum(2), 0, 1) ** 2 / (d + .004) ** 2 + 1e-6; W[i:i + 8000] = np.einsum("nk,nkj->nj", (g / g.sum(1, keepdims=True)).astype("f4"), K[j])
    W[W < .02] = 0; return W / W.sum(1, keepdims=True), [str(x) for x in raw["names"]]
