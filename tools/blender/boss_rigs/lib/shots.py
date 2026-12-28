"""Pose the real old and new boss files for a picture sheet. A boss's own shots file lists the shots and calls run().
shot: dict(name, label, clip=(name, seconds or 0..1 share as "50%"), extra={joint: 4x4} for the new rig, at=("Head", offset) or point, dir, span or dist (studs), ground)"""
import sys, os, json, numpy as np; HERE = "C:/Users/disha/AsurasPath/work/boss_rigs/"; sys.path[:0] = [HERE + "lib", HERE + "check3"]; from lab import *; from cliplib import read
class Rig:
    def __init__(s, glb): d = load_skin(glb); s.__dict__.update(d); s.rest = np.array(s.rest); s.ri = np.linalg.inv(s.rest)
    def mats(s, p):
        G = [None] * len(s.names)
        def g(i):
            if G[i] is None: L = s.rest[i] if s.parent[i] < 0 else s.ri[s.parent[i]] @ s.rest[i]; L = L @ p[s.names[i]] if s.names[i] in p else L; G[i] = L if s.parent[i] < 0 else g(s.parent[i]) @ L
            return G[i]
        return np.stack([g(i) for i in range(len(s.names))])
    def pose(s, p):
        G = s.mats(p); M = G @ s.ri; i = np.argsort(-s.W, 1)[:, :4]; w = np.take_along_axis(s.W, i, 1); w = w / w.sum(1, keepdims=True); X = np.zeros((len(s.P), 3)); Y = np.zeros_like(X)
        for k in range(4): A = M[i[:, k]]; X += w[:, k:k + 1] * (np.einsum("nij,nj->ni", A[:, :3, :3], s.P) + A[:, :3, 3]); Y += w[:, k:k + 1] * np.einsum("nij,nj->ni", A[:, :3, :3], s.N)
        return X, Y / np.maximum(np.linalg.norm(Y, axis=1, keepdims=True), 1e-9), G
def moment(clips, clip):
    if clip is None: return {}
    K = read(clips % clip[0]); t = np.array([k[0] for k in K]); w = clip[1]; w = t[-1] * float(w[:-1]) / 100 if isinstance(w, str) else w; return K[int(np.abs(t - w).argmin())][1]
def run(tag, live, new, clips, shots, out, U, preview=None, root=1.0):   # root: studs per model unit in the clips, which carry the body's offset in studs at scale 1 (Drust 5.5)
    A, B = Rig(live), Rig(new); os.makedirs(out, exist_ok=True); rows = []; cams = []; floor = float(A.P[:, 1].min())
    for w, r in (("live", A), ("new", B)):
        D = dict(T=r.T.astype(np.int32), UV=r.UV.astype(np.float32), part=np.array([(str(c)) for c in r.chunk[r.T[:, 0]]])); row = []
        for k, s in enumerate(shots):
            p = dict(moment(clips, s.get("clip"))); p.update({"Root": np.block([[p["Root"][:3, :3], p["Root"][:3, 3:] / root], [np.zeros((1, 3)), np.ones((1, 1))]])} if "Root" in p else {}); p = {**p, **{n: (p[n] @ m if n in p else m) for n, m in s.get("extra", {}).items()}} if w == "new" else p; X, Y, G = r.pose(p); D["P%d" % k], D["N%d" % k] = X.astype(np.float32), Y.astype(np.float32)
            if w == "live": j, o = s["at"]; C = G[A.names.index(j)]; R0 = C[:3, :3] @ A.rest[A.names.index(j)][:3, :3].T if s.get("follow", True) else np.eye(3); c = C[:3, 3] + R0 @ np.array(o); d = R0 @ np.array(s["dir"], float) if s.get("follow", True) else np.array(s["dir"], float); d /= np.linalg.norm(d); cams.append(dict(name="%s_%s" % (tag, s["name"]), label=s["label"], at=c.tolist(), dir=d.tolist(), up=(R0 @ [0, 1, 0]).tolist() if s.get("follow", True) else [0, 1, 0], span=s.get("span"), dist=s["dist"] / U if s.get("dist") else None, ground=s.get("ground", False)))
            if preview is not None: c = cams[k]; row.append(draw(X, r.T, tuple(c["dir"]), size=420, span=c["span"] or 2 * c["dist"] * .7, centre=tuple(c["at"]), up=tuple(c["up"]), tex=preview, UVc=r.UV[r.T]))
        rows.append(row); np.savez(os.path.join(out, "%s_%s.npz" % (tag, w)), **D)
    json.dump(dict(floor=floor, shots=cams), open(os.path.join(out, tag + ".json"), "w"), indent=1)
    if preview is not None: sheet(rows, os.path.join(out, tag + "_preview.png"), [[w + " " + s["name"] for s in shots] for w in ("old", "new")])
