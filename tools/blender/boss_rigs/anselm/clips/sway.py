"""How the string of beads, the hem and the hair answer an animator's posed clip: how long after the body they arrive, how far they swing, whether a bead sinks into the chest. Several settings of the game's own cloth beside each other.
python sway.py POSED.npz COLS.json CLOTH.json OUTDIR [name ...]"""
import json, sys, os
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE.parent), str(HERE.parent / "hand"), "C:/Users/disha/AsurasPath/work/boss_rigs/lib"]
from film import SCALE, cloth
FPS = 30; MAP = {"UpperTorso": "Chest", "Head": "Skull"}
# sheet: (pull back to the sculpted place, how far it may roam, air), each times the value it has now, full at the loose end and nothing at the fixed one
TRIES = {"now": {}, "beads soft": dict(Necklace=(.35, 1.4, 2)), "beads softer": dict(Necklace=(.2, 1.7, 3)), "beads softest": dict(Necklace=(.1, 2.0, 4)), "beads softer, light air": dict(Necklace=(.2, 1.7, 1)),
         "hem heavy": dict(Coat=(.5, 1, .4), Under=(.5, 1, .4)), "hem slow": dict(Coat=(.4, 1.1, 1.8), Under=(.4, 1.1, 1.8)), "hem calmer": dict(Coat=(2, 1, .4), Under=(2, 1, .4)), "hair soft": dict(Hair=(.5, 1, .5), Beard=(.4, 1.4, 1))}


def changed(c, how):
    c = json.loads(json.dumps(c)); loose = {}
    for p in c["particles"]: loose[p["sheet"]] = max(loose.get(p["sheet"], 0), p["reach"])
    for p in c["particles"]:
        if p["sheet"] in how and not p.get("pin"):
            f = min(p["reach"] / loose[p["sheet"]] * 1.5, 1); p["shape"], p["reach"], p["drag"] = (v * (1 + (k - 1) * f) for v, k in zip((p["shape"], p["reach"], p["drag"]), how[p["sheet"]]))
    return c


def late(a, b, most=20):
    """seconds the second comes after the first, and how well they belong together; the slow way over the ground taken off"""
    a, b = (x - np.array([np.convolve(np.pad(c, 22, "edge"), np.ones(45) / 45, "valid") for c in x.T]).T for x in (a, b)); r = [float((a[:len(a) - k] * b[k:]).sum() / (np.linalg.norm(a[:len(a) - k]) * np.linalg.norm(b[k:]) + 1e-9)) for k in range(most)]; k = int(np.argmax(r)); return k / FPS, r[k]


def one(job):
    name, c, limbs, D, C, Y, o, walk, faces = job; A = cloth(c, limbs); bone = {b["name"]: np.array(b["at"], float) for b in c["bones"]}; at = {}
    for j in range(A.shape[1]): x = c["bones"][int(A[0, j, 0])]["name"]; at[x] = np.einsum("nji,nj->ni", Y, A[:, j, 1:4] / SCALE - o)      # in the space that travels with him
    said = []; body = lambda n, p: np.einsum("nij,j->ni", D[:, C[n], :, :3], p) + D[:, C[n], :, 3]; ch = D[:, C["Chest"]]; bead = ["Bead%02d" % (k + 1) for k in range(17)]
    for k in (12, 10, 8, 7, 5, 3): n = bead[k - 1]; rides = body("Chest", bone[n]); t, r = late(rides[walk], at[n][walk]); inn = np.einsum("nji,nj->ni", ch[:, :, :3], at[n] - rides); said.append("%d: %.2f s (%.2f) swing %.2f" % (k, t, r, np.ptp(inn[walk], axis=0).max()))
    deep = max(float((-(np.einsum("nji,nj->ni", ch[:, :, :3], at[n] - body("Chest", bone[n])) @ faces[k])).max()) for k, n in enumerate(bead)); X = np.array([at[n] for n in bead]); gap = np.linalg.norm(X - np.roll(X, -1, 0), axis=2); rest = np.array([np.linalg.norm(bone[bead[k]] - bone[bead[(k + 1) % 17]]) for k in range(17)]); jump = float(np.linalg.norm(np.diff(X, 2, axis=1), axis=2).max())
    hip = body("LowerTorso", np.array((-.09, -.25, -.1)))
    def group(s, row, lead):
        q = [i for i in at if i.startswith("Cl_%s_" % s) and i.endswith("_%d" % row)]; m = np.mean([at[i] for i in q], 0); base = np.mean([body(lead, bone[i]) for i in q], 0); t, r = late(base[walk], m[walk]); return "%.2f s (%.2f) swing %.2f" % (t, r, np.ptp((m - base)[walk], axis=0).max())
    low = np.mean([at["Cl_Coat_%d_4" % k][:, 1].mean() for k in range(10)]); return name, "%-24s beads %s | deepest into the chest %.3f, gap %.2f to %.2f, roughest step %.3f\n%26s hem %s, %.2f high | hair %s | beard %s" % (name, "; ".join(said), deep, (gap / rest[:, None]).min(), (gap / rest[:, None]).max(), jump, "", group("Coat", 4, "LowerTorso"), low + 3.19, group("Hair", 3, "Skull"), group("Beard", 2, "Skull")), A


if __name__ == "__main__":
    f = np.load(sys.argv[1]); D, K, Y = f["D"].astype(float), f["K"].astype(float), f["Y"].astype(float); o = (f["here"] + f["at"]).astype(float); C = {(c[3:] if c.startswith("Sk_") else c): i for i, c in enumerate(json.load(open(sys.argv[2])))}; c = json.load(open(sys.argv[3])); N = len(D); limbs = np.zeros((N, len(c["limbs"]), 3, 4))
    for l, n in enumerate(c["limbs"]): m = K[:, :3] if n == "Glaive" else D[:, C.get(MAP.get(n, n), C["Skull"])]; limbs[:, l, :, :3] = Y @ m[..., :3]; limbs[:, l, :, 3] = np.einsum("nij,nj->ni", Y, m[..., 3]) + o
    go = np.linalg.norm(np.gradient(o * SCALE, axis=0), axis=1) * FPS; walk = go > .8; print("%d pictures, he walks in %d of them, %.2f studs a second" % (N, walk.sum(), np.median(go[walk]))); faces = np.load("C:/Users/disha/AsurasPath/work/boss_rigs/anselm/skeleton/body/beads.npy")[:, :3, 2]; os.makedirs(sys.argv[4], exist_ok=True); names = sys.argv[5:] or list(TRIES)
    with ProcessPoolExecutor(2) as pool:
        for name, said, A in pool.map(one, [(n, changed(c, TRIES[n]), limbs, D, C, Y, o, walk, faces) for n in names]): print(said, flush=True); np.save("%s/%s.npy" % (sys.argv[4], name.replace(" ", "_").replace(",", "")), A.astype("f4"))
