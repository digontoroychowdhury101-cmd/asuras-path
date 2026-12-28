"""Things the sculptor left fused and that must move apart: the beard from the chest, the back hair from the shoulders, the right sleeve from his side.
part(m, A, B) cuts a welded mesh between triangle sets A and B (each side gets its own points along the border); free(m, tris, cols, how) takes the hold of joints `cols` off the points of `tris`."""
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from patch import patch, rims
from necklace import MADE


def part(m, A, B):
    F = m["F"].copy(); both = np.intersect1d(F[A], F[B]); new = np.arange(len(m["P"])); new[both] = len(m["P"]) + np.arange(len(both)); F[A] = new[F[A]]; print("  parted along %d points" % len(both)); return {**m, "F": F, **{k: np.concatenate([m[k], m[k][both]]) for k in ("P", "N", "W")}}


def free(m, tris, cols, how=lambda P: 1.0, back=None):
    """the hold goes to the point's other joints; a point held by nothing else gets it from its neighbours in the same set, or `back`"""
    ids = np.unique(m["F"][tris]); W = m["W"].copy(); w = W[ids]; k = np.broadcast_to(how(m["P"][ids]), len(ids))[:, None]; cut = w.copy(); cut[:, cols] = 0; s = cut.sum(1); at = np.full(len(W), -1); at[ids] = np.arange(len(ids)); G = at[m["F"][tris]]; e = np.concatenate([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]); M = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(ids),) * 2).tocsr()
    poor = s < .35; cut[~poor] /= s[~poor, None]; have = ~poor
    for _ in range(400):
        if have.all(): break
        n = np.asarray(M @ have.astype(float)); go = ~have & (n > 0)
        if not go.any(): break
        cut[go] = (M[go] @ (cut * have[:, None])) / n[go, None]; have |= go
    if not have.all(): assert back is not None, "%d points held by nothing else" % (~have).sum(); cut[~have] = 0; cut[~have, back] = 1
    for _ in range(12): cut[poor] = ((M[poor] @ cut) / np.maximum(np.asarray(M[poor].sum(1)), 1e-9) + cut[poor]) / 2
    w = w * (1 - k) + cut * k; j = np.argpartition(-w, 4, 1)[:, 4:]; np.put_along_axis(w, j, 0, 1); W[ids] = w / w.sum(1, keepdims=True); return {**m, "W": W}


def tidy(F, yes, turns=14, least=60):
    """a yes/no on every triangle made whole: averaged over neighbours, then islands under `least` triangles join what surrounds them"""
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); t = np.tile(np.arange(len(F)), 3); o = np.lexsort((e[:, 1], e[:, 0])); e, t = e[o], t[o]; same = (e[1:] == e[:-1]).all(1); a, b = t[:-1][same], t[1:][same]; n = len(F); M = coo_matrix((np.ones(2 * len(a)), (np.r_[a, b], np.r_[b, a])), (n, n)).tocsr(); deg = np.maximum(np.asarray(M.sum(1)).ravel(), 1); v = yes.astype(float)
    for _ in range(turns): v = (v + M @ v / deg) / 2
    yes = v > .5; k = yes[a] == yes[b]; lab = connected_components(coo_matrix((np.ones(k.sum()), (a[k], b[k])), (n, n)))[1]; small = np.bincount(lab)[lab] < least; return yes ^ small


