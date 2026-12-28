"""A professional move on Anselm's new skeleton, fingers too: every joint turns as the performer's does, lengths stay his own, feet that stand in the clip stand still.
python carry.py BODY.npz PACK.zip "name.fbx"  prints the checks. BODY.npz: body.py's body_done.npz."""
import sys
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE.parent)]
import fbx
from skeleton import PARENT, load_skin, UP
C = np.diag([-1.0, 1.0, -1.0])      # their figure looks along +z, he along -z
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Little"); THEIRS = dict(LowerTorso="Hips", UpperTorso="Spine", Chest="Spine2", Head="Neck", Skull="Head")
for s in ("Right", "Left"):
    THEIRS.update({s + "ShoulderBlade": s + "Shoulder", s + "UpperArm": s + "Arm", s + "LowerArm": s + "ForeArm", s + "Hand": s + "Hand", s + "UpperLeg": s + "UpLeg", s + "LowerLeg": s + "Leg", s + "Foot": s + "Foot", s + "Toes": s + "ToeBase"})
    for f in FINGERS:
        for i in (1, 2, 3): THEIRS["%s%s%d" % (s, f, i)] = "%sHand%s%d" % (s, "Pinky" if f == "Little" else f, i); PARENT["%s%s%d" % (s, f, i)] = s + "Hand" if i == 1 else "%s%s%d" % (s, f, i - 1)
unit = lambda v: v / np.linalg.norm(v)


def frame(along, across): z = unit(along); x = across - z * (across @ z); x = unit(x); return np.stack([x, np.cross(z, x), z], 1)


def swing_twist(R, axis):
    """how far R turns about the axis (radians)"""
    q = np.array([1 + np.trace(R), R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]]); return 2 * np.arctan2(q[1:] @ axis, q[0]) if abs(q[0]) + np.abs(q[1:]).sum() > 1e-9 else np.pi


def about(axis, a): x, y, z = axis; K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


class Man:
    """his joints at rest and which way each limb points"""
    def __init__(self, body):
        b = np.load(body); names, order = [str(x) for x in b["names"]], [str(x) for x in b["order"]]; rest = load_skin(UP % "A")["rest"]; self.at = {n[3:]: rest[i][:3, 3] for i, n in enumerate(names) if n.startswith("Sk_") and "LFing" not in n}; self.at.update(dict(zip(order, b["places"]))); self.at = {n: self.at[n] for n in PARENT}; self.col = {**{n[3:]: i for i, n in enumerate(names) if n.startswith("Sk_")}, **{n: len(names) + i for i, n in enumerate(order)}}
        P, W = b["P"], b["W"]; self.ground = P[:, 1].min(); self.tip = {}
        for s in ("Right", "Left"):
            for f in FINGERS: k = "%s%s3" % (s, f); q = P[W[:, self.col[k]] > .6]; self.tip[k] = q[np.linalg.norm(q - self.at[s + "Hand"], axis=1).argmax()] if len(q) else 2 * self.at[k] - self.at[k[:-1] + "2"]
        self.frames = self.lines(self.at, self.tip)

    @staticmethod
    def lines(at, tip):
        F = {}
        for s, side in (("Right", 1), ("Left", -1)):
            a, e, h = (at[s + x] for x in ("UpperArm", "LowerArm", "Hand")); hinge = np.cross(e - a, h - e); hinge = np.cross(e - a, (0, 0, -1.0)) if np.linalg.norm(hinge) < .05 * np.linalg.norm(e - a) * np.linalg.norm(h - e) else hinge; F[s + "UpperArm"], F[s + "LowerArm"] = frame(e - a, hinge), frame(h - e, hinge); row = at[s + "Index1"] - at[s + "Little1"]; F[s + "Hand"] = frame(at[s + "Middle1"] - h, row)
            for f in FINGERS:
                p = [at["%s%s%d" % (s, f, i)] for i in (1, 2, 3)] + [tip["%s%s3" % (s, f)]]
                for i in (1, 2, 3): F["%s%s%d" % (s, f, i)] = frame(p[i] - p[i - 1], row)
            x = np.array((1.0, 0, 0)); F[s + "UpperLeg"], F[s + "LowerLeg"] = frame(at[s + "LowerLeg"] - at[s + "UpperLeg"], x), frame(at[s + "Foot"] - at[s + "LowerLeg"], x); toe = (at[s + "Toes"] - at[s + "Foot"]) * (1, 0, 1); F[s + "Foot"] = F[s + "Toes"] = frame(toe, np.cross((0, 1.0, 0), toe))
        return F


def leg(hip, knee, foot, goal, l1, l2):
    """hip, knee and foot as they are -> where knee and foot come when the foot must stand on the goal; the knee keeps its side"""
    d = goal - hip; n = np.clip(np.linalg.norm(d), abs(l1 - l2) + 1e-4, (l1 + l2) * .9995); d = unit(d); a = np.arccos(np.clip((l1 * l1 + n * n - l2 * l2) / (2 * l1 * n), -1, 1)); out = knee - hip; out = out - d * (out @ d); out = unit(out) if np.linalg.norm(out) > 1e-6 else np.array((0, 0, -1.0)); return hip + (d * np.cos(a) + out * np.sin(a)) * l1, hip + d * n


def turn_to(R, now, want): a, b = unit(now), unit(want); x = np.cross(a, b); s = np.linalg.norm(x); return R if s < 1e-9 else about(x / s, np.arctan2(s, a @ b)) @ R


