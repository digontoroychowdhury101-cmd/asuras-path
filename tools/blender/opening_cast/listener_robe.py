"""The Listener's skirt as cloth: a net of bones hung from the sash, moved by the game's own simulation (src/shared/ClothSim.luau).

    python tools/blender/opening_cast/listener_robe.py SPLIT.npz CLOTH.json [--game]      --game also writes src/shared/ListenerClothData.luau

The sculpt's skirt is one sheet with real slits: two front panels, a strip on his right, and a back that wraps round his left side.
The net follows them, so a panel can lift off a raised knee while the others hang. Heights below are the sculpt's; everything written is
in game space (listener_rig.grow), numpy only.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

from listener_rig import JOINTS, TALL, grow

sys.path.append(str(Path(__file__).resolve().parents[1] / "shen_import"))      # write_cloth_data.lua

ROOT = Path(__file__).resolve().parents[3]
ROWS = [-0.12, -0.38, -0.62, -1.05, -1.56, -2.12]           # row 0 is pinned to the hips, under the sash
PANELS = {"L": 3, "R": 3, "S": 2, "B": 7}                    # columns of bones: left front, right front, right strip, back and left side
JOIN = [("L", "R", 2), ("R", "S", 2), ("S", "B", 4), ("B", "L", 2)]    # neighbours are one sheet down to this row; the slit opens below it
LIMBS = ["LowerTorso", "RightUpperLeg", "RightLowerLeg", "LeftUpperLeg", "LeftLowerLeg"]
SHAPE, REACH, DRAG = (0.12, 0.014), (0.22, 1.5), (0.45, 0.8)     # sash to hem, as in tools/blender/shen_import/skin_rig.py
# how a front panel rides its leg, rows 1 to 5: share, limb, and how far it may stray. It lies on the thigh and hangs from the knee
RIDE = [(0.1, "UpperLeg", 0.18), (0.55, "UpperLeg", 0.22), (0.9, "UpperLeg", 0.2), (0.88, "UpperLeg", 0.22), (0.85, "LowerLeg", 0.45)]
ALONG, ACROSS, BEND, ROOM = 0.95, 0.5, 0.14, 0.055
height = lambda y: grow([0, y, 0])[1]
around = lambda V: np.degrees(np.arctan2(V[:, 0] / 0.75, -(V[:, 2] - 0.02) / 0.42))      # 0 in front, 90 on his right
SPLIT = [-56, 0, 54.5, 128]                                  # where the panels meet
ease = lambda t: (lambda u: u * u * (3 - 2 * u))(np.clip(t, 0, 1))


def panels(V, T):
    """The panel of each vertex: by connection below the slits, by angle above them, where the sheet is one."""
    from scipy.sparse import coo_matrix                          # here, because Blender's own Python has none and only needs carry() and skin()
    from scipy.sparse.csgraph import connected_components
    a, y = around(V), V[:, 1]
    out = np.array(["B", "L", "R", "S", "B"])[np.searchsorted(SPLIT, a)]
    low = y < height(ROWS[2]) - 0.02
    t = T[low[T].all(1)]
    lab = connected_components(coo_matrix((np.ones(2 * len(t)), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (len(V),) * 2), directed=False)[1]
    n = np.bincount(lab[low], minlength=lab.max() + 1)
    for k in np.flatnonzero(n > 1500):                       # a big piece is the panel most of it lies in; the front is one piece down to its slit
        ids = np.flatnonzero(low & (lab == k))
        names, count = np.unique(out[ids], return_counts=True)
        main = names[count.argmax()]
        out[ids] = np.where(a[ids] < 0, "L", "R") if main in "LR" else main
    return out


def widths(V, piece, level):
    """The angle each panel spans at each row: {panel: [row, (from, to)]}."""
    a, y = around(V), V[:, 1]
    out = {}
    for p in PANELS:
        mine = piece == p
        deg = np.where((p == "B") & (a < 90), a + 360, a)
        out[p] = np.array([np.percentile(deg[mine & (np.abs(y - h) < 0.05)], (1, 99)) for h in level])
    for p, q, last in JOIN:                                      # one sheet: they meet at one line
        for r in range(last + 1):
            at = SPLIT[["BL", "LR", "RS", "SB"].index(p + q)]
            out[p][r, 1], out[q][r, 0] = at + 360 * (p == "B"), at
    return out


def build(split):
    z = np.load(split)
    V, T = z["LowerTorso/V"], z["LowerTorso/T"]
    piece = panels(V, T)
    a, y = around(V), V[:, 1]
    level = [height(r) for r in ROWS]
    names = list(PANELS)
    wide = widths(V, piece, level)
    key, at = {}, []
    joined = {(p, PANELS[p] - 1): (q, 0, r) for p, q, r in JOIN}
    for r, h in enumerate(level):
        for p in names:
            for c, deg in enumerate(np.linspace(*wide[p][r], PANELS[p])):
                if (p, c) in joined and r <= joined[p, c][2]:
                    continue                                     # the neighbour's first column stands for both
                off = np.abs((a - deg + 180) % 360 - 180)
                near = (np.abs(y - h) < 0.05) & (np.hypot(V[:, 0], V[:, 2] * 1.6) > 0.5)
                ids = np.argsort(np.where(near & (piece == p), off, 1e9))[:30]
                assert off[ids].max() < 20, (p, c, r, off[ids].max())
                key[p, c, r] = len(at)
                at.append(np.r_[V[ids].mean(0)[[0]], h, V[ids].mean(0)[[2]]])
    for (p, c), (q, d, last) in joined.items():
        for r in range(last + 1):
            key[p, c, r] = key[q, d, r]
    at = np.array(at)
    # bones, particles, links
    bones = [{"name": "Root", "at": [0, 0, 0]}] + [{"name": "Sk_" + n, "limb": n, "at": np.round(JOINTS[n], 4).tolist()} for n in LIMBS]
    first = {}
    for k3, i in key.items():
        first.setdefault(i, k3)
    parts = []
    hip, knee = ({s: JOINTS[s + k] for s in ("Right", "Left")} for k in ("UpperLeg", "LowerLeg"))
    for i, P in enumerate(at):
        p, c, r = first[i]
        f = r / (len(ROWS) - 1)
        mix2 = lambda t: round(t[0] + (t[1] - t[0]) * f, 4)
        q = {"sheet": "Robe", "c": names.index(p) * 4 + c, "r": r, "at": np.round(P, 4).tolist(), "pin": r == 0, "anchor": "LowerTorso", "shape": mix2(SHAPE), "reach": mix2(REACH), "drag": mix2(DRAG)}
        if r and p in "LR":
            share, limb, q["reach"] = RIDE[r - 1]
            if r <= 2:                                           # above the slit the two panels are one sheet, so its middle stays with the hips
                share *= ease((abs(P[0]) - 0.1) / 0.2)
            elif c == {"R": 0, "L": PANELS["L"] - 1}[p]:         # its inner edge hangs past the thigh, with nothing under it
                share, q["reach"] = share * 0.75, q["reach"] + 0.15
            if share > 0.02:
                q["anchor2"], q["mix"] = ("Right" if p == "R" else "Left") + limb, round(float(share), 3)
        if r:
            q["bone"] = len(bones)
            bones.append({"name": f"Cl_Robe_{p}{c}_{r}", "at": q["at"]})
        if p == "S":                                             # two bones wide, so the breeze takes it like a ribbon
            q["drag"], q["shape"] = round(q["drag"] * 0.5, 4), round(q["shape"] * 1.8, 4)
        parts.append(q)
    links = {}

    def link(i, j, k):
        if i != j and (min(i, j), max(i, j)) not in links:
            links[min(i, j), max(i, j)] = [i, j, round(float(np.linalg.norm(at[i] - at[j])), 4), k]
    for (p, c, r), i in key.items():
        n = PANELS[p]
        if r + 1 < len(ROWS):
            link(i, key[p, c, r + 1], ALONG)
            for d in (-1, 1):
                if 0 <= c + d < n:
                    link(i, key[p, c + d, r + 1], ACROSS * 0.45)
        if r + 2 < len(ROWS):
            link(i, key[p, c, r + 2], BEND)
        if c + 1 < n:
            link(i, key[p, c + 1, r], ACROSS)
    for (p, c, r), i in key.items():                             # each bone's frame: its neighbours across and along
        if r and first[i] == (p, c, r):
            n = PANELS[p]
            left, right = key[p, max(c - 1, 0), r], key[p, min(c + 1, n - 1), r]
            for (u, m), (q, d, last) in joined.items():
                if (q, d) == (p, c) and r <= last:
                    left = key[u, m - 1, r]
            parts[i].update(uA=left, uB=right, vA=key[p, c, r - 1], vB=key[p, c, min(r + 1, len(ROWS) - 1)])
    # his legs, as volumes the cloth stays out of
    solid = []

    def leg(limb, a_, b_, lo, hi, top=1.0):
        P, d = z[limb + "/V"], b_ - a_
        t = (P - a_) @ d / (d @ d)
        off = np.linalg.norm(P - a_ - np.outer(t, d), axis=1)
        rad = [float(np.percentile(off[np.abs(t - u) < 0.12], 88)) * k for u, k in ((lo, top), (hi, 1.0))]
        solid.append({"limb": limb, "a": np.round(a_, 4).tolist(), "b": np.round(b_, 4).tolist(), "r": round(rad[0], 4), "rb": round(rad[1], 4), "firm": True})
    for s in ("Right", "Left"):
        leg(s + "UpperLeg", hip[s], knee[s], 0.6, 0.9, 0.72)     # measured below the part drawn in under the skirt, then drawn in as much (listener_split.tucked)
        leg(s + "LowerLeg", knee[s], JOINTS[s + "Foot"], 0.15, 0.85)
    for q, P in zip(parts, at):
        if q["pin"]:
            continue
        q["hit"] = []
        for k, s in enumerate(solid):
            a_, d = np.array(s["a"]), np.array(s["b"]) - s["a"]
            u = float(np.clip((P - a_) @ d / (d @ d), 0, 1))
            gap, here = float(np.linalg.norm(P - a_ - d * u)), s["r"] + (s["rb"] - s["r"]) * u
            q["hit"].append([k, ROOM, 1] if gap >= here + ROOM else [k, round(gap * 0.98, 4), 0])   # where it rests closer, it keeps that
    cloth = {"crowd": True, "limbs": LIMBS, "bones": bones, "particles": parts, "links": list(links.values()), "colliders": solid, "hits": {"Robe": list(range(len(solid)))},
             "sheets": [{"name": "Robe", "kind": "Robe", "cols": 16, "rows": len(ROWS) - 1, "closed": False, "first": 0}]}
    J, W = weights(V, piece, wide, key, parts, level)
    return cloth, J, W


def weights(V, piece, wide, key, parts, level):
    """Four bones a point: the net's cell it lies in. Above the first row it is the hips' alone."""
    row = np.clip(np.interp(-V[:, 1], [-h for h in level], np.arange(len(level))), 0, len(level) - 1 - 1e-6)
    r0 = row.astype(int)
    fr = ease(row - r0) * 0.4 + (row - r0) * 0.6
    J, W = np.zeros((len(V), 4), int), np.zeros((len(V), 4))
    a = around(V)
    for p, n_ in PANELS.items():
        ids = np.flatnonzero(piece == p)
        deg = np.where((p == "B") & (a[ids] < 90), a[ids] + 360, a[ids])
        lo, hi = (np.interp(row[ids], np.arange(len(level)), wide[p][:, k]) for k in (0, 1))
        col = np.clip((deg - lo) / (hi - lo), 0, 1) * (n_ - 1 - 1e-6)
        c0 = col.astype(int)
        fc = col - c0
        for n, (dc, dr) in enumerate(((0, 0), (1, 0), (0, 1), (1, 1))):
            bone = np.array([[parts[key[p, c, r]].get("bone", 1) for r in range(len(level))] for c in range(n_)])
            J[ids, n] = bone[c0 + dc, r0[ids] + dr]
            W[ids, n] = (fc if dc else 1 - fc) * (fr[ids] if dr else 1 - fr[ids])
    return once(J, W)


def once(J, W):
    """No point names a bone twice: the top row's columns are all the hips, and Roblox does not add two entries of one bone (his first film, 24 Dec 2026)."""
    J, W = J.copy(), W.copy()
    for n in range(1, J.shape[1]):
        for m in range(n):
            same = (J[:, n] == J[:, m]) & (W[:, n] > 0)
            W[same, m] += W[same, n]
            W[same, n] = 0
    J[W == 0] = 0
    return J, W


