"""The opening's wake (draft): the player rises from the held last frame of the swordsman's Death, the fall's clip
(OpeningRules.FallClips.Player), to the first frame of the Jian idle, sword not in hand. The left hand plants on the
ground and pushes, the right foot steps up to one knee with the right hand on that knee, the body rises slow and
heavy, then settles into the guard. Not registered and not uploaded: it waits for the creator's yes.

    python tools/animation/opening_cast/getup_clip.py   ->  work/opening/getup/ (rbxmx, strip.png, errors.json)

The rise uses the fall's own solver (swordsman body), so its first frame is the Death's last; over the settle the arms
hand over, joint by joint in rotation, to the Jian idle's solved arms, while torso and legs are keyed to the Jian
ready stance, so its last frame is the idle's first. Only LowerTorso (the root joint) moves position.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import castlib as C  # noqa: E402
import swordsman_clips as S  # noqa: E402
import jianlib as J  # noqa: E402
import rig  # noqa: E402

OUT = HERE.parents[2] / "work" / "opening" / "getup"
ARMS = [s + p for s in ("Right", "Left") for p in ("UpperArm", "LowerArm", "Hand")]
GROUND_HAND = rig.GROUND + 0.37          # an open hand flat on the ground: its centre half a hand above the sole line


class GetUp(S.SClip):
    """Swordsman-solver clip with one extra scalar, armsJ: 0 = the cast arm solve, 1 = the Jian idle's arms."""

    def __init__(self, *a, **kw):
        super().__init__(*a, **kw)
        self.base["armsJ"] = 0.0
        jian = J.Clip("idle0", 0.1, [(0.0, J.pose(), "linear")])
        self.jian_local, _, _ = jian.solve(jian.controls(0.0))

    def channel(self, name, t):
        if name == "armsJ":
            keyed = [(kt, c[name], e) for kt, c, e in self.keys if name in c]
            return float(np.asarray(J.Clip.channel(self, name, t)).ravel()[0]) if keyed else 0.0
        return super().channel(name, t)

    def solve(self, c):
        local, world, diag = super().solve(c)
        w = float(np.clip(c["armsJ"], 0.0, 1.0))
        if w > 0:
            for part in ARMS:
                a, b = local[part], self.jian_local[part]
                q = rig.slerp(rig.quat(a[:3, :3]), rig.quat(b[:3, :3]), w)
                local[part] = rig.frame(rig.mat(q), a[:3, 3] * (1 - w) + b[:3, 3] * w)
            world = rig.fk(local)
        return local, world, diag


