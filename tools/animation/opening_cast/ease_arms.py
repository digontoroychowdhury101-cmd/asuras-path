"""Takes the one-frame elbow flips out of Anselm's exported clips.

    python tools/animation/opening_cast/ease_arms.py CLIP.rbxmx [...] [--write]

His solver sometimes swings an elbow round the shoulder-to-hand line and back inside a frame or two while the hand hardly moves. Here that swing is spread
over the frames around it. Both hands and the weapon stay exactly where they were (a hand that itself flips while it is off the weapon turns with its arm), and frames away
from a flip keep their text to the letter.
Run it after a re-export: the exporter does not know about it. Prints the largest one-frame turns and how deep each arm sits in his body, before and after.
"""
import re
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
from clip_poses import Clip, _shift  # noqa: E402

FPS = 30
FLIP, ROLL_FLIP = 50.0, 80.0  # degrees a frame: an elbow's swing about the arm line, a forearm's roll
SINK, WRIST = 0.18, 90.0  # an arm may sit this deep in his body (rig units) and a wrist bend this far, or as far as it already did


def unit(v):
    return v / max(float(np.linalg.norm(v)), 1e-9)


def turn(R):
    return float(np.degrees(np.arccos(np.clip((np.trace(R) - 1) / 2, -1, 1))))


def about(axis, deg):
    k, a = unit(axis), np.radians(deg)
    K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def signed(a, b, axis):
    return float(np.degrees(np.arctan2(np.dot(np.cross(a, b), axis), a @ b)))


class Arm:
    """One arm of a clip as three curves: where the elbow sits about the shoulder-hand line, and each bone's roll against the plane the arm bends in."""

    def __init__(self, clip, side):
        self.clip, self.parts = clip, [side + p for p in ("UpperArm", "LowerArm", "Hand")]
        J = clip.joints
        rest = [np.array(J[p][2], float) for p in self.parts]
        self.u0, self.l0 = rest[1] - rest[0], rest[2] - rest[1]
        self.a, self.b = np.linalg.norm(self.u0), np.linalg.norm(self.l0)
        self.W = [clip.world(i / FPS) for i in range(int(round(clip.length * FPS)) + 1)]
        self.S, self.H, self.axis, self.ref, side_, roll_u, roll_l = [], [], [], [], [], [], []
        for W in self.W:
            S, E, H = [(W[p] @ np.append(r, 1))[:3] for p, r in zip(self.parts, rest)]
            x = unit(H - S)
            if self.axis:  # carry the zero direction along with the arm by the smallest turn
                v, k = np.cross(self.axis[-1], x), float(self.axis[-1] @ x)
                e = self.ref[-1]
                e = e + np.cross(v, e) + np.cross(v, np.cross(v, e)) / max(1 + k, 1e-6)
            else:
                e = E - S
            e = unit(e - x * (e @ x))
            p = E - S - x * ((E - S) @ x)
            self.S.append(S), self.H.append(H), self.axis.append(x), self.ref.append(e)
            side_.append(signed(e, unit(p), x))
            hinge = unit(np.cross(x, p))
            for bone, part, out in ((E - S, self.parts[0], roll_u), (H - E, self.parts[1], roll_l)):
                out.append(self.roll_of(W[part][:3, :3], bone, hinge, part))
        self.side, self.roll_u, self.roll_l = (np.degrees(np.unwrap(np.radians(c))) for c in (side_, roll_u, roll_l))

    def mark(self, part):
        """A direction across the bone at rest, to read its roll from."""
        bone = unit(self.u0 if part == self.parts[0] else self.l0)
        m = np.eye(3)[int(np.argmin(np.abs(bone)))]
        return unit(m - bone * (m @ bone))

    def roll_of(self, R, bone, hinge, part):
        return signed(hinge, R @ self.mark(part), unit(bone))

    def solve(self, i, side, roll_u, roll_l):
        """World rotations of both bones with the elbow at `side` degrees; the hand does not move."""
        S, H, x = self.S[i], self.H[i], self.axis[i]
        d = min(float(np.linalg.norm(H - S)), self.a + self.b - 1e-9)
        along = (self.a ** 2 - self.b ** 2 + d * d) / (2 * d)
        p = about(x, side) @ self.ref[i]
        E = S + x * along + p * np.sqrt(max(self.a ** 2 - along ** 2, 0))
        hinge, out = unit(np.cross(x, p)), []
        for rest, bone, part, roll in ((self.u0, E - S, self.parts[0], roll_u), (self.l0, H - E, self.parts[1], roll_l)):
            f, f0, m0 = unit(bone), unit(rest), self.mark(part)
            m = about(f, roll) @ hinge
            out.append(np.column_stack((f, m, np.cross(f, m))) @ np.column_stack((f0, m0, np.cross(f0, m0))).T)
        return out

    def hand_roll(self, i, side):
        """The forearm roll that leaves the wrist the least to do."""
        R = self.solve(i, side, 0.0, 0.0)[1]
        M = R.T @ self.W[i][self.parts[2]][:3, :3]
        axis = unit(self.l0)
        w = np.array([M[2, 1] - M[1, 2], M[0, 2] - M[2, 0], M[1, 0] - M[0, 1]])
        return float(np.degrees(2 * np.arctan2(w @ axis, 1 + np.trace(M)))) if 1 + np.trace(M) > 1e-6 else 0.0


