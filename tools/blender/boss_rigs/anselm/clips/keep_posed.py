"""The hands of an animator's posed clip, with body, arms, steps and staff kept exactly as posed. Only three things change:
 - where the wood leaves the right hand's own line (a change of carry, a blow) the hand is led round the wood smoothly instead of flipping over in one picture; thumb, index and middle finger stay shut, ring and little finger loosen by at most half while the wood turns or runs;
 - every finger of a hand on the wood closes on the wood as it is there;
 - a left hand that comes to the wood closes on it. Everywhere else the left hand stays as posed (a bead it holds is not touched).
python keep_posed.py POSED.npz    (beside it what posed_hands.py needs) -> out/: fixed.npz, hands.json, right.jpg, left.jpg, log
python keep_posed.py              checks the search on a made-up change of carry"""
import json, os, subprocess, sys
import numpy as np
from scipy.optimize import least_squares
from scipy.optimize._numdiff import approx_derivative, group_columns
from scipy.sparse import lil_matrix
import film, wrist
from carry import about, swing_twist, turn_to, unit
from film import Shaft, arm, finger_turns, slerp, wrist_of
from posed_hands import FPS, HERE, T5, angles, draw_rows, man_of, put, shut_of, soft
OFF = 6      # degrees between hand and wood from which the wood counts as leaving the hand
D2 = np.degrees


def lead(feel, phi, v, s, edge, home):
    """feel(i, phi, v1, v2, swing, slide) -> wrist short of its place, twist, bend, elbow: a way for every picture. phi: roll round the wood, v: the wood off the hand's line, two ways (all degrees), s: slide along the wood; the first and last `edge` pictures stay. home: the posed elbow
    Easy wrist, wood along the hand, no jumps in the roll, the lean or the elbow"""
    n = len(phi); free = np.arange(edge, n - edge); x0 = np.c_[phi, v, np.zeros(n), s]; S = np.array([20, 10, 10, 20, .1]); keep = np.linalg.norm(np.diff(home, 2, axis=0), axis=1)
    def rows(x):
        y = x0.copy(); y[free] += x.reshape(-1, 5) * S; out = []; E = []
        for i in range(n): off, tw, be, el = feel(i, *y[i]); E.append(el); out += [30 * off, max(abs(tw) - 60, 0) / 10, max(be - 45, 0) / 8, y[i, 1] / 22, y[i, 2] / 22, y[i, 3] / 45, (y[i, 4] - s[i]) / .15]
        one, two = np.diff(y, axis=0), np.diff(y, 2, axis=0); return np.concatenate([out, (one[:, 0] / 25), (two[:, 0] / 7), (one[:, 1:3] / 14).ravel(), (two[:, 1:3] / 8).ravel(), one[:, 3] / 14, two[:, 3] / 10, (np.maximum(np.linalg.norm(np.diff(np.array(E), 2, axis=0), axis=1) - .05, 0) / .08)])
    m = len(rows(np.zeros(len(free) * 5))); J = lil_matrix((m, len(free) * 5), dtype=int); at = [np.repeat(np.arange(n), 7), np.arange(n - 1), np.arange(n - 2), np.repeat(np.arange(n - 1), 2), np.repeat(np.arange(n - 2), 2), np.arange(n - 1), np.arange(n - 2), np.arange(n - 2)]; at = np.concatenate(at)
    for r, i in enumerate(at):
        for j in range(max(i, edge), min(i + 3, n - edge)): J[r, (j - edge) * 5:(j - edge) * 5 + 5] = 1
    J = J.tocsr(); columns = group_columns(J); r = least_squares(rows, np.zeros(len(free) * 5), jac=lambda x: approx_derivative(rows, x, method="2-point", sparsity=(J, columns)).toarray(), ftol=1e-4, max_nfev=40); y = x0.copy(); y[free] += r.x.reshape(-1, 5) * S; return r.cost, y


