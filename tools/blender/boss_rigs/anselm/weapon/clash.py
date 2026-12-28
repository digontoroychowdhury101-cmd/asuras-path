"""Where Anselm's polearm meets his own body, robe and the ground, clip by clip, on the real skinned mesh with the game's own cloth. No Blender.
python clash.py FRAMESDIR OUT.json [P1_Idle ...]     goes on where it stopped; TABLE=1 prints the table only
The posed skin (points and triangle centres) is put into the polearm's own space and read from its distance field; the polearm's points are put into each limb's.
Depths in studs as the game shows them (1 rig unit = 1.3). A point that deep in the sculpt's own standing pose already does not count. Hands hold it, so they are listed apart."""
import glob, json, os, re, subprocess, sys, urllib.request, zipfile
import numpy as np
M = "C:/Users/disha/AsurasPath/"; sys.path[:0] = [M + "work/boss_rigs/check3", M + "tools/animation/opening_cast"]
FR, OUT = os.path.abspath(sys.argv[1]), sys.argv[2]; os.environ["SHEN_BAKE_DIR"] = FR
import cloth_bake as CB
from skinlib import Skin
S = 1.3; DEEP, LEAD = .03, 18   # rig units that count; the shot's idle before the clip
if os.name != "nt":   # the version of tools/toolchain.env
    d = str(CB.ROOT) + "/work/bin/luau"; os.makedirs(d, exist_ok=True)
    if not os.path.exists(d + "/luau"):
        v = "0.748"; urllib.request.urlretrieve("https://github.com/luau-lang/luau/releases/download/%s/luau-ubuntu.zip" % v, "/tmp/luau.zip"); zipfile.ZipFile("/tmp/luau.zip").extractall(d); [os.chmod(f, 0o755) for f in glob.glob(d + "/*")]
def field(z, n):
    g = z[n + "_grid"].astype(np.float32); lo, st = z[n + "_origin"], float(z[n + "_step"]); ax, c = (z[n + "_axes"], z[n + "_centre"]) if n + "_axes" in z.files else (np.eye(3), np.zeros(3)); top = np.array(g.shape) - 1
    def depth(P):
        q = ((P - c) @ ax.T - lo) / st; out = np.full(len(P), -1., np.float32); k = np.nonzero(((q >= 0) & (q <= top)).all(1))[0]; q = q[k]; i = np.minimum(q.astype(int), top - 1); f = q - i; v = 0
        for a in (0, 1):
            for b in (0, 1):
                for e in (0, 1): v = v + (f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1]) * (f[:, 2] if e else 1 - f[:, 2]) * g[i[:, 0] + a, i[:, 1] + b, i[:, 2] + e]
        out[k] = -v; return out
    return depth, lambda P: (P - c) @ ax[0]
class Form:
    def __init__(f, ph):
        I = M + "work/shen_import/"; s = Skin(M + "assets/build/grandmaster_shen/Shen_P%d_Game.glb" % ph); info = json.load(open(M + "work/opening_cast_bake/shen%d/pieces.json" % ph)); assert np.abs(s.V0 - s.P).max() < 1e-3
        prim = [info[nd["name"]]["group"] or "?" for nd in s.g.j["nodes"] if "mesh" in nd and "skin" in nd for _ in s.g.j["meshes"][nd["mesh"]]["primitives"]]; mesh = np.empty(len(s.P), int); at = 0; k = 0
        for nd in s.g.j["nodes"]:
            if "mesh" in nd and "skin" in nd:
                for pr in s.g.j["meshes"][nd["mesh"]]["primitives"]: n = s.g.j["accessors"][pr["attributes"]["POSITION"]]["count"]; mesh[at:at + n] = k; at += n; k += 1
        f.s, f.P = s, s.P.astype(np.float32); f.F = s.F; f.names = s.names; group = np.array(prim)[mesh]
        limb = np.array([n[3:] if n.startswith("Sk_") else "" for n in s.names]); lead = limb[s.JI[np.arange(len(s.P)), s.W.argmax(1)]]; bodyish = ~np.isin(group, [g for g in set(prim) if re.search("Robe|Hair|Beard|Bead|Mantle|Sleeve|Ribbon|Fissure", g)])
        f.lab = np.where(bodyish & (lead != ""), lead, group); f.lab = np.array([re.sub("^([LR])Fing.*", lambda m: {"L": "Left", "R": "Right"}[m[1]] + "Hand", str(x)) for x in f.lab]); f.lab = np.concatenate([f.lab, f.lab[f.F[:, 0]]]); f.kinds = sorted(set(f.lab))
        z, zw = np.load(I + "sdf_p%d.npz" % ph), np.load(I + "sdf_p%d_Weapon.npz" % ph); f.weapon, f.along = field(zw, "Weapon"); f.solid = {k[:-5]: field(z, k[:-5])[0] for k in z.files if k.endswith("_grid")}; f.cloud = np.load(I + "wcloud_p%d.npz" % ph)["points"]; f.floor = float(s.P[:, 1].min())
        from scipy.spatial import cKDTree
        f.firm = {}
        for n in f.solid: v = np.nonzero(lead == n)[0]; w = (s.W[v] * (s.JI[v] == s.names.index("Sk_" + n))).sum(1); f.firm[n] = (cKDTree(s.P[v]), w > .8)
        one = np.tile(np.eye(4), (len(s.names), 1, 1)); f.rest = f.weapon(f.points(one)) > DEEP; f.restw = {n: d(f.cloud) > DEEP for n, d in f.solid.items()}
    def points(f, D):
        X = 0
        for k in range(4): m = D[f.s.JI[:, k]].astype(np.float32); X = X + f.s.W[:, k, None] * (np.einsum("nij,nj->ni", m[:, :3, :3], f.P) + m[:, :3, 3])
        f.X = X; return np.concatenate([X, X[f.F].mean(1)])