def fit(curve, keep, plus=0.0):
    """The smoothest curve that stays near `curve` where `keep` is high. `plus` is added before smoothness is judged."""
    B = np.diff(np.eye(len(curve)), 2, axis=0)
    return np.linalg.solve(np.diag(keep) + B.T @ B, keep * curve - B.T @ B @ (plus + 0 * curve))


def flips(arm):
    """Runs of frames in which the elbow or the forearm flips, as (first, last)."""
    carried, runs = arm.side + arm.roll_l, []
    for i in range(1, len(arm.W)):
        if abs(arm.side[i] - arm.side[i - 1]) > FLIP or abs(carried[i] - carried[i - 1]) > ROLL_FLIP:
            if runs and i - runs[-1][1] <= 4:
                runs[-1][1] = i
            else:
                runs.append([i, i])
    return runs


def nearest_turns(d):
    """The two shortest ways round to the same end: whole turns taken out of a change of d degrees."""
    k = round(d / 360)
    return sorted((k - 1, k, k + 1), key=lambda j: abs(d - 360 * j))[:2]


def ease(arm, first, last, reach, free):
    """Curves with the flip in frames first..last spread over `reach` frames more on each side: each way round, the elbow straight there or bowed to
    either side, and the forearm's roll following its own way or the hand's."""
    n = len(arm.W)
    a, b = max(first - (1 if free else 1 + reach), 0), min(last + reach, n - 1)  # a free hand has only just let go
    near = np.zeros(n, bool)
    near[a + 1:b] = True
    along = np.clip((np.arange(n) - a) / (b - a), 0, 1)
    ramp, bow = along * along * (3 - 2 * along), np.sin(np.pi * along) ** 2

    def way(curve, k):  # outside the span the pose is the same, whole turns apart
        shifted = curve - 360.0 * k * (np.arange(n) >= b)
        return np.where(near, shifted[a] + (shifted[b] - shifted[a]) * ramp, shifted)

    keep = np.where(near, 0.01, 1e6)
    roll_u = fit(way(arm.roll_u, round((arm.roll_u[b] - arm.roll_u[a]) / 360)), keep)
    if near.sum() < 1:
        return
    for ks in nearest_turns(arm.side[b] - arm.side[a]):
        for out in (0, -45, 45):
            side = fit(way(arm.side, ks), keep) + out * bow
            for kr in nearest_turns(side[b] - side[a] + arm.roll_l[b] - arm.roll_l[a]):
                own = way(arm.roll_l, kr)
                yield near, side, roll_u, fit(own, keep, side)
                hand = own.copy()
                for i in np.flatnonzero(near):
                    hand[i] = own[i] + (arm.hand_roll(i, side[i]) - own[i] + 180) % 360 - 180
                for pull in (0.05, 0.4):
                    yield near, side, roll_u, fit(hand, np.where(near, pull, 1e6), side)


def poses(arm, near, side, roll_u, roll_l, free):
    span = np.flatnonzero(near)
    out = {int(i): arm.solve(i, side[i], roll_u[i], roll_l[i]) for i in span}
    if free:  # the hand's own bend at the wrist, eased from one end of the span to the other
        a, b = span[0] - 1, span[-1] + 1
        A, B = [arm.W[i][arm.parts[1]][:3, :3].T @ arm.W[i][arm.parts[2]][:3, :3] for i in (a, b)]
        D = A.T @ B
        w, angle = np.array([D[2, 1] - D[1, 2], D[0, 2] - D[2, 0], D[1, 0] - D[0, 1]]), turn(D)
        for i in span:
            u = (i - a) / (b - a)
            out[int(i)].append(out[int(i)][1] @ A @ (about(w, angle * u * u * (3 - 2 * u)) if angle > 0.01 else np.eye(3)))
    return out


def steps(arm, new, first, last):
    """Largest one-frame turn of each bone in the world."""
    worst = []
    for k, part in enumerate(arm.parts[:2]):
        R = [new[i][k] if i in new else W[part][:3, :3] for i, W in enumerate(arm.W)][first:last + 1]
        d = [turn(a.T @ b) for a, b in zip(R, R[1:])]
        worst.append(max(d))
    return worst


def sinks(L, rig, arm, new, first, last):
    """How deep this arm sits in his body (on every frame and halfway between) and in the weapon, and how far its wrist bends."""
    side = "Left" if arm.parts[0].startswith("Left") else "Right"
    deep = []
    Ws = [with_arm(arm, i, new) for i in range(first, last + 1)]
    for i, W in enumerate(Ws):
        for M in (W, L.joint_mix(rig, W, Ws[i + 1], 0.5)) if i + 1 < len(Ws) else (W,):
            deep.append(L.arm_torso_world(rig, M, dense=True)[side])
    blade = []
    for W in Ws:
        G = W["Glaive"]
        P = rig.WDENSE @ G[:3, :3].T + G[:3, 3] + G[:3, :3] @ rig.WGRIP
        j = [(W[k] @ np.append(rig.JOINT[k], 1))[:3] for k in arm.parts]
        blade.append(L.arm_clash(rig, side, *j, P, W[arm.parts[0]][:3, :3], W[arm.parts[1]][:3, :3]))
    wrist = max(turn(W[arm.parts[1]][:3, :3].T @ W[arm.parts[2]][:3, :3]) for W in Ws)
    return max(deep), max(blade), wrist


