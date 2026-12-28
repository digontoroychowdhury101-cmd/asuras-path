"""Anselm's clips as players get them, as posed frames for cloth_bake.py: python live_frames.py OUTDIR [--check]
A clip whose repo file is not the live one is read from anselm/weapon/live (tools/animation/live_vs_repo.py --live-dir). --check compares with the solver's own frames."""
import glob, json, os, re, sys
import numpy as np
M = "C:/Users/disha/AsurasPath/"; sys.path.insert(0, M + "work/boss_rigs/check3"); import cliplib
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); text = open(M + "src/shared/BossRigs.luau", encoding="utf-8").read()
def rig(ph):
    block = text.split("AsuraBoss_GrandmasterShen_P%d = {" % ph)[1].split(":: Def")[0]
    return [(a, b, np.array([float(x) for x in c.split(",")])) for a, b, c in re.findall(r'Bone = "(\w+)", Parent = "(\w+)",(?: Motor = "\w+",)? At = V\(([^)]*)\)', block)]
def parts(joints, T):
    D = {"HumanoidRootPart": np.eye(4)}
    for n, parent, p in joints:
        P, Q = np.eye(4), np.eye(4); P[:3, 3], Q[:3, 3] = p, -p; D[n] = D[parent] @ P @ T.get(n, np.eye(4)) @ Q
    return D
def mix(a, b, u):
    m = a * (1 - u) + b * u; U, _, V = np.linalg.svd(m[:3, :3]); m[:3, :3] = U @ V
    return m
if __name__ == "__main__":
    worst = 0
    for f in sorted(glob.glob(M + "assets/animations/opening_cast/shen/*.rbxmx")):
        n = os.path.basename(f)[:-6]; live = M + "work/boss_rigs/anselm/weapon/live/" + n + ".rbxmx"; f = live if os.path.exists(live) else f; J = rig(int(n[17])); K = cliplib.read(f); L = K[-1][0]
        names = {j[0] for j in J}; assert names == {b for t, T in K for b in T if b in names}, n
        t = np.array([k[0] for k in K]); frames = []
        for i in range(int(round(L * 30)) + 1):
            k = max(int(np.searchsorted(t, i / 30 + 1e-4)) - 1, 0); h = min(k + 1, len(t) - 1); u = 0 if h == k else min(max((i / 30 - t[k]) / (t[h] - t[k]), 0), 1)
            frames.append({"t": i / 30, "parts": {b: m.ravel().round(6).tolist() for b, m in parts(J, {b: mix(K[k][1][b], K[h][1].get(b, K[k][1][b]), u) for b in K[k][1]}).items()}})
        json.dump({"name": n, "length": L, "frames": frames}, open(OUT + "/" + n + ".json", "w"))
        if "--check" in sys.argv:
            old = json.load(open(M + "work/opening_cast_bake/shen/" + n + ".json"))["frames"]; d = max(np.abs(np.array(a["parts"][b]) - np.array(o["parts"][b])).max() for a, o in zip(frames, old) for b in names); worst = max(worst, d)
            if d > .01 or len(old) != len(frames): print(n, "%.3f" % d, len(old), len(frames))
    print("worst difference from the solver's frames", worst)