def clip(hand=(-1.5, None, -1.2), low=-1.25, pitch=-44.0, flex=-10.0, lift=0.08):
    """The wake. hand: the planted left hand (x, -, z); low: the pelvis height while the hand takes the weight; pitch: the
    hip fold (LowerTorso pitch), shared with the chest so the fold comes from the hips, not a shear at the waist."""
    death = S.death()
    start = {k: (tuple(np.ravel(v)) if np.ndim(v) else float(v)) for k, v in death.controls(death.length).items()}
    jr = J.pose()
    hand = (hand[0], GROUND_HAND + lift, hand[2])
    rfoot = (0.4, -0.85, 0, 10, 0)        # the right foot stepped up flat: one knee
    LF_FLAT = start["lf"][:4] + (0.0,)    # the left foot rolled flat on its toe, where it knelt
    yaw = start["pelR"][1]
    keys = [
        (0.0, dict(start), "linear"),
        # gather: the hips fold, the head comes up, the left hand reaches wide and forward and plants
        (0.6, {"rf": start["rf"], "pelR": (pitch, yaw * 0.5, 0), "chest": (pitch, -4, 6), "pel": (0.0, low - 0.04, 0.12),
               "neck": (40, 0, 6), "lh": hand, "lelb": (-1, 0.35, 0.1), "lflex": flex, "lookW": 0.0}, "inout"),
        # weight onto the straightening arm; the right foot steps up under him, the right hand comes onto that knee
        (1.15, {"rf": rfoot, "rknee": (0.1, 0.3, -1), "pel": (0.05, low, 0.05), "pelR": (pitch, yaw * 0.3, 0),
                "chest": (pitch + 2, 0, 4), "neck": (38, 0, 4), "lh": hand}, "inout"),
        # the push: arm straight, hand and knee take him; the hips start up first
        (1.5, {"lf": start["lf"], "rf": rfoot, "pel": (0.05, low + 0.12, 0.0), "pelR": (pitch, yaw * 0.2, 0),
               "chest": (pitch + 4, 0, 2), "neck": (36, 0, 2), "lh": hand, "lookW": 0.05}, "inout"),
        # hips rise while the chest stays folded; the hand lets go
        (1.95, {"lf": start["lf"], "pel": (0.05, -0.85, -0.1), "pelR": (pitch + 6, 0, 0), "chest": (pitch + 8, 0, 2),
                "neck": (32, 0, 2), "lh": (-0.85, -1.75, -0.75), "lelb": (-1, -0.4, 0.3), "lflex": -30.0}, "inout"),
        # then the chest straightens; the left foot rolls flat
        (2.35, {"pel": (0.05, -0.62, -0.08), "pelR": (-10, 0, 0), "chest": (-10, -2, 0), "neck": (20, 0, 0),
                "lf": start["lf"], "lh": (-0.6, -1.3, -0.35), "lelb": (-1, -1, 0.3), "lflex": 0.0,
                "rh": (0.6, -1.25, -0.4), "lookW": 0.2}, "inout"),
        # the head comes up last
        (2.7, {"pel": (0.05, -0.5, -0.05), "pelR": (0, yaw * 0.6, 0), "chest": (-4, -6, 0), "neck": (4, 0, 0), "lookW": 0.7,
               "lf": LF_FLAT, "lknee": (-0.2, 0, -1), "rf": rfoot, "armsJ": 0.0}, "inout"),
        (2.75, {"lf": LF_FLAT, "rf": rfoot}, "linear"),  # feet held where they stand: no spline drift before the step
        # settle into the Jian guard: the idle's first frame
        (3.3, {"pel": jr["pel"], "pelR": jr["pelR"], "chest": jr["chest"], "neck": jr["neck"], "look": jr["look"],
               "lookW": jr["lookW"], "lf": jr["lf"], "rf": jr["rf"], "lknee": jr["lknee"], "rknee": jr["rknee"],
               "lh": jr["lh"], "rh": jr["grip"], "armsJ": 1.0}, "inout"),
    ]
    c = GetUp("Opening_GetUp", 3.3, keys, priority="Action4", slot="Opening.GetUp", feet_free=[(0.6, 1.15), (2.75, 3.3)],
                 notes="Wake: from the fall's held Death frame, hand push and one knee, slow and heavy, into the Jian guard.")
    for n, (t, ch, e) in enumerate(c.keys):
        if 1.1 <= t <= 1.96:   # from the step to the hand's release: the right hand rides on the knee
            _, world, _ = c.solve(c.controls(t))
            knee = rig.joint_world(world, "RightLowerLeg")
            c.keys[n] = (t, dict(ch, rh=tuple(np.round(knee + np.array([0.0, 0.32, -0.05]), 3)), relb=(1, -0.3, 0.2)), e)
    return c


def idle_keys(jr):
    """The Jian idle's first frame as keys (its own solved arms via armsJ 1)."""
    return {"pel": jr["pel"], "pelR": jr["pelR"], "chest": jr["chest"], "neck": jr["neck"], "look": jr["look"], "lookW": jr["lookW"],
            "lf": jr["lf"], "rf": jr["rf"], "lknee": jr["lknee"], "rknee": jr["rknee"], "lh": jr["lh"], "rh": jr["grip"], "armsJ": 1.0}


def prone():
    """Face-down on the ground, head turned on its cheek, hands by the shoulders, legs straight with the toes down."""
    pz = -0.4
    return {"pel": (0.0, -1.52, pz), "pelR": (-84, 0, 0), "chest": (-2, 0, 0), "neck": (0, 75, 0), "lookW": 0.0,
            "lf": (-0.5, pz + 2.65, 0.0, -6, -82), "rf": (0.5, pz + 2.65, 0.0, 6, -82), "lknee": (0, -1, 0.3), "rknee": (0, -1, 0.3),
            "lh": (-1.15, GROUND_HAND + 0.15, pz - 1.2), "lelb": (-1, 1, 0), "lflex": 0.0,
            "rh": (0.9, GROUND_HAND + 0.6, pz - 1.0), "relb": (1, 1, 0.3), "rflex": 0.0, "armsJ": 0.0}