def m4(v): m = np.eye(4); m[:3, :3] = np.reshape(v[:9], (3, 3)); m[:3, 3] = v[9:]; return m
def clip(f, ph, name):
    shot = "c%d_%s" % (ph, name); CB.bake_shot(shot, ph, [("Idle", .6, 0., 0.), (name, None, 0., 0.)]); p = str(CB.OUT) + "/" + shot + CB.SUFFIX + ".json"; F = json.load(open(p))["frames"][LEAD:]; os.remove(p); rows = {}; low = []
    for i, fr in enumerate(F):
        D = np.array([m4(fr["bones"][n]) if n in fr["bones"] else np.eye(4) for n in f.names]); G = np.reshape(fr["props"]["Glaive"], (4, 4)); Q = (f.points(D) - G[:3, 3]) @ G[:3, :3]; d = np.where(f.rest, 0, f.weapon(Q)); hit = np.nonzero(d > DEEP)[0]; low.append(float((f.cloud @ G[:3, :3].T + G[:3, 3])[:, 1].min() - f.floor) * S)
        for k in set(f.lab[hit]):
            h = hit[f.lab[hit] == k]; s = f.along(Q[h]); j = h[d[h].argmax()]; rows.setdefault(k, []).append([i, float(d[h].max()) * S, float(np.median(s)), len(h)])
        W = f.cloud @ G[:3, :3].T + G[:3, 3]
        for n, dep in f.solid.items():
            T = D[f.names.index("Sk_" + n)]; R = (W - T[:3, 3]) @ T[:3, :3]; e = dep(R); e[f.restw[n]] = 0; h = np.nonzero(e > DEEP)[0]
            if len(h): t, firm = f.firm[n]; h = h[firm[t.query(R[h])[1]]]
            if len(h): s = f.along(f.cloud[h]); rows.setdefault("in " + n, []).append([i, float(e[h].max()) * S, float(np.median(s)), float(np.ptp(s)) * S])
    return {"frames": len(F), "rows": rows, "low": low}
def table(R):
    for c, r in sorted(R.items()):
        n = r["frames"]; b = sorted(((k, v) for k, v in r["rows"].items() if "Hand" not in k), key=lambda kv: -max(x[1] for x in kv[1]))
        print("%-22s %3d frames | lowest over floor %5.2f | " % (c, n, min(r["low"])) + "; ".join("%s %.2f at %.2f s, %d%%%s" % (k, max(x[1] for x in v), max(v, key=lambda x: x[1])[0] / 30, round(100 * len(v) / n), " blade" if max(v, key=lambda x: x[1])[2] > -.35 else "") for k, v in b[:5]))
R = json.load(open(OUT)) if os.path.exists(OUT) else {}
if os.environ.get("TABLE") != "1":
    todo = sys.argv[3:] or sorted(os.path.basename(p)[16:-5] for p in glob.glob(FR + "/GrandmasterShen_*.json")); forms = {}
    for c in todo:
        if c in R: continue
        ph = int(c[1]); forms.setdefault(ph, None); forms[ph] = forms[ph] or Form(ph); R[c] = clip(forms[ph], ph, c[3:]); json.dump(R, open(OUT, "w"))
table(R)