def off_weapon(rig, arm, first, last):
    """Whether this hand flips in frames first..last with its palm clear of the weapon all the while."""
    hand = arm.parts[2]
    if hand != "LeftHand" or max(turn(arm.W[i - 1][hand][:3, :3].T @ arm.W[i][hand][:3, :3]) for i in range(first, last + 1)) < 90:
        return False
    for W in arm.W[first:last + 1]:
        G = W["Glaive"]
        P = rig.WDENSE @ G[:3, :3].T + G[:3, 3] + G[:3, :3] @ rig.WGRIP
        if np.linalg.norm(P - (W[hand] @ np.append(rig.PALM0, 1))[:3], axis=1).min() < 0.5:
            return False
    return True


def with_arm(arm, i, new):
    if i not in new:
        return arm.W[i]
    W, J = dict(arm.W[i]), arm.clip.joints
    for part, R in zip(arm.parts, new[i]):
        joint = W[J[part][0]] @ np.append(J[part][1], 1)
        M = np.eye(4)
        M[:3, :3] = R
        M[:3, 3] = joint[:3] - R @ np.asarray(J[part][2], float)
        W[part] = M
    return W


def rewrite(text, arm, new):
    """The clip's own text with this arm's rotations replaced on the eased frames only."""
    J = arm.clip.joints
    frames = re.split(r'(?=\t<Item class="Keyframe")', text)
    for f, block in enumerate(frames):
        t = re.search(r'<float name="Time">([^<]+)', block)
        i = int(round(float(t.group(1)) * FPS)) if t and f else None
        if i not in new:
            continue
        assert abs(float(t.group(1)) - i / FPS) < 1e-3, "a key off the 30 fps grid"
        W = with_arm(arm, i, new)
        for part in arm.parts:
            M = W[J[part][0]][:3, :3].T @ W[part][:3, :3]
            cells = "".join("<R%d%d>%.6f</R%d%d>" % (r, c, M[r, c], r, c) for r in range(3) for c in range(3))
            block, hits = re.subn(r'(<string name="Name">%s</string><CoordinateFrame name="CFrame"><X>[^<]+</X><Y>[^<]+</Y><Z>[^<]+</Z>)(?:<R\d\d>[^<]+</R\d\d>){9}' % part, lambda m: m.group(1) + cells, block)
            assert hits == 1, part
        frames[f] = block
    return "".join(frames)


def main(paths, write):
    import shen_lib as L
    rigs = {}
    for path in map(Path, paths):
        phase = int(path.stem.split("_P")[1][0])
        for side in ("Left", "Right"):
            arm = Arm(Clip(path), side)
            for first, last in flips(arm):
                rig = rigs.get(phase) or rigs.setdefault(phase, L.Rig(phase))
                lo, hi = max(first - 11, 0), min(last + 10, len(arm.W) - 1)
                was, was_in, best = steps(arm, {}, lo, hi), sinks(L, rig, arm, {}, lo, hi), None
                tries, free = [], off_weapon(rig, arm, first, last)
                for reach in range(1, 9):
                    for near, *curves in ease(arm, first, last, reach, free):
                        new = poses(arm, near, *curves, free)
                        now = steps(arm, new, lo, hi)
                        if max(now) <= max(was) - 15:
                            tries.append((max(now) + 2 * reach, len(tries), now, new))
                for _, _, now, new in sorted(tries)[:60]:
                    now_in = sinks(L, rig, arm, new, lo, hi)
                    if all(v <= max(w, m) + 0.005 for v, w, m in zip(now_in, was_in, (SINK, 0.05, WRIST))):
                        best = max(now), now, now_in, new
                        break
                line = "%-22s %-5s f%d-%d turn %3.0f %3.0f, in body %.2f, in weapon %.2f, wrist %3.0f" % (path.stem.replace("GrandmasterShen_", ""), side, first, last, *was, *was_in)
                if not best:
                    print(line, "-> left alone (%d ways tried)" % len(tries), flush=True)
                    continue
                print(line, "-> turn %3.0f %3.0f, in body %.2f, in weapon %.2f, wrist %3.0f, %d frames" % (*best[1], *best[2], len(best[3])), flush=True)
                if write:
                    path.write_bytes(rewrite(path.read_bytes().decode(), arm, best[3]).encode())
                    arm = Arm(Clip(path), side)  # a later flip starts from the eased clip


if __name__ == "__main__":
    main([a for a in sys.argv[1:] if a != "--write"], "--write" in sys.argv)
