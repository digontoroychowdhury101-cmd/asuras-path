"""Is this hand on the weapon a hand one can believe? The gate for every posed clip of Anselm with the polearm in his hand. Every picture counts, not the usual one.
python grip_gate.py POSED.npz [--free Right=6.7-7.1] [--free Left=0-17.7] [--json OUT.json]      seconds; exit 1 if a picture fails. --free: there the hand is meant to let go (wrist, elbow and wood going through the hand are still checked)
   POSED.npz: D pictures x 178 joints x 3x4 (moves from rest), K the polearm, 30 pictures a second. The left hand counts where it is near the wood
python grip_gate.py --build FOLDER   makes gate_data.npz out of slim.npz, glaive.npz, joints_form1.json, cols.json, hands_form1_thumb.npz
python grip_gate.py                  checks itself

WHOLE BEND of the wrist: the angle between forearm (elbow to wrist) and hand (wrist to middle knuckle). Sideways and backwards one at a time hide it: 52 and 60 apart were 92 together.
The limits are what 95 of 100 pictures of 51 professional great sword clips stay under (both hands): bend 51 to 53 in the calm, 66 to 67 inside a blow, peaks over that last 3 pictures, 99 of 100 stay under 82. Elbow (0 = straight): 95 of 100 bent more than 19, in their walks more than 11, the most folded 144. A polearm set down beside the body needs 141 and looks right, so only a fold no arm can do fails.
Palm and fingers cannot be read from those clips (no sword in them). Their limits come from looking: what is under them looks held from close by.
THROUGH HIM: the middle line of wood and blade against bars as thick as his body under the cloth (bars and limits measured by the chat that draws his clips). It fails a clip.
CUTS THE CLOTH: skin points of robe, beard and hair that lie inside the wood. Those are open sheets, so inside and outside of them cannot be asked. It is only told, never a fail: the game's cloth is pushed away by the polearm, a posed file does not have that."""
import argparse, json, os, sys
import numpy as np
FPS = 30; T5 = ("Thumb", "Index", "Middle", "Ring", "Little"); HERE = os.path.dirname(os.path.abspath(__file__))
CALM, BLOW, PEAK, SHORT = 50, 65, 80, 3      # degrees; a peak between BLOW and PEAK may last SHORT pictures
FAST = 10                                    # the polearm's line swings by more than this in a picture (two pictures either side count too): a blow
FLICK = 16                                     # degrees a finger joint may turn from one picture to the next (a fist closes in a fifth of a second)
SOCKET = .21      # a shoulder joint from its place on the chest: 20 degrees of the shoulder blade are .18; more is an arm that leaves him (found moves of a man with longer collar bones: .44 to 1.02)
STRAIGHT, FOLDED = 15, 145                   # the elbow's bend
PALM, TIP, LOOSE, SUNK = .08, .07, .12, .05    # model units off the wood (the wood is .12 from its middle to its skin): palm; thumb, index, middle; ring and little, which may loosen. SUNK: into the wood
BODY = dict(head=[("Skull", (0, -.10, -.02), (0, .30, 0), .26)], trunk=[("Chest", (0, 0, -.12), (0, .40, -.04), .38), ("UpperTorso", (0, 0, -.12), (0, .45, -.12), .34), ("LowerTorso", (0, .05, -.12), (0, .45, -.12), .34)], legs=[(s + "UpperLeg", (0, -.15, 0), None, .24) for s in ("Right", "Left")])      # joint, from, to (from its rest place; None: to the knee), how thick
DEEP, ONCE, SOON, CUT = .04, .15, 2, .11       # model units inside him that count; that fail in a single picture; pictures running that may; how deep a sheet lies in the wood before it is told
unit = lambda v: v / np.linalg.norm(v, axis=-1, keepdims=True); angle = lambda a, b: np.degrees(np.arccos(np.clip((unit(a) * unit(b)).sum(-1), -1, 1)))