def stand(man, R, root, goal):
    """turns, place of the hips, places of both ankles -> joint -> 4x4 on his rest pose, and where every joint is"""
    at, X, R = man.at, {"LowerTorso": root}, dict(R)
    for n, p in PARENT.items():
        if p: X[n] = X[p] + R[p] @ (at[n] - at[p])
    for j, s in enumerate(("Right", "Left")):
        h, kn, f = (s + x for x in ("UpperLeg", "LowerLeg", "Foot")); a, b = leg(X[h], X[kn], X[f], goal[j], np.linalg.norm(at[kn] - at[h]), np.linalg.norm(at[f] - at[kn])); R[h] = turn_to(R[h], X[kn] - X[h], a - X[h]); R[kn] = turn_to(R[kn], R[kn] @ (at[f] - at[kn]), b - a); X[kn], X[f] = a, b; X[s + "Toes"] = b + R[f] @ (at[s + "Toes"] - at[f])
    G = {}
    for n in PARENT: g = np.eye(4); g[:3, :3] = R[n]; g[:3, 3] = X[n] - R[n] @ at[n]; G[n] = g
    return G, X, R


def moves(man, clip, fps=30):
    """the clip on his proportions, feet not planted yet: turns of every joint, place of the hips, places of both ankles, which foot stands"""
    T = clip.at(None); src = {n: C @ T[THEIRS[n]][:3, 3] for n in PARENT if n in THEIRS}; tips = {"%s%s3" % (s, f): C @ T["%sHand%s4" % (s, "Pinky" if f == "Little" else f)][:3, 3] for s in ("Right", "Left") for f in FINGERS}; theirs = Man.lines(src, tips); fit = {n: theirs[n] @ man.frames[n].T for n in theirs}
    tall = lambda at: np.mean([np.linalg.norm(at[s + "UpperLeg"] - at[s + "LowerLeg"]) + np.linalg.norm(at[s + "LowerLeg"] - at[s + "Foot"]) for s in ("Right", "Left")]); k = tall(man.at) / tall(src); N = max(int(round(clip.length * fps)) + 1, 2); at = man.at; g = clip.at(np.arange(N) / fps); there = lambda n: g[n][:, :3, 3] @ C.T
    R = {n: C @ g[THEIRS[n]][:, :3, :3] @ T[THEIRS[n]][:3, :3].T @ C @ fit.get(n, np.eye(3)) for n in THEIRS}; root = there("Hips") * k + [at["LowerTorso"][0], at["LowerTorso"][1] - src["LowerTorso"][1] * k, at["LowerTorso"][2]]
    for s in ("Right", "Left"): ax = unit(at[s + "Hand"] - at[s + "LowerArm"]); R[s + "ForearmTwist"] = np.stack([l @ about(ax, swing_twist(l.T @ h, ax) / 2) for l, h in zip(R[s + "LowerArm"], R[s + "Hand"])])
    feet, flat = (np.stack([there(s + x) for s in ("Right", "Left")], 1) for x in ("Foot", "ToeBase")); speed = np.linalg.norm(np.gradient(flat, axis=0), axis=2) * fps; stands = (flat[:, :, 1] < flat[:, :, 1].min() + 3) & (speed < 12); sole = src["RightFoot"][1]      # centimetres
    goal = feet * k; goal[:, :, 1] = (feet[:, :, 1] - sole) * k + np.array([at[s + "Foot"][1] for s in ("Right", "Left")]); goal[:, :, [0, 2]] += at["LowerTorso"][[0, 2]]      # ankles where the performer's are, in his size
    return dict(turns=[{n: r[i] for n, r in R.items()} for i in range(N)], root=root, goal=goal, stands=stands, scale=k)


def carry(man, clip, fps=30):
    """-> dict: G joint -> (frames, 4, 4) on his rest pose (what the skin weights want), stands (frames, 2)"""
    m = moves(man, clip, fps); g = [stand(man, R, r, q)[0] for R, r, q in zip(m["turns"], m["root"], m["goal"])]; return dict(m, G={n: np.stack([x[n] for x in g]) for n in PARENT})


def checks(man, m):
    at, G = man.at, m["G"]; X = {n: np.einsum("fij,j->fi", G[n][:, :3, :3], at[n]) + G[n][:, :3, 3] for n in PARENT}; slip = 0.0
    long = max(np.abs(np.linalg.norm(X[n] - X[p], axis=1) - np.linalg.norm(at[n] - at[p])).max() for n, p in PARENT.items() if p)
    for j, s in enumerate(("Right", "Left")): on = m["stands"][:, j]; d = np.linalg.norm(np.diff(X[s + "Toes"][:, [0, 2]], axis=0), axis=1)[on[1:] & on[:-1]]; slip = max(slip, d.max() if len(d) else 0)
    low = min(X[s + "Toes"][:, 1].min() for s in ("Right", "Left")) - at["RightToes"][1]; ortho = max(np.abs(g[:, :3, :3] @ g[:, :3, :3].transpose(0, 2, 1) - np.eye(3)).max() for g in G.values()); jump = max(np.degrees(np.arccos(np.clip((np.einsum("fij,fij->f", g[1:, :3, :3], g[:-1, :3, :3]) - 1) / 2, -1, 1))).max() for g in G.values())
    return dict(length_error=round(float(long), 5), foot_slip_a_frame=round(float(slip), 4), lowest_toe=round(float(low), 3), not_a_turn=round(float(ortho), 6), biggest_turn_a_frame=round(float(jump), 1)), X


if __name__ == "__main__":
    man = Man(sys.argv[1]); clip = fbx.load(sys.argv[2], sys.argv[3]); m = carry(man, clip); c, X = checks(man, m); print(sys.argv[3], "%.2f s" % clip.length, c); assert c["length_error"] < 1e-4 and c["not_a_turn"] < 1e-4, "a limb slides or stretches"
