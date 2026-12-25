"""The Twin Daggers' special move in three cuts of 1.25 s. Drawn, not uploaded: today's clip is `sais.nightfall`. bake_trajectories.py reads its blades.

White from high left down to the right, blue across, white rising (CUTS: the hand, the first and the last picture of each).
MOVE counts in drawn frames of 1/60 s and THIRD, the last cut, in played pictures; WHEN says on which picture a drawn frame is played.
He is free to cut again on picture FREE.
"""
import re
from pathlib import Path

import numpy as np
import rig
from scipy.interpolate import PchipInterpolator
from rig import unit

# A hand is `c` from its shoulder in the chest's frame, `w` from its shoulder in the world's, or `p` a place. A blade points in `c` or `w`.
c, w, p = (lambda *v, kind=kind: (kind, *v) for kind in "cwp")
# yaw: hips, + brings the right shoulder forward; lean: spine toward his right; fwd: toward the foe; twist, bend: ribs beyond the hips.
MOVE = dict(
 yaw={0:18,4:0,9:46,13:66,16:69,19:50,20:34.5,21:15,22:-6,23:-26,24:-43.5,26:-52,28:-55,30:-70,32:-100,34:-140,36:-180,38:-220,40:-259,42:-294,44:-320,47:-342,51:-352,56:-348,61:-340,65:-342},
 lean={0:0,4:6,9:2,13:3,16:0,19:-10,20:-14,21:-17,22:-18,24:-15,27:-3,30:2,32:-6,35:-3,38:0,40:5,42:11,44:15,47:19,50:15,54:7,58:0,62:0,65:0},
 fwd={0:3,4:5,9:-5,13:-10,16:-8,19:0,20:7,21:13,22:18,24:22,27:17,30:10,31:7,34:2,38:0,40:3,42:10,44:16,47:19,51:12,56:3,61:5,65:3},
 twist={0:-8,4:-14,9:4,13:20,17:24,19:21,20:16,22:13,24:11,26:8,29:10,32:12,36:9,40:3,42:-3,44:-11,47:-20,51:-14,56:-6,61:-9,65:-8},
 bend={0:0,4:2,12:-4,17:-5,20:-3,24:2,28:3,32:-3,36:0,40:1,44:4,48:6,56:3,65:0},
 pel={0:(0,-.5,0),4:(.22,-.6,.0),9:(-0.15,-.6,.45),13:(-0.25,-0.70,0.60),16:(-0.29,-1.00,0.55),19:(-0.38,-1.30,0.40),20:(-0.42,-1.34,0.28),21:(-0.46,-1.34,0.12),22:(-0.48,-1.32,-0.05),24:(-0.50,-1.28,-0.28),27:(-.42,-1.12,-.15),30:(-.72,-.9,.65),32:(-1.12,-.82,.62),34:(-1.38,-.76,.2),36:(-1.44,-.72,-.3),38:(-1.22,-.74,-.75),40:(-.55,-.82,-1.05),42:(.5,-1.02,-1.25),44:(1.02,-1.27,-1.35),47:(1.12,-1.38,-1.38),50:(.95,-1.12,-1.12),54:(.55,-.76,-.7),58:(.2,-.52,-.3),61:(.02,-.62,-.02),65:(0,-.5,0)},
 LH={0:c(.3,-.75,-1.1),4:w(-.75,-1.15,-.5),8:w(-1.1,-1.0,.15),12:w(-1.2,-.6,.4),16:w(-1.28,-.05,.35),19:w(-1.3,.2,.3),24:w(-1.27,.5,.2),26:w(-1.15,.85,.05),28:w(-1.0,1.08,-.12),29:w(-.85,1.15,-.4),30:w(-.2,1.15,-.85),31:w(.65,.65,-1.0),32:w(1.2,-.1,-.6),33:w(1.25,-.6,-.2),38:c(-.95,-.95,.1),41:c(-.8,-1.1,.3),43:c(-.95,-.9,.4),45:w(-1.2,-.35,.5),48:w(-1.28,.45,.4),50:w(-1.28,.3,.0),55:w(-.65,-.45,-1.1),65:c(.3,-.75,-1.1)},
 LB={0:c(0,.1,-1),4:w(-.5,-.6,-.55),8:w(-.8,-.55,.1),12:w(-.88,-.3,.35),16:w(-.96,.02,.25),19:w(-.95,.2,.2),24:w(-.88,.42,.15),26:w(-.7,.7,.1),28:w(-.5,.86,.05),29:w(-.45,.88,0),30:w(.1,.95,-.25),31:w(.75,.55,-.3),32:w(.97,-.1,-.15),33:w(.88,-.45,0),38:c(-.6,-.75,.2),41:c(-.4,-.85,.4),43:c(-.7,-.6,.4),45:w(-.92,-.1,.35),48:w(-.85,.5,.2),50:w(-.88,.35,-.2),55:w(-.3,.05,-.95),65:c(0,.1,-1)},
 RH={0:c(-.4,-.85,-1.0),4:c(.05,-.35,-1.15),8:p(.1,.95,-1.45),11:p(-.7,1.5,-1.15),14:p(-1.35,1.55,-.85),17:p(-1.5,1.3,-.75),19:p(-1.15,1.0,-.85),24:p(1.42,-.5,-.5),26:w(1.2,-.7,-.02),28:w(1.22,-.72,.12),30:w(1.24,-.5,.22),31:w(1.15,-.65,.35),32:w(1.0,-.85,.62),33:w(.5,-1.02,.95),35:c(1.12,-.5,.05),36:c(1.2,.2,0),37:c(1.08,.8,0),39:w(-.8,1.15,-.2),40:w(-.35,1.35,-.4),41:w(.35,1.3,-.55),42:w(1.0,.7,-.65),43:w(1.35,.05,-.4),44:w(1.25,-.55,-.15),47:w(.95,-1.05,.35),50:w(1.2,-.75,-.1),53:w(1.2,-.15,-.55),57:w(.6,-.25,-1.15),65:c(-.4,-.85,-1.0)},
 RB={0:c(0,.1,-1),4:w(.35,.45,-.85),8:w(-.2,.9,-.4),11:w(-.65,.75,-.05),14:w(-.85,.5,.15),17:w(-.93,.3,.15),19:w(-.93,.34,-.15),24:w(.88,-.4,-.22),26:w(.86,-.48,.05),28:w(.9,-.42,.15),30:w(.9,-.36,.2),31:w(.83,-.5,.25),32:w(.66,-.68,.32),33:w(.15,-.9,.4),35:c(.92,-.3,0),36:c(.9,.35,0),37:c(.7,.7,0),39:w(-.85,.5,.1),40:w(-.65,.75,.05),41:w(.05,1,-.1),42:w(.75,.62,-.25),43:w(.98,.05,-.15),44:w(.88,-.45,0),47:w(.7,-.6,.45),50:w(.92,-.3,.0),53:w(.8,.35,-.45),57:w(.2,.45,-.88),65:c(0,.1,-1)},
)


