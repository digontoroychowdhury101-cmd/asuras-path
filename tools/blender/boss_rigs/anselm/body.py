"""Anselm's first form put together: mended cloth, beard, hair and sleeve parted, the whole necklace, his boots' weights from UniRig; then six bends measured and drawn.
python body.py OUTDIR [draw]: OUTDIR/body_mended.npz (mend.py) -> OUTDIR/body_done.npz, OUTDIR/bends.png"""
import sys
from collections import Counter
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE / "unirig")]
import necklace, part
from bring import bring
from skeleton import ORDER, joints, pose, riders, UP, PARENT
from lab import load_skin, rot, edges, draw, sheet
JOB = "C:/Users/disha/AsurasPath/work/boss_rigs/anselm/skeleton/unirig_job"; bare = lambda who: np.char.replace(np.char.rstrip(who.astype(str), "_0123456789"), "Shen1_", "")


def boots(m, al):
    """how foot and toes share their points: from UniRig, which bends the boots more evenly; who holds the foot at all stays ours"""
    for s in ("Right", "Left"): f, t = al.index("Sk_%sFoot" % s), al.index(s + "Toes"); ids = np.flatnonzero(m["W"][:, f] + m["W"][:, t] > 0); U, un = bring(m["P"][ids], m["N"][ids], JOB); a, b = U[:, un.index(s + "Foot")], U[:, un.index(s + "Toes")]; both = m["W"][ids, f] + m["W"][ids, t]; r = np.where(a + b > .1, b / np.maximum(a + b, 1e-9), m["W"][ids, t] / both); m["W"][ids, t] = both * r; m["W"][ids, f] = both * (1 - r)
    return m


def sleeves(m, al):
    """His sleeves are gathered into the wraps: they belong to the arm. Their cloth joints hang on a ring at the elbow that collapses when it bends and flips them over (up to 180 degrees), so upper arm and forearm take their skin, changing softly across the elbow. The shoulder flaps keep half their swing, the rest goes to the shoulder blade."""
    W, P, d = m["W"].copy(), m["P"], load_skin(UP % "A"); at = lambda n: d["rest"][list(d["names"]).index("Sk_" + n)][:3, 3]; unit = lambda v: v / np.linalg.norm(v)
    for s in ("Left", "Right"):
        a, e, h = (at(s + x) for x in ("UpperArm", "LowerArm", "Hand")); k = [al.index("Cl_%sSleeve_%d_1" % (s[0], i)) for i in range(3)]; v = np.flatnonzero(W[:, k].sum(1) > 0); t = np.clip(((P[v] - e) @ unit(unit(e - a) + unit(h - e)) + .25) / .5, 0, 1); low = t * t * (3 - 2 * t); own = W[v][:, k].sum(1); W[np.ix_(v, k)] = 0; W[v, al.index("Sk_%sUpperArm" % s)] += own * (1 - low); W[v, al.index("Sk_%sLowerArm" % s)] += own * low
        for i in range(3): k = al.index("Cl_%sMantle_%d_1" % (s[0], i)); half = W[:, k] / 2; W[:, k] -= half; W[:, al.index(s + "ShoulderBlade")] += half
    j = np.argpartition(-W, 4, 1)[:, 4:]; np.put_along_axis(W, j, 0, 1); return {**m, "W": W / W.sum(1, keepdims=True)}


def chest(m, al):
    """The front of his chest still hung on the joints of the old necklace and the beard: a pole held before him pushed it out like a flap."""
    W, w = m["W"].copy(), bare(m["who"])
    for pieces, old in ((("UpperTorso", "LeftMantle", "RightMantle", "Head"), "Cl_Beads"), (("UpperTorso",), "Cl_Beard")):
        v = np.unique(m["F"][np.isin(w, pieces)]); k = [i for i, n in enumerate(al) if n.startswith(old)]; W[v, al.index("Chest")] += W[np.ix_(v, k)].sum(1); W[np.ix_(v, k)] = 0
    return {**m, "W": W}


def even(m):
    """The hold runs softly from joint to joint inside each group of pieces; points shared with another group stay as they are, so no seam opens."""
    W, F, w = m["W"].copy(), m["F"], bare(m["who"]); e = np.vstack([F[:, :2], F[:, 1:], F[:, [2, 0]]]); N = coo_matrix((np.ones(len(e), "f4"), e.T), shape=(len(W),) * 2).tocsr(); N = ((N + N.T) > 0).astype("f4"); arm = [s + x for s in ("Left", "Right") for x in ("Mantle", "UpperArm", "LowerArm")]
    for pieces, turns in ((["UpperTorso", "LowerTorso"] + arm, 20), ([s + x for s in ("Left", "Right") for x in ("UpperLeg", "LowerLeg")], 20), (["HairBack", "Beard"], 8), (["Robe" + x for x in ("Left", "Right", "Front", "Back", "Inner")], 20)):
        q = np.isin(w, pieces); v = np.setdiff1d(F[q], F[~q]); M = N[v]; n = np.asarray(M.sum(1)).astype("f4")
        for _ in range(turns): W[v] += .5 * (M @ W / n - W[v])
    j = np.argpartition(-W, 4, 1)[:, 4:]; np.put_along_axis(W, j, 0, 1); return {**m, "W": W / W.sum(1, keepdims=True)}


