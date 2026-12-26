"""Plain stand-ins until Bosses has his real walk: he stands up, lays the glaive on his shoulder, walks slowly. Baked through the game's cloth. stalk.py [draw]"""
import sys, os, math
os.environ['SHEN_SHOT_SUFFIX'] = '_routes'
R0 = 'C:/Users/disha/AsurasPath/'; sys.path.insert(0, R0 + 'tools/animation/opening_cast')
import numpy as np, cloth_bake as c, shen_lib as L
from pathlib import Path
c.OUT = Path(__file__).resolve().parent
RIG = {p: L.Rig(p) for p in (1, 2)}; sm = lambda x, a, b: (lambda u: u * u * (3 - 2 * u))(min(max((x - a) / (b - a), 0), 1)); V = lambda *a: np.array(a, float); at = lambda M, p: M[:3, :3] @ p + M[:3, 3]
LIMBS = ["LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"]
def clip(name, t, loop=False):
    d = c.load(1, name); fr = d["frames"]; n = len(fr) - 1; f = (t % d["length"] if loop else min(t, d["length"])) * 30; i = min(int(f), n - 1); g = lambda k: {a: np.array(b, float).reshape(4, 4) for a, b in fr[k]["parts"].items()}
    return c.lerp_pose(g(i), g(i + 1), min(f - i, 1))
def onto(ph, P):  # his first body's pose on the second's bones: same turns, own lengths, soles on the same height
    if ph == 1: return P
    r, out = RIG[2], {"HumanoidRootPart": P["HumanoidRootPart"].copy()}
    for k in LIMBS:
        j = r.JOINT[k]; M = np.eye(4); M[:3, :3] = P[k][:3, :3]; par = r.PARENT[k]
        M[:3, 3] = ((at(P[k], RIG[1].JOINT[k]) - RIG[1].JOINT[k] + j) if k == "LowerTorso" else at(out[par], j)) - M[:3, :3] @ j; out[k] = M
    low = lambda q, rg: min(at(q[s + "Foot"], rg.JOINT[s + "Foot"])[1] - rg.JOINT[s + "Foot"][1] for s in ("Left", "Right")); d = low(P, RIG[1]) - low(out, r)
    for k in LIMBS: out[k][1, 3] += d
    out["Glaive"] = P["Glaive"].copy(); return out
def limb(r, P, side, wrist, pole, Rh=None):
    u, l, h = side + "UpperArm", side + "LowerArm", side + "Hand"; J = r.JOINT; S = at(P["UpperTorso"], J[u]); A, B, p0 = (r.ARM_U, r.ARM_L, r.ELBOW0) if side == "Right" else (r.LARM_U, r.LARM_L, r.LELBOW0)
    Ru, Rl, W = L.two_bone(S, wrist, A, B, p0, pole, side, {})
    for k, R, p in ((u, Ru, S), (l, Rl, S + Ru @ A), (h, Rl if Rh is None else Rh, W)): M = np.eye(4); M[:3, :3] = R; M[:3, 3] = p - R @ J[k]; P[k] = M
def carry(ph, P, where, u):
    """u 0: as the clip holds it, 1: on his right shoulder / set down like a staff. The blade goes over the top; the free hand sinks to his side."""
    if u <= 0: return P
    r = RIG[ph]; T = P["UpperTorso"]; J = r.JOINT; G = P["Glaive"]; h0 = G[:3, :3] @ r.HAFT0; f0 = r.fist_point(at(G, r.GRIP0), h0, G[:3, :3] @ r.FACE0, -1.8)
    if where == "shoulder": h1 = L.unit(T[:3, :3] @ V(.30, .50, .82)); q = at(T, J["RightUpperArm"] + V(-.02, .52, .06)); f1 = q - h1 * 1.12; face1, rs = V(0, 1, 0), -1.35; mid = V(.25, 1, -.12); pole = V(.75, -1, -.1)
    else: h1 = L.unit(V(.05, 1, .02)); f1 = V(1.42, .45, -.75); face1, rs = V(0, 0, -1), .72; mid = V(.2, .8, -.6); pole = V(.8, -.6, .5)
    v = 2 * u - 1; mid = L.unit(mid); s = lambda a, b, x: L.rodrigues(L.rotvec(L.frame3(b, L.orth(V(1, 0, .01), b)) @ L.frame3(a, L.orth(V(1, 0, .01), a)).T) * x) @ a
    h = L.unit(s(h0, mid, u * 2) if u < .5 else s(mid, h1, v)); f = f0 * (1 - u) + f1 * u + V(.12, .1, -.35) * 4 * u * (1 - u)
    face = L.orth(L.orth(G[:3, :3] @ r.FACE0, h) * (1 - u) + L.orth(face1, h) * u + V(1e-3, 0, 0), h); rsl = -1.8 * (1 - u) + rs * u
    M = np.eye(4); M[:3, :3] = r.hand_rotation(h, face); M[:3, 3] = r.weapon_origin(f, h, face, rsl) - M[:3, :3] @ r.GRIP0; P["Glaive"] = M
    S = at(T, J["RightUpperArm"]); g = r.GRIP0 - J["RightHand"]; W = f - g
    for _ in range(6):
        Ru, Rl, w = L.two_bone(S, W, r.ARM_U, r.ARM_L, r.ELBOW0, pole, "r", {}); Rh = r.fist_rotation(h, f - (S + Ru @ r.ARM_U), face); W = f - Rh @ g
    limb(r, P, "Right", W, pole, Rh)
    w0 = at(P["LeftHand"], J["LeftHand"]); S = at(T, J["LeftUpperArm"]); limb(r, P, "Left", w0 * (1 - u) + (S + T[:3, :3] @ V(-.38, -1.42, -.12)) * u + V(-.35, 0, -.1) * 4 * u * (1 - u), V(-.5, -.1, 1))
    return P
