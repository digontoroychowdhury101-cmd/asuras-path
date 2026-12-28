"""The hands of an animator's posed clip put right: the shaft lies along the knuckles and every finger on the wood, a hand at the necklace holds one bead between thumb and two fingers, a hand with nothing to do hangs loose. Body, legs and time stay as they were posed, the two arms bend a little. The shaft stays too, unless the wrist would have to break: then it turns by the few degrees wrist.py finds, and the log and hands.json say so.
python posed_hands.py POSED.npz    (D: picture x 178 joints x 3x4, K: the polearm; beside it slim.npz, glaive.npz, hands_form1_thumb.npz, joints_form1.json, beads.npy, cloth_p1.json) -> out/: fixed.npz, hands.json (the angles), sheet.jpg, bead.jpg, log
Runs in a job folder in the cloud too: numpy, scipy and Pillow only."""
import json, os, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial import cKDTree
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE.parent), str(HERE.parent / "hand"), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
import film
from carry import FINGERS, Man, about, swing_twist, unit
from film import Shaft, arm, finger_turns, slerp, wrist_of
from right import turns
import wrist
FPS = 30; T5 = FINGERS
# a hand that hangs: every finger bent a little more than the one before it, the thumb beside them. Degrees on the sculpted hand: knuckle, middle, end, sideways for each finger, then the thumb's roll
LOOSE = np.array([-4, 4, 4, 0] + [-6, -10, -6, 2] + [0, -2, -2, 0] + [6, 5, 2, -1] + [11, 10, 5, -3] + [0.0])


def man_of(joints, slim, cols):
    m = Man.__new__(Man); m.at = {j["name"]: np.array(j["at"], float) for j in json.load(open(joints))["joints"]}; m.tip = {}; col = {(c[3:] if c.startswith("Sk_") else c): i for i, c in enumerate(cols)}
    for s in ("Right", "Left"):
        for f in T5: k = "%s%s3" % (s, f); h = (slim["w"] * (slim["I"] == col[k])).sum(1); q = slim["P"][h > .6].astype(float); m.tip[k] = q[np.linalg.norm(q - m.at[s + "Hand"], axis=1).argmax()]
    m.frames = m.lines(m.at, m.tip); return m


class Hand:
    """one hand's skin, posed by 21 angles in its own rest place"""
    def __init__(self, z, side):
        self.X, self.B, self.H, self.ax, self.sd, self.tips, self.rad = (z[side + "_" + k].astype(float) for k in ("X", "B", "heads", "axes", "side", "tips", "radius")); self.names, self.par = [str(n) for n in z["names"]], [int(p) for p in z["parent"]]; self.own = np.where(self.B[:, 16] > .3, 16, self.B[:, :16].argmax(1)); self.use = np.flatnonzero(self.own < 16)[::4]
    def pose(self, a, k):
        T = turns(a, self.ax, self.sd); A = [(np.eye(3), self.H[0])]
        for j in range(1, 16): pr, pp = A[self.par[j]]; A.append((pr @ T[self.names[j]], pp + pr @ (self.H[j] - self.H[self.par[j]])))
        B = self.B[k, :16]; q = sum(B[:, j, None] * ((self.X[k] - self.H[j]) @ A[j][0].T + A[j][1]) for j in range(16)) / B.sum(1)[:, None]; J = np.array([[A[1 + 3 * i + c][1] for c in range(3)] + [A[3 + 3 * i][1] + A[3 + 3 * i][0] @ (self.tips[i] - self.H[3 + 3 * i])] for i in range(5)])
        pads = np.array([unit(np.cross(A[3 + 3 * i][0] @ self.ax[i], J[i, 3] - J[i, 2])) for i in range(5)]); return q, J, pads


def quiet(sh, z):
    """how well a whole hand closes at every place of the shaft: the worst of palm and five fingers; rings and collars are bad places"""
    h = Hand(z, "Right"); k = np.flatnonzero(h.own < 16)[::2]; own = h.own[k]; p, u = z["seat"]; bad = np.zeros(len(sh.steps))
    for i, s in enumerate(sh.steps):
        q = h.pose(angles(z, 1.0, sh.under(s)), k)[0] - p - sh.out["Right"] * (sh.thick(s) - sh.usual); l = q @ u; g = np.linalg.norm(q - np.outer(l, u), axis=1) - np.interp(s + l, sh.steps, sh.wide); bad[i] = max(abs(np.percentile(g[np.isin(own, w)], 3)) for w in ([0], *([2 + 3 * f, 3 + 3 * f] for f in range(5))))
    return bad


