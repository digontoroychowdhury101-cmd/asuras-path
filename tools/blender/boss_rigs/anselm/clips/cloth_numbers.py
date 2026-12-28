"""Do beads, robe, hair and blade behave in this clip? The numbers beside grip_gate.py's (hands, elbows, wood) for every posed clip of Anselm's first form; the cloth is the game's own (ClothSim.luau).
python cloth_numbers.py CLOTH.json POSED.npz ... [--write FOLDER] [--water 0.6-0.8 ...]     one line a clip, FAILS with what and when; exit 1 if one fails
python cloth_numbers.py CLOTH.json                                    checks itself: he stands still (passes), his thigh jumps through the coat and the blade goes into the floor (fails)
--water: in these seconds the blade's point is meant to go under (he stands in the lake); robe, beads, hair and legs are still checked
All in model units (x 1.3 = studs), seconds at 30 pictures a second. What lies in him at rest counts from there."""
import json, sys
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE.parent), str(HERE.parent / "hand"), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from film import SCALE, cloth
FPS, FLOOR = 30, -3.19; TIP = np.array((-.4020, -2.1791, -3.5794)); SKULL = np.array((-.12, 1.92, -.17)); MAP = {"UpperTorso": "Chest", "Head": "Skull"}
MOST = dict(bead=.10, gap=1.6, leg=.16, floor=.10, tip=.10, hair=.62)   # a bead into the chest; the string pulled wide (times its rest); a cloth joint into a thigh or shin; the hem, the blade's point into the floor; the ends of his long hair above the middle of his head: higher than hair that lies over the head of a man on the ground
LAST = dict(bead=3, gap=3, leg=3, floor=3, tip=3, hair=12)                                                               # pictures running before it counts; hair may fly up while he falls or strikes


def hanging(c, loose=2., room=.06):
    """his long hair hangs (ClothSim: loose), and lies on his body instead of keeping the distance it had from chest and back in the sculpt: that held it in the air over a level back"""
    c = json.loads(json.dumps(c))
    for p in c["particles"]:
        if p["sheet"] == "Hair" and not p.get("pin"):
            p["loose"] = loose
            for h in p["hit"]: k = c["colliders"][h[0]]; h[1] = round(min(h[1], max(k["r"], k.get("rb", k["r"])) + room), 4) if h[1] > 0 else h[1]
    return c


def spans(bad, last=3):
    out, i = [], 0
    while i < len(bad):
        if bad[i]:
            j = i
            while j < len(bad) and bad[j]: j += 1
            if j - i >= last: out.append("%.2f-%.2f" % (i / FPS, j / FPS))
            i = j
        i += 1
    return out