# (hand, blade direction) of the first cut on frames 19 to 24, in the body's own space: over his head, down past his right knee
FIRST = [((-1.15, 1.0, -.85), (-.93, .34, -.15)), ((-.72, .9, -1.38), (-.77, .4, -.5)), ((-.08, .62, -1.6), (-.25, .62, -.74)),
         ((.66, .2, -1.52), (.55, .38, -.74)), ((1.22, -.15, -1.12), (.86, -.1, -.5)), ((1.42, -.5, -.5), (.88, -.4, -.22))]

# (x, z, lift, yaw, pitch) of a planted foot, and where a flying ankle hangs from the hips
# The game carries him toward the foe and back while the clip plays (Step in the baked trajectories). A planted foot stands on the real
# floor, so its z here is the floor's and the clip lets the hips travel over it.
STEP = np.array([[float(x) for x in pair] for pair in re.findall(r"\{ ([\d.]+), ([\d.]+) \}", re.search(
    r"\tTwinDaggers_Art = \{.*?Step = \{(.*?) \}, *\n", (Path(__file__).resolve().parents[3] / "src/shared/StrikeTrajectoryData.luau").read_text(encoding="utf-8"), re.S).group(1))])
WHEN = {0: 0, 19: 19, 24: 24, 28: 31, 32: 36, 34: 40, 39: 46, 44: 51, 48: 57, 65: 75}  # drawn frame: the frame it is played on
_moment = PchipInterpolator(list(WHEN.values()), list(WHEN))
_n = np.linspace(0, WHEN[65], 40 * WHEN[65] + 1)
played = lambda i: float(np.interp(i, _moment(_n), _n))  # the inverse of the drawn moment
TOTAL, FREE = WHEN[65], WHEN[44]
d = lambda n: round(float(_moment(n)), 3)  # played picture -> drawn moment
THIRD = dict(
 yaw={33:-88,36:-146,38:-184,40:-222,42:-250,44:-258,46:-268,47:-282,48:-300,49:-318,50:-333,51:-343,53:-353,57:-357,64:-350,75:-342},
 lean={36:-4,39:-5,42:-17,46:-21,48:-8,50:7,52:12,57:10,64:1,75:0},
 fwd={36:6,39:6,42:10,46:12,48:10,50:5,52:1,57:0,64:3,75:3},
 twist={36:10,39:12,42:18,45:17,46:15,48:9,50:1,52:-6,57:-9,64:-9,75:-8},
 bend={36:-2,42:-4,46:-6,49:0,52:4,57:3,75:0},
 pel={36:(-1.12,-.82,.6),38:(-1.1,-.86,.2),40:(-.9,-1.0,-.3),42:(-.68,-1.36,-.7),46:(-.64,-1.48,-.76),48:(-.4,-1.3,-.93),50:(.02,-.86,-1.1),52:(.2,-.62,-1.15),57:(.2,-.58,-1.1),64:(.1,-.6,-.6),70:(.03,-.6,-.1),75:(0,-.5,0)},
 LH={38:w(1.1,-.95,-.1),42:w(1.05,-1.0,.1),46:w(.9,-1.1,.15),49:w(.45,-1.25,.5),51:w(.0,-1.28,.72),53:w(-.5,-1.2,.7),57:w(-.95,-1.0,.35),62:w(-.8,-1.0,.0),68:c(-.1,-.85,-.95),75:c(.3,-.75,-1.1)},
 LB={38:w(.78,-.6,.05),42:w(.8,-.58,.1),46:w(.75,-.62,.15),49:w(.45,-.85,.25),51:w(.05,-.93,.35),53:w(-.42,-.82,.38),57:w(-.82,-.5,.25),62:w(-.72,-.6,-.2),68:c(-.25,-.1,-.9),75:c(0,.1,-1)},
 RH={31:w(1.25,-.6,.0),33:w(1.32,-.45,.05),36:w(1.34,-.4,.1),37:w(1.25,-.55,.35),39:w(.6,-.95,.8),41:w(-.25,-1.05,.8),43:w(-.95,-.95,.35),46:w(-1.12,-.82,.12),47:w(-1.2,-.45,-.05),48:w(-1.05,.4,-.35),49:w(-.45,1.05,-.5),50:w(.3,1.2,-.42),51:w(.75,1.08,-.3),53:w(.9,1.02,-.2),57:w(.92,.98,-.15),63:w(.7,.35,-.95),75:c(-.4,-.85,-1.0)},
 RB={31:w(.92,-.38,.1),33:w(.95,-.3,.05),36:w(.95,-.3,.1),37:w(.88,-.42,.2),39:w(.5,-.8,.3),41:w(-.1,-.93,.3),43:w(-.72,-.65,.2),44:w(-.88,-.42,.15),46:w(-.96,-.2,.1),47:w(-.98,.05,-.05),48:w(-.82,.52,-.2),49:w(-.35,.9,-.22),50:w(.28,.93,-.18),51:w(.6,.78,-.12),53:w(.72,.67,.0),57:w(.7,.69,.0),63:w(.3,.7,-.6),75:c(0,.1,-1)}
)
for _k, _new in THIRD.items():
    MOVE[_k] = {**{i: v for i, v in MOVE[_k].items() if i < d(min(_new)) - 1e-6}, **{d(n): v for n, v in _new.items()}}