def adopt(m):
    """a loose scrap of the robe lying in the surface of a sleeve is the sleeve's own: it follows the arm, not the hip"""
    F, w = m["F"], bare(m["who"]); e = np.vstack([F[:, :2], F[:, 1:]]); L = connected_components(coo_matrix((np.ones(len(e)), e.T), shape=(len(m["P"]),) * 2), False)[1][F[:, 0]]; n = np.bincount(L); sleeve = np.unique(F[np.isin(w, [s + a + "Arm" for s in ("Left", "Right") for a in ("Upper", "Lower")])]); t = cKDTree(m["P"][sleeve])
    for k in np.unique(L[np.isin(w, ("LowerTorso", "UpperTorso")) & (n[L] < 500) & (n[L] > 20)]):
        q = np.flatnonzero(L == k); v = np.unique(F[q]); d, i = t.query(m["P"][v])
        if np.median(d) < .03: m["W"][v] = m["W"][sleeve[i]]; m["who"][q] = m["who"][np.flatnonzero((F == sleeve[np.bincount(i).argmax()]).any(1))[0]]; print("  scrap of %d triangles at %s given to %s" % (len(q), m["P"][v].mean(0).round(2), m["who"][q[0]]))
    mid = m["P"][m["F"]].mean(1); w = bare(m["who"]); return part.soften(m, np.flatnonzero(np.isin(w, [s + x + "Arm" for s in ("Left", "Right") for x in ("Upper", "Lower")]) & (mid[:, 1] > .02) & (mid[:, 1] < .6)))      # the elbow inside the sleeve: plugs and scraps ease into it


def bends(m, names, order, places, frames_, toe, O, picture):
    rest = load_skin(UP % "A")["rest"]; at = {n: i for i, n in enumerate(names)}; new = {n: len(names) + i for i, n in enumerate(ORDER)}; J = dict(zip(order, places)); J.update(Right_toe_line=toe[0], Left_toe_line=toe[1]); cloth = riders(); x, y, z = np.eye(3); F = lambda i: np.cross(y, toe[i]); P, T = m["P"], m["F"]
    fore = lambda s: (lambda v: v / np.linalg.norm(v))(rest[at["Sk_%sHand" % s]][:3, 3] - rest[at["Sk_%sLowerArm" % s]][:3, 3])
    POSES = {"looks over his left shoulder": dict(UpperTorso=rot(y, 12), Chest=rot(y, 14), Head=rot(y, 28), Skull=rot(y, 32)), "bows": dict(UpperTorso=rot(x, -14), Chest=rot(x, -16), Head=rot(x, -14), Skull=rot(x, -16)), "shrugs": dict(RightShoulderBlade=rot(z, 16), LeftShoulderBlade=rot(z, -16), Head=rot(x, -6), Skull=rot(x, 8)), "arms out": dict(LeftUpperArm=rot(z, -35), RightUpperArm=rot(z, 35), Chest=rot(y, 10)), "wrists": dict(RightForearmTwist=rot(fore("Right"), 55), RightHand=rot(fore("Right"), 70), LeftForearmTwist=rot(fore("Left"), -55), LeftHand=rot(fore("Left"), -70)), "toes": dict(RightToes=rot(F(0), 32), LeftToes=rot(F(1), 32))}
    E = edges(T); L = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1); E = E[L > .004]; L = L[L > .004]; w = bare(m["who"]); of = np.zeros(len(P), int); kinds, wi = np.unique(w, return_inverse=True); of[T] = wi[:, None]; H = np.c_[P, np.ones(len(P))]; rows, lab = [], []; tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy", mmap_mode="r")[::2, ::2] / 255.0 if picture else None
    for n, turn in POSES.items():
        A = pose(turn, 0, names, rest, J, at, new, cloth); A = np.concatenate([A, np.repeat(A[new["Chest"]][None], len(frames_), 0)]); Q = np.einsum("nk,kij,nj->ni", m["W"], A[:, :3], H, optimize=True); l = np.linalg.norm(Q[E[:, 0]] - Q[E[:, 1]], axis=1); r = l / L; bad = (r > 1.6) & (l - L > .006); print("%-30s worst %.1f, over 1.5: %d, over 2: %d |" % (n, r.max(), (r > 1.5).sum(), (r > 2).sum()), ", ".join("%s %d" % (kinds[k], c) for k, c in Counter(of[E[bad, 0]].tolist()).most_common(6)))
        if picture: low = n in ("toes",); arm = n == "wrists"; rows.append([draw(Q, T, e, size=560, span=1.3 if low else 2.5, centre=(.1 if e[0] >= 0 else -.1, -2.75, -.1) if low else (0, .1, -.2) if arm else (-.1, 1.2, -.15), tex=tex, UVc=m["C"], cull=True) for e in ((0, 0, -1), (-1, .15, -.6), (1, .15, -.6), (0, .3, 1))]); lab.append([n, "", "", ""])
    if picture: sheet(rows, O + "/bends.png", lab)


def main(O, picture=True):
    b = np.load(O + "/body_mended.npz"); names, order = [str(x) for x in b["names"]], [str(x) for x in b["order"]]; al = names + order; m = dict(P=b["P"].astype(float), N=b["N"], F=b["T"], C=b["UV"], W=b["W"].astype("f4"), who=b["chunk"].astype("U40"), fresh=b["fresh"])
    m, old = necklace.strip(m); m = even(adopt(sleeves(chest(part.anselm(m, al), al), al))); m = boots(m, al); m, beads = necklace.string(m, old); assert np.abs(m["W"].sum(1) - 1).max() < 1e-4 and (m["W"] > 0).sum(1).max() <= 4, "weights"
    np.savez_compressed(O + "/body_done.npz", **m, names=names, order=order + ["Bead%02d" % (i + 1) for i in range(len(beads))], places=np.vstack([b["places"], beads[:, :3, 3]]), beads=beads); bends(m, names, order, b["places"], beads, np.load(O + "/toe_lines.npy"), O, picture)


if __name__ == "__main__": main(sys.argv[1], "draw" in sys.argv)