def angles(z, amount, under):
    """the 21 angles themselves (finger_turns gives the turns)"""
    k = z["thick"]; palm = np.array([[np.interp(under[0], k, z["closed"][:, b, c]) for c in range(21)] for b in range(len(z["fine"]))]); of = np.r_[np.repeat(np.arange(5), 4), 0]; return film.OPEN + amount * (np.array([np.interp(under[1][of[c]], z["fine"], palm[:, c]) for c in range(21)]) - film.OPEN)


def shut_of(z, T, under):
    """how far shut the index, middle, ring and little finger of a posed hand are (0 open, 1 the whole grip), read back from the turns of their three joints each. T: name -> 3x3 on the joint before it"""
    def bend(T): return np.array([(lambda m: np.arctan2(np.array((m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1])) @ z["Right_axes"][i] / 2, (np.trace(m) - 1) / 2))(T["%s%d" % (f, k)]) for i, f in enumerate(T5) if i for k in (1, 2, 3)])
    a, b = (bend(finger_turns(z, "Right", np.full(5, x), under)) for x in (0.0, 1.0)); a, b, c = (x.reshape(4, 3) for x in (a, b, bend(T))); return ((c - a) * (b - a)).sum(1) / ((b - a) ** 2).sum(1)


def soft(x, n): k = np.hanning(2 * n + 3)[1:-1]; return np.convolve(np.pad(x, n, "edge"), k / k.sum(), "valid")


def apart(a, b, c, d): s = np.linspace(0, 1, 7); return np.linalg.norm((a + s[:, None] * (b - a))[:, None] - (c + s[:, None] * (d - c))[None], axis=2).min()


def pinch(job):
    """thumb on one side of a bead, index and middle finger on the other, nothing inside the chest or the next beads, the wrist at ease"""
    man, z, X, start, c, r, others, body, normal, was = job; h = Hand(z, "Left"); k = h.use; own = h.own[k]; tree = cKDTree(body); w0 = h.H[0]; S = np.r_[np.full(3, .1), np.full(3, .4), np.full(21, 30.0)]; low = np.r_[[-80, -50, -30, -60], np.tile([-35, -10, -30, -14], 4), -60]; high = np.r_[[70, 70, 70, 60], np.tile([85, 95, 70, 14], 4), 60]
    def place(v): v = v * S; n = np.linalg.norm(v[3:6]); return (about(v[3:6] / n, n) if n > 1e-9 else np.eye(3)) @ start[0], start[1] + v[:3], v[6:]
    def cost(v, tell=False):
        R, t, a = place(v); q, J, pads = h.pose(a, k); q, J, pads = (q - w0) @ R.T + t, (J - w0) @ R.T + t, pads @ R.T; g = np.linalg.norm(q - c, axis=1) - r; mid = J[:, 2] * .35 + J[:, 3] * .65; to = [unit(c - m) for m in mid]; f = [3 * np.minimum(g + .003, 0)]
        for i in range(3): f += [2 * np.sort(g[own == 3 + 3 * i])[:5], [.12 * (1 - pads[i] @ to[i])]]
        for o in others: f.append(3 * np.minimum(np.linalg.norm(q - o, axis=1) - r + .012, 0))
        d, n = tree.query(q); deep = ((q - body[n]) * normal[n]).sum(1); deep = np.where(d < .25, deep, 1); f.append(3 * np.minimum(deep - .004, 0)); f += [[.3 * max(to[0] @ to[1] + .75, 0), .2 * max(to[0] @ to[2] + .6, 0)]]
        f.append([2 * min(apart(J[i, b], J[i, b + 1], J[j, e], J[j, e + 1]) - h.rad[i] - h.rad[j] + .006, 0) for i, j in ((0, 1), (0, 2), (1, 2), (2, 3), (3, 4)) for b in (1, 2) for e in (1, 2)])
        m = np.eye(4); m[:3, :3] = R; m[:3, 3] = t - R @ man.at["LeftHand"]; _, _, off, tw, bend = arm(man, None, X, "Left", m, 0.0); f.append([2 * off, .04 * tw, .05 * bend, .5 * max(abs(tw) - 1.0, 0), .5 * max(bend - .7, 0)]); f += [.0007 * (a[12:20] - LOOSE[12:20] - 6), .0003 * (a[:12] - LOOSE[:12]), .02 * v[3:6], .01 * v[:3], [.0003 * a[20]]]
        if tell: return dict(thumb=float(np.sort(g[own == 3])[:5].mean()), index=float(np.sort(g[own == 6])[:5].mean()), middle=float(np.sort(g[own == 9])[:5].mean()), deepest_in_bead=float(g.min()), deepest_in_chest=float(deep.min()), across=float(np.degrees(np.arccos(np.clip(to[0] @ to[1], -1, 1)))), twist=float(np.degrees(tw)), bend=float(np.degrees(bend)), wrist_short=float(off))
        return np.concatenate([np.ravel(x) for x in f])
    v0 = np.r_[np.zeros(6), np.r_[[0, 20, 20, 0], np.tile([35, 25, 15, 0], 2), LOOSE[12:20] + 6, 0] / 30]; b = np.r_[np.full(3, -5), np.full(3, -5), low / 30], np.r_[np.full(3, 5), np.full(3, 5), high / 30]; s = least_squares(cost, v0, bounds=b, max_nfev=45); return s.cost, place(s.x), cost(s.x, True)


