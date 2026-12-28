"""Can this body stalk? Four tests on professional walks at his walking speed (2.5 to 3.5 studs a second): walks on with the polearm on his right shoulder; circles left with it on the left one; walks on, the blade trailing behind;
stands with it set down like a staff, spine, neck and head following somebody one after the other while the left hand lets go of the shaft. Not the final moves: those are drawn on it later.
python stalk.py BODY.npz SLIM.npz CLOTH.json OUTDIR N   -> OUTDIR/N.npz, N = 0 to 3; "join" puts the four behind one another. BODY may be cut down to hands and feet"""
import json, os, sys
import numpy as np
from scipy.optimize import minimize
from scipy.spatial import cKDTree
from film import *

AXE = MAIN + "/work/found/mixamo_melee_axe/Pro Melee Axe Pack.zip"; SLOW = .9; WIND = float(os.environ.get("WIND", 1)); EYE = np.array((0, 0, -1.0))
RX = lambda d: rot((1, 0, 0), d); RY = lambda d: rot((0, 1, 0), d); RZ = lambda d: rot((0, 0, 1), d)


def align(a, b): c = np.cross(a, b); n = np.linalg.norm(c); return np.eye(3) if n < 1e-9 else about(c / n, np.arctan2(n, a @ b))


def laid(sh, s, at, way, roll=0.0):
    """the polearm with its place s on a point, running along way towards the blade, rolled round itself"""
    K = np.eye(4); K[:3, :3] = about(way, roll) @ align(sh.way(s), way); K[:3, 3] = at - K[:3, :3] @ sh.point(s); return K


def grip(sh, K, side, s, phi, flip):
    """the hand's place when it holds the shaft at s; flip: thumb towards the butt"""
    p, u = sh.at[side]; p = p + sh.out[side] * (sh.thick(s, flip) - sh.usual); q, w = K[:3, :3] @ sh.point(s) + K[:3, 3], K[:3, :3] @ sh.way(s); R = about(w, phi) @ align(u, -w if flip else w); m = np.eye(4); m[:3, :3] = R; m[:3, 3] = q - R @ p; return m