stepped = lambda i: float(np.interp(float(played(i)) / 60, STEP[:, 0], STEP[:, 1]))
TOE = np.array([-0.5, 0, -0.5])  # the corner of the sole a foot turns on
def toes(x, z, yaw):
    at = rig.ry(yaw) @ TOE
    return np.array([x + at[0], z + at[2]])
def on_the_ball(x, z, turned, yaw, heel):
    """The foot of a spot (x, z) turned `turned` degrees, twisted to `yaw` on the corner of its toes with the heel up."""
    at = toes(x, z, turned) - toes(0, 0, yaw)
    return (at[0], at[1], 0, yaw, -heel)


COIL = {"lf": (-1.35, -0.55, 0, 45, 0), "rf": (0.35, -2.5, 0, -10, 0)}  # the left foot stays behind, the right one steps far into the lunge and lands on the hit
def ball_turn(first, last, x, z, turned, end, heel):
    """A foot that turns on its ball from frame `first` to `last`, its heel rising."""
    return {i: on_the_ball(x, z, turned, turned + (end - turned) * (i - first) / (last - first), heel * (i - first) / (last - first)) for i in range(first, last + 1)}


PUSH = {"lf": ball_turn(18, 25, -1.35, -0.55, 45, 31, 40), "rf": {**ball_turn(21, 26, 0.35, -2.5, -10, -20, 25), 30: (0.3, -2.2, 0.35, -55, -35), 32: (0.1, -1.8, 0.45, -100, -40)}}
LAND = (d(42), (0.3, -1.95, 0, -290, 0))  # he comes down into the coil on both feet and cuts from there
AIR = {28: (0.9, -1.6, -0.3), 31: (1.1, -1.5, 0.3), d(37): (0.95, -1.35, 0.1), d(40): (0.8, -1.3, -0.3), d(42): (0.7, -1.3, -0.5)}  # the free leg swings round
SPOT, DOWN, GONE = (-1.1, -0.95), 28, d(64)
SPUN = {28: -25, 30: -32, 32: -88, d(38): -138, d(40): -176, d(42): -206, d(46): -226, d(49): -262, d(51): -286, d(53): -297, GONE: -300}
HEEL = {28: 8, 30: 14, 32: 24, d(40): 20, d(46): 22, d(51): 38, GONE: 38}
LEG = 1.85  # a flying ankle never asks for more leg than this
smooth = lambda u: (lambda v: v * v * (3 - 2 * v))(min(1.0, max(0.0, u)))