def fall():
    """Run through: a recoil, the knees give and the hips drop first, the knees hit, the weight tips forward off them, the
    hands catch, the arms give and the chest lands; a small rebound, then still. Shaped on the CC0 UAL1 Death01's timing
    (slow sag to 0.5 s, free drop by 1.0 s, settled by 1.5 s), forward instead of back."""
    jr, GH, P = J.pose(), GROUND_HAND, prone()
    lf0, rf0 = jr["lf"], jr["rf"]
    keys = [
        (0.0, idle_keys(jr), "linear"),
        (0.12, {"pel": (0.05, -0.38, 0.2), "pelR": (6, 0, 0), "chest": (12, 0, 0), "neck": (-12, 0, 0), "lookW": 0.0, "armsJ": 0.0,
                "lh": (-0.75, 0.0, -0.55), "lelb": (-1, -0.5, 0.3), "rh": (0.8, 0.05, -0.6), "relb": (1, -0.5, 0.3), "lf": lf0, "rf": rf0}, "snap"),
        (0.5, {"pel": (0.05, -0.8, 0.05), "pelR": (-4, 0, 0), "chest": (-12, 0, 2), "neck": (14, 0, 0), "lf": lf0[:4] + (-40,), "rf": rf0,
               "lknee": (-0.1, -0.2, -1), "rknee": (0.1, -0.2, -1), "lh": (-0.8, -0.75, -0.35), "rh": (0.85, -0.7, -0.4)}, "in"),
        (0.72, {"pel": (0.05, -1.1, -0.05), "pelR": (-10, 0, 0), "chest": (-24, 0, 0), "neck": (24, 0, 0),
                "lf": (-0.5, 0.6, 0, 0, -75), "rf": (0.45, 0.6, 0, 0, -75), "lknee": (0, -1, -0.3), "rknee": (0, -1, -0.3),
                "lh": (-0.75, -1.0, -0.9), "rh": (0.75, -0.95, -0.9)}, "in"),
        (0.85, {"pel": (0.05, -0.9, -0.2), "pelR": (-30, 0, 0), "lf": (-0.52, 1.0, 0, 0, -75), "rf": (0.47, 1.0, 0, 0, -75),
                "lh": (-0.85, -1.45, -1.45), "rh": (0.85, -1.4, -1.45)}, "in"),
        (0.95, {"pel": (0.05, -1.25, -0.4), "pelR": (-45, 0, 0), "chest": (-25, 0, 0), "neck": (30, 0, 0),
                "lf": (-0.55, 2.1, 0, 0, -75), "rf": (0.5, 2.1, 0, 0, -75), "lknee": (0, -1, -0.3), "rknee": (0, -1, -0.3),
                "lh": (-1.0, GH, -2.1), "lelb": (-1, -0.3, 0.3), "rh": (1.0, GH + 0.15, -2.0), "relb": (1, -0.3, 0.3)}, "in"),
        (1.12, dict(P, pel=(0.0, -1.55, -0.4), pelR=(-78, 0, 0), chest=(-6, 0, 0), neck=(10, 40, 0), lf=(-0.5, 1.8, 0.35, -6, -55),
                    rf=(0.5, 1.8, 0.28, 6, -55), lknee=(0, -1, 0), rknee=(0, -1, 0)), "in"),
        # the impact kicks the lower legs up at the knee for a beat (the reference's feet rise ~0.3 here)
        (1.16, {"lf": (-0.5, 1.8, 0.6, -6, -50), "rf": (0.5, 1.8, 0.48, 6, -50), "lknee": (0, -1, 0), "rknee": (0, -1, 0)}, "out"),
        (1.3, {"pelR": (-82, 0, 0), "chest": (-4, 0, 0), "neck": (6, 70, 0), "pel": (0.0, -1.5, -0.4), "lf": P["lf"], "rf": P["rf"],
               "lknee": P["lknee"], "rknee": P["rknee"]}, "in"),
        (1.6, P, "settle"),
    ]
    return GetUp("Opening_Fall", 1.6, keys, priority="Action4", slot="Opening.Fall", feet_free=[(0.35, 1.6)],
                 notes="The duel's end: run through, the knees give, the hands catch, face-down; held through the lift.")