def run(cloth, poses, scale=1.0, warm=90, wind=1.0, every=1, passes=3):
    """poses: {limb: 4x4 from rest} at 60 a second; every=2, passes=1 is the game on low graphics. Returns the limb and cloth bones' maps from rest, [frame, bone, 3, 4], from the game's own code."""
    row = lambda M: " ".join("%.5f" % v for n in LIMBS for v in np.r_[M[n][:3, 3] * scale, M[n][:3, :3].ravel()])
    from write_cloth_data import lua
    d = {k: cloth[k] for k in ("limbs", "particles", "links", "colliders", "hits", "sheets")}
    code = "local Sim = (function()\n" + (ROOT / "src/shared/ClothSim.luau").read_text(encoding="utf-8") + "\nend)()\nlocal s = Sim.new(" + lua(d) + f", {scale})\nlocal wind = table.clone(Sim.DefaultWind); wind.gust *= {wind}; wind.x *= {wind}; wind.z *= {wind}\n" + "local text = [==[\n" + "\n".join(map(row, poses)) + """
]==]
local rows = {}
for line in string.gmatch(text, "[^\\n]+") do local r = {}; for v in string.gmatch(line, "%S+") do r[#r + 1] = tonumber(v) end; rows[#rows + 1] = r end
Sim.reset(s, rows[1])
for _ = 1, """ + str(warm) + """ do Sim.step(s, rows[1], 1 / 60, wind, 3) end
for n, row in rows do
	if n % """ + str(every) + """ == 0 then Sim.step(s, row, """ + str(every) + """ / 60, wind, """ + str(passes) + """) end
	local out = {}
	for k, g in s.bones do
		out[#out + 1] = string.format("%.5f %.5f %.5f", s.x[g.i], s.y[g.i], s.z[g.i])
		for q = 1, 9 do out[#out + 1] = string.format("%.5f", s.R[(k - 1) * 9 + q]) end
	end
	print(table.concat(out, " "))
end
"""
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "robe.luau"
        path.write_text(code, encoding="utf-8")
        exe = next(p for p in (ROOT / "work/bin/luau/luau.exe", ROOT.parents[2] / "work/bin/luau/luau.exe") if p.exists())
        res = subprocess.run([str(exe), "-O2", str(path)], capture_output=True, text=True)
    assert res.returncode == 0, res.stderr[-1500:]
    sim = np.array([[float(v) for v in ln.split()] for ln in res.stdout.strip().split("\n")])
    assert len(sim) == len(poses) and np.isfinite(sim).all()
    sim = sim.reshape(len(poses), -1, 12)
    out = np.zeros((len(poses), len(cloth["bones"]), 3, 4))
    out[:, 0, :3, :3] = np.eye(3)
    for f, M in enumerate(poses):
        for k, n in enumerate(LIMBS):
            out[f, 1 + k] = M[n][:3]
    R = sim[:, :, 3:].reshape(len(poses), -1, 3, 3)
    rest = np.array([b["at"] for b in cloth["bones"][1 + len(LIMBS):]])
    assert R.shape[1] == len(rest)
    out[:, 1 + len(LIMBS):, :3, :3] = R
    out[:, 1 + len(LIMBS):, :3, 3] = sim[:, :, :3] / scale - np.einsum("fbij,bj->fbi", R, rest)
    return out