def track(keys):
    at = sorted(keys)
    curve = PchipInterpolator(at, np.array([keys[i] for i in at], float))
    return lambda i: curve(np.clip(i, at[0], at[-1]))


def spinning(i):
    """The planted foot of the pivot: the corner of its toes stays on SPOT."""
    yaw = float(track(SPUN)(i))
    at = np.array(SPOT) - toes(0, 0, yaw)
    return (at[0], at[1], 0, yaw, -float(track(HEEL)(i)))


def euler_of(R):
    """The rig's own angles (R = Rx Ry Rz) for a rotation."""
    return tuple(np.degrees([np.arctan2(-R[1, 2], R[2, 2]), np.arcsin(np.clip(R[0, 2], -1, 1)), np.arctan2(-R[0, 1], R[0, 0])]))


def leaning(right, forward):
    size = np.hypot(right, forward)
    return np.eye(3) if size < 1e-6 else rig.axis_angle(np.array([-forward, 0, -right]) / size, size)


def bodies(frames):
    move = {k: track(MOVE[k]) for k in ("yaw", "lean", "fwd", "twist", "bend", "pel")}
    out = []
    for i in frames:
        hips = leaning(move["lean"](i), move["fwd"](i)) @ rig.ry(float(move["yaw"](i)))
        ribs = rig.ry(float(move["twist"](i)))
        ribs = ribs @ (hips @ ribs).T @ rig.axis_angle((0, 0, -1), float(move["bend"](i))) @ hips @ ribs
        world = rig.fk({"LowerTorso": rig.frame(hips, move["pel"](i)), "UpperTorso": rig.frame(ribs)})
        out.append({"yaw": float(move["yaw"](i)), "hips": hips, "ribs": ribs, "pel": move["pel"](i), "chest": world["UpperTorso"][:3, :3], "low": world["LowerTorso"],
                    "L": rig.joint_world(world, "LeftUpperArm"), "R": rig.joint_world(world, "RightUpperArm")})
    return out


def arms(drawn_on, body, frames, side, most):
    """(hand, blade direction) of one arm on every frame, both carried by the chest."""
    drawn = {}
    for part in "HB":
        keys = {}
        for i, (kind, *v) in MOVE[side + part].items():
            b = drawn_on[i]
            keys[i] = v if kind == "c" else b["chest"].T @ (np.array(v, float) - (b[side] if kind == "p" else 0))
        drawn[part] = track(keys)
    out = []
    for i, b in zip(frames, body):
        hand = drawn["H"](i)
        out.append((b[side] + b["chest"] @ (hand * min(1.0, most / np.linalg.norm(hand))), unit(b["chest"] @ unit(drawn["B"](i)))))
    return out


def planted(keys, i, now=None):
    """A foot between two places on the floor: it is lifted across, never slid. `now` is the frame it is seen on, if not `i`."""
    ride = np.array([0, stepped(i if now is None else now), 0, 0, 0])
    at = sorted(keys)
    for a, b in zip(at, at[1:]):
        if i <= b:
            u, start, end = smooth((i - a) / (b - a)), np.array(keys[a], float), np.array(keys[b], float)
            far, out = np.hypot(*(toes(*end[[0, 1, 3]]) - toes(*start[[0, 1, 3]]))), (1 - u) * start + u * end
            out[2] += min(0.4, 0.15 + far * 0.4) * np.sqrt(np.sin(np.pi * u)) if far > 0.1 else 0
            return out + ride
    return np.array(keys[at[-1]], float) + ride