def getup2(T=None):
    """The wake from the fall's face-down frame: hands slide under the shoulders, a heavy push-up with the hips left on
    the ground, the hips back onto the knees, the right foot steps through to one knee with the right hand on it, then
    hips, chest and head rise in turn into the Jian guard. T: optional {key time: channel overrides} for tuning."""
    jr, GH, P = J.pose(), GROUND_HAND, prone()
    pz = P["pel"][2]
    lh, rh = (-1.0, GH + 0.15, pz - 1.25), (1.0, GH + 0.6, pz - 1.25)   # the planted hands, under the shoulders
    toes = P["lf"][1]
    rfoot = (0.4, -0.5, 0, 10, 0)
    LF_FLAT = (-0.6, 0.4, 0, 20, 0)
    keys = [
        (0.0, dict(P), "linear"),
        (0.5, {"lh": lh, "rh": rh, "lelb": (-1, 1, 0), "relb": (1, 1, 0.3), "neck": (25, 25, 0), "pelR": (-84, 0, 0), "pel": P["pel"]}, "inout"),
        # the push: hips left on the ground, the arms straighten and lift the chest
        (1.05, {"pel": P["pel"], "pelR": P["pelR"], "chest": (40, 0, 0), "neck": (5, 0, 0), "lh": lh, "rh": rh, "lf": P["lf"], "rf": P["rf"],
                "lelb": (-1, -0.2, 0.4), "relb": (1, -0.2, 0.4)}, "inout"),
        # the hips lift off the ground first, a plank on straight arms
        (1.3, {"pel": (0.0, -0.8, -0.1), "pelR": (-78, 0, 0), "chest": (10, 0, 0), "lf": (-0.5, toes - 0.2, 0, 0, -80),
               "rf": (0.5, toes - 0.2, 0, 0, -80), "lknee": (0, -1, -0.4), "rknee": (0, -1, -0.4), "lh": lh, "rh": rh}, "inout"),
        # the hips back onto the knees: on all fours
        (1.55, {"pel": (0.0, -1.2, 0.9), "pelR": (-45, 0, 0), "chest": (-20, 0, 0), "neck": (35, 0, 0),
                "lh": (-0.8, GH + 0.15, -1.2), "rh": (0.8, GH + 0.6, -1.2),   # the hands walk back under the shoulders
                "lf": (-0.5, toes - 0.6, 0.0, 0, -80), "rf": (0.5, toes - 0.6, 0.0, 0, -80), "lknee": (0, -1, -0.4), "rknee": (0, -1, -0.4)}, "inout"),
        (1.78, {"rf": (0.45, 1.0, 0.3, 5, -30), "lh": (-0.8, GH + 0.15, -1.2), "pelR": (-54, 0, 0)}, "inout"),   # the right foot swings through, clear of the ground
        (2.0, {"pel": (0.05, -1.3, 0.6), "pelR": (-30, 0, 0), "chest": (-12, 0, 2), "neck": (24, 0, 0), "lh": (-1.0, GH + 0.15, -0.6),
               "rf": rfoot, "rknee": (0.1, 0.3, -1), "lf": (-0.5, toes - 0.9, 0.0, 0, -80)}, "inout"),
        (2.45, {"pel": (0.05, -1.0, 0.2), "pelR": (-24, 0, 0), "chest": (-14, 0, 2), "neck": (24, 0, 0), "rf": rfoot,
                "lf": (-0.5, toes - 1.2, 0.0, 0, -80), "lh": (-0.9, -1.6, -0.6), "lelb": (-1, -0.4, 0.3), "lflex": -20.0}, "inout"),
        (2.85, {"pel": (0.05, -0.6, -0.02), "pelR": (-10, 0, 0), "chest": (-10, -2, 0), "neck": (22, 0, 0), "rf": rfoot,
                "lf": LF_FLAT, "lknee": (-0.2, 0, -1), "lh": (-0.6, -1.3, -0.35), "lelb": (-1, -1, 0.3), "lflex": 0.0,
                "rh": (0.6, -1.25, -0.4), "relb": (1, -1, 0.3), "lookW": 0.2}, "inout"),
        (3.1, {"pel": (0.05, -0.5, -0.05), "pelR": (0, 0, 0), "chest": (-4, -6, 0), "neck": (4, 0, 0), "lookW": 0.7, "lf": LF_FLAT,
               "rf": rfoot, "armsJ": 0.0}, "inout"),
        (3.4, idle_keys(jr), "inout"),
    ]
    for t, over in (T or {}).items():
        n = next(i for i, k in enumerate(keys) if abs(k[0] - t) < 1e-6)
        keys[n] = (t, dict(keys[n][1], **over), keys[n][2])
    c = GetUp("Opening_GetUp", 3.4, keys, priority="Action4", slot="Opening.GetUp", feet_free=[(0.9, 2.0), (2.45, 3.4)],
              notes="Wake: from the fall's face-down frame, push up, knees, one knee and a hand on it, slow and heavy, into the Jian guard.")
    for n, (t, ch, e) in enumerate(c.keys):
        if 1.95 <= t <= 2.5:   # the right hand rides on the stepped knee; the left joins it for the push up off it
            _, world, _ = c.solve(c.controls(t))
            knee = rig.joint_world(world, "RightLowerLeg")
            over = {"rh": tuple(np.round(knee + np.array([0.0, 0.32, -0.05]), 3)), "relb": (1, -0.3, 0.2)}
            if t > 2.1:
                over.update(lh=tuple(np.round(knee + np.array([-0.38, 0.34, -0.1]), 3)), lelb=(-1, -0.3, 0.2), lflex=0.0)
            c.keys[n] = (t, dict(ch, **over), e)
    plant_hands(c, 0.4, 2.05)
    return c