def sort_cloth(m):
    """collar and mantle cloth out of the hair and beard pieces (hair is neutral grey, all cloth is warm or blue), the robe's side out of the arm piece (it hangs from the trunk)"""
    tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy", mmap_mode="r"); uv = m["C"].mean(1) % 1; px = np.asarray(tex[(uv[:, 1] * (tex.shape[0] - 1)).astype(int), (uv[:, 0] * (tex.shape[1] - 1)).astype(int)])[:, :3].astype(float); hue = (px[:, 0] - px[:, 2]) / np.maximum(px.max(1), 1); who = m["who"].astype("U40"); hair = np.char.find(who, "Hair") + np.char.find(who, "Beard") > -2
    mid = m["P"][m["F"]].mean(1); ids = np.flatnonzero(hair); beside = (np.char.find(who[ids], "Beard") > 0) & (np.abs(mid[ids, 0] + .13) > .15) & (mid[ids, 1] < 1.6); cloth = ids[tidy(m["F"][ids], (hue[ids] > .06) | (hue[ids] < -.22) | beside)]; who[cloth] = "Shen1_UpperTorso"; side = []
    for n, s, far in (("Right", 1, .56), ("Left", -1, .86)): ids = np.flatnonzero((who == "Shen1_%sUpperArm" % n) & (mid[:, 0] * s < far)); side.append(ids[tidy(m["F"][ids], (hue[ids] < -.22) | (m["W"][m["F"][ids]][:, :, m["trunk"]].sum(2).mean(1) > .5))])
    side = np.concatenate(side); who[side] = "Shen1_UpperTorso"; print("  given back to the robe: %d triangles from hair and beard, %d from the arms" % (len(cloth), len(side))); return {**m, "who": who, "hue": hue, "light": px.max(1)}


