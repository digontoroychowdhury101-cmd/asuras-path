"""Anselm's first form with a full skeleton: the 123 old joints stay as they are, 38 new ones hang beneath or between them.
python skeleton.py OUTDIR (reads OUTDIR/hands_form1.npz) -> body_form1.npz, skeleton.png
Old "Head" sits at the foot of the neck and turns neck and head together; the new Skull sits under the ears, so the neck bends in two places."""
import sys
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE / "hand"), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from lab import load_skin, draw, sheet, rot, weld, edges, stretch
UP = "C:/Users/disha/AsurasPath/work/boss_rigs/anselm/up/out/Anselm_P1_%s.glb"
PARENT = dict(LowerTorso=None, UpperTorso="LowerTorso", Chest="UpperTorso", Head="Chest", Skull="Head")
for s in ("Right", "Left"):
    PARENT.update({s + "ShoulderBlade": "Chest", s + "UpperArm": s + "ShoulderBlade", s + "LowerArm": s + "UpperArm", s + "ForearmTwist": s + "LowerArm", s + "Hand": s + "LowerArm", s + "UpperLeg": "LowerTorso", s + "LowerLeg": s + "UpperLeg", s + "Foot": s + "LowerLeg", s + "Toes": s + "Foot"})
    PARENT.update({s + f + str(k): (s + f + str(k - 1) if k > 1 else s + "Hand") for f in ("Thumb", "Index", "Middle", "Ring", "Little") for k in (1, 2, 3)})
ORDER = ["Chest", "Skull", "RightShoulderBlade", "LeftShoulderBlade", "RightForearmTwist", "LeftForearmTwist", "RightToes", "LeftToes"] + [s + f + str(k) for s in ("Left", "Right") for f in ("Thumb", "Index", "Middle", "Ring", "Little") for k in (1, 2, 3)]
ramp = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def body():
    """every piece of the first form with the new hands and the new bracer in it"""
    H = np.load(sys.argv[1] + "/hands_form1.npz"); br = np.load(sys.argv[1] + "/bracer.npz"); out = []; d0 = load_skin(UP % "A"); names = list(d0["names"]); at = {n: k for k, n in enumerate(names)}; wide = len(names) + len(ORDER); new = {n: len(names) + k for k, n in enumerate(ORDER)}
    for c in "AB":
        d = load_skin(UP % c)
        for name in dict.fromkeys(d["chunk"]):
            k = np.flatnonzero(d["chunk"] == name); T = d["T"][np.isin(d["T"][:, 0], k)] - k[0]; P, N, UV, W = d["P"][k], d["N"][k], d["UV"][k], np.c_[d["W"][k], np.zeros((len(k), len(ORDER)))]
            if name.endswith("Hand"):
                s = "Left" if "Left" in name else "Right"; P, N, UV, T, B = (H[s + "_" + x] for x in ("P", "N", "UV", "T", "W")); W = np.zeros((len(P), wide)); W[:, at["Sk_%sHand" % s]] = B[:, 0]; W[:, at["Sk_%sLowerArm" % s]] = B[:, 16]
                for j, n in enumerate(H["names"][1:]): W[:, new[s + str(n)]] = B[:, 1 + j]
            if name == "Shen1_RightLowerArm":      # sleeve kept, bracer new
                t = br["TR"][br["sleeve"]] - k[0]; use = np.unique(t); m = np.full(len(k), -1); m[use] = np.arange(len(use)); f, ids, co = H["Bracer_T"], H["Bracer_ids"], H["Bracer_corners"][:, ::-1]
                key, inv = np.unique(np.c_[f.ravel(), co.ravel()], axis=0, return_inverse=True); P, N, UV, W = np.vstack([P[use], H["Bracer_P"][key[:, 0]]]), np.vstack([N[use], H["Bracer_N"][key[:, 0]]]), np.vstack([UV[use], d["UV"][key[:, 1]]]), np.vstack([W[use], np.c_[H["Bracer_W"][key[:, 0]], np.zeros((len(key), len(ORDER)))]]); T = np.vstack([m[t], inv.reshape(-1, 3) + len(use)])
            out.append([str(name), P, N, UV, T, W])
    return names, d0["rest"], out, H, new, at