def numbers(D, K, c, names, A=None):
    C = {str(n).replace("Sk_", ""): i for i, n in enumerate(names)}; limb = lambda n: K[:, :3] if n == "Glaive" else D[:, C.get(MAP.get(n, n), C["Skull"])]
    limbs = np.stack([limb(n) for n in c["limbs"]], 1).astype(float); A = cloth({**c, "floorY": FLOOR * SCALE}, limbs) if A is None else A; bone = {b["name"]: np.array(b["at"], float) for b in c["bones"]}
    at = {c["bones"][int(A[0, j, 0])]["name"]: A[:, j, 1:4] / SCALE for j in range(A.shape[1])}; put = lambda M, p: np.einsum("nij,j->ni", M[:, :, :3], p) + M[:, :, 3]; r = {}
    ch = limb("Chest"); beads = ["Bead%02d" % (k + 1) for k in range(17)]; mid = np.mean([bone[b] for b in beads], 0) * (1, 0, 1)
    out = {b: (bone[b] * (1, 0, 1) - mid) / np.linalg.norm(bone[b] * (1, 0, 1) - mid) for b in beads}; X = np.array([at[b] for b in beads]); rest = np.array([bone[b] for b in beads])
    r["bead"] = np.max([-(np.einsum("nji,nj->ni", ch[:, :, :3], at[b] - put(ch, bone[b])) @ out[b]) for b in beads], 0)
    r["gap"] = (np.linalg.norm(X - np.roll(X, -1, 0), axis=2) / np.linalg.norm(rest - np.roll(rest, -1, 0), axis=1)[:, None]).max(0)
    deep = np.zeros(len(D)); robe = [b for b in at if b.startswith(("Cl_Coat", "Cl_Under"))]
    for k in c["colliders"]:
        if not k["limb"].endswith(("UpperLeg", "LowerLeg")): continue
        a, b = np.array(k["a"], float), np.array(k["b"], float); ab = b - a; M = limb(k["limb"])
        def into(p): t = np.clip((p - a) @ ab / (ab @ ab), 0, 1); return k["r"] + (k.get("rb", k["r"]) - k["r"]) * t - np.linalg.norm(p - a - t[..., None] * ab, axis=-1)
        for n in robe: deep = np.maximum(deep, into(np.einsum("nji,nj->ni", M[:, :, :3], at[n] - M[:, :, 3])) - max(float(into(bone[n])), 0))
    r["leg"] = deep; r["floor"] = np.max([np.minimum(FLOOR, bone[n][1]) - at[n][:, 1] for n in robe], 0); r["tip"] = FLOOR - put(K[:, :3], TIP)[:, 1]
    sk = limb("Skull"); ends = [b for b in at if b.startswith("Cl_Hair") and b.endswith("_3")]; r["hair"] = np.median([at[b][:, 1] for b in ends], 0) - put(sk, SKULL)[:, 1]; r["cloth"] = A; return r


def said(r):
    bad = {k: spans(r[k] > MOST[k], LAST[k]) for k in MOST}; bad = {k: v for k, v in bad.items() if v}
    return not bad, ("FAILS " + "; ".join("%s at %s s" % (k, ", ".join(v)) for k, v in bad.items()) if bad else "passes") + " | most: " + " ".join("%s %.2f" % (k, r[k].max()) for k in MOST)


if __name__ == "__main__":
    a = sys.argv[1:]; folder = a.pop(a.index("--write") + 1) if "--write" in a else None; a = [x for x in a if x != "--write"]; water = []
    while "--water" in a: i = a.index("--water"); water.append([round(float(x) * FPS) for x in a.pop(i + 1).split("-")]); a.pop(i)
    c = json.load(open(a[0])); names = np.load(HERE / "gate_data.npz")["cols"]; worst = True
    if len(a) == 1:
        D = np.zeros((40, 178, 3, 4)); D[:, :, :, :3] = np.eye(3); K = np.tile(np.eye(4), (40, 1, 1)); r = numbers(D, K, c, names); ok, s = said(r); print("still:", s); D2, K2 = D.copy(), K.copy(); K2[20:, 1, 3] = -1.5; n = [str(n).replace("Sk_", "") for n in names]; D2[20:, n.index("LeftUpperLeg"), 2, 3] = -.5; D2[20:, n.index("Chest"), 2, 3] = -.4; D2[20:, n.index("Skull"), 1, 3] = -3
        no = numbers(D2, K2, c, names, r["cloth"]); print("limbs moved under cloth that stays:", said(no)[1]); assert ok and all(spans(no[k] > MOST[k]) for k in ("leg", "bead", "tip", "hair")); print("ok"); sys.exit()
    for p in a[1:]:
        f = np.load(p); r = numbers(f["D"].astype(float), f["K"].astype(float), c, names)
        for i, j in water: r["tip"][i:j + 1] = -9
        ok, s = said(r); worst &= ok; line = "%-28s %s" % (Path(p).stem.replace("GrandmasterShen_P1_", ""), s); print(line, flush=True)
        if folder: open(Path(folder) / "cloth.txt", "a", encoding="utf8").write(line + "\n")
    sys.exit(0 if worst else 1)