def anselm(m, names):
    m = sort_cloth({**m, "trunk": [i for i, n in enumerate(names) if n in ("Sk_UpperTorso", "Sk_LowerTorso", "Chest") or n.startswith(("Cl_Coat", "Cl_Under"))]}); trunk = m.pop("trunk"); hue, light = m.pop("hue"), m.pop("light"); mid = m["P"][m["F"]].mean(1); torso = m["who"] == "Shen1_UpperTorso"
    blue, cream = (lambda T: lambda c: T[0][T[1].query(c)[1]])((lambda g: (g, cKDTree(g)))(mid[torso & (hue < -.4) & (light > 45) & (mid[:, 1] < 1.5)])), (lambda T: lambda c: T[0][T[1].query(c)[1]])((lambda g: (g, cKDTree(g)))(mid[torso & (hue > .08) & (hue < .22) & (light > 195) & (mid[:, 2] < 0)]))
    cloth = torso | np.char.endswith(m["who"].astype(str), "Mantle"); pale = np.flatnonzero(cloth & (mid[:, 2] > .02) & (mid[:, 1] > 1.2) & (light > 80) & (hue > -.3) & (hue < .2) | torso & (cKDTree(MADE).query(mid)[0] < .17) & (light < 90) & (hue > -.3)); near = cKDTree(mid[torso]).query(blue(mid[pale]))[1]; m["C"] = m["C"].copy(); m["C"][pale] = m["C"][np.flatnonzero(torso)[near]]; print("  %d pale or bead-brown triangles made robe" % len(pale))
    who = m["who"].astype(str); is_ = lambda *k: np.isin(np.char.replace(np.char.rstrip(who, "_0123456789"), "Shen1_", ""), k); col = lambda *k: [i for i, n in enumerate(names) if any(x in n for x in k)]; body = [i for i, n in enumerate(names) if not any(x in n for x in ("Cl_Hair", "Cl_Beard", "Sk_Head", "Skull"))]; skull = [n.replace("Sk_", "") for n in names].index("Skull")
    hair, beard, head = is_("HairBack"), is_("Beard"), is_("Head"); m = part(m, beard, ~beard & ~head & ~hair); m = part(m, hair, ~hair & ~head & ~beard); m = free(m, np.flatnonzero(beard), body, back=skull); m = free(m, np.flatnonzero(hair), body, back=skull); m = free(m, np.flatnonzero(~hair & ~beard & ~head), col("Cl_Hair", "Cl_Beard"))
    # a hand's breadth of the skirt was filed under the forearm that hangs in front of it
    q = np.flatnonzero(is_("LeftLowerArm") & (mid[:, 1] < .5)); q = q[tidy(m["F"][q], hue[q] < -.22, least=200)]; full = who[np.char.find(who, "Robe") > -1]; kinds, n = np.unique(full, return_counts=True); near = [np.linalg.norm(mid[who == k] - mid[q].mean(0), axis=1).min() + (9 if c + len(q) > 19500 else 0) for k, c in zip(kinds, n)]; m["who"][q] = who[q] = kinds[int(np.argmin(near))]; print("  %d triangles of the skirt taken from the left forearm to %s" % (len(q), who[q[0]]))
    # trousers: what hangs on the skirt's joints is skirt, the rest is leg and nothing in between
    leg = np.flatnonzero(is_(*[s + x for s in ("Right", "Left") for x in ("UpperLeg", "LowerLeg")])); skirt = col("Cl_Coat", "Cl_Under"); t = leg[tidy(m["F"][leg], m["W"][m["F"][leg]][:, :, skirt].sum(2).mean(1) > .5)]; m["who"][t] = who[t] = "Shen1_RobeInner_2"; print("  %d triangles of the trousers' pieces are skirt" % len(t))
    robe = np.char.find(who, "Robe") > -1; m = part(m, robe, ~robe & ~is_("UpperTorso", "LowerTorso")); m = free(m, np.flatnonzero(robe), col("UpperArm", "UpperLeg", "LowerLeg", "Foot", "Toes"), back=[n.replace("Sk_", "") for n in names].index("LowerTorso"))      # the skirt was welded to trousers and sleeve in thin rings
    m = free(m, np.flatnonzero(robe | is_("LowerTorso")), [i for i, n in enumerate(names) if any(x in n for x in ("Hand", "LowerArm", "Forearm", "Thumb", "Index", "Middle", "Ring", "Little"))], back=[n.replace("Sk_", "") for n in names].index("LowerTorso"))
    m = free(m, np.setdiff1d(leg, t), skirt, back=[n.replace("Sk_", "") for n in names].index("LowerTorso"))
    v = np.unique(m["F"][q]); rest = np.setdiff1d(np.unique(m["F"][robe]), v); d, i = cKDTree(m["P"][rest]).query(m["P"][v], 48); k = 1 / np.maximum(d, 1e-4) ** 2; w = (m["W"][rest[i]] * k[:, :, None]).sum(1); j = np.argpartition(-w, 4, 1)[:, 4:]; np.put_along_axis(w, j, 0, 1); m["W"][v] = w / w.sum(1, keepdims=True)      # it hangs as the cloth around it does
    mid = m["P"][m["F"]].mean(1); low = mid[:, 1] < .92; fade = lambda P: np.clip((.95 - P[:, 1]) / .22, 0, 1)
    for n, s in (("Right", 1), ("Left", -1)):
        arm = is_(n + "UpperArm", n + "LowerArm", n + "Mantle") & low; side = is_("UpperTorso", "LowerTorso") & low & (mid[:, 0] * s > 0); m = part(m, arm, side); m = free(m, np.flatnonzero(arm), trunk, fade, names.index("Sk_%sUpperArm" % n)); m = free(m, np.flatnonzero(side), col(n[0] + "Sleeve", n + "UpperArm", n + "LowerArm", n[0] + "Mantle"), fade, names.index("Sk_UpperTorso"))
        m = soften(m, np.flatnonzero(is_(n + "UpperArm", n + "Mantle", n + "LowerArm") & (mid[:, 1] > .02)))
    m = collar(m, is_("UpperTorso", "RightMantle", "LeftMantle"), is_("Head"), col("Sk_Head", "Skull")); return close(m, blue, cream)


def around(m, tris):
    """the points of these triangles and who touches whom"""
    ids = np.unique(m["F"][tris]); at = np.full(len(m["P"]), -1); at[ids] = np.arange(len(ids)); G = at[m["F"][tris]]; e = np.unique(np.sort(np.concatenate([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]), 1), axis=0); A = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(ids),) * 2).tocsr(); return ids, e, A


def soften(m, tris, jump=.12, rings=5, turns=25):
    """where the hold jumps from one point to the next it is spread over the rings around"""
    ids, e, A = around(m, tris); W = m["W"].copy(); w = W[ids].astype(float); far = np.abs(w[e[:, 0]] - w[e[:, 1]]).sum(1) / 2 > jump; k = np.zeros(len(ids)); k[e[far]] = 1; n = np.asarray(A.sum(1)).ravel()
    for _ in range(rings): k = np.maximum(k, (A @ (k > 0) > 0) * .8)
    for _ in range(turns): w += (A @ w / n[:, None] - w) * k[:, None] * .5
    j = np.argpartition(-w, 4, 1)[:, 4:]; np.put_along_axis(w, j, 0, 1); W[ids] = w / w.sum(1, keepdims=True); print("  hold spread at %d points" % (k > 0).sum()); return {**m, "W": W}


