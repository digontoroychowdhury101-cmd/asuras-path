"""A found two-handed blow laid on Anselm: its body, arms and shaft in his proportions, his feet by our own plan, the server's step after the blow taken out again. For drafts.

The movements are read from work/found/ (Mixamo, licence and limits in the SOURCE.md there); nothing of them is in this file, and neither they nor a clip that is still plainly
theirs may go on GitHub.
"""
import os
import sys
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d, maximum_filter1d

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "reference"))
import shen_answers as A  # noqa: E402
import shen_clips as S  # noqa: E402
import shen_lib as L  # noqa: E402
from fbx_motion import Motion  # noqa: E402
from found import angles, part, unit3  # noqa: E402
from struck import planted  # noqa: E402

FOUND = Path(os.environ.get("FOUND", "C:/Users/disha/AsurasPath/work/bosses/found_mixamo"))
K = S.K
B_SOLE, TIP = -3.1924, 4.83  # the floor under his feet; from the middle of his grip to the blade's tip, rig units


def root(t, pull):
    """How far the server has taken him on at t (BossMotion.pull), rig units; pull: (studs, from when, over how long)."""
    if not pull:
        return 0.0
    u = np.clip((t - pull[1]) / pull[2], 0, 1)
    return pull[0] / L.SCALE * (3 * u * u - 2 * u ** 3)


def step(a, b, t0, t1, high=.4, peel=30, heel=12, risen=0):
    """Keys of one step from a to b: the heel rises over a standing ball for the first third, the foot swings, lands on its heel and is flat at t1. risen: how far the heel is up already."""
    off, down = t0 + .3 * (t1 - t0), t1 - .06
    A0, B0, out = np.array(planted(a, -peel)), np.array(planted(b, heel)), [(t0, planted(a, -risen))]
    for t in np.arange(np.ceil(t0 * 60 + .5), t1 * 60 - .5) / 60:
        if t <= off:
            out.append((t, planted(a, -risen - (peel - risen) * L.smooth01((t - t0) / (off - t0)))))
        elif t < down:
            u = (t - off) / (down - off)
            s = u * u * (3 - 2 * u) * .5 + .5 * u
            v = A0 + (B0 - A0) * s
            v[2] += high * np.sin(np.pi * u ** .75)
            v[4] = -peel + (heel + peel) * L.smooth01(min(1, u * 1.25))
            out.append((t, tuple(v)))
        else:
            out.append((t, planted(b, heel * (1 - L.smooth01((t - down) / (t1 - down))))))
    return out + [(t1, b)]


def heel(a, at):
    """Keys of a foot that stays on its ball while its heel goes up and down: at = [(second, degrees)]."""
    w = PchipInterpolator(*np.array(at, float).T)
    return [(t, planted(a, float(w(t)))) for t in np.arange(at[0][0], at[-1][0] + 1e-6, 1 / 30)]