def plant_hands(c, t0, t1):
    """A hand keyed on the ground in [t0, t1] is lowered or raised until its box sits on the ground: the wrist turns as
    the arm straightens, so a fixed target alone floats or sinks the hand."""
    for _ in range(3):
        for n, (t, ch, e) in enumerate(c.keys):
            if not t0 <= t <= t1:
                continue
            _, world, diag = c.solve(c.controls(t))
            over = {}
            for side, key in (("Left", "lh"), ("Right", "rh")):
                if key in ch and ch[key][1] < GROUND_HAND + 0.7 and diag[side.lower() + "_excess"] < 0.02:  # a hand short of its target is a reach problem, not a height one
                    gap = min(q[1] for q in rig.obb_points(world, side + "Hand")) - rig.GROUND
                    over[key] = (ch[key][0], ch[key][1] - gap, ch[key][2])
            c.keys[n] = (t, dict(ch, **over), e)


def pose_error(a, b):
    worst = (0.0, "")
    for part in a:
        if part in b:
            deg = math.degrees(rig.angle_of(a[part][:3, :3].T @ b[part][:3, :3]))
            worst = max(worst, (deg, part))
    shift = float(np.linalg.norm(a["LowerTorso"][:3, 3] - b["LowerTorso"][:3, 3]))
    return {"max_deg": round(worst[0], 3), "part": worst[1], "root_shift_studs": round(shift, 4)}


FACES = [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]
SHADE = {"Head": (214, 190, 160), "UpperTorso": (150, 70, 60), "LowerTorso": (120, 60, 52)}