def joints(rest, at, pieces, H, form="Shen1", trunk={"Chest": (-.09, .74, -.06), "Skull": (-.12, 1.92, -.17), "RightShoulderBlade": (.10, 1.36, -.10), "LeftShoulderBlade": (-.29, 1.36, -.10)}):
    """where the new joints stand, in the body's own space"""
    p = dict(trunk)
    for s in ("Right", "Left"):
        a, b = rest[at["Sk_%sLowerArm" % s]][:3, 3], rest[at["Sk_%sHand" % s]][:3, 3]; p[s + "ForearmTwist"] = (a + b) / 2; F = next(x for x in pieces if x[0] == form + "_%sFoot" % s)[1]; sole = F[F[:, 1] < F[:, 1].min() + .05]; c = sole.mean(0); u = np.linalg.svd((sole - c)[:, [0, 2]], full_matrices=False)[2][0]; u = u if u[1] < 0 else -u; along = (sole - c)[:, [0, 2]] @ u; ball = along.min() + .70 * np.ptp(along); p[s + "Toes"] = (c[0] + u[0] * ball, F[:, 1].min() + .09, c[2] + u[1] * ball); p[s + "_toe_line"] = np.array((u[0], 0, u[1]))
        for j, n in enumerate(H["names"][1:]): p[s + str(n)] = H[s + "_heads"][1 + j]
    return {k: np.array(v, float) for k, v in p.items()}


def share(pieces, at, new, rest, J, middle=-.095, chest=(.42, 1.0), blade=(.24, .62), up=(.72, 1.15)):
    """the old joints' hold split over the new ones"""
    for x in pieces:
        P, W = x[1], x[5]; col = lambda n: W[:, at["Sk_" + n]]
        def give(old, n, s): v = W[:, old] * s; W[:, new[n]] += v; W[:, old] -= v
        U = at["Sk_UpperTorso"]; give(U, "Chest", ramp(P[:, 1], *chest)); side = P[:, 0] - middle
        for s, m in (("Right", 1), ("Left", -1)): give(new["Chest"], s + "ShoulderBlade", ramp(m * side, *blade) * ramp(P[:, 1], *up))
        h = rest[at["Sk_Head"]][:3, 3]; give(at["Sk_Head"], "Skull", ramp((P - h) @ np.array((0, 1, -.6)) / np.hypot(1, .6), .02, .20))
        for s in ("Right", "Left"):
            a, b = rest[at["Sk_%sLowerArm" % s]][:3, 3], rest[at["Sk_%sHand" % s]][:3, 3]; u = (P - a) @ (b - a) / ((b - a) @ (b - a)); give(at["Sk_%sLowerArm" % s], s + "ForearmTwist", ramp(u, .15, 1.0)); give(at["Sk_%sFoot" % s], s + "Toes", ramp((P - J[s + "Toes"]) @ J[s + "_toe_line"], -.07, .07))
        o = np.argsort(-W, 1)[:, 4:]; np.put_along_axis(W, o, 0, 1); W /= W.sum(1, keepdims=True)


def pose(turn, move, names, rest, J, at, new, cloth):
    """turn: joint -> 3x3 in body space, taken from the parent's place -> one 4x4 a column"""
    head = {**{n: rest[at["Sk_" + n]][:3, 3] for n in PARENT if "Sk_" + n in at}, **{k: v for k, v in J.items() if k in new}}; G = {}
    for n in PARENT:
        up = G[PARENT[n]] if PARENT[n] else np.eye(4); L = np.eye(4); L[:3, :3] = turn.get(n, np.eye(3)); L[:3, 3] = head[n] - L[:3, :3] @ head[n] + (move if n == "LowerTorso" else 0); G[n] = up @ L
    A = np.tile(np.eye(4), (len(names) + len(ORDER), 1, 1))
    for n in PARENT: A[at["Sk_" + n] if "Sk_" + n in at else new[n]] = G[n]
    for k, n in enumerate(names):      # cloth joints ride along stiffly here; the game's simulation moves them
        if n in cloth: A[k] = sum(w * G[l] for l, w in cloth[n])
        if "LFing" in n: A[k] = G["LeftHand"]
    return A


def riders(cloth="C:/Users/disha/AsurasPath/work/shen_import/cloth_p1.json"):
    import json
    c = json.load(open(cloth)); out = {}
    for p in c["particles"]:
        if "bone" in p:
            m = p.get("mix", 0); a = p["anchor"]; a = {"UpperTorso": "Chest", "Head": "Skull"}.get(a, a); a = p["sheet"][0].replace("R", "Right").replace("L", "Left") + "ShoulderBlade" if "Mantle" in p["sheet"] else a; b = {"UpperTorso": "Chest"}.get(p.get("anchor2"), p.get("anchor2")); out[c["bones"][p["bone"]]["name"] if p["bone"] < len(c["bones"]) else ""] = [(a, 1 - m if b else 1)] + ([(b, m)] if b else [])
    return out