class Blow:
    """The found movement read in his space. mirror: a swordsman's right hand is the one near the blade, Anselm's is the one at the butt."""

    def __init__(self, file, mirror=True):
        self.m, self.J = Motion(str(FOUND / file)), S.RIGS[1].JOINT
        self.Q = np.diag([1.0, 1.0, -1.0]) if mirror else np.diag([-1.0, 1.0, -1.0])
        self.side = {"Left": "Right", "Right": "Left"} if mirror else {"Left": "Left", "Right": "Right"}
        r, J = self.m.world(), self.J
        far = lambda a, b: np.linalg.norm(np.subtract(a, b))  # noqa: E731
        limb = lambda *n: sum(far(self.p(r, a), self.p(r, b)) for a, b in zip(n, n[1:]))  # noqa: E731
        ours = lambda *n: sum(far(J[a], J[b]) for a, b in zip(n, n[1:]))  # noqa: E731
        self.leg = ours("LeftUpperLeg", "LeftLowerLeg", "LeftFoot") / limb("LeftUpLeg", "LeftLeg", "LeftFoot")
        self.arm = ours("LeftUpperArm", "LeftLowerArm", "LeftHand") / limb("LeftArm", "LeftForeArm", "LeftHand")
        self.rest = r
        lead, rear = self.side["Left"] + "Hand", self.side["Right"] + "Hand"  # theirs that become his left (nearer the blade) and his right
        T = np.arange(0, self.m.length, 1 / 60)
        W = [self.m.world(t) for t in T]
        gap = np.array([far(self.p(w, lead), self.p(w, rear)) for w in W])
        own = [unit3(w[lead]).T @ self.Q @ L.unit(self.p(w, lead) - self.p(w, rear)) for w, g in zip(W, gap) if g < 1.6 * np.median(gap)]
        self.axis = L.unit(np.median(own, 0))
        d = np.array([self.shaft(w) for w in W])
        tip = np.array([self.p(w, lead) * self.arm for w in W]) + 4.5 * d
        v = gaussian_filter1d(np.gradient(tip, axis=0), 1.0, axis=0)
        self.fast = int(np.argmax(np.linalg.norm(v, axis=1)))
        self.edge = unit3(W[self.fast][lead]).T @ self.Q @ L.orth(v[self.fast], d[self.fast])  # the side of the blade that led at its fastest, in the lead hand
        self.lead, self.rear = lead, rear
        self.fast = T[self.fast]

    def p(self, w, n):
        return self.Q @ w[n][:3, 3]

    def turned(self, w, n):
        return self.Q @ unit3(w[n]) @ unit3(self.rest[n]).T @ self.Q

    def shaft(self, w):
        return L.unit(self.Q @ unit3(w[self.side["Left"] + "Hand"]) @ self.axis)

    def at(self, t):
        w = self.m.world(float(np.clip(t, 0, self.m.length - 1e-3)))
        neck = (self.p(w, "LeftArm") + self.p(w, "RightArm")) / 2
        mid = (self.p(w, self.lead) + self.p(w, self.rear)) / 2
        def out(s):  # the way an elbow stands out from the line shoulder to hand
            a, e, h = (self.p(w, self.side[s] + n) for n in ("Arm", "ForeArm", "Hand"))
            d = L.unit(h - a)
            return ((e - a) - d * ((e - a) @ d)) * self.arm

        return {"relb": out("Right"), "lelb": out("Left"), "hips": (self.p(w, "Hips") - self.p(self.rest, "Hips")) * self.leg, "hip": self.turned(w, "Hips"), "trunk": self.turned(w, "Spine2"), "skull": self.turned(w, "Head"),
                "hands": (mid - neck) * self.arm, "shaft": self.shaft(w), "edge": L.unit(self.Q @ unit3(w[self.lead]) @ self.edge)}


def settle(clip, frames=1.5):
    """An elbow swings round the line from shoulder to hand no faster than a man's: its angle there, carried along as that line turns, is evened out (least where the arm is bent most)."""
    J, n = clip.rig.JOINT, len(clip.keys)
    solved = [(c, clip.solve(c)[1]) for c in (clip.controls(k[0]) for k in clip.keys)]
    for key, s in (("relb", "Right"), ("lelb", "Left")):
        S, E, H = (np.array([w[b][:3, :3] @ J[s + j] + w[b][:3, 3] for _, w in solved]) for b, j in (("UpperTorso", "UpperArm"), (s + "UpperArm", "LowerArm"), (s + "LowerArm", "Hand")))
        way = [L.unit(h - a) for a, h in zip(S, H)]
        pole = [L.orth(np.array(k[1][key], float), d) for k, d in zip(clip.keys, way)]
        bent = np.array([np.linalg.norm((e - a) - d * ((e - a) @ d)) for a, e, d in zip(S, E, way)]) ** 2 + 1e-3
        ref = [pole[0]]
        for a, b in zip(way, way[1:]):
            ref.append(L.orth(L.short_arc(a, b) @ ref[-1], b))
        ang = np.unwrap([np.arctan2(np.cross(q, p) @ d, q @ p) for q, p, d in zip(ref, pole, way)])
        even = gaussian_filter1d(ang * bent, frames) / gaussian_filter1d(bent, frames)
        i = np.arange(n)
        even += (ang[0] - even[0]) * np.exp(-(i / 2) ** 2) + (ang[-1] - even[-1]) * np.exp(-((n - 1 - i) / 2) ** 2)
        for k, q, a, d in zip(clip.keys, ref, even, way):
            k[1][key] = tuple(L.rodrigues(d * a) @ q)