def foot(side, i, body, home, total):
    guard = (*home[:2], 0, home[3] - 360, 0)
    if side == "lf":
        if DOWN < i < GONE:
            return np.array(spinning(i)) + [0, stepped(i), 0, 0, 0]
        return planted({0: home, 1: home, 7: COIL[side], **PUSH[side], DOWN: spinning(DOWN)} if i <= DOWN else {GONE: spinning(GONE), 62: guard, total: guard}, i)
    before, (down, spot) = {0: home, 9: home, 19: COIL[side], **PUSH[side]}, LAND
    turned = {d(n): on_the_ball(*spot[:2], spot[3], spot[3] - 6 * (n - 46), 5 * (n - 46)) for n in range(46, 52)}
    after = {down: spot, **turned, d(57): turned[d(51)], d(68): guard, total: guard}
    up = 26
    if i <= up:
        return planted(before, i)
    if i >= down:
        return planted(after, i)
    b = body
    hip = (b["low"] @ np.array([0.5, -0.2, 0, 1]))[:3]
    leg = (b["low"] @ np.append(track(AIR)(i), 1))[:3] - hip
    ankle = hip + leg * min(1.0, LEG / np.linalg.norm(leg))
    out = np.array([ankle[0], ankle[2], ankle[1] - rig.GROUND, b["yaw"], -35.0])
    for weight, ground in ((smooth((i - up) / 5), planted(before, up, i)), (smooth((down - i) / 7), planted(after, down, i))):
        out = weight * out + (1 - weight) * ground
    out[2] = max(out[2], 0.1)  # clear of the floor until it lands
    return out


def off_the_floor(hand, point, length=2.25, gap=0.18):
    """A blade that would cut the floor lifts its point until it just clears."""
    room = (hand[1] - rig.GROUND - gap) / length
    if point[1] >= -room:
        return point
    return unit([point[0], 0, point[2]]) * np.sqrt(max(0, 1 - room ** 2)) - np.array([0, room, 0])


def nightfall(ready, m):
    from sais import left, right
    first, last, total = (int(round(t * 60)) for t in (m["startup"], m["startup"] + m["active"], m["total"]))
    path = [(tuple(g), tuple(unit(np.array(d, float))), tuple(unit(np.cross(d, (0, 1, 0))))) for g, d in FIRST]
    assert (first, last, total) == (19, 24, TOTAL) and len(path) == last - first + 1, "the move's time changed: draw its tables anew"
    total = 65  # the tables' own frames
    frames = [float(_moment(n)) if n > 24 else n for n in range(TOTAL + 1)]  # the drawn moment of every played frame
    at = sorted({i for k in ('LH', 'LB', 'RH', 'RB') for i in MOVE[k]})
    drawn_on, body = dict(zip(at, bodies(at))), bodies(frames)
    lhs, rhs, keys = arms(drawn_on, body, frames, "L", 1.5), arms(drawn_on, body, frames, "R", 1.4), []
    for n, (i, b) in enumerate(zip(frames, body)):
        chest, thumb = b["chest"], tuple(b["chest"][:, 1] + 0.05)
        out = {"pelR": euler_of(b["hips"]), "chest": euler_of(b["ribs"]), "pel": tuple(b["pel"]), "lookW": float(track({0: 0.8, 21: 0.8, 24: 0.95, 28: 0.7, 32: 0, 40: 0, 44: 0.8})(i))}
        out.update(right(rhs[n][0], off_the_floor(*rhs[n]), thumb, tuple(chest @ (0.8, -0.6, 0.4))))
        out.update(left(lhs[n][0], off_the_floor(*lhs[n]), thumb, tuple(chest @ (-0.8, -0.6, 0.4))))
        flying, ahead = min(max((i - 28) / 3, 0), max((LAND[0] + 1 - i) / 3, 0), 1), b["hips"] @ (0, 0.15, -1.0)
        for side, knee in (("lf", "lknee"), ("rf", "rknee")):
            out[side] = tuple(foot(side, i, b, ready[side], total))
            fly = flying if side == "rf" else 0
            out[knee] = tuple(unit((1 - fly) * np.asarray(ready[knee], float) + fly * (rig.ry(out[side][3]).T @ ahead)))
        if first <= i <= last:
            out.update(zip(("grip", "dir", "edge"), path[n - first]))
        keys.append((n / 60, out, "linear"))
    return keys


# (hand, first frame, last frame) of each cut as the player should count it
CUTS = [(h, WHEN[a], WHEN[b]) for h, a, b in (("R", 19, 24), ("L", 28, 32), ("R", 39, 44))]