if __name__ == "__main__":
    names, rest, pieces, H, new, at = body(); J = joints(rest, at, pieces, H); share(pieces, at, new, rest, J); cloth = riders(); O = sys.argv[1]
    for n in ORDER[:8]: print(n, J[n].round(3), "holds", sum(int((x[5][:, new[n]] > .5).sum()) for x in pieces), "points")
    n0 = np.cumsum([0] + [len(x[1]) for x in pieces]); P, N, UV, W = (np.vstack([x[i] for x in pieces]) for i in (1, 2, 3, 5)); T = np.vstack([x[4] + n0[i] for i, x in enumerate(pieces)]); chunk = np.concatenate([[x[0]] * len(x[1]) for x in pieces]); assert np.abs(W.sum(1) - 1).max() < 1e-6 and (W > 0).sum(1).max() <= 4
    np.savez_compressed(O + "/body_form1.npz", P=P, N=N, UV=UV, W=W.astype("f4"), T=T, chunk=chunk, names=names, order=ORDER, places=np.array([J[n] for n in ORDER])); np.save(O + "/toe_lines.npy", np.array([J[s + "_toe_line"] for s in ("Right", "Left")]))
    x, y, z = np.eye(3); F = lambda s: np.cross(y, J[s + "_toe_line"])
    fore = lambda s: (lambda v: v / np.linalg.norm(v))(rest[at["Sk_%sHand" % s]][:3, 3] - rest[at["Sk_%sLowerArm" % s]][:3, 3])
    POSES = {"rest": {}, "looks over his left shoulder": dict(UpperTorso=rot(y, 12), Chest=rot(y, 14), Head=rot(y, 28), Skull=rot(y, 32)), "bows, chin down": dict(UpperTorso=rot(x, -14), Chest=rot(x, -16), Head=rot(x, -14), Skull=rot(x, -16)), "shrugs": dict(RightShoulderBlade=rot(z, 16), LeftShoulderBlade=rot(z, -16), Head=rot(x, -6), Skull=rot(x, 8)), "heels up, palms turned": dict(RightToes=rot(F("Right"), 32), LeftToes=rot(F("Left"), 32), RightForearmTwist=rot(fore("Right"), 55), RightHand=rot(fore("Right"), 70), LeftForearmTwist=rot(fore("Left"), -55), LeftHand=rot(fore("Left"), -70))}
    tex = np.load("C:/Users/disha/AsurasPath/work/shen_import/tex_p1_color.npy") / 255.0; first, w = weld(P); E = edges(w[T]); L = np.linalg.norm(P[first[E[:, 0]]] - P[first[E[:, 1]]], axis=1) > .004; rows, lab = [], []
    top, low = np.array((-.1, 1.35, -.15)), np.array((.1, -2.75, -.1)); arm = np.array((0, .1, -.2)); hair = ~np.isin(chunk[T[:, 0]], ["Shen1_HairBack_%d" % i for i in range(1, 5)])
    for what, turn in POSES.items():
        A = pose(turn, 0, names, rest, J, at, new, cloth); Q = np.einsum("nk,kij,nj->ni", W, A[:, :3], np.c_[P, np.ones(len(P))]); r = stretch(P[first], Q[first], E)[L]; e = E[L][np.argsort(-r)[:400]]; print("%-30s stretch worst %.2f, over 1.5: %d, over 2: %d, shortest %.2f | most on" % (what, r.max(), (r > 1.5).sum(), (r > 2).sum(), r.min()), dict(zip(*np.unique(chunk[first[e[:, 0]]], return_counts=True))) if r.max() > 1.5 else "")
        v = ((0, 0, -1), (-1, .1, -.6), (1, .1, -.6), (0, .2, 1)); feet = "heels" in what; rows.append([draw(Q, T, e, size=560, span=1.5 if feet and i > 1 else 2.9 if feet else 2.4, centre=low if feet and i > 1 else arm if feet else top, tex=tex, UVc=UV[T]) for i, e in enumerate(v)]); lab.append([what] + [""] * 3)
    sheet(rows, O + "/skeleton.png", lab)
