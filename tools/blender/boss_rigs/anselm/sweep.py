"""Anselm's own moves on today's file and the parted one: how many edges stretch. Goes on where it stopped. Counts body edges only (cloth weight under a quarter), since the game simulates his cloth and this does not; ALL=1 counts everything.
python sweep.py 1|2 [moments per clip] [seconds]    -> sweep_1.json; prints the table once all clips are in"""
import sys, os, json, glob, time; T0 = time.time(); sys.path[:0] = ["C:/Users/disha/AsurasPath/work/boss_rigs/lib", "C:/Users/disha/AsurasPath/work/boss_rigs/check3"]; from lab import *; import cliplib
LIMIT = float(sys.argv[3]) if len(sys.argv) > 3 else 1e9; ph = sys.argv[1]; K = int(sys.argv[2]) if len(sys.argv) > 2 else 5; out = "sweep_%s%s.json" % (ph, "" if os.environ.get("ALL") == "1" else "_body"); R = json.load(open(out)) if os.path.exists(out) else {}
files = {os.path.basename(f)[len("GrandmasterShen_P1_"):-6]: f for f in sorted(glob.glob("C:/Users/disha/AsurasPath/assets/animations/opening_cast/shen/GrandmasterShen_P%s_*.rbxmx" % ph))}
todo = [n for n in files if n not in R]
if todo:
    src = open("C:/Users/disha/AsurasPath/work/boss_rigs/check3/shen_measure.py").read().split("def both(G):")[0]; argv = sys.argv; sys.argv = ["x", ph]; g = {}; exec(src, g); sys.argv = argv; S = {}
    for w, p in (("today", "C:/Users/disha/AsurasPath/assets/build/grandmaster_shen/Shen_P%s_Game.glb" % ph), ("new", "Shen_P%s_Parted.glb" % ph)):
        s = load_skin(p); f, inv = weld(s["P"], 1e-6); E = edges(inv[s["T"]]); P = s["P"][f].astype(np.float32); W = s["W"][f]; L = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1); cw = W[:, [j for j, x in enumerate(s["names"]) if x.startswith("Cl_")]].sum(1); ok = (L > .004) & ((cw[E[:, 0]] < .25) & (cw[E[:, 1]] < .25) | (os.environ.get("ALL") == "1")); i = np.argpartition(-W, 4, 1)[:, :4]; wt = np.take_along_axis(W, i, 1); wt = (wt / wt.sum(1, keepdims=True)).astype(np.float32); S[w] = P, E[ok], L[ok], i, wt; Ri = np.linalg.inv(s["rest"])
    for n in todo:
        if time.time() - T0 > LIMIT: break
        c = cliplib.read(files[n]); t = np.array([k[0] for k in c]); r = {w: [] for w in S}
        for q in np.linspace(0, 1, K):
            M = (g["pose"](c[int(np.abs(t - q * t[-1]).argmin())][1]) @ Ri).astype(np.float32)
            for w, (P, E, L, i, wt) in S.items():
                X = sum(wt[:, k, None] * (np.einsum("nij,nj->ni", M[i[:, k], :3, :3], P) + M[i[:, k], :3, 3]) for k in range(4)); s = np.linalg.norm(X[E[:, 0]] - X[E[:, 1]], axis=1) / L; r[w].append([float((s > 2).mean() * 100), float((s > 1.5).mean() * 100), float(s.max())])
        R[n] = r
    json.dump(R, open(out, "w"))
print("form", ph, len(R), "of", len(files), "clips")
if len(R) == len(files):
    worse = 0
    for n, r in R.items(): a, b = np.array(r["today"]), np.array(r["new"]); worse += int((b[:, 0] > a[:, 0] + .02).sum()); print("%-22s today %6.3f %7.1fx   new %6.3f %7.1fx" % (n, a[:, 0].mean(), a[:, 2].max(), b[:, 0].mean(), b[:, 2].max()))
    a, b = (np.concatenate([np.array(r[w]) for r in R.values()]) for w in ("today", "new")); print("ALL %d moments: past 2x %.3f%% -> %.3f%%, past 1.5x %.3f%% -> %.3f%%, worst %.1fx -> %.1fx; worse at %d moments" % (len(a), a[:, 0].mean(), b[:, 0].mean(), a[:, 1].mean(), b[:, 1].mean(), a[:, 2].max(), b[:, 2].max(), worse))