def draw(world, view, size=300, scale=48):
    """Orthographic part boxes of the R15 body; view rotates the body about Y (0 = side on, the facing to the right)."""
    img = Image.new("RGB", (size, size), (238, 236, 230))
    d = ImageDraw.Draw(img)
    R = rig.ry(view)
    gy = size - 30
    d.line([(0, gy), (size, gy)], fill=(120, 110, 95), width=2)

    def P(p):
        q = R @ (np.asarray(p) - np.array([0, rig.GROUND, 0]))
        return (size / 2 - q[2] * scale, gy - q[1] * scale), q[0]

    polys = []
    for part in world:
        if part not in rig.SIZES or part == "HumanoidRootPart":
            continue
        pts = rig.obb_points(world, part)
        proj = [P(p) for p in pts]
        for f in FACES:
            polys.append((sum(proj[i][1] for i in f) / 4, [proj[i][0] for i in f], part))
    for depth, poly, part in sorted(polys, key=lambda x: x[0]):
        base = SHADE.get(part, (96, 122, 160) if "Left" in part else (206, 186, 140))  # left limbs blue, right sand
        k = 0.75 + 0.25 * max(-1.0, min(1.0, depth / 1.5))
        d.polygon(poly, fill=tuple(int(v * k) for v in base), outline=(60, 55, 50))
    return img


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    c = clip()
    baked = c.bake()
    death = S.death()
    death_end = death.solve(death.controls(death.length))[0]
    jian = J.Clip("idle0", 0.1, [(0.0, J.pose(), "linear")])
    jian0 = jian.solve(jian.controls(0.0))[0]
    measures, problems = C.validate(c, baked)
    errors = {"start_vs_death_last": pose_error(baked[0][1], death_end), "end_vs_jian_idle_first": pose_error(baked[-1][1], jian0),
              "validate": measures, "problems": problems}
    J.write_rbxmx(c, baked, OUT / (c.name + ".rbxmx"))
    times = [0.0, 0.3, 0.6, 0.9, 1.15, 1.35, 1.5, 1.75, 1.95, 2.15, 2.35, 2.55, 2.7, 3.0, 3.3]
    strip = Image.new("RGB", (300 * len(times), 640), (238, 236, 230))
    d = ImageDraw.Draw(strip)
    for i, t in enumerate(times):
        frame = min(baked, key=lambda f: abs(f[0] - t))
        strip.paste(draw(frame[2], 0), (300 * i, 20))
        strip.paste(draw(frame[2], 180), (300 * i, 340))
        d.text((300 * i + 8, 4), "%.2f s" % t, fill=(30, 30, 30))
    d.text((8, 324), "left side (the planted hand)", fill=(30, 30, 30))
    strip.save(OUT / "strip.png")
    (OUT / "errors.json").write_text(json.dumps(errors, indent=1, default=float))
    print(json.dumps(errors, indent=1, default=float))


def strip(c, baked, times, path, S=360):
    img = Image.new("RGB", (S * len(times), 2 * S + 40), (238, 236, 230))
    d = ImageDraw.Draw(img)
    for i, t in enumerate(times):
        frame = min(baked, key=lambda f: abs(f[0] - t))
        img.paste(draw(frame[2], 0, size=S, scale=40), (S * i, 20))
        img.paste(draw(frame[2], 180, size=S, scale=40), (S * i, S + 40))
        d.text((S * i + 8, 4), "%s  %.2f s" % (c.name, t), fill=(30, 30, 30))
    d.text((8, S + 24), "left side", fill=(30, 30, 30))
    img.save(path)


def main_pair():
    """The new pair: Opening_Fall (face-down) and the wake from it. Writes work/opening/getup/pair2/."""
    sys.path.insert(0, str(HERE.parents[1]))
    import test_animation_rigidity as R
    out = OUT / "pair2"
    out.mkdir(parents=True, exist_ok=True)
    f, g = fall(), getup2()
    fb, gb = f.bake(), g.bake()
    jian = J.Clip("idle0", 0.1, [(0.0, J.pose(), "linear")])
    jian0 = jian.solve(jian.controls(0.0))[0]
    errors = {"fall_start_vs_jian_idle_first": pose_error(fb[0][1], jian0), "getup_start_vs_fall_last": pose_error(gb[0][1], fb[-1][1]),
              "getup_end_vs_jian_idle_first": pose_error(gb[-1][1], jian0)}
    for c, b in ((f, fb), (g, gb)):
        path = out / (c.name + ".rbxmx")
        J.write_rbxmx(c, b, path)
        measures, problems = C.validate(c, b)
        errors[c.name] = {"validate": measures, "problems": problems, "rigidity": R.check_clip(str(path))}
    strip(f, fb, [0, 0.12, 0.3, 0.5, 0.62, 0.72, 0.85, 0.95, 1.05, 1.12, 1.3, 1.6], out / "strip_fall.png")
    strip(g, gb, [0, 0.5, 1.05, 1.3, 1.55, 1.78, 2.0, 2.25, 2.45, 2.65, 2.85, 3.1, 3.4], out / "strip_getup.png")
    (out / "errors.json").write_text(json.dumps(errors, indent=1, default=float))
    print(json.dumps(errors, indent=1, default=float))


if __name__ == "__main__":
    main_pair() if "pair" in sys.argv[1:] else main()
