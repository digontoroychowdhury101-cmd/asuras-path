"""Pack Anselm's body and our joints for UniRig: python make_job.py HANDDIR JOBDIR (HANDDIR/body_form1.npz from ../skeleton.py)."""
import json, shutil, sys
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE.parent), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from skeleton import PARENT, UP
from lab import load_skin, weld
D, JOB = Path(sys.argv[1]), Path(sys.argv[2]); JOB.mkdir(parents=True, exist_ok=True); b, H = np.load(D / "body_form1.npz"), np.load(D / "hands_form1.npz"); rest = load_skin(UP % "A")["rest"]
TURN = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.0]])      # our body looks along -z with y up, UniRig's along -y with z up
at = {str(n): k for k, n in enumerate(b["names"])}; head = {n: rest[at["Sk_" + n]][:3, 3] for n in PARENT if "Sk_" + n in at}; head.update({str(n): p for n, p in zip(b["order"], b["places"])})
P2 = {**PARENT, "RightHand": "RightForearmTwist", "LeftHand": "LeftForearmTwist"}; order = []      # for UniRig the twist stands in the arm's line; parents first, depth first
def walk(n): order.append(n); [walk(c) for c in P2 if P2[c] == n]
walk("LowerTorso"); J = np.array([head[n] for n in order]); tail = J.copy(); toe = np.load(D / "toe_lines.npy")
for k, n in enumerate(order):
    kids = [head[c] for c in order if P2[c] == n]; tail[k] = np.mean(kids, 0) if kids else J[k]
tail[order.index("Skull")] += (0, .75, 0); tail[order.index("RightToes")] += toe[0] * .22; tail[order.index("LeftToes")] += toe[1] * .22
for s in ("Right", "Left"):
    for f, tip in zip(("Thumb", "Index", "Middle", "Ring", "Little"), H[s + "_tips"]): tail[order.index(s + f + "3")] = tip
def pack(name, keep):
    w = weld(b["P"])[1]; T = w[b["T"][keep]]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]; ids, F = np.unique(T, return_inverse=True); F = F.reshape(-1, 3); V = np.zeros((w.max() + 1, 3)); V[w] = b["P"]; V = V[ids] @ TURN.T
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); vn = np.zeros_like(V); [np.add.at(vn, F[:, i], fn) for i in range(3)]; unit = lambda x: x / (np.linalg.norm(x, axis=1, keepdims=True) + 1e-12)
    m = np.tile(np.eye(4), (len(order), 1, 1)); m[:, :3, 3] = J @ TURN.T
    np.savez_compressed(JOB / (name + ".npz"), vertices=V.astype("f4"), vertex_normals=unit(vn).astype("f4"), faces=F.astype("i8"), face_normals=unit(fn).astype("f4"), joints=(J @ TURN.T).astype("f4"), tails=(tail @ TURN.T).astype("f4"), parents=np.array([None if P2[n] is None else order.index(P2[n]) for n in order], object), names=np.array(order), matrix_local=m.astype("f4"), skin=np.array(None), no_skin=np.array(None), path=np.array(None), cls=np.array(None))
    print(name, len(V), "points", len(F), "triangles", len(order), "joints")
c = b["chunk"][b["T"][:, 0]]; loose = np.array([any(k in str(x) for k in ("Hair", "Robe", "Bead", "Beard", "Coat", "Under", "Sash", "Mantle")) for x in np.unique(c)]); print("left out of the bare body:", np.unique(c)[loose])
pack("body_whole", np.ones(len(c), bool)); pack("body_bare", ~np.isin(c, np.unique(c)[loose])); [shutil.copy(HERE / f, JOB / f) for f in ("job.py", "flash_attn_shim.py")]
(JOB / "job.json").write_text(json.dumps({"what": "UniRig: skin weights for Anselm's own joints", "script": "job.py", "files": ["body_whole.npz", "body_bare.npz", "flash_attn_shim.py"], "expect": ["out/body_whole_0.npz", "out/body_bare_0.npz"], "minutes": 15, "where": "cloud", "gpu": "L4"}, indent=1))