def eyes(P, r, deg):
    j = at(P["Head"], r.JOINT["Head"]); P["Head"][:3, :3] = L.rx(math.radians(deg)) @ P["Head"][:3, :3]; P["Head"][:3, 3] = j - P["Head"][:3, :3] @ r.JOINT["Head"]; return P
def walk(ph, n, stand, lift, go, where, look, start=None):
    """stand (a, b): from the kneel to his feet; lift (a, b): the glaive; go: when he starts to walk"""
    fr, roots, z, dist = [], [], 0.0, 0.0
    for i in range(n):
        t = i / 30; v = sm(t, go, go + .9); dist += v / 30; z -= v * 1.98 * c.SCALE / 30
        P = c.fade_pose(clip("Idle", .6 + t, True), clip("WalkForward", .1 + dist, True), v, 1)
        if start: P = c.fade_pose(start, P, sm(t, *stand), 1)
        P = {k: m.copy() for k, m in onto(ph, P).items()}; r = RIG[ph]
        sole = max(0, max(r.JOINT[s + "Foot"][1] - at(P[s + "Foot"], r.JOINT[s + "Foot"])[1] for s in ("Left", "Right")))  # nobody sinks into the stilled water
        for k in LIMBS + ["Glaive"]: P[k][1, 3] += sole
        fr.append(eyes(carry(ph, P, where, sm(t, *lift)), r, look * sm(t, *(stand if start else (-1, 0))))); roots.append((0.0, 0.0, z, 0.0))
    return fr, roots
SHOTS = {"Stalk": (1, lambda: walk(1, 372, (.2, 2.9), (3.1, 5.5), 5.9, "shoulder", 11, clip("DeathblowVictim", .22))),
         "Stand": (2, lambda: walk(2, 210, (0, 1), (-2, -1), 3.4, "staff", 0))}
if __name__ == "__main__":
    for name, (ph, make) in SHOTS.items():
        fr, roots = make(); r = RIG[ph]
        if "draw" in sys.argv:
            from PIL import Image, ImageDraw
            pick = [int(x * (len(fr) - 1)) for x in (0, .15, .27, .32, .37, .42, .48, .55, .62, .7, .8, .95)]; im = Image.new("RGB", (12 * 200, 760), (24, 24, 26)); d = ImageDraw.Draw(im)
            for c_, i in enumerate(pick):
                for row, ax in ((0, 0), (1, 2)):
                    ox, oy = c_ * 200 + 95, 235 + row * 380
                    pts = [(at(fr[i][k], p), (205, 90, 60) if k[0] == "R" else (70, 130, 210) if k[0] == "L" and k != "LowerTorso" else (150, 150, 150)) for k in LIMBS if k in r.samples for p in r.samples[k][::9]] + [(at(fr[i]["Glaive"], p), (240, 220, 90)) for p in r.samples["Weapon"][::4]]
                    pts.sort(key=lambda q: (-1 if ax == 0 else 1) * q[0][2 if ax == 0 else 0])
                    for p, col in pts: x = ox + p[ax] * 38 * (-1 if ax == 0 else 1); y = oy - p[1] * 42; d.rectangle((x, y, x + 1.6, y + 1.6), fill=col)
                d.text((c_ * 200 + 5, 5), "%s %.1f s" % (name, i / 30), fill=(255, 255, 255))
            im.save(c.OUT / ("draw_%s.png" % name))
        else:
            c.sequence = lambda *a, **k: (fr, roots); c.bake_shot("c%d_%s" % (ph, name), ph, [])