def collar(m, cloth, neck, head, reach=.16):
    """the collar lies on the chest and does not turn with the head; the neck's lowest skin eases into it"""
    m = free(m, np.flatnonzero(cloth), head); a, b = np.unique(m["F"][cloth]), np.unique(m["F"][neck]); W = m["W"].copy(); seam = np.intersect1d(a, b)
    if len(seam): d, i = cKDTree(m["P"][seam]).query(m["P"][b]); k = np.clip(1 - d / reach, 0, 1); k = (k * k * (3 - 2 * k))[:, None]; w = W[b] * (1 - k) + W[seam[i]] * k; j = np.argpartition(-w, 4, 1)[:, 4:]; np.put_along_axis(w, j, 0, 1); W[b] = w / w.sum(1, keepdims=True)
    return {**m, "W": W}


def close(m, blue, cream):
    """what the beads, the beard and the arm used to cover"""
    who = lambda: np.char.replace(np.char.rstrip(m["who"].astype(str), "_0123456789"), "Shen1_", ""); arm = lambda s: np.isin(who(), [s + x for x in ("UpperArm", "Mantle", "LowerArm", "Hand")]); robe = lambda: ~np.isin(who(), ("HairBack", "Beard", "Head"))
    for at, src in (((.2, 1.35, -.45), blue), ((-.17, .85, -.7), blue), ((.12, 1.0, -.6), blue), ((.17, 1.18, -.54), blue), ((.03, 1.0, -.6), blue), ((-.01, 1.02, -.66), blue), ((-.38, .98, -.69), cream)):
        open_ = [l for l in rims(m["F"]) if len(l) > 5]; near = min(np.linalg.norm(m["P"][l] - at, axis=1).min() for l in open_)
        if near < .13: m = patch(m, at, 1, src)      # else closed together with its neighbour
    m = patch(m, (-.1, 1.5, .4), 1, lambda c: cream(c) if c[2] < -.15 else blue(c), power=1, only=robe())      # neck and nape first: their rim runs into both armholes
    for s, at in (("Right", (.4, .8, -.05)), ("Left", (-.65, .7, -.05))):
        m = patch(m, at, 1, blue, only=robe() & ~arm(s))
        m["fresh"] = m["fresh"] * 2      # 2 = made earlier, 1 = this plug
        m = patch(m, at, 1, blue, power=1, only=arm(s))      # power 1: flat, so it stays inside the robe
        new = np.flatnonzero((m["fresh"] == 1) & arm(s)); m["fresh"] = m["fresh"] > 0; all_ = m["P"][m["F"]].mean(1); m["C"][new] = m["C"][cKDTree(all_).query(blue(all_[new]))[1]]
    return m


if __name__ == "__main__":      # two squares side by side, one held by joint 0, one by joint 1, blended at the border
    P = np.array([(x, y, 0) for y in range(3) for x in range(5)], float); F = np.array([t for y in range(2) for x in range(4) for a in [y * 5 + x] for t in ((a, a + 1, a + 6), (a, a + 6, a + 5))]); W = np.c_[1 - P[:, 0] / 4, P[:, 0] / 4, np.zeros((15, 3))]; A = P[F].mean(1)[:, 0] < 2; m = part(dict(P=P, N=P, W=W, F=F), A, ~A); m = free(free(m, np.flatnonzero(A), [1]), np.flatnonzero(~A), [0])
    assert len(m["P"]) == 18 and np.allclose(m["W"][np.unique(m["F"][A]), 0], 1) and np.allclose(m["W"][np.unique(m["F"][~A]), 1], 1) and np.allclose(m["P"][m["F"]], P[F]); print("part ok")
