"""How Anselm's beads swing: one point of the game's own cloth (src/shared/ClothSim.luau) in the middle of every bead, strung in a loop. Data only, the game's code stays as it is.
python swing.py BEADS.npy (17 x 4 x 4 rest frames, necklace.py) OUT.json : cloth_p1.json with the string added, tried on a chest that turns, bows, jumps and stands."""
import json, os, subprocess, sys
import numpy as np
MAIN = "C:/Users/disha/AsurasPath"; HERE = os.path.dirname(os.path.abspath(__file__)); SCALE = 1.3
unit = lambda v: v / np.linalg.norm(v, axis=-1, keepdims=True)
lua = lambda v: ("true" if v else "false") if isinstance(v, bool) else repr(v) if isinstance(v, (int, float)) else '"%s"' % v if isinstance(v, str) else "{" + ",".join(map(lua, v)) + "}" if isinstance(v, (list, tuple)) else "{" + ",".join("%s=%s" % (k, lua(x)) for k, x in v.items()) + "}"


def string(c, M):
    """the old rigid row of beads (four joints for nine beads) stays in the file, so nothing that counts on it moves"""
    X = M[:, :3, 3]; n = len(X); p0, b0 = len(c["particles"]), len(c["bones"]); low = X[:, 1].min(); c = json.loads(json.dumps(c)); c["sheets"].append(dict(name="Necklace", kind="Beads", cols=1, rows=n, closed=True, first=p0))
    for i, x in enumerate(X):
        free = float(np.clip((1.62 - x[1]) / (1.62 - low), 0, 1)) * float(x[2] < -.2)      # 0 at the nape and under the hair, 1 at the lowest bead
        q = dict(sheet="Necklace", c=0, r=i, at=x.round(4).tolist(), pin=free == 0, anchor="UpperTorso", shape=round(.16 - .125 * free, 4), reach=round(.02 + .33 * free ** 2.6, 4), drag=.02, bone=b0 + i, uA=p0 + i, uB=p0 + (i + n // 2) % n, vA=p0 + (i - 1) % n, vB=p0 + (i + 1) % n)
        c["particles"].append(q); c["bones"].append(dict(name="Bead%02d" % (i + 1), at=q["at"]))
    ball, R, chest = len(c["colliders"]), .6, X - M[:, :3, 2] * .6      # the chest under each bead: a ball it just touches at rest
    for o in chest: c["colliders"].append(dict(limb="UpperTorso", a=o.round(4).tolist(), b=o.round(4).tolist(), r=R, firm=False))
    for i in range(n):
        q = c["particles"][p0 + i]
        if not q["pin"]: q["hit"] = [[ball + j, round(float(min(R, np.linalg.norm(X[i] - chest[j]) * .985)), 4), 0] for j in range(max(i - 2, 0), min(i + 3, n))]
        for step, k in ((1, .98), (2, .25)): j = (i + step) % n; c["links"].append([p0 + i, p0 + j, round(float(np.linalg.norm(X[i] - X[j])), 4), k])
    return c


def guard(c):
    """The game's surface guard (ClothSim.skinPass) keeps the robe out of his legs. Its samples on shoulder flaps, sleeves, hair and beard were taken for the old moves; with an arm raised or the head turned they throw the cloth out by half a stud. Only the robe keeps its samples; flaps and sleeves clear the trunk and the pole, not the arm they lie on."""
    P, k = c["particles"], c["skin"]; robe = lambda b: b < 0 or P[b]["sheet"] in ("Coat", "Under"); new = {x: [] for x in k}; i = j = 0
    for n, (m, q) in enumerate(zip(k["n"], k["nc"])):
        if all(map(robe, k["b"][i:i + m])): new["v"] += k["v"][3 * n:3 * n + 3]; new["b"] += k["b"][i:i + m]; new["w"] += k["w"][i:i + m]; new["c"] += k["c"][j:j + q]; new["n"].append(m); new["nc"].append(q)
        i += m; j += q
    c["skin"] = new
    for q in P:
        if q["sheet"][1:] in ("Mantle", "Sleeve") and q.get("hit"): q["hit"] = [h for h in q["hit"] if c["colliders"][h[0]]["limb"] in ("UpperTorso", "LowerTorso", "Glaive")]
    print("surface guard: %d of %d samples kept" % (len(new["n"]), len(k["n"]))); return c


def tried(c, n):
    """2 s turning left and right, 1.5 s bowing, 1 s jump, 2 s still: the string seen from the moving chest"""
    from math import sin, pi, radians, cos
    rows, poses = [], []
    for f in range(int(6.5 * 30)):
        t = f / 30; yaw = 32 * sin(2 * pi * t / 1) * (t < 2); bow = 38 * sin(pi * (t - 2) / 1.5) * (2 <= t < 3.5); up = 5 * sin(pi * (t - 3.5)) * (3.5 <= t < 4.5); a, b = radians(yaw), radians(-bow); R = np.array([[cos(a), 0, sin(a)], [0, 1, 0], [-sin(a), 0, cos(a)]]) @ np.array([[1, 0, 0], [0, cos(b), -sin(b)], [0, sin(b), cos(b)]]); h = np.array([-.1, .25, -.1]) * SCALE; o = h - R @ h + [0, up, 0]; poses.append((R, o)); rows.append(" ".join("%.5f" % v for v in [*o, *R.ravel()] * len(c["limbs"])))
    code = "local Sim=(function()\n" + open(HERE + "/../../../../src/shared/ClothSim.luau", encoding="utf8").read() + "\nend)()\nlocal def=" + lua({k: c[k] for k in ("particles", "links", "colliders", "hits", "limbs", "sheets", "grip", "skin")}) + "\nlocal s=Sim.new(def,%r)\nlocal rows={}\nfor line in string.gmatch([==[\n%s\n]==],'[^\\n]+') do local r={} for v in string.gmatch(line,'%%S+') do r[#r+1]=tonumber(v) end rows[#rows+1]=r end\nlocal w,h,m=Sim.DefaultWind,1/60,{}\nSim.reset(s,rows[1])\nfor _=1,90 do Sim.step(s,rows[1],h,w,3) end\nfor f=1,#rows do local a,b=rows[math.max(f-1,1)],rows[f] for i=1,#a do m[i]=(a[i]+b[i])/2 end Sim.step(s,m,h,w,3) Sim.step(s,b,h,w,3) local o={} for k=#s.bones-%d,#s.bones do local g=s.bones[k] o[#o+1]=string.format('%%.5f %%.5f %%.5f',s.x[g.i],s.y[g.i],s.z[g.i]) for q=1,9 do o[#o+1]=string.format('%%.5f',s.R[(k-1)*9+q]) end end print(table.concat(o,' ')) end" % (SCALE, "\n".join(rows), n - 1)
    path = "%s/_swing_%d.luau" % (os.environ.get("TEMP", "."), os.getpid()); open(path, "w", encoding="utf8").write(code); r = subprocess.run([MAIN + "/work/bin/luau/luau.exe", path], capture_output=True, text=True); os.unlink(path); assert r.returncode == 0, r.stderr[-800:]
    A = np.array([l.split() for l in r.stdout.strip().split("\n")], float).reshape(len(rows), n, 12); assert np.isfinite(A).all(); Q = np.stack([(a[:, :3] - o) @ R / SCALE for a, (R, o) in zip(A, poses)]); T = np.stack([R.T @ a[:, 3:].reshape(n, 3, 3) for a, (R, o) in zip(A, poses)]); return Q, T


# "deepest" is measured along the way the bead faces at rest, so sliding down the round chest counts too; a bead is .24 thick
if __name__ == "__main__":
    F = np.load(sys.argv[1]); X = F[:, :3, 3]; n = len(X); c = guard(string(json.load(open(MAIN + "/work/shen_import/cloth_p1.json")), F)); Q, T = tried(c, n); d = Q - X; far = np.linalg.norm(d, axis=2); gap = np.linalg.norm(Q - np.roll(Q, -1, 1), axis=2); rest = np.linalg.norm(X - np.roll(X, -1, 0), axis=1); into = -(d * F[None, :, :3, 2]).sum(2); turn = np.degrees(np.arccos(np.clip((np.trace(T @ T[0].transpose(0, 2, 1), axis1=2, axis2=3) - 1) / 2, -1, 1)))
    for what, a, b in (("turns", 0, 60), ("bows", 60, 105), ("jumps", 105, 135), ("lands", 135, 165), ("still", 165, 195)): print("%-6s furthest from its place: %s | deepest into the chest %.3f | gap to the next bead %.2f to %.2f of rest | most turned %.0f" % (what, " ".join("%.2f" % v for v in far[a:b].max(0)), into[a:b].max(), (gap[a:b] / rest).min(), (gap[a:b] / rest).max(), turn[a:b].max()))
    print("largest step in one picture %.3f, turn %.0f" % (np.linalg.norm(np.diff(Q, axis=0), axis=2).max(), np.abs(np.diff(turn, axis=0)).max())); assert into.max() < .05 and (gap / rest).min() > .88 and turn.max() < 60 and far[165:].max() < .04 and far[105:135].max() > .15, "the string misbehaves"; json.dump(c, open(sys.argv[2], "w")); np.savez(sys.argv[2].replace(".json", "_try.npz"), Q=Q, T=T)