def flick(M):
    """M: picture x joint x 3x3, one finger from the hand outwards -> the most any of its joints turns against the one before it, picture by picture"""
    r = np.einsum("njba,njbc->njac", M[:, :-1], M[:, 1:]); t = np.degrees(np.arccos(np.clip((np.einsum("njab,njab->nj", r[:-1], r[1:]) - 1) / 2, -1, 1))).max(1); return np.r_[0, t]


def runs(bad, value):
    """[(from, to, worst value, its picture)] for every unbroken stretch"""
    i = np.flatnonzero(bad); out = []
    for r in np.split(i, np.flatnonzero(np.diff(i) > 1) + 1):
        if len(r): k = r[np.abs(value[r]).argmax()]; out.append((int(r[0]), int(r[-1]), float(value[k]), int(k)))
    return out


def around(way):
    """a finger may reach a little past half way round (180 is not -180), the thumb comes from the other side"""
    return np.r_[(way[0] + 225) % 360 - 225, (way[1:] + 135) % 360 - 135]


def near_wood(palm):
    """the left hand holds: near the wood, without the three pictures in which it arrives or leaves"""
    on = np.zeros(len(palm), bool)
    for a, b, _, _ in runs(palm < .12, palm): on[a + 3 * (a > 0):b + 1 - 3 * (b < len(palm) - 1)] = True
    return on


def wrist_fails(bend, blow):
    over = np.where(blow, bend > PEAK, bend > CALM)
    for a, b, _, _ in runs(blow & (bend > BLOW), bend):
        if b - a + 1 > SHORT: over[a:b + 1] = True
    return over


def polar(Y, L):
    """along the pole, away from its middle, which way round"""
    seg = np.diff(L, axis=0); far = np.r_[0, np.cumsum(np.linalg.norm(seg, axis=1))]; t = np.clip(((Y[:, None] - L[:-1]) * seg).sum(2) / (seg ** 2).sum(1), 0, 1); q = Y[:, None] - L[:-1] - t[..., None] * seg; d = np.linalg.norm(q, axis=2); k = d.argmin(1); r = np.arange(len(Y)); u = unit(seg[k]); a = unit(np.cross(u, (1.0, .3, 0))); b = np.cross(u, a); v = q[r, k]
    return far[k] + t[r, k] * np.linalg.norm(seg[k], axis=1), d[r, k], np.arctan2((v * b).sum(1), (v * a).sum(1))