def main(posed):
    os.makedirs("out", exist_ok=True); film.GLAIVE = "glaive.npz"; f = np.load(posed); D, K = f["D"].astype(float), f["K"].astype(float); K0 = K.copy(); N = len(D); slim = dict(np.load("slim.npz")); z = dict(np.load("hands_form1_thumb.npz")); order = json.load(open("cols.json")); C = {(c[3:] if c.startswith("Sk_") else c): i for i, c in enumerate(order)}; man = man_of("joints_form1.json", slim, order); at = man.at; sh = Shaft(man, z); new = D.copy(); told = {}
    where = lambda i, n, E=D: E[i, C[n], :, :3] @ at[n] + E[i, C[n], :, 3]; bead0 = np.load("beads.npy")[:, :3, 3]; beads = np.einsum("nkij,kj->nki", D[:, [C["Bead%02d" % (k + 1)] for k in range(17)]][..., :3], bead0) + D[:, [C["Bead%02d" % (k + 1)] for k in range(17)]][..., 3]
    P, I, w, F, who = slim["P"].astype(float), slim["I"].astype(int), slim["w"].astype(float), slim["F"], slim["who"].astype(str); skin = lambda E, i, v: sum(w[v, q, None] * np.einsum("nij,nj->ni", E[i][I[v, q]], np.c_[P[v], np.ones(len(v))]) for q in range(4))
    bad = quiet(sh, z); np.savetxt("out/shaft_places.txt", np.c_[sh.steps - sh.s0, sh.wide, bad], "%.3f", header="place (0 = the sculpt's), thickness, how far the worst finger stands off or sinks in"); print("places on the shaft where a closed hand is within .03 everywhere: %d of %d" % ((bad < .03).sum(), len(bad)))
    # the hand on the shaft: where it is, how it is turned round it
    at_s, phi = np.zeros(N), np.zeros(N); palm = sh.at["Right"][0]; grid = np.linspace(0, sh.far[-1], 800); line = np.array([sh.point(s) for s in grid])
    for i in range(N):
        k = K[i][:3]; q = (D[i, C["RightHand"], :, :3] @ palm + D[i, C["RightHand"], :, 3] - k[:, 3]) @ k[:, :3]; at_s[i] = grid[np.linalg.norm(line - q, axis=1).argmin()] - sh.s0; h = sh.hand("Right", at_s[i], 0.0)[:3, :3]; phi[i] = swing_twist(k[:, :3].T @ D[i, C["RightHand"], :, :3] @ h.T, sh.way(sh.s0 + at_s[i]))
    back = [sh.under(sh.s0 + s) for s in at_s]; part_ = lambda i: {f + str(k): D[i, C["Right" + ("Hand" if k == 1 else f + str(k - 1))], :, :3].T @ D[i, C["Right" + f + str(k)], :, :3] for f in T5[1:] for k in (1, 2, 3)}; asked = np.array([shut_of(z, part_(i), back[i]) for i in range(N)]); test = np.array((1, 1, 1, .5, .4)); assert np.abs(shut_of(z, finger_turns(z, "Right", test, back[0]), back[0]) - test[1:]).max() < .01, "reading the grip back"
    # the reading leans on the place along the wood, a shut finger can read .75: a finger counts as loosened when it is well open, or clearly more open than the tightest of the four
    whole = asked.max(1); loose = np.where((asked < .6) | (asked < whole[:, None] - .25), 1 - np.clip(asked / np.maximum(np.where(whole < .6, 1, whole), .6)[:, None], 0, 1), 0); loose = np.stack([soft(np.array([loose[max(i - 3, 0):i + 4, f].max() for i in range(N)]), 3) for f in range(4)], 1); away = loose.min(1); loose = np.c_[away, loose]      # the thumb lets go only when the whole hand does
    for f, n in enumerate(T5[1:]): print("%s loosened on purpose:" % n, ["%.2f to %.2f s, %.2f shut" % (a / FPS, b / FPS, 1 - loose[a:b + 1, f + 1].max()) for a, b in wrist.stretches(loose[:, f + 1] > .05, 3, 2)])
    print("the posed hand, seconds: how far shut (index middle ring little):", " ".join("%.1f:%s" % (i / FPS, "/".join("%.2f" % x for x in asked[i])) for i in range(0, N, 6)))
    phi = np.unwrap(phi); near = lambda s: (lambda c: sh.steps[c][np.argmin(25 * bad[c] + np.abs(sh.steps[c] - sh.s0 - s))] - sh.s0)(np.flatnonzero(np.abs(sh.steps - sh.s0 - s) < .30)); wr = np.zeros((N, 6)); was = np.zeros((N, 2)); left_was = np.zeros((N, 2)); XR = []
    for i in range(N): X = {n: where(i, n) for n in ("RightUpperArm", "RightLowerArm", "RightHand")}; X["RightElbow"] = X["RightLowerArm"] - X["RightUpperArm"]; XR.append(X); was[i], left_was[i] = (np.degrees(wrist_of(man, e, D[i, C[e + "LowerArm"], :, :3], D[i, C[e + "Hand"], :, :3])) for e in ("Right", "Left"))
    def seated(K, at_s, fixed=0.0):
        """place, easiest way round and swing for every picture"""
        s_new = at_s + soft(np.array([near(s) - s for s in at_s]) * (away < .01), 9) * (1 - fixed); reach = lambda i, dp, sw: arm(man, None, XR[i], "Right", K[i] @ sh.hand("Right", s_new[i], phi[i] + np.radians(dp)), np.radians(sw))
        def feel(i, dp, sw): _, _, off, tw, be = reach(i, dp, sw); return off, np.degrees(tw), np.degrees(be)
        way = np.zeros((N, 2)); easy = [feel(i, 0, 0) for i in range(N)]; stays = all(o < .05 and abs(t) < wrist.HARD[0] and b < wrist.HARD[1] for o, t, b in easy); print("the arm stays as posed" if stays else "another way round is looked for: posed way at most %s" % np.abs(easy).max(0).round(2)); way = way if stays else wrist.route(feel, N, 60); return s_new, way, reach, np.array([feel(i, *way[i]) for i in range(N)])
    s_new, way, reach, got = seated(K, at_s); hard = lambda g: (np.abs(g[:, 1]) > wrist.HARD[0]) | (g[:, 2] > wrist.HARD[1]); print("with the shaft as posed: wrist twist/bend at most %.0f/%.0f, %d pictures too far" % (np.abs(got[:, 1]).max(), got[:, 2].max(), hard(got).sum())); told["shaft_turned"] = []; held, fixed = at_s.copy(), np.zeros(N)
    mine = [c for n, c in C.items() if (n.startswith("Right") and any(x in n for x in ("Hand", "Arm", "Forearm", *T5))) or "RSleeve" in n or "RFing" in n]; rest = np.flatnonzero((w * np.isin(I, mine)).sum(1) < .2)[::6]
    for a, b in wrist.stretches(hard(got)):
        pics = [int(x) for x in np.linspace(a, b, 7)[1:6]]
        def feels(i, m, sw): _, Y, off, tw, be = arm(man, None, XR[i], "Right", m, sw); return Y["RightHand"], off, np.degrees(tw), np.degrees(be)
        x, pivot, wood = wrist.lean(sh, K, pics, at_s[pics], lambda i: XR[i]["RightHand"], [skin(D, i, rest) for i in pics], feels, lambda s: np.interp(sh.s0 + s, sh.steps, bad)); h = wrist.fade(N, a, b); held += h * (x[2] - held); fixed = np.maximum(fixed, h); K = np.array([wrist.leaned(K[i], sh, h[i] * x[0], h[i] * x[1], pivot, wood) if h[i] > 0 else K[i] for i in range(N)]); told["shaft_turned"].append(dict(seconds=[round(a / FPS, 2), round(b / FPS, 2)], yaw=round(float(np.degrees(x[0])), 1), steeper=round(float(np.degrees(x[1])), 1), place=round(float(x[2]), 2))); print("   shaft turned:", told["shaft_turned"][-1])
    if told["shaft_turned"]: s_new, way, reach, got = seated(K, held, fixed)
    slide = soft(np.abs(np.gradient(s_new)) * FPS, 3); shut = np.minimum((1 - .3 * np.clip((slide - .25) / .8, 0, 1))[:, None], 1 - loose); U = [sh.under(sh.s0 + q) for q in s_new]; U = np.array([soft(c, 4) for c in np.array([[u[0], *u[1]] for u in U]).T]).T; under_ = [(u[0], u[1:]) for u in U]
    for i in range(N): T, Y, off, tw, bend = reach(i, *way[i]); put(new[i], C, man, "Right", T, Y, finger_turns(z, "Right", shut[i], under_[i])); wr[i] = [s_new[i], *way[i], off, np.degrees(tw), np.degrees(bend)]
    print("the hand goes round the shaft by at most %.1f degrees a picture more than posed" % np.abs(np.diff(way[:, 0])).max())
    print("right hand: place on the shaft moved by at most %.2f; wrist twist/bend at most %.0f/%.0f (posed: %.0f/%.0f); wrist short of its place by at most %.3f; pictures over 75 twist or 50 bend: %d (posed: %d)" % (np.abs(s_new - at_s).max(), np.abs(wr[:, 4]).max(), wr[:, 5].max(), np.abs(was[:, 0]).max(), was[:, 1].max(), wr[:, 3].max(), ((np.abs(wr[:, 4]) > 75) | (wr[:, 5] > 50)).sum(), ((np.abs(was[:, 0]) > 75) | (was[:, 1] > 50)).sum()))
    # the left hand: which pictures are at the beads
    kn = np.array([np.mean([where(i, "Left" + n + "1") for n in T5[1:]], 0) for i in range(N)]); d = np.linalg.norm(beads - kn[:, None], axis=2); on = d.min(1) < .42; runs = [r for r in np.split(np.arange(N), np.flatnonzero(np.diff(on.astype(int))) + 1) if on[r[0]] and len(r) > 20]; hold = np.zeros(N); fit = None
    if runs:
        run = max(runs, key=len); i = int(run[len(run) // 2]); speed = np.linalg.norm(np.gradient(kn, axis=0), axis=1) * FPS; calm = run[speed[run] < .5]; run = np.arange(calm[0], calm[-1] + 1) if len(calm) else run; hold[run] = 1; hold = soft(hold, 9); print("left hand at the beads from %.2f to %.2f s, fitted at %.2f s" % (run[0] / FPS, run[-1] / FPS, i / FPS))
        out = ~np.isin(np.char.replace(who, "Shen1_", ""), ("LeftHand", "LeftLowerArm", "LeftUpperArm", "Necklace")); v = np.unique(F[out]); Q = np.zeros_like(P); Q[v] = skin(D, i, v); t = F[out]; n = np.zeros_like(P); fn = np.cross(Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]]); [np.add.at(n, t[:, q], fn) for q in range(3)]; v = v[(np.linalg.norm(Q[v] - kn[i], axis=1) < .9) & (np.linalg.norm(n[v], axis=1) > 0)]; body, normal = Q[v], n[v] / np.linalg.norm(n[v], axis=1)[:, None]; nv = np.unique(F[who == "Shen1_Necklace"]); r = float(np.median(np.linalg.norm(P[nv][:, None] - bead0[None], axis=2).min(1))); print("a bead is %.3f from its middle to its skin; %d points of robe and beard around it" % (r, len(v)))
        X = {n: where(i, n) for n in ("LeftUpperArm", "LeftLowerArm", "LeftHand")}; X["LeftElbow"] = X["LeftLowerArm"] - X["LeftUpperArm"]; Hr = D[i, C["LeftHand"], :, :3]; out_ = D[i, C["Chest"], :, :3] @ np.array((0, 0, -1.0)); jobs = []; which = [int(b) for b in np.argsort(d[i])[:4]]
        for b in which:
            for turn in (-90, -45, 0, 45, 90):
                for tip in (-50, 0, 50): R = about(out_, np.radians(turn)) @ about(unit(Hr @ man.along["Left"]), np.radians(tip)) @ Hr; reach = np.mean([R @ (at["Left" + n + "3"] - at["LeftHand"]) for n in ("Index", "Thumb")], 0); jobs.append((man, z, X, (R, beads[i, b] - reach + out_ * .05), beads[i, b], r, [beads[i, (b + 1) % 17], beads[i, b - 1]], body, normal, None))
        with ProcessPoolExecutor(max(os.cpu_count() or 2, 2)) as pool: got = list(pool.map(pinch, jobs))
        for b in which: g = min(got[15 * which.index(b):15 * which.index(b) + 15], key=lambda g: g[0]); print("   bead %d: cost %.4f" % (b + 1, g[0]), {k: round(x, 3) for k, x in g[2].items()})
        k = int(np.argmin([g[0] for g in got])); bead = which[k // 15]; (R, t, a), said = got[k][1:]; ch = D[i, C["Chest"], :, :3]; fit = dict(bead=bead + 1, R=ch.T @ R, t=ch.T @ (t - beads[i, bead]), a=a); told["bead"] = dict(bead=bead + 1, measured=said, fingers=dict(zip(T5, a[:20].reshape(5, 4).round(1).tolist())), thumb_roll=round(float(a[20]), 1), hand_in_chest=fit["R"].round(4).tolist(), wrist_from_bead_in_chest=fit["t"].round(4).tolist())
    lw = np.zeros((N, 2)); names = [str(n) for n in z["names"]]; free = turns(LOOSE, z["Left_axes"], z["Left_side"])
    for i in range(N):
        X = {n: where(i, n) for n in ("LeftUpperArm", "LeftLowerArm", "LeftHand")}; X["LeftElbow"] = X["LeftLowerArm"] - X["LeftUpperArm"]; m = np.vstack([D[i, C["LeftHand"]], [0, 0, 0, 1]]); g = free
        if fit and hold[i] > 0:
            ch = D[i, C["Chest"], :, :3]; h = hold[i]; R = slerp(m[:3, :3], ch @ fit["R"], h); t = X["LeftHand"] * (1 - h) + (beads[i, fit["bead"] - 1] + ch @ fit["t"]) * h; m = np.eye(4); m[:3, :3] = R; m[:3, 3] = t - R @ at["LeftHand"]; g = turns(LOOSE + h * (fit["a"] - LOOSE), z["Left_axes"], z["Left_side"])
        T, Y, off, tw, bend = arm(man, None, X, "Left", m, 0.0); put(new[i], C, man, "Left", T, Y, g); lw[i] = np.degrees((tw, bend))
    print("left hand: wrist twist/bend at most %.0f/%.0f (posed: %.0f/%.0f)" % (np.abs(lw[:, 0]).max(), lw[:, 1].max(), np.abs(left_was[:, 0]).max(), left_was[:, 1].max()))
    ride = {}      # sleeves go with the arm they lie on
    c = json.load(open("cloth_p1.json"))
    for p in c["particles"]:
        if "bone" in p and p["bone"] < len(c["bones"]): ride[c["bones"][p["bone"]]["name"]] = p["anchor"] if p.get("mix", 0) < .5 else p["anchor2"]
    for n, a in ride.items():
        if n in C and any(a == s + x for s in ("Right", "Left") for x in ("UpperArm", "LowerArm", "Hand")): j, q = C[n], C[a]; R = new[:, q, :, :3] @ D[:, q, :, :3].transpose(0, 2, 1); new[:, j, :, 3] = np.einsum("nij,nj->ni", R, D[:, j, :, 3] - D[:, q, :, 3]) + new[:, q, :, 3]; new[:, j, :, :3] = R @ D[:, j, :, :3]
    for j, n in enumerate(order):
        if "LFing" in n: new[:, j] = new[:, C["LeftHand"]]
    d = {k: f[k] for k in f.files}; np.savez_compressed("out/fixed.npz", **{**d, "D": new.astype("f4"), "K": K.astype(f["K"].dtype)}); long = max(np.abs(np.linalg.norm(np.array([where(i, a, new) - where(i, b, new) for i in range(0, N, 7)]), axis=1) - np.linalg.norm(at[a] - at[b])).max() for s in ("Right", "Left") for a, b in ((s + "LowerArm", s + "UpperArm"), (s + "Hand", s + "LowerArm"), (s + "Index1", s + "Hand"), (s + "Thumb3", s + "Thumb2"))); print("a limb is longer or shorter by at most %.5f" % long); assert long < 1e-3
    for tag, E, K_ in (("before", D, K0), ("after", new, K)):
        np.savez("out/%s_film.npz" % tag, D=E.astype("f4"), shaft=K_[:, :3], cols=np.array(order), on=np.c_[(shut.min(1) > .985).astype(float), np.zeros(N)], fps=FPS); r = subprocess.run([sys.executable, str(HERE / "hold.py"), "slim.npz", "out/%s_film.npz" % tag, "glaive.npz"], env={**os.environ, "HOLD": "out/%s_" % tag}, capture_output=True, text=True); print("==", tag); print(r.stdout[-3500:], r.stderr[-1500:]); os.unlink("out/%s_film.npz" % tag)
    key = lambda i: dict(t=round(i / FPS, 2), place=round(float(wr[i, 0]), 3), place_posed=round(float(at_s[i]), 3), round_the_shaft=round(float(np.degrees(phi[i]) + wr[i, 1]), 1), elbow_swing=round(float(wr[i, 2]), 1), wrist_twist=round(float(wr[i, 4]), 1), wrist_bend=round(float(wr[i, 5]), 1), wrist_twist_posed=round(float(was[i, 0]), 1), wrist_bend_posed=round(float(was[i, 1]), 1), closed=shut[i].round(2).tolist(), fingers=angles(z, np.r_[np.repeat(shut[i], 4), shut[i][0]], under_[i]).round(1).tolist()); told["right_hand"] = [key(i) for i in range(0, N, 15)]; told["loose"] = LOOSE.tolist(); told["order_of_the_21"] = "knuckle, middle, end, sideways for thumb, index, middle, ring, little; then the thumb's roll"; json.dump(told, open("out/hands.json", "w"), indent=1)
    # the worst three before, the same moments after, then the worst one after
    a, b = np.load("out/before_Right.npy"), np.load("out/after_Right.npy"); rank = lambda r: r[np.argsort(-np.abs(r[:, [*range(1, 7), *range(14, 19)]]).max(1)), 0].astype(int); pics = []
    for i in rank(a):
        if all(abs(i - p) > 45 for p in pics): pics.append(int(i))
        if len(pics) == 3: break
    draw_rows("out/sheet.jpg", [(i, "Right") for i in pics + [int(rank(b)[0]), int((wr[:, 5] / 50 + np.abs(wr[:, 4]) / 75).argmax())]], D, new, (K0, K), C, man, (P, I, w, F, who), skin); mid = [int(run[len(run) // 5]), int(run[-len(run) // 5])] if fit else []; loose = [int(x) for x in np.flatnonzero(hold < .01)[[0, -1]]]; draw_rows("out/bead.jpg", [(i, "Left") for i in mid + [int(np.flatnonzero(hold < .01)[len(np.flatnonzero(hold < .01)) // 5])] + loose[1:]], D, new, (K0, K), C, man, (P, I, w, F, who), skin)
    open("out/done.txt", "w").write("done")


def put(G, C, man, side, T, Y, fingers):
    """one arm's joints into a picture"""
    at = man.at; R = {side + "UpperArm": T[side + "UpperArm"], side + "LowerArm": T[side + "LowerArm"], side + "Hand": T[side + "Hand"]}; X = {n: Y[n] for n in R}; L = R[side + "LowerArm"]; ax = unit(at[side + "Hand"] - at[side + "LowerArm"]); n = side + "ForearmTwist"; R[n] = L @ about(ax, swing_twist(L.T @ R[side + "Hand"], ax) / 2); X[n] = X[side + "LowerArm"] + L @ (at[n] - at[side + "LowerArm"])
    for f in T5:
        for k in (1, 2, 3): n, p = "%s%s%d" % (side, f, k), side + "Hand" if k == 1 else "%s%s%d" % (side, f, k - 1); R[n] = R[p] @ fingers["%s%d" % (f, k)]; X[n] = X[p] + R[p] @ (at[n] - at[p])
    for n in R: G[C[n], :, :3] = R[n]; G[C[n], :, 3] = X[n] - R[n] @ at[n]


def draw_rows(path, rows, old, new, K, C, man, mesh, skin):
    """each row: one moment, three views as posed, the same three put right"""
    from PIL import Image, ImageDraw; from lab import draw
    P, I, w, F, who = mesh; Z = 330; g = np.load("glaive.npz"); o = Image.new("RGB", (Z * 6 + 12, Z * len(rows)), "white"); hands = {s: np.char.endswith(who, s + "Hand") for s in ("Right", "Left")}; shade = np.select([hands["Right"] | hands["Left"], who == "Shen1_Necklace", np.char.find(who, "Hair") >= 0, np.char.find(who, "Beard") >= 0], [.88, .55, .7, .7], .33); tone = np.c_[shade, shade * np.where(who == "Shen1_Necklace", .7, .97), shade * np.where(who == "Shen1_Necklace", .4, .94)]
    for r, (i, side) in enumerate(rows):
        for h, D in enumerate((old, new)):
            G = D[i, C[side + "Hand"]]; e = lambda n: G[:, :3] @ man.at[side + n] + G[:, 3]; c = (e("Middle1") + e("Hand") * .3 + e("Middle3") * .7) / 2; row, fore = unit(e("Index1") - e("Little1")), unit(e("Middle1") - e("Hand")); face = unit(np.cross(row, fore)); own = np.char.find(who, side) >= 0; keep = own & (np.char.find(who, "Arm") >= 0) | hands[side] | ((who == "Shen1_Necklace") & (side == "Left")) | (np.char.find(who, "UpperTorso") >= 0 if side == "Left" else False); v = np.unique(F[keep]); X = np.zeros_like(P); X[v] = skin(D, i, v); t = F[keep]; near = np.linalg.norm(X[t].mean(1) - c, axis=1) < .75; Q = np.vstack([X, g["P"] @ K[h][i][:3, :3].T + K[h][i][:3, 3]]); T = np.vstack([t[near], g["T"] + len(P)]); col = np.vstack([tone[keep][near], np.tile((.42, .22, .12), (len(g["T"]), 1))])
            for k, eye in enumerate((face, -face, unit(row + .5 * face)) if side == "Right" else (D[i, C["Chest"], :, :3] @ np.array((0, .1, -1.0)), unit(D[i, C["Chest"], :, :3] @ np.array((-.8, .5, -.6))), unit(D[i, C["Chest"], :, :3] @ np.array((.7, .6, -.6))))):
                m = np.asarray(draw(Q, T, eye, size=Z, span=1.0, centre=c, col=col, cull=False)); m = m * 255 if m.dtype.kind == "f" and m.max() <= 1.01 else m; o.paste(Image.fromarray(m.astype("u1")[..., :3]), (k * Z + h * (3 * Z + 12), r * Z)); ImageDraw.Draw(o).line([(k * Z + h * (3 * Z + 12), r * Z), (k * Z + h * (3 * Z + 12), r * Z + Z)], fill="white", width=3)
        ImageDraw.Draw(o).text((6, r * Z + 6), "%.2f s, as posed" % (i / FPS), fill=(0, 0, 0)); ImageDraw.Draw(o).text((3 * Z + 18, r * Z + 6), "put right", fill=(0, 0, 0))
    o.save(path, quality=90)


if __name__ == "__main__": main(sys.argv[1])