def within(clip, limit):
    """Where the back hand would have to reach further than limit from its shoulder, the whole weapon comes nearer to that shoulder, evenly over a few pictures."""
    J, keys = clip.rig.JOINT, clip.keys
    v = []
    for k in keys:
        w = clip.solve(clip.controls(k[0]))[1]["UpperTorso"]
        v.append(np.array(k[1]["rp"], float) - (w[:3, :3] @ J["RightUpperArm"] + w[:3, 3]))
    v = np.array(v)
    far = np.linalg.norm(v, axis=1)
    over = gaussian_filter1d(maximum_filter1d(np.maximum(far - limit, 0), 7), 3.0)
    over[[0, -1]] = 0
    for k, a, d, o in zip(keys, v, far, over):
        k[1]["rp"] = tuple(np.array(k[1]["rp"], float) - a / d * o)


def lay(name, file, when, end, contact, feet, mirror=True, go=None, pull=None, enter=.22, leave=.45, sink=0.0, grip=(S.RSL, S.LSL), reach=1.0, hips=1.0, chest=1.0, head=.8, off=(0, 0, 0), ahead=(0, 0), arm=None, run=None, after=0.0, low=None, notes="", **more):
    """when: [(our second, theirs)]. go: [(second, (x, z))] where the hips are over the floor, else theirs. feet: foot -> [(second, (x, z, lift, yaw, pitch))]. All of it as if the
    floor stood still; the server's step (pull) is taken out at the end, so a planted foot stays where it is in the game.
    ahead: seconds the hips and the chest run before the blade through the blow itself. after: the same on the way home, both alike.
    run: a sword stops where it has cut, a polearm does not: ([(second, share)], degrees more for shaft, chest and hips), to his right. low: how near the blade's tip may come to the floor."""
    G, rig, b = A.guard(1), S.RIGS[1], Blow(file, mirror)
    J = rig.JOINT
    at = PchipInterpolator(*np.array(when, float).T)
    into, out = (lambda t: L.smooth01(t / enter)), (lambda t: L.smooth01((end - t) / leave))
    done = -root(end, pull)
    D0, E0 = L.unit(np.array(G["haft"], float)), L.unit(np.array(G["face"], float))
    hipG, chestG, headG = L.euler(G["pelR"]), L.euler(G["pelR"]) @ L.euler(G["chest"]), L.euler(G["pelR"]) @ L.euler(G["chest"]) @ L.euler(G["neck"])
    lead0 = np.array(G["rp"], float) + D0 * G["lsl"] / 2  # the middle of his grip in the stance
    walk = PchipInterpolator([t for t, _ in go], np.array([v for _, v in go], float)) if go else None

    def shoulders(pel, R1, R2):
        low = rig.pivoted(np.eye(4), "LowerTorso", L.homog(R1, pel))
        up = rig.pivoted(low, "UpperTorso", L.homog(R1.T @ R2))
        return (up @ np.append((J["LeftUpperArm"] + J["RightUpperArm"]) / 2, 1))[:3]

    mix = lambda A0, B0, w: part(B0 @ A0.T, w) @ A0  # noqa: E731  w of the way from A0 to B0
    keys = [K(0, **G)]
    feet = {f: sorted({round(t, 4): x for t, x in v}.items()) for f, v in feet.items()}
    more_on = PchipInterpolator(*np.array(run[0], float).T) if run else None
    about = lambda deg: L.ry(-np.radians(deg))  # noqa: E731
    way = {f: [PchipInterpolator([t for t, _ in v], np.array([x for _, x in v], float)[:, i]) for i in range(5)] for f, v in feet.items()}
    n = round(end * L.FPS)
    bend = {k: gaussian_filter1d(np.array([b.at(float(at(i / L.FPS)))[k] for i in range(n + 1)]), 1.0, axis=0) for k in ("relb", "lelb")}
    for i in range(1, n):
        t = i / L.FPS
        w, x = min(into(t), out(t)), b.at(float(at(t)))
        home = np.array(G["pel"], float) + (0, 0, done if t > contact else 0)
        early = L.smooth01((t - contact + .55) / .3) * L.smooth01((contact + .4 - t) / .4)
        home_first = after * L.smooth01((t - contact - .3) / .25) * L.smooth01((end - t) / .3)
        hip, trunk = (b.at(float(at(min(t + s * early + home_first, end))))[k] for s, k in zip(ahead, ("hip", "trunk")))
        on = float(more_on(t)) if run else 0.0
        chest_on = on * run[2] if run else 0.0
        if run:
            hip, trunk = about(on * run[3]) @ hip, about(chest_on) @ trunk
            x = {**x, "shaft": about(on * run[1]) @ x["shaft"], "edge": about(on * run[1]) @ x["edge"], "hands": about(chest_on) @ x["hands"], "skull": about(chest_on * .6) @ x["skull"]}
        R1, R2, R3 = mix(hipG, part(hip, hips), w), mix(chestG, part(trunk, chest), w), mix(headG, part(x["skull"], head), w)
        pel = home + (x["hips"] + (0, sink, 0) - home) * w
        if walk is not None:
            pel[[0, 2]] = walk(t)
        neck = shoulders(pel, R1, R2)
        d = L.unit(mix(np.eye(3), L.short_arc(D0, x["shaft"]), w) @ D0)
        e = L.orth(L.short_arc(D0, d) @ E0, d)
        f = L.orth(x["edge"], d)
        turn = np.arctan2(float(np.dot(np.cross(e, f), d)), float(np.dot(e, f)))
        e = L.rodrigues(d * turn * w) @ e
        mid = neck + x["hands"] * reach + np.array(off, float)
        mid = lead0 + (0, 0, done if t > contact else 0) + (mid - lead0 - (0, 0, done if t > contact else 0)) * w
        if low is not None:  # the blade drags over the floor instead of going under it
            need = (B_SOLE + low - mid[1]) / TIP
            if d[1] < need:
                flat = np.linalg.norm(d[[0, 2]])
                d = np.array([d[0] / flat * np.sqrt(1 - need ** 2), need, d[2] / flat * np.sqrt(1 - need ** 2)])
                e = L.orth(e, d)
        back = np.array([0, 0, root(t, pull)])
        r, s = G["rsl"] + (grip[0] - G["rsl"]) * w, G["lsl"] + (grip[1] - G["lsl"]) * w
        now = {foot: tuple(np.array([c(t) for c in v]) + (0, back[2], 0, 0, 0)) for foot, v in way.items()}
        keys.append(K(t, "lin", pel=tuple(pel + back), pelR=tuple(angles(R1)), chest=tuple(angles(R1.T @ R2)), neck=tuple(angles(R2.T @ R3)), rp=tuple(mid - d * s / 2 + back), haft=tuple(d), face=tuple(e),
                      rsl=r, lsl=s, lhw=1.0,
                      **{k: tuple(L.unit(L.unit(np.array(G[k], float)) * (1 - w) + L.unit(v[i]) * w)) for k, v in bend.items()}, **now))
    clip = L.Clip(rig, "GrandmasterShen_P1_" + name, end, keys + [K(end, "lin", **G)], contacts=[contact], move=name, feet_free=[(0, end)], authored_feet=True, notes=notes, **more)
    clip.pull = pull
    if arm:
        within(clip, arm)
    settle(clip)
    return clip