def build(folder):
    import film; from posed_hands import man_of
    p = lambda n: os.path.join(folder, n); z, g, cols, slim = dict(np.load(p("hands_form1_thumb.npz"))), np.load(p("glaive.npz")), json.load(open(p("cols.json"))), dict(np.load(p("slim.npz"))); film.GLAIVE = p("glaive.npz"); man = man_of(p("joints_form1.json"), slim, cols); sh = film.Shaft(man, z); L = g["line"].astype(float); L = np.vstack([L, L[-1] + (L[-1] - L[-2]) * .6]); s, d, _ = polar(g["P"].astype(float), L); edges = np.arange(0, s.max(), .04)
    thick = np.array([np.percentile(d[(np.abs(s - e) < .04) & (d < .30)], 90) if ((np.abs(s - e) < .04) & (d < .30)).sum() > 5 else np.nan for e in edges]); ok = ~np.isnan(thick); out = dict(line=L, edges=edges, thick=np.interp(edges, edges[ok], thick[ok]), cols=np.array(cols)); P, I, w = slim["P"].astype(float), slim["I"].astype(int), slim["w"].astype(float); held = lambda n: (w * (I == cols.index(n))).sum(1)
    for side in ("Right", "Left"):
        q, u = sh.at[side]; v = np.flatnonzero(held("Sk_%sHand" % side) > .9); y = P[v] - q; l = y @ u; far = np.linalg.norm(y - np.outer(l, u), axis=1); near = np.abs(l) < .16; v = v[near][np.argsort(far[near])[:60]]; out[side + "_palm"] = P[v]      # the skin the wood lies on in the fist
        for f in T5:
            for tag, v in (("", np.flatnonzero(held("%s%s2" % (side, f)) + held("%s%s3" % (side, f)) > .7)), ("_end", np.flatnonzero(held("%s%s3" % (side, f)) > .8))): v = v[::max(len(v) // 120, 1)]; out[side + f + tag + "_P"], out[side + f + tag + "_I"], out[side + f + tag + "_w"] = P[v], I[v], w[v]
        for j in ("UpperArm", "LowerArm", "Hand", "Middle1"): out[side + "_" + j] = man.at[side + j]
    for j in ("Skull", "Chest", "UpperTorso", "LowerTorso", "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg"): out["at_" + j] = man.at[j]
    v = g["P"].astype(float); out["tip"] = v[np.argmax((v - g["line"][0]) @ (g["line"][-1] - g["line"][0]))]; top = np.array(cols)[I[np.arange(len(I)), w.argmax(1)]]
    arm = np.array([any(x in str(c) for x in ("Arm", "Hand", "Forearm", "Thumb", "Index", "Middle", "Ring", "Little", "Bead", "Foot", "Toes", "LowerLeg")) for c in top])
    for n, on in (("beard", np.char.find(top, "Cl_Beard") >= 0), ("hair", np.char.find(top, "Cl_Hair") >= 0), ("robe", None)): on = on if on is not None else ~arm & np.array(["Beard" not in c and "Hair" not in c and "Head" not in c and "Skull" not in c for c in top]); v = np.flatnonzero(on); v = v[::max(len(v) // 6000, 1)]; out[n + "_P"], out[n + "_I"], out[n + "_w"] = P[v], I[v], w[v]
    np.savez_compressed(os.path.join(HERE, "gate_data.npz"), **out); print("gate_data.npz made")


def measure(D, K, z):
    """-> side -> bend, elbow, palm, tips (5), turn round the wood (5), a row a picture"""
    C = {str(c): i for i, c in enumerate(z["cols"])}; col = lambda n: C.get("Sk_" + n, C.get(n)); L = z["line"]; wood = lambda s: np.interp(s, z["edges"], z["thick"]); N = len(D); out = {}
    into = lambda i, X: (X - K[i, :3, 3]) @ K[i, :3, :3]
    for side in ("Right", "Left"):
        at = {j: z[side + "_" + j] for j in ("UpperArm", "LowerArm", "Hand", "Middle1")}; go = lambda c, p: np.einsum("nij,j->ni", D[:, col(side + c), :, :3], p) + D[:, col(side + c), :, 3]; el, wr = go("LowerArm", at["LowerArm"]), go("Hand", at["Hand"])
        m = dict(bend=angle(wr - el, go("Hand", at["Middle1"]) - wr), elbow=angle(el - go("UpperArm", at["UpperArm"]), wr - el), palm=np.zeros(N), sunk=np.zeros(N), tips=np.zeros((N, 5)), round=np.zeros((N, 5)), socket=np.linalg.norm(np.einsum("nji,nj->ni", D[:, col("Chest"), :, :3], go("UpperArm", at["UpperArm"]) - D[:, col("Chest"), :, 3]) - at["UpperArm"], axis=1))
        for i in range(N):
            h = D[i, col(side + "Hand")]; s, d, a = polar(into(i, z[side + "_palm"] @ h[:, :3].T + h[:, 3]), L); m["palm"][i] = np.median(d - wood(s)); m["sunk"][i] = np.percentile(d - wood(s), 3); pw = np.angle(np.exp(1j * a).mean()); skin = lambda n: into(i, sum(z[n + "_w"][:, q, None] * np.einsum("nij,nj->ni", D[i][z[n + "_I"][:, q]], np.c_[z[n + "_P"], np.ones(len(z[n + "_P"]))]) for q in range(4))); way = []
            for k, f in enumerate(T5): s, d, a = polar(skin(side + f + "_end"), L); m["tips"][i, k] = np.percentile(d - wood(s), 3); way.append(np.degrees(np.angle(np.exp(1j * (np.angle(np.exp(1j * a).mean()) - pw)))))
            sign = np.sign(np.mean(way[1:])) or 1; m["round"][i] = around(np.array(way) * sign)
        m["flick"] = np.stack([flick(D[:, [col(side + "Hand")] + [col("%s%s%d" % (side, f, k)) for k in (1, 2, 3)], :, :3]) for f in T5], 1); out[side] = m
    line = unit(K[:, :3, :3] @ (L[-1] - L[0])); v = angle(line[1:], line[:-1]); v = np.r_[v[:1], v]; out["blow"] = np.array([v[max(i - 2, 0):i + 3].max() > FAST for i in range(N)]); return out


def inside(line, a, b, r):
    """how far the deepest place of the wood lies in the bar from a to b"""
    d = b - a; s = np.clip((line - a) @ d / (d @ d), 0, 1); return max(float((r - np.linalg.norm(line - a - s[:, None] * d, axis=1)).max()), 0.0)


def body(D, K, z):
    """-> head, trunk, legs: how deep the wood is in him; robe, beard, hair: how deep a sheet is in the wood; a number a picture"""
    C = {str(c): i for i, c in enumerate(z["cols"])}; col = lambda n: C.get("Sk_" + n, C.get(n)); L = z["line"]; line = np.vstack([a + np.linspace(0, 1, 12)[:, None] * (b - a) for a, b in zip(np.vstack([L[:-1], z["tip"]])[:-1], np.vstack([L[:-1], z["tip"]])[1:])]); out = {n: np.zeros(len(D)) for n in (*BODY, "robe", "beard", "hair")}
    for i, (M, k) in enumerate(zip(D, K)):
        put = lambda j, p: M[col(j), :, :3] @ p + M[col(j), :, 3]; wood = line @ k[:3, :3].T + k[:3, 3]
        for n, bars in BODY.items(): out[n][i] = max(inside(wood, put(j, z["at_" + j] + a), put(j, z["at_" + j.replace("Upper", "Lower")] if b is None else z["at_" + j] + b), r) for j, a, b, r in bars)
        for n in ("robe", "beard", "hair"):
            X = np.c_[z[n + "_P"], np.ones(len(z[n + "_P"]))]; Y = sum(z[n + "_w"][:, q, None] * np.einsum("nij,nj->ni", M[z[n + "_I"][:, q]], X) for q in range(4)); s, d, _ = polar((Y - k[:3, 3]) @ k[:3, :3], L); out[n][i] = max(float((np.interp(s, z["edges"], z["thick"]) - d).max()), 0.0)
    return out


def through(deep):
    """the pictures in which the wood really goes through him: longer than SOON pictures, or very deep once"""
    bad = np.zeros(len(deep), bool)
    for a, b, worst, _ in runs(deep > DEEP, deep): bad[a:b + 1] = b - a + 1 > SOON or worst > ONCE
    return bad


def judge(m, free):
    """-> [(side, what, from, to, worst, its picture)]"""
    found = []; blow = m["blow"]
    for side in ("Right", "Left"):
        found += [(side, f + " flicks", *x) for k, f in enumerate(T5) for x in runs(m[side]["flick"][:, k] > FLICK, m[side]["flick"][:, k])]; q = m[side]; N = len(blow); on = np.ones(N, bool) if side == "Right" else near_wood(q["palm"])
        grip = on.copy()
        for a, b in free.get(side, []): grip[max(int(round(a * FPS)), 0):int(round(b * FPS)) + 1] = False
        t, r = q["tips"], q["round"]; tests = [("wrist bends too far", on & wrist_fails(q["bend"], blow), q["bend"]), ("elbow locked straight", on & (q["elbow"] < STRAIGHT), q["elbow"]), ("elbow folded too far", on & (q["elbow"] > FOLDED), q["elbow"]), ("shoulder off its place", q["socket"] > SOCKET, q["socket"]), ("palm off the wood", grip & (q["palm"] > PALM), q["palm"]), ("palm inside the wood", grip & (q["palm"] < -SUNK), q["palm"]), ("wood through the open hand", ~grip & (np.minimum(q["sunk"], t.min(1)) < -SUNK), np.minimum(q["sunk"], t.min(1)))]
        for k, f in enumerate(T5): far = LOOSE if k > 2 else TIP; tests += [(f + " off the wood", grip & (t[:, k] > far), t[:, k]), (f + " inside the wood", grip & (t[:, k] < -SUNK), t[:, k]), (f + " not round the wood", grip & ((r[:, k] > -45) if k == 0 else (r[:, k] < (45 if k > 2 else 75))), r[:, k])]
        found += [(side, what, *x) for what, bad, v in tests for x in runs(bad, v)]
    found += [("Body", "wood through the " + n, *x) for n in BODY for x in runs(through(m["body"][n]), m["body"][n])]
    return found


def main():
    a = argparse.ArgumentParser(); a.add_argument("posed"); a.add_argument("--free", action="append", default=[]); a.add_argument("--json"); a = a.parse_args(); f = np.load(a.posed); z = dict(np.load(os.path.join(HERE, "gate_data.npz"))); free = {}
    for x in a.free: side, t = x.split("="); assert side in ("Right", "Left"), x; free.setdefault(side, []).append(tuple(float(v) for v in t.split("-")))
    D, K = f["D"].astype(float), f["K"].astype(float); assert D.shape[1] == len(z["cols"]), "other joints than the gate knows"; m = measure(D, K, z); m["body"] = body(D, K, z); found = judge(m, free); N = len(D); sec = lambda i: "%.2f" % (i / FPS)
    print("%d pictures, %.1f s; blow at %s" % (N, N / FPS, ", ".join("%s-%s" % (sec(x[0]), sec(x[1])) for x in runs(m["blow"], np.ones(N))) or "no time")); left = near_wood(m["Left"]["palm"]); print("left hand counted at", ", ".join("%s-%s" % (sec(x[0]), sec(x[1])) for x in runs(left, np.ones(N))) or "no time")
    for side in ("Right", "Left"):
        q = m[side]
        if side == "Right" or left.any(): v = np.ones(N, bool) if side == "Right" else left; print("%-5s bend: half under %.0f, most %.0f | elbow %.0f to %.0f | palm off: half under %.3f, most %.3f" % (side, np.median(q["bend"][v]), q["bend"][v].max(), q["elbow"][v].min(), q["elbow"][v].max(), np.median(q["palm"][v]), q["palm"][v].max()))
    bad = np.zeros(N, bool)
    for side, what, i, k, v, p in found: bad[i:k + 1] = True
    for n in ("robe", "beard", "hair"):
        cuts = runs(m["body"][n] > CUT, m["body"][n])
        if cuts: print("told only: the wood cuts the %s %s" % (n, " | ".join("%s-%s (%.2f at %s)" % (sec(a), sec(b), v, sec(k)) for a, b, v, k in cuts)))
    for side in ("Right", "Left", "Body"):
        for what in dict.fromkeys(x[1] for x in found if x[0] == side): print("%-5s %-24s" % (side, what), " | ".join(("%s-%s (%." + ("0" if ("wood" not in what or "round" in what) and "place" not in what else "2") + "f at %s)") % (sec(x[2]), sec(x[3]), x[4], sec(x[5])) for x in found if x[0] == side and x[1] == what))
    print("FAILS in %d of %d pictures" % (bad.sum(), N) if bad.any() else "PASSES")
    if a.json: json.dump(dict(blow=m["blow"].tolist(), body={k: v.round(3).tolist() for k, v in m["body"].items()}, fails=found, **{s: {k: v.round(3).tolist() for k, v in m[s].items()} for s in ("Right", "Left")}), open(a.json, "w"))
    return int(bad.any())


def test():
    c, no = np.zeros(20, bool), np.full(20, 40.0); b = ~c; assert not wrist_fails(no, c).any(); x = no.copy(); x[5] = 55; assert wrist_fails(x, c).sum() == 1 and not wrist_fails(x, b).any(); x[5:8] = 75; assert not wrist_fails(x, b).any(); x[5:9] = 75; assert wrist_fails(x, b).sum() == 4; x[5:9] = 40; x[3] = 85; assert wrist_fails(x, b).sum() == 1
    # sideways 40 and backwards 40 at once: each looks fine, together they fail
    r = np.radians(40); h = unit(np.array([np.tan(r), np.tan(r), 1.0])); assert 48 < angle(np.array([0, 0, 1.0]), h) < 52; L = np.array([[0, 0, 0], [0, 1.0, 0], [0, 2, 0]]); s, d, a = polar(np.array([[.1, .5, 0], [-.2, 1.5, 0]]), L); assert np.allclose(s, (.5, 1.5)) and np.allclose(d, (.1, .2)) and abs(abs(np.degrees(a[0] - a[1])) - 180) < 1e-6; assert around(np.array([-170, -175, 170, 90, -20.0])).tolist() == [-170, 185, 170, 90, -20] and around(np.array([120.0, 0]))[0] == 120; x = np.full(20, .5); x[4:12] = .02; assert np.flatnonzero(near_wood(x)).tolist() == [7, 8]; assert runs(np.array([0, 1, 1, 0, 1]) > 0, np.array([0, 2, 3, 0, 1.0])) == [(1, 2, 3.0, 2), (4, 4, 1.0, 4)]
    pole = np.linspace((-1, 0, 0), (1, 0, 0), 41); assert abs(inside(pole, np.array([0, -1.0, .1]), np.array([0, 1.0, .1]), .3) - .2) < 1e-6 and inside(pole, np.array([0, -1.0, .5]), np.array([0, 1.0, .5]), .3) == 0; x = np.zeros(12); x[2:4] = .1; assert not through(x).any(); x[2:5] = .1; x[8] = .2; assert np.flatnonzero(through(x)).tolist() == [2, 3, 4, 8]; R = lambda d: np.array([[1, 0, 0], [0, np.cos(np.radians(d)), -np.sin(np.radians(d))], [0, np.sin(np.radians(d)), np.cos(np.radians(d))]]); M = np.array([[R(50 * i), R(50 * i + a)] for i, a in enumerate((0, 5, 35, 35))]); assert np.allclose(flick(M), (0, 5, 30, 0))
    # an open hand with the wood through it: seen on both sides, in a free time and before the left hand ever holds; a good fist and a far hand are not
    N = 12; fist = lambda: dict(bend=np.full(N, 20.0), elbow=np.full(N, 60.0), palm=np.zeros(N), sunk=np.full(N, -.02), tips=np.zeros((N, 5)), round=np.tile((-90.0, 120, 120, 120, 120), (N, 1)), flick=np.zeros((N, 5)), socket=np.zeros(N)); far = lambda: {**fist(), "palm": np.full(N, .5), "sunk": np.full(N, .4), "tips": np.full((N, 5), .4)}; m = dict(Right=fist(), Left=far(), blow=np.zeros(N, bool), body={n: np.zeros(N) for n in BODY}); assert judge(m, {}) == []
    for side in ("Right", "Left"): m[side]["sunk"][5] = -.09; assert [x[:4] for x in judge(m, {"Right": [(0, 1)]})] == [(side, "wood through the open hand", 5, 5)]; m[side]["sunk"][5] = 0; m[side]["socket"][7] = .45; assert [x[:4] for x in judge(m, {})] == [(side, "shoulder off its place", 7, 7)]; m[side]["socket"][7] = 0
    print("ok")


if __name__ == "__main__": test() if len(sys.argv) < 2 else build(sys.argv[2]) if sys.argv[1] == "--build" else sys.exit(main())