def main(posed):
    os.makedirs("out", exist_ok=True); film.GLAIVE = "glaive.npz"; f = np.load(posed); D, K = f["D"].astype(float), f["K"].astype(float); K0 = K.copy(); N = len(D); slim = dict(np.load("slim.npz")); z = dict(np.load("hands_form1_thumb.npz")); order = json.load(open("cols.json")); C = {(c[3:] if c.startswith("Sk_") else c): i for i, c in enumerate(order)}; man = man_of("joints_form1.json", slim, order); at = man.at; sh = Shaft(man, z); new = D.copy(); told = dict(led=[])
    where = lambda i, n, E=D: E[i, C[n], :, :3] @ at[n] + E[i, C[n], :, 3]; grid = np.linspace(0, sh.far[-1], 800); line = np.array([sh.point(s) for s in grid]); e1 = unit(np.cross(sh.u0, (0, 1.0, 0))); e2 = np.cross(sh.u0, e1)

    def read(side):
        """place on the wood, roll round it, how the wood leans in the hand (two ways), how far the palm's seat is from its place: degrees and units"""
        o = np.zeros((N, 5)); p, u = sh.at[side]
        for i in range(N):
            k, H = K[i][:3], D[i, C[side + "Hand"]]; q = (H[:, :3] @ p + H[:, 3] - k[:, 3]) @ k[:, :3]; d = np.linalg.norm(line - q, axis=1); s = grid[d.argmin()] - sh.s0; w = sh.way(sh.s0 + s); Q = k[:, :3].T @ H[:, :3] @ sh.hand(side, s, 0.0)[:3, :3].T; a = swing_twist(Q, w); T = Q @ about(w, -a); t = np.arccos(np.clip((np.trace(T) - 1) / 2, -1, 1)); x = np.array((T[2, 1] - T[1, 2], T[0, 2] - T[2, 0], T[1, 0] - T[0, 1])); x = x / max(np.linalg.norm(x), 1e-9) * t; o[i] = s, D2(a), D2(x @ e1), D2(x @ e2), d.min()
        return o
    arms = {s: [{n: where(i, s + n) for n in ("UpperArm", "LowerArm", "Hand")} for i in range(N)] for s in ("Right", "Left")}

    def goal(side, i, s, phi, v1=0.0, v2=0.0):
        """the hand's 4x4: on the wood at s, rolled by phi, the wood leaning in it by v about the palm's seat"""
        m = sh.hand(side, s, np.radians(phi)); v = np.radians(e1 * v1 + e2 * v2); a = np.linalg.norm(v)
        if a > 1e-9: r = about(v / a, a); p = sh.point(sh.s0 + s); g = np.eye(4); g[:3, :3] = r; g[:3, 3] = p - r @ p; m = g @ m
        return K[i] @ m

    def reach(side, i, m, swing=0.0):
        """the posed arm brought to that hand; the elbow turns along with the arm, or a straight arm's elbow would change sides"""
        X = arms[side][i]; S, E, W = X["UpperArm"], X["LowerArm"], X["Hand"]; to = m[:3, :3] @ at[side + "Hand"] + m[:3, 3]; return arm(man, None, {side + "UpperArm": S, side + "LowerArm": E, side + "Hand": W, side + "Elbow": turn_to(E - S, W - S, to - S)}, side, m, np.radians(swing))
    R = read("Right"); lean = np.hypot(R[:, 2], R[:, 3]); fine = (lean < OFF) & (R[:, 4] < .1); print("the wood off the right hand's line by more than %d degrees in %d pictures: " % (OFF, (~fine).sum()), " ".join("%.2f" % (i / FPS) for i in np.flatnonzero(~fine)))
    way = np.zeros((N, 5)); t = np.arange(N); roll = np.unwrap(np.radians(R[fine, 1])); way[:, 0] = D2(np.interp(t, t[fine], roll)); ok = R[:, 4] < .1; way[:, 4] = np.interp(t, t[ok], R[ok, 0])
    for a, b in wrist.stretches(~fine, 18, 2):
        a, b = max(a - 12, 0), min(b + 12, N - 1); pic = np.arange(a, b + 1)
        def feel(i, phi, v1, v2, sw, s): _, Y, off, tw, be = reach("Right", pic[i], goal("Right", pic[i], s, phi, v1, v2), sw); return off, D2(tw), D2(be), Y["RightLowerArm"]
        home = np.array([arms["Right"][i]["LowerArm"] for i in pic]); tries = []
        for v in (np.zeros((len(pic), 2)), np.clip(R[pic, 2:4], -30, 30)): tries.append(lead(feel, way[pic, 0], v, way[pic, 4], 3, home))
        cost, y = min(tries, key=lambda x: x[0]); way[pic] = y; told["led"].append([round(a / FPS, 2), round(b / FPS, 2)]); print("hand led round the wood from %.2f to %.2f s: cost %s, roll %.0f to %.0f, wood leans in the hand by at most %.0f (posed %.0f), elbow swung by at most %.0f, place moved by at most %.2f" % (a / FPS, b / FPS, [round(x[0], 1) for x in tries], y[0, 0], y[-1, 0], np.hypot(y[:, 1], y[:, 2]).max(), lean[pic].max(), np.abs(y[:, 3]).max(), np.abs(y[:, 4] - way[pic, 4]).max()))
    # how much ring and little finger let go: while the wood leans, turns or runs in the hand
    turn = np.maximum.reduce([np.hypot(way[:, 1], way[:, 2]) / 20, np.abs(np.gradient(way[:, 0])) / 10, np.abs(np.gradient(way[:, 4])) * FPS / 2.0]); turn = np.array([turn[max(i - 2, 0):i + 3].max() for i in range(N)]); turn = soft(np.where(turn < .2, 0, np.minimum(turn, 1)), 4); shut = np.ones((N, 5)); shut[:, 3] -= .35 * turn; shut[:, 4] -= .5 * turn
    U = np.array([np.r_[(lambda u: (u[0], *u[1]))(sh.under(sh.s0 + s))] for s in way[:, 4]]); U = np.array([soft(c, 2) for c in U.T]).T; under = [(u[0], u[1:]) for u in U]; wr = np.zeros((N, 6)); drawn = np.zeros(N)
    for i in range(N):
        T, Y, off, tw, be = reach("Right", i, goal("Right", i, way[i, 4], *way[i, :3]), way[i, 3]); m = goal("Right", i, way[i, 4], *way[i, :3]); miss = Y["RightHand"] - (m[:3, :3] @ at["RightHand"] + m[:3, 3]); K[i][:3, 3] += miss; drawn[i] = np.linalg.norm(miss)      # an arm too short: the wood comes to the hand
        put(new[i], C, man, "Right", T, Y, finger_turns(z, "Right", shut[i], under[i])); tw0, be0 = wrist_of(man, "Right", D[i, C["RightLowerArm"], :, :3], D[i, C["RightHand"], :, :3]); wr[i] = D2(tw), D2(be), D2(tw0), D2(be0), off, 0
    say = lambda side, E: np.degrees(np.arccos(np.clip((np.einsum("nij,nij->n", E[1:, C[side], :, :3], E[:-1, C[side], :, :3]) - 1) / 2, -1, 1)))
    print("wood brought to the hand by at most %.3f, over .01 in %d pictures: %s" % (drawn.max(), (drawn > .01).sum(), " ".join("%.2f" % (i / FPS) for i in np.flatnonzero(drawn > .01)[::3])))
    # the left hand: only where it is on the wood
    L = read("Left"); near = np.clip((.35 - L[:, 4]) / .25, 0, 1); near = near * near * (3 - 2 * near) * (np.hypot(L[:, 2], L[:, 3]) < 25); near[near < .02] = 0; lw = np.zeros((N, 4)); moved = np.zeros(N)
    for i in np.flatnonzero(near):
        m = np.vstack([D[i, C["LeftHand"]], [0, 0, 0, 1]]); g = goal("Left", i, L[i, 0], L[i, 1]); h = near[i]; p = at["LeftHand"]; a, b = m[:3, :3] @ p + m[:3, 3], g[:3, :3] @ p + g[:3, 3]; r = slerp(m[:3, :3], g[:3, :3], h); g = np.eye(4); g[:3, :3] = r; g[:3, 3] = a * (1 - h) + b * h - r @ p; moved[i] = np.linalg.norm(b - a) * h; T, Y, off, tw, be = reach("Left", i, g); u = finger_turns(z, "Left", np.ones(5), sh.under(sh.s0 + L[i, 0])); was = {n + str(k): D[i, C["Left" + ("Hand" if k == 1 else n + str(k - 1))], :, :3].T @ D[i, C["Left%s%d" % (n, k)], :, :3] for n in T5 for k in (1, 2, 3)}; put(new[i], C, man, "Left", T, Y, {n: slerp(was[n], u[n], h) for n in was}); lw[i] = D2(tw), D2(be), *D2(wrist_of(man, "Left", D[i, C["LeftLowerArm"], :, :3], D[i, C["LeftHand"], :, :3]))
    on = np.flatnonzero(near); print("left hand on the wood in %d pictures, %s; moved by at most %.3f; untouched in all others" % (len(on), "%.2f to %.2f s" % (on[0] / FPS, on[-1] / FPS) if len(on) else "never", moved.max()))
    ride = {}; c = json.load(open("cloth_p1.json"))      # sleeves go with the arm they lie on
    for p in c["particles"]:
        if "bone" in p and p["bone"] < len(c["bones"]): ride[c["bones"][p["bone"]]["name"]] = p["anchor"] if p.get("mix", 0) < .5 else p["anchor2"]
    for n, a in ride.items():
        if n in C and any(a == s + x for s in ("Right", "Left") for x in ("UpperArm", "LowerArm", "Hand")): j, q = C[n], C[a]; r = new[:, q, :, :3] @ D[:, q, :, :3].transpose(0, 2, 1); new[:, j, :, 3] = np.einsum("nij,nj->ni", r, D[:, j, :, 3] - D[:, q, :, 3]) + new[:, q, :, 3]; new[:, j, :, :3] = r @ D[:, j, :, :3]
    for j, n in enumerate(order):
        if "LFing" in n: new[:, j] = new[:, C["LeftHand"]]
    np.savez_compressed("out/fixed.npz", **{**{k: f[k] for k in f.files}, "D": new.astype("f4"), "K": K.astype(f["K"].dtype)})
    # checks: lengths, jumps, wrists, grip
    long = max(np.abs(np.linalg.norm(np.array([where(i, a, new) - where(i, b, new) for i in range(N)]), axis=1) - np.linalg.norm(at[a] - at[b])).max() for s in ("Right", "Left") for a, b in ((s + "LowerArm", s + "UpperArm"), (s + "Hand", s + "LowerArm"), (s + "Index1", s + "Hand"), (s + "Thumb3", s + "Thumb2"))); print("a limb is longer or shorter by at most %.5f" % long); assert long < 1e-3
    keep = [j for n, j in C.items() if not (any(n.startswith(s + x) for s in ("Right", "Left") for x in ("UpperArm", "LowerArm", "Hand", "ForearmTwist", *T5)) or n in ride or "Fing" in n or "Sleeve" in n)]; assert np.abs(new[:, keep] - D[:, keep]).max() < 1e-9, "the body moved"
    same = near == 0; j = [j for n, j in C.items() if n.startswith("Left") and any(x in n for x in ("Arm", "Hand", *T5))]; assert np.abs(new[same][:, j] - D[same][:, j]).max() < 1e-9, "the left hand moved where it should not"
    for n in ("RightHand", "RightLowerArm", "RightUpperArm", "LeftHand"): a, b = say(n, D), say(n, new); print("%-14s turns in one picture by at most: posed %3.0f at %.2f s, now %3.0f at %.2f s; over 40 degrees: posed %d, now %d pictures" % (n, a.max(), (a.argmax() + 1) / FPS, b.max(), (b.argmax() + 1) / FPS, (a > 40).sum(), (b > 40).sum()))
    over = lambda t, b: (np.abs(t) > wrist.HARD[0]) | (b > wrist.HARD[1]); runs = lambda bad: ["%.2f to %.2f" % (a / FPS, b / FPS) for a, b in wrist.stretches(bad, 5, 1)]
    for side, w, who in (("right", wr, np.arange(N)), ("left", lw, on)):
        if len(who): w = w[who]; print("%s wrist twist/bend at most %.0f/%.0f (posed %.0f/%.0f); pictures over 75/50: %d (posed %d)" % (side, np.abs(w[:, 0]).max(), w[:, 1].max(), np.abs(w[:, 2]).max(), w[:, 3].max(), over(w[:, 0], w[:, 1]).sum(), over(w[:, 2], w[:, 3]).sum()))
    print("right wrist over its limits at", runs(over(wr[:, 0], wr[:, 1]))); np.savez("out/way.npz", way=way, wr=wr, shut=shut, near=near, read=R)
    held = np.c_[np.ones(N), near > .999].astype(float)
    if "quick" not in sys.argv:
        for tag, E, K_ in (("before", D, K0), ("after", new, K)):
            np.savez("out/%s_film.npz" % tag, D=E.astype("f4"), shaft=K_[:, :3], cols=np.array(order), on=held, fps=FPS); r = subprocess.run([sys.executable, str(HERE / "hold.py"), "slim.npz", "out/%s_film.npz" % tag, "glaive.npz"], env={**os.environ, "HOLD": "out/%s_" % tag}, capture_output=True, text=True); os.unlink("out/%s_film.npz" % tag)
            if r.returncode > 1 or not r.stdout: print(r.stderr[-1500:])
            for side, open_ in (("Right", shut), ("Left", np.ones((N, 5)))): print(tag, side, grip(np.load("out/%s_%s.npy" % (tag, side)), open_))
    pick = lambda T: [(int(round(x * FPS)), s) for x, s in T]; mesh = (slim["P"].astype(float), slim["I"].astype(int), slim["w"].astype(float), slim["F"], slim["who"].astype(str)); P, I, w = mesh[:3]; skin = lambda E, i, v: sum(w[v, q, None] * np.einsum("nij,nj->ni", E[i][I[v, q]], np.c_[P[v], np.ones(len(v))]) for q in range(4)); worst = int(np.argmax(np.maximum(np.abs(wr[:, 0]) / 75, wr[:, 1] / 50)))
    told["right_hand"] = [dict(t=round(i / FPS, 2), place=round(way[i, 4], 3), roll=round(way[i, 0], 1), lean=way[i, 1:3].round(1).tolist(), elbow_swing=round(way[i, 3], 1), wrist=wr[i, :2].round(1).tolist(), wrist_posed=wr[i, 2:4].round(1).tolist(), closed=shut[i].round(2).tolist(), fingers=angles(z, np.r_[np.repeat(shut[i], 4), shut[i][0]], under[i]).round(1).tolist()) for i in range(0, N, 5)]; json.dump(told, open("out/hands.json", "w"), indent=1)
    draw_rows("out/right.jpg", pick(((3.0, "Right"), (9.0, "Right"), (11.07, "Right"), (11.1, "Right"), (11.7, "Right"), (12.9, "Right"), (16.4, "Right"), (17.6, "Right"), (18.2, "Right"), (18.3, "Right"))) + [(worst, "Right")], D, new, (K0, K), C, man, mesh, skin); draw_rows("out/left.jpg", pick(((8.5, "Left"), (17.77, "Left"), (18.0, "Left"), (18.3, "Left"), (19.3, "Left"))), D, new, (K0, K), C, man, mesh, skin); open("out/done.txt", "w").write("done")