def walk(man, name, seconds, pack=AXE):
    """a walking clip played over and over at SLOW of its own speed"""
    m = moves(man, fbx.load(pack, name), FPS / SLOW); n = len(m["turns"]) - 1; go = (m["root"][n] - m["root"][0]) * (1, 0, 1); return [(m["turns"][i % n], m["root"][i % n] + go * (i // n), m["goal"][i % n] + go * (i // n), name) for i in range(int(seconds * FPS))], np.linalg.norm(go) * 1.3 / (n / FPS)


def upright(B, facing=None):
    """hips and legs stay the performer's; the back half as bent as his, neck and head calm and turned to the prey"""
    out = []
    for R, root, goal, name in B:
        R = dict(R); base = np.eye(3)
        for n, share in (("UpperTorso", .6), ("Chest", .45)): R[n] = slerp(base, R[n], share)
        R["Head"], R["Skull"] = slerp(base, R["Head"], .2), slerp(base, R["Skull"], .1); out.append((R, root, goal, name))
    return out


class Skin:
    def __init__(self, slim): z = np.load(slim); self.P, self.F, self.I, self.w = z["P"].astype(float), z["F"], z["I"].astype(int), z["w"].astype(float); self.who = np.char.replace(np.char.rstrip(z["who"].astype(str), "_0123456789"), "Shen1_", ""); self.H = np.c_[self.P, np.ones(len(self.P))]

    def part(self, *names): return np.unique(self.F[np.isin(self.who, names)])

    def at(self, D, v): return sum(self.w[v, j, None] * np.einsum("nij,nj->ni", D[self.I[v, j]], self.H[v]) for j in range(4))


def depth(sh, K, X, r=.088):
    """how deep each point of the skin lies in the shaft (positive = inside the wood), butt to socket"""
    L = sh.line @ K[:3, :3].T + K[:3, 3]; return r - off_line(X, L)


def off_line(P, line): a, d = line[:-1], np.diff(line, axis=0); t = np.clip(np.einsum("nsk,sk->ns", P[:, None] - a[None], d) / (d * d).sum(1), 0, 1); return np.linalg.norm(P[:, None] - a[None] - t[..., None] * d[None], axis=2).min(1)


def over(sh, skin, X, side, x, el, yaw, sc, sink):
    """lay the shaft over a shoulder: x to the side of his neck, blade behind and el degrees up, until it sinks into the cloth by no more than sink"""
    way = RY(yaw) @ RX(-el) @ np.array((0, 0, 1.0)); y0, y1 = .9, 2.4
    for _ in range(18):
        y = (y0 + y1) / 2; K = laid(sh, sc, np.array((x, y, .02)), way); hit = depth(sh, K, X).max() > sink
        # buried deeper than its own thickness no point of the skin is near: then the shaft is under the shoulder's top
        near = X[np.abs(X[:, 0] - x) < .1]; near = near[np.abs(near[:, 2] - .02) < .1]; hit |= len(near) > 0 and near[:, 1].max() > y + .05
        y0, y1 = (y, y1) if hit else (y0, y)
    return laid(sh, sc, np.array((x, y1, .02)), way)


def carried(man, sh, skin, B, side, trail=False):
    """the best place for the shaft in the chest's (or the hips') own room, and how the hand holds it there"""
    s_ = 1 if side == "Right" else -1; R, root, goal, _ = B[0]; G, X, _ = stand(man, dict(R), root, goal); X[side + "Elbow"] = unit(np.array((s_ * .55, -1, .25))); best = (1e9,); ride = G["LowerTorso" if trail else "Chest"]
    solid, soft = (skin.P[skin.part(*n)] for n in (("UpperTorso", side + "Mantle", side + "UpperArm"), ("Necklace", "Beard", "Head")))
    if trail: choices = [("trail", x, el, yaw) for x in (1.0, 1.15, 1.3) for el in (-12, -16, -20) for yaw in (0, 8, 16)]
    else: choices = [("over", x, el, yaw) for x in (.36, .46, .56) for el in (8, 18, 28, 38) for yaw in (-24, -12, 0, 12)]
    for kind, x, el, yaw in choices:
        if trail:      # blade low behind him, the hand beside his hip
            way = RY(s_ * yaw) @ RX(-el) @ np.array((0, 0, 1.0)); K = laid(sh, 2.6, np.array((s_ * x, -.32, .0)), way); bad = 0
        else: K = over(sh, skin, solid, side, s_ * x + man.at["Chest"][0], el, s_ * yaw, 2.9, .03); d = depth(sh, K, soft); bad = np.maximum(d, 0).max() * 8 + (d > 0).mean() * 20
        W = ride @ K
        for s in ((2.6,) if trail else (1.0, 1.3, 1.6, 1.9)):
            for flip in ((False, True) if trail else (False,)):
                for phi in np.radians(np.arange(-180, 180, 20)):
                    for sw in np.radians((-50, -25, 0, 25, 50)):
                        T, Y, miss, tw, bend = arm(man, G, X, side, grip(sh, W, side, s, phi, flip), sw); reach = np.linalg.norm(Y[side + "Hand"] - Y[side + "UpperArm"]); cost = bend ** 2 + .6 * tw ** 2 + 5 * max(abs(tw) - 1.3, 0) + 60 * miss + 10 * max(reach - REACH, 0) + 10 * max((.75 if trail else 1.0) - reach, 0) + bad + sw ** 2 * .3
                        if cost < best[0]: best = (cost, K, s, phi, flip, sw, dict(place=(kind, x, el, yaw), hand_at=s, flip=flip, wrist=(round(np.degrees(tw)), round(np.degrees(bend))), reach=round(float(reach), 2), soft=round(float(bad), 2)))
    print("  ", side, best[-1]); return best


def play(man, sh, z, B, name, side, hold, free, extra=None):
    """hold: (frame -> polearm, s, phi, flip, swivel) of the hand that carries; free: the other hand's place in the chest's room"""
    out, shaft, wrist = [], [], []
    for i, (R, root, goal, _) in enumerate(B):
        t = i / FPS; R = dict(R)
        if extra: extra(t, R)
        G, X, R = stand(man, R, root, goal); K = hold[0](i, G)
        for s in ("Right", "Left"):
            s_ = 1 if s == "Right" else -1; ax = unit(man.at[s + "Hand"] - man.at[s + "LowerArm"]); X[s + "Elbow"] = unit(np.array((s_ * .55, -1, .25))); on = 1.0 if s == side else free(t)[1]
            if s == side: g = grip(sh, K, s, *hold[1:4]); T, Y, miss, tw, bend = arm(man, G, X, s, g, hold[4]); shut = np.ones(5)
            else:
                p, h, g2 = free(t); swing = np.array((0, .02, .16)) * (goal[1 if s == "Right" else 0][2] - goal[0 if s == "Right" else 1][2]) * .5; q = G["Chest"][:3, :3] @ (p + swing) + G["Chest"][:3, 3]; M_ = np.eye(4); M_[:3, 3] = q - man.at[s + "Hand"]
                if g2 is not None: g = grip(sh, K, *g2); wr = g[:3, :3] @ man.at[s + "Hand"] + g[:3, 3]; c = smooth(h[0] / .5); M_[:3, 3] = (1 - c) * q + c * wr - man.at[s + "Hand"]
                T, Y, miss, tw, bend = arm(man, G, X, s, M_, 0.0); L = T[s + "LowerArm"]; T[s + "Hand"] = L if g2 is None else slerp(L, g[:3, :3], c); tw, bend = wrist_of(man, s, L, T[s + "Hand"]); shut = np.full(5, .3) if g2 is None else np.array([h[1 + k] for k in range(5)])
            R.update(T); X.update(Y); still = wrist_of(man, s, np.eye(3), np.eye(3))[0]; R[s + "ForearmTwist"] = R[s + "LowerArm"] @ about(ax, (tw - still) / 2); X[s + "ForearmTwist"] = X[s + "LowerArm"] + R[s + "LowerArm"] @ (man.at[s + "ForearmTwist"] - man.at[s + "LowerArm"]); F = finger_turns(z, s, shut, sh.under(hold[1], hold[3]) if s == side else sh.under(g2[1], g2[3]) if g2 is not None else sh.under(sh.s0))
            for f in FINGERS:
                for k in (1, 2, 3): n = "%s%s%d" % (s, f, k); p = PARENT[n]; R[n] = R[p] @ F["%s%d" % (f, k)]; X[n] = X[p] + R[p] @ (man.at[n] - man.at[p])
            wrist.append((miss, abs(np.degrees(tw)), np.degrees(bend)))
        out.append({n: np.c_[R[n], X[n] - R[n] @ man.at[n]] for n in PARENT}); shaft.append(K[:3])
    w = np.array(wrist).reshape(len(B), 2, 3); print("  %s: wrist off %.3f, twisted %.0f, bent %.0f at most" % (name, *w[:, 0 if side == "Right" else 1].max(0))); return out, np.array(shaft)


def simulate(c, man, body, frames, shaft):
    """the game's cloth on these limbs -> every skin joint of every picture"""
    MAP = {"UpperTorso": "Chest", "Head": "Skull"}; limbs = np.array([[f[MAP.get(l, l)] if l != "Glaive" else shaft[i] for l in c["limbs"]] for i, f in enumerate(frames)]); A = cloth(c, limbs, WIND); cols = [str(x) for x in body["names"]] + [str(x) for x in body["order"]]; D = np.zeros((len(frames), len(cols), 3, 4), "f4"); D[..., :3] = np.eye(3)
    for n in PARENT: D[:, cols.index("Sk_" + n) if "Sk_" + n in cols else cols.index(n)] = [f[n] for f in frames]
    for j in range(A.shape[1]): x = c["bones"][int(A[0, j, 0])]; k = cols.index(x["name"]); R = A[:, j, 4:].reshape(-1, 3, 3); D[:, k, :, :3] = R; D[:, k, :, 3] = A[:, j, 1:4] / SCALE - R @ np.array(x["at"])
    return D, cols


def late(lead, tail, most=24):
    """how many seconds the tail comes after what leads it, how far it swings, and how well the two belong together"""
    a, b = (x - np.array([np.convolve(np.pad(c, 20, "edge"), np.ones(41) / 41, "valid") for c in x.T]).T for x in (lead, tail)); r = [float((a[:len(a) - k] * b[k:]).sum() / (np.linalg.norm(a[:len(a) - k]) * np.linalg.norm(b[k:]) + 1e-9)) for k in range(most)]; k = int(np.argmax(r)); return round(k / FPS, 2), round(float(np.ptp(b, axis=0).max()), 2), round(r[k], 2)


if __name__ == "__main__":
    BODY_, SLIM, CLOTH, OUT, WHICH = sys.argv[1:6]
    if WHICH == "join":
        q = [np.load("%s/%d.npz" % (OUT, i)) for i in range(4)]; n = np.cumsum([0] + [len(x["D"]) for x in q]); np.savez_compressed(OUT + "/film.npz", **{k: np.concatenate([x[k] for x in q]) for k in ("D", "shaft", "stands", "names")}, cols=q[0]["cols"], fps=FPS, cut=n); print("joined", n); sys.exit()
    WHICH = int(WHICH); man = Man(BODY_); z = dict(np.load(HANDS)); sh = Shaft(man, z); skin = Skin(SLIM); c = json.load(open(CLOTH)); body_ = np.load(BODY_); shots = []; print("shaft %.2f long, right hand at rest at %.2f" % (sh.far[-1], sh.s0))
    hang = {s: np.array(((1.14 if s == "Right" else -1.10), -.30, -.20)) for s in ("Right", "Left")}; loose = lambda s: (lambda t: (hang[s], 0, None)); rides = lambda n, K: (lambda i, G: G[n] @ K)
    for name, clip, side, trail in [x for i, x in enumerate((("walks on, right shoulder", "unarmed walk forward.fbx", "Right", False), ("circles, left shoulder", "standing walk left.fbx", "Left", False), ("walks on, blade trailing", "standing walk forward.fbx", "Right", True))) if i == WHICH]:
        B, v = walk(man, clip, 3.9); print("%s: %.2f studs a second" % (name, v)); B = feet(man, upright(B), BODY_); _, K, s, phi, flip, sw, _ = carried(man, sh, skin, B, side, trail); fr, sf = play(man, sh, z, B, name, side, (rides("LowerTorso" if trail else "Chest", K), s, phi, flip, sw), loose("Left" if side == "Right" else "Right")); shots.append((name, fr, sf, B))
    # set down like a staff: somebody walks past him, eyes first
    if WHICH == 3:
        B = [(R, root, goal, n) for R, root, goal, n in walk(man, "standing idle.fbx", 6.0)[0]]; B = feet(man, upright(B), BODY_); foot = np.array((.40, at_floor(man) + .02, -1.10)); K = laid(sh, 0.0, foot, unit(np.array((.03, 1, .05)))); G, X, _ = stand(man, dict(B[0][0]), *B[0][1:3]); bests = {}
        for side, lo, hi in (("Right", 2.6, 3.6), ("Left", 2.0, 3.4)):
            s_ = 1 if side == "Right" else -1; X[side + "Elbow"] = unit(np.array((s_ * .55, -1, .25))); best = (1e9,)
            for s in np.arange(lo, hi, .2):
                for phi in np.radians(np.arange(-180, 180, 15)):
                    T, Y, miss, tw, bend = arm(man, G, X, side, grip(sh, K, side, s, phi, False), 0.0); cost = bend ** 2 + .6 * tw ** 2 + 60 * miss + (0 if side == "Right" or abs(s - bests["Right"][1]) > .42 else 9)
                    if cost < best[0]: best = (cost, s, phi, round(np.degrees(tw)), round(np.degrees(bend)), round(miss, 3))
            bests[side] = best; print("  set down,", side, best[1:])
        prey = lambda t: 38 * np.sin(np.clip((t - .6) / 4.6, 0, 1) * 2 * np.pi)      # degrees, left and right of him
        def follow(t, R):
            a = {n: RY(share * prey(t - late)) for n, share, late in (("Skull", .45, 0), ("Head", .25, .12), ("Chest", .2, .3), ("UpperTorso", .1, .42))}; up = np.eye(3)
            for n in ("UpperTorso", "Chest", "Head", "Skull"): up = up @ a[n]; R[n] = up @ R[n]
            for s in ("Right", "Left"): R[s + "ShoulderBlade"] = a["UpperTorso"] @ a["Chest"] @ R[s + "ShoulderBlade"]
        def lets_go(t):
            o = np.array([smooth((t - 1.6 - k) / .4) for k in (.45, .28, .20, .10, 0)]); return hang["Left"], np.r_[1 - smooth((t - 2.2) / 1.0), 1 - .7 * o], ("Left", bests["Left"][1], bests["Left"][2], False)
        fr, sf = play(man, sh, z, B, "set down", "Right", (lambda i, G: K, bests["Right"][1], bests["Right"][2], False, 0.0), lets_go, follow); shots.append(("set down, looks after somebody, left hand lets go", fr, sf, B))
    Ds = []
    for name, fr, sf, B in shots:
        D, cols = simulate(c, man, body_, fr, sf); Ds.append(D); res = {}
        for part in ("UpperTorso", "RightMantle", "LeftMantle", "RightUpperArm", "LeftUpperArm", "Necklace", "Beard", "HairBack", "Head", "RobeRight", "RobeLeft", "RobeBack", "RobeFront", "LowerTorso"):
            v = skin.part(part)[::3]; d = np.array([[(lambda q: (q.max(), (q > .02).sum()))(depth(sh, np.vstack([sf[i], (0, 0, 0, 1)]), skin.at(D[i], v)))] for i in range(0, len(fr), 6)])[:, 0]
            if d[:, 0].max() > .02: res[part] = "%.2f deep, %.0f%% of the pictures" % (d[:, 0].max(), 100 * (d[:, 0] > .02).mean())
        print(name, "| shaft inside:", res)
        way = lambda n, p: np.einsum("fij,j->fi", D[:, cols.index(n), :, :3], p) + D[:, cols.index(n), :, 3]; bone = {b["name"]: np.array(b["at"]) for b in c["bones"]}; hips = way("Sk_LowerTorso", man.at["LowerTorso"]); hem = np.mean([way("Cl_Coat_%d_4" % k, bone["Cl_Coat_%d_4" % k]) for k in range(10)], 0); beads = way("Bead09", bone["Bead09"]) if "Bead09" in bone else way("Bead09", man.at["Chest"]); chest = way("Chest", man.at["Chest"]); hair = np.mean([way("Cl_Hair_%d_3" % k, bone["Cl_Hair_%d_3" % k]) for k in range(5)], 0)
        loose = lambda lead, tail: float(np.ptp(tail - lead, axis=0).max()); print("  against what carries it: hem %.2f, beads %.2f, hair %.2f" % (loose(hips, hem), loose(chest, beads), loose(chest, hair))); print("  comes after, swings, belongs: robe hem", late(hips, hem), "beads", late(chest, beads), "hair", late(chest, hair), "| hem stands %.2f over the ground" % (np.mean([way("Cl_Coat_%d_4" % k, bone["Cl_Coat_%d_4" % k])[:, 1].mean() for k in range(10)]) - man.ground))
        ground = man.ground; low = [min(skin.at(D[i], skin.part(s + "Foot"))[:, 1].min() for s in ("Right", "Left")) - ground for i in range(0, len(fr), 6)]; tip = np.array([(sf[i][:, :3] @ sh.P.T).T[:, 1].min() + sf[i][1, 3] for i in range(0, len(fr), 6)]) - ground; print("  soles %.3f lowest, polearm %.2f lowest" % (min(low), tip.min()))
    sh_all = np.concatenate([s[2] for s in shots]); np.savez_compressed("%s/%d.npz" % (OUT, WHICH), D=np.concatenate(Ds), cols=cols, shaft=sh_all, fps=FPS, names=[s[0] for s in shots], stands=np.array([b[2] for s in shots for b in s[3]]))
