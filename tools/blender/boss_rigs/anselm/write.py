"""Anselm's first form as model files: python write.py OUTDIR NEWDIR (OUTDIR/body_done.npz from body.py) -> NEWDIR/Anselm_P1_A.glb and _B.glb. The old 123 joints keep name, place and order; the new ones hang beside them under Root, so the old clips play on."""
import os, sys
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from write_all import write_all
from lab import load_skin
from skeleton import UP
MOST = 18000      # triangles in one mesh; Roblox takes 20000


def pieces(b):
    """one piece a chunk; a point is doubled only where the picture is cut"""
    P, N, W, F, C, who = (b[k] for k in ("P", "N", "W", "F", "C", "who")); out = {}
    for n in np.unique(who):
        t = np.flatnonzero(who == n); parts = [t]
        while max(map(len, parts)) > MOST: big = max(range(len(parts)), key=lambda i: len(parts[i])); q = parts.pop(big); c = P[F[q]].mean(1); o = np.argsort(c[:, np.ptp(c, 0).argmax()]); parts += [q[o[:len(o) // 2]], q[o[len(o) // 2:]]]
        for i, q in enumerate(parts):
            key = np.c_[F[q].reshape(-1), np.round(C[q].reshape(-1, 2) * 2 ** 20).astype(np.int64)]; u, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); v = u[:, 0].astype(int); T = inv.reshape(-1, 3); T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0])]; out[str(n) + ("" if i == 0 else "_x%d" % i)] = (P[v], N[v], C[q].reshape(-1, 2)[first], T, W[v])
    return out


if __name__ == "__main__":
    O, new = sys.argv[1:3]; os.makedirs(new, exist_ok=True); b = np.load(O + "/body_done.npz"); names, order, beads = [str(x) for x in b["names"]], [str(x) for x in b["order"]], b["beads"]; A = pieces(b); used = set(); print(len(A), "pieces,", sum(len(p[3]) for p in A.values()), "triangles, largest", max(len(p[3]) for p in A.values()))
    for half in "AB":
        d = load_skin(UP % half); J = [dict(name=n, parent=names[p] if p >= 0 else None, rest=d["rest"][i]) for i, (n, p) in enumerate(zip(d["names"], d["parent"]))]; root = J[0]["name"]
        for n, at in zip(order, b["places"]): m = np.eye(4); m[:3, 3] = at; J.append(dict(name=n if n.startswith("Bead") else "Sk_" + n, parent=root, rest=m))
        for j, f in zip([j for j in J if j["name"].startswith("Bead")], beads, strict=True): j["rest"] = f
        old = set(d["chunk"].astype(str)); mine = [n for n in A if n not in used and (half == "B" or n in old or n.split("_x")[0] in old)]; used |= set(mine)
        write_all(UP % half, "%s/Anselm_P1_%s.glb" % (new, half), J, [(n, *A[n]) for n in mine], len(names)); r = load_skin("%s/Anselm_P1_%s.glb" % (new, half)); assert list(r["names"])[:len(names)] == names and np.abs(r["rest"][:len(names)] - d["rest"]).max() < 1e-6; print(half, len(mine), "pieces,", len(r["names"]), "joints, old ones untouched")
    assert used == set(A), "a piece in neither file"