def grip(r, open_):
    """hold.py's rows -> which pictures fail: palm and the fingers that are meant to be shut there"""
    i = r[:, 0].astype(int); must = open_[i] > .985; gap, turn, end = r[:, 2:7], r[:, 7:12], r[:, 14:19]; need = np.array([-45, 75, 75, 75, 75]); round_ = np.where(need < 0, turn > need, turn < need) | np.isnan(turn); bad = {"palm": np.abs(r[:, 1]) > .03}
    for k, n in enumerate(T5): bad[n] = must[:, k] & ((np.abs(gap[:, k]) > .03) | (np.abs(end[:, k]) > .03) | round_[:, k])
    any_ = np.any(list(bad.values()), axis=0); return "%d of %d pictures fail" % (any_.sum(), len(r)) + " " + str({n: int(b.sum()) for n, b in bad.items()}) + " at " + " ".join("%.2f" % (x / FPS) for x in i[any_][:40]) + "; palm at most %.3f off, %.3f in" % (r[:, 1].max(), -r[:, 1].min()) + "; loosened on purpose (ring, little): %d, %d" % ((~must[:, 3]).sum(), (~must[:, 4]).sum())


def test():
    """a wood that crosses the arm while the easy roll moves by 90 degrees: the way found has to arrive, without a jump, wrist inside its limits"""
    n = 40; easy = np.interp(np.arange(n), [12, 27], [70, -20])
    def feel(i, phi, v1, v2, sw, s): across = 30 * np.exp(-((i - 20) / 3) ** 2); return 0.0, (phi - easy[i]) * .8, max(np.hypot(v1 - across, v2) + 25, 0), np.zeros(3)
    phi = np.where(np.arange(n) < 20, 70.0, -20.0); c, y = lead(feel, phi, np.zeros((n, 2)), np.zeros(n), 3, np.zeros((n, 3))); assert abs(y[0, 0] - 70) < 1e-9 and abs(y[-1, 0] + 20) < 1e-9 and np.abs(np.diff(y[:, 0])).max() < 25 and np.hypot(y[:, 1], y[:, 2]).max() < 31, (np.abs(np.diff(y[:, 0])).max(), y[:, 1].max()); print("ok, biggest step %.0f degrees" % np.abs(np.diff(y[:, 0])).max())


if __name__ == "__main__": main(sys.argv[1]) if len(sys.argv) > 1 else test()