def carry(P, F, V, J, W):
    """The weights of another mesh of the same skirt (the reduced one), from the nearest point of this one. Each point is looked up a little
    inside its own triangles: on the very edge of a slit the nearest point may belong to the panel across it."""
    c, n, mid = P[F].mean(1), np.zeros(len(P)), np.zeros(P.shape)
    for k in range(3):
        np.add.at(mid, F[:, k], c)
        np.add.at(n, F[:, k], 1)
    q = (P + 0.35 * (mid / np.maximum(n, 1)[:, None] - P) * (n > 0)[:, None]).astype("f4")
    v2, near = (V ** 2).sum(1).astype("f4"), np.empty(len(P), int)
    for i in range(0, len(P), 256):
        near[i:i + 256] = (v2 - 2 * q[i:i + 256] @ V.T.astype("f4")).argmin(1)
    return J[near], W[near], np.linalg.norm(q - V[near], axis=1)


def skin(D, J, W, P, N=None):
    """Points (and normals) carried by one frame's bones."""
    A = np.einsum("vk,vkij->vij", W, D[J])
    p = np.einsum("vij,vj->vi", A[:, :, :3], P) + A[:, :, 3]
    return p if N is None else (p, np.einsum("vij,vj->vi", A[:, :, :3], N))


if __name__ == "__main__":
    cloth, J, W = build(sys.argv[1])
    assert np.allclose(W.sum(1), 1) and max(len(b) for b in cloth["bones"]) and len({tuple(b["at"]) for b in cloth["bones"]}) == len(cloth["bones"])
    rest = {n: np.eye(4) for n in LIMBS}
    still = run(cloth, [rest] * 30, wind=0.0)[-1]                # hung with no wind and no motion it must stay the sculpt
    z = np.load(sys.argv[1])
    V = z["LowerTorso/V"][::37]
    off = np.linalg.norm(skin(still, J[::37], W[::37], V) - V, axis=1)
    print({"bones": len(cloth["bones"]), "particles": len(cloth["particles"]), "links": len(cloth["links"]), "sag at rest": round(float(np.percentile(off, 99)), 3)})
    assert np.percentile(off, 99) < 0.12, "the skirt does not hold its sculpted shape at rest"
    Path(sys.argv[2]).write_text(json.dumps(cloth))
    np.savez(Path(sys.argv[2]).with_suffix(".npz"), J=J.astype("u1"), W=W.astype("f4"))
    if "--game" in sys.argv:
        from write_cloth_data import lua
        (ROOT / "src/shared/ListenerClothData.luau").write_text("--!strict\n-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/ListenerClothData\n"
            "-- The new Oath-Bound Monk's skirt for BossCloth. Generated by tools/blender/opening_cast/listener_robe.py. Do not edit: rest points are in rig studs at scale 1.\n"
            "local Data: any = " + lua(cloth) + "\nreturn Data\n", encoding="utf-8")
