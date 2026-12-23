"""Jian clip authoring on the shared R15 template rig (tools/animation/general_zhao/rig.py: same joints, FK, analytic
limb IK and foot frames that baked General Zhao's 59 published clips).

A clip is a list of keys (time, controls, ease). Every control channel interpolates on its own between the keys that set
it (Catmull-Rom through the keys, re-timed by the ending key's ease), so arcs stay round and a key only lists what
changes. Controls, all in HumanoidRootPart space (+X right, +Y up, -Z forward):
    pel / pelR   LowerTorso offset (studs) and rotation (CFrame.Angles degrees) on the Root joint - cosmetic only
    chest, neck  Waist and Neck rotations; the head also stabilises toward `look` by `lookW`
    grip         the sword fist: the point of the blade axis level with the hand centre
    dir, edge    blade direction (hand -Z) and the edge side it turns toward (hand +Y); a jian is double edged
    relb         right elbow pole
    lh, lfing, lpalm, lelb   free left hand: centre, finger direction (hand -Y), palm side (hand -X), elbow pole
    lf, rf       feet (x, z, lift, yaw, pitch); lknee, rknee their knee poles
The jian is CharacterService's WEAPON_VISUALS.Jian: 4.2 studs welded to RightHand, hand-local axis (0, -0.158, z) from
the pommel at z = +0.48 to the tip at z = -3.8, edges along hand +/-Y. Animation never moves that weld.
"""
import json
import math
import subprocess
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent / "general_zhao"))
import rig  # noqa: E402
from rig import unit  # noqa: E402

FPS = 60
BLADE_Y = -0.158                     # blade axis below the hand centre (half the R15 hand height)
POMMEL_Z, GUARD_Z, TIP_Z = 0.48, -0.4, -3.8
HAND_UP = np.array([0, 0.1316, 0])   # wrist joint from the hand centre (RightWrist Attachment1)
ARM_REACH = 0.774 + 0.807 + 0.1316   # shoulder -> hand centre at full extension

EASE = {
    "linear": lambda t: t,
    "in": lambda t: t * t * t,
    "out": lambda t: 1 - (1 - t) ** 3,
    "inout": lambda t: t * t * (3 - 2 * t),
    "snap": lambda t: 2 * t * t - t ** 3,          # rest to moving: explodes and arrives travelling
    "whip": lambda t: 1.5 * t * t - 0.5 * t ** 3,
    "settle": lambda t: 1 - (1 - t) ** 2,
    "in2": lambda t: t * t,
    "step": lambda t: 1.0 if t >= 1 else 0.0,
}

READY = {
    # Ready stance: sword-side foot forward, body bladed a quarter turn, blade level at the opponent's throat,
    # left hand in sword-fingers by the right forearm.
    "pel": (0.05, -0.32, 0.05), "pelR": (0, 24, 0), "chest": (4, -12, 0), "neck": (0, 0, 0),
    "look": (0, 1.4, -30), "lookW": 0.9,
    "grip": (0.42, -0.62, -1.05), "dir": (-0.18, 0.32, -1), "edge": (0, 1, 0.2), "relb": (1, -1, 0.4),
    "lh": (-0.05, -0.25, -0.95), "lfing": (0.25, 0.55, -1), "lpalm": (1, -0.2, 0), "lelb": (-1, -1, 0.3),
    "lf": (-0.75, 0.6, 0, 40, 0), "rf": (0.45, -0.6, 0, -8, 0), "lknee": (-0.3, 0, -1), "rknee": (0.1, 0, -1),
}
VECTOR = {"pel", "look", "grip", "relb", "lh", "lelb", "lknee", "rknee"}
EULER = {"pelR", "chest", "neck"}
SCALAR = {"lookW"}
DIRECTION = {"dir", "edge", "lfing", "lpalm"}
FEET = {"lf", "rf"}


def pose(**over):
    out = dict(READY)
    out.update(over)
    return out


def timing():
    """The Jian's authoritative timing from the built WeaponSchema (1.4x tempo, 60 Hz), so clips cannot drift from
    the move data."""
    luau = ROOT / "work/bin/luau" / ("luau.exe" if sys.platform == "win32" else "luau")
    out = subprocess.run([str(luau), str(HERE / "timing.luau")], capture_output=True, text=True, cwd=str(HERE), check=True)
    return json.loads(out.stdout.strip().splitlines()[-1])


class Clip:
    def __init__(self, name, length, keys, loop=False, priority="Action", contacts=(), move=None, kind="",
                 active=None, notes="", mask=None, feet_free=(), slot=""):
        self.name, self.length, self.loop, self.priority = name, float(length), loop, priority
        self.keys = sorted(((float(t), c, e) for t, c, e in keys), key=lambda k: k[0])
        self.contacts = [float(c) for c in contacts]
        self.move, self.kind, self.active, self.notes = move, kind, active, notes
        self.mask = None if mask is None else set(mask)
        self.slot = slot  # AnimationCatalog slot name the clip fills, e.g. "Jian.Light1"  # keyed parts; the rest are Weight-0 containers
        self.feet_free = [tuple(w) for w in feet_free]  # windows where a foot may leave the ground or slide (dodges)
        self.base = dict(READY)
        self.natural = False  # True: elbows and grip roll are chosen by natural_arms, not taken from the poles as drawn
        self.dual = False     # True: a blade in each hand, so the left rolls about its own blade and keeps its aim
        self.haft = False     # True: both hands on one weapon, whose shaft runs through them
        self.pivot = BLADE_Y  # height of the blade's line in the right hand: what a roll turns about
        self.fist = False     # True: the right hand is empty, so a roll turns it about its knuckles
        self.reach = (0.774 + 0.807) * 0.995, 1.55  # most a right wrist and a free left hand are asked to go from the shoulder
        self.steel = GUARD_Z, TIP_Z  # the blade along hand Z, kept off the arm that holds it
        self.joins = []       # (time, () -> local pose) a string hands over to or from: the arms are chosen to meet it

    def frames(self):
        n = int(round(self.length * FPS))
        return [i / FPS for i in range(n + 1)]

    def channel(self, name, t):
        keyed = [(kt, c[name], e) for kt, c, e in self.keys if name in c]
        if not keyed:
            return self.base[name]
        if self.loop and keyed[-1][0] < self.length - 1e-6:
            keyed = keyed + [(self.length, keyed[0][1], keyed[0][2])]
        if t <= keyed[0][0]:
            return keyed[0][1]
        if t >= keyed[-1][0]:
            return keyed[-1][1]
        vals = [np.asarray(k[1], float) for k in keyed]
        for i in range(len(keyed) - 1):
            t0, t1 = keyed[i][0], keyed[i + 1][0]
            if t <= t1:
                u = EASE[keyed[i + 1][2]]((t - t0) / (t1 - t0) if t1 > t0 else 1.0)
                p1, p2 = vals[i], vals[i + 1]
                if np.allclose(p1, p2, atol=1e-6):
                    out = p1
                else:
                    p0 = vals[i - 1] if i > 0 else (vals[-2] if self.loop else p1)
                    p3 = vals[i + 2] if i + 2 < len(vals) else (vals[1] if self.loop else p2)
                    m1 = np.zeros_like(p1) if np.allclose(p0, p1, atol=1e-6) else (p2 - p0) * 0.5
                    m2 = np.zeros_like(p2) if np.allclose(p2, p3, atol=1e-6) else (p3 - p1) * 0.5
                    u2, u3 = u * u, u * u * u
                    out = (2 * u3 - 3 * u2 + 1) * p1 + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * p2 + (u3 - u2) * m2
                    if name in FEET:  # a travelling foot lifts in an arc rather than skating
                        dist = float(np.linalg.norm(p2[:2] - p1[:2]))
                        out = out.copy()
                        out[2] = max(out[2], min(0.45, dist * 0.35) * math.sin(math.pi * u) if dist > 0.08 else 0)
                return unit(out) if name in DIRECTION else out
        return keyed[-1][1]

    def controls(self, t):
        return {name: self.channel(name, t) for name in self.base}

    # ------------------------------------------------------------------------------------------------ solve
    def solve(self, c):
        local = {"LowerTorso": rig.frame(rig.euler(c["pelR"]), c["pel"]), "UpperTorso": rig.frame(rig.euler(c["chest"]))}
        world = rig.fk(local)
        head_pos = rig.joint_world(world, "Head")
        fwd = unit(np.asarray(c["look"], float) - head_pos)
        Rchest = world["UpperTorso"][:3, :3]
        Rlook = rig.align(np.array([0, 0, -1.0]), np.array([0, 1.0, 0]), fwd, Rchest[:, 1])
        q = rig.slerp(rig.quat(np.eye(3)), rig.quat(Rchest.T @ Rlook), float(c["lookW"]))
        local["Head"] = rig.frame(rig.mat(q) @ rig.euler(c["neck"]))
        world = rig.fk(local)
        diag = {}
        self.arms(c, local, world, diag)
        for side, key, pole in (("Left", "lf", "lknee"), ("Right", "rf", "rknee")):
            x, z, lift, yaw, pitch = c[key]
            RF, pF = rig.foot_frame(x, z, lift, yaw, pitch)
            diag[side.lower() + "_leg_excess"] = rig.solve_limb(world, local, side + "UpperLeg", side + "LowerLeg",
                                                                side + "Foot", RF, pF, rig.ry(yaw) @ np.asarray(c[pole], float), 1)
        world = rig.fk(local)
        return local, world, diag

    def arms(self, c, local, world, diag):
        """Both arms onto a body already placed: writes their joints into `local` and `world`, their shortfalls into `diag`."""
        # right arm: the hand frame carries the blade; overreach pulls the fist in along the arm, never the blade off
        d = unit(np.asarray(c["dir"], float))
        RH, _ = rig.hand_frame((0, 0, 0), d, 0, np.asarray(c["edge"], float))
        grip = np.asarray(c["grip"], float)
        pH = grip - RH @ np.array([0, BLADE_Y, 0])
        S = rig.joint_world(world, "RightUpperArm")
        W = pH + RH @ HAND_UP
        over = float(np.linalg.norm(W - S)) - self.reach[0]
        diag["right_pull"] = max(0.0, over)
        if over > 0:
            pH = pH - unit(W - S) * over
        diag["right_excess"] = rig.solve_limb(world, local, "RightUpperArm", "RightLowerArm", "RightHand", RH, pH,
                                              np.asarray(c["relb"], float), -1)
        # left arm: free hand, fingers (hand -Y) along lfing, palm (hand -X) toward lpalm
        fing = unit(np.asarray(c["lfing"], float))
        RL = rig.align(np.array([0, -1.0, 0]), np.array([-1.0, 0, 0]), fing, np.asarray(c["lpalm"], float))
        diag["left_excess"] = rig.solve_limb(world, local, "LeftUpperArm", "LeftLowerArm", "LeftHand", RL,
                                             np.asarray(c["lh"], float), np.asarray(c["lelb"], float), -1)

    def pose_at(self, t):
        if not hasattr(self, "_baked"):
            self._baked = self.bake()
        return self._baked[int(round(t * FPS))][1]

    def bake(self):
        out = []
        turns = natural_arms(self) if self.natural else None
        for i, t in enumerate(self.frames()):
            c = self.controls(t)
            if turns is not None:
                c = turn_arms(c, *turns[i], clip=self)
                c = c if self.dual else loose_wrists(self, c)
            local, world, diag = self.solve(c)
            out.append((t, local, world, diag, c))
        return out


# ------------------------------------------------------------------------------------------------ natural arms
SWIVEL = np.arange(-120, 121, 24)   # degrees the elbow may turn about the shoulder-to-hand line, from its drawn pole
ROLL = np.arange(-180, 180, 30)     # degrees the hand may roll about the blade (right) or the knuckle line (left, fists)
LIMITS = {"UpperArm": (130, 75), "LowerArm": (150, 75), "Hand": (65, 35)}  # comfortable (bend, twist) from the hanging arm


def bend_twist(R):
    """Degrees a joint bends its bone (local Y) and twists it about its own length."""
    bend = math.degrees(math.acos(float(np.clip(R[1, 1], -1, 1))))
    q = rig.quat(R)
    return bend, (math.degrees(2 * math.atan2(q[2], q[0])) + 180) % 360 - 180


def _about(axis, degrees_, v):
    a, v, t = unit(np.asarray(axis, float)), np.asarray(v, float), math.radians(degrees_)
    return v * math.cos(t) + np.cross(a, v) * math.sin(t) + a * np.dot(a, v) * (1 - math.cos(t))


def turn_arms(c, right, left, clip, body=None):
    c = dict(c)
    body = body or rig.fk({"LowerTorso": rig.frame(rig.euler(c["pelR"]), c["pel"]), "UpperTorso": rig.frame(rig.euler(c["chest"]))})
    c["relb"] = tuple(_about(np.asarray(c["grip"], float) - rig.joint_world(body, "RightUpperArm"), right[0], c["relb"]))
    c["lelb"] = tuple(_about(np.asarray(c["lh"], float) - rig.joint_world(body, "LeftUpperArm"), left[0], c["lelb"]))
    if clip.fist:                   # a fist rolls about its knuckles, so its thumb side turns and its aim does not
        c["dir"] = tuple(_about(c["edge"], right[1], np.asarray(c["dir"], float) - np.asarray(c["edge"], float) * np.dot(c["dir"], c["edge"]) / np.dot(c["edge"], c["edge"])))
    else:
        old, c["edge"] = unit(np.asarray(c["edge"], float)), tuple(unit(_about(c["dir"], right[1], c["edge"])))
        c["grip"] = tuple(np.asarray(c["grip"], float) + (clip.pivot - BLADE_Y) * (old - np.asarray(c["edge"])))
    if clip.dual:
        blade = np.cross(c["lfing"], c["lpalm"])
        c["lfing"], c["lpalm"] = tuple(_about(blade, left[1], c["lfing"])), tuple(_about(blade, left[1], c["lpalm"]))
    else:
        c["lpalm"] = tuple(_about(c["lfing"], left[1], c["lpalm"]))
    shoulder = rig.joint_world(body, "LeftUpperArm")  # the free hand asks for no more than the arm has
    out = np.asarray(c["lh"], float) - shoulder
    c["lh"] = tuple(shoulder + out * min(1.0, clip.reach[1] / float(np.linalg.norm(out))))
    return c


def _held(R, most=75.0):
    angle = rig.angle_of(R)
    return R if angle <= most else rig.mat(rig.slerp(rig.quat(np.eye(3)), rig.quat(R), most / angle))


def loose_wrists(clip, c, most=75.0):
    """An empty hand follows its forearm: past `most` degrees from it, the hand gives way and keeps only its place."""
    for _ in range(6):
        local, world, _ = clip.solve(c)
        c, bent = dict(c), False
        for side in ("Left", "Right") if clip.fist else ("Left",):
            R = local[side + "Hand"][:3, :3]
            angle = rig.angle_of(R)
            if angle <= most + 1:
                continue
            bent = True
            H = world[side + "LowerArm"][:3, :3] @ _held(R, most)
            if side == "Left":
                c["lfing"], c["lpalm"] = tuple(-H[:, 1]), tuple(-H[:, 0])
            else:
                hand = np.asarray(c["grip"], float) - BLADE_Y * unit(np.asarray(c["edge"], float))
                c["dir"], c["edge"], c["grip"] = tuple(-H[:, 2]), tuple(H[:, 1]), tuple(hand + BLADE_Y * H[:, 1])
        if not bent:
            break
    return c


def natural_arms(clip):
    """Per frame ((right swivel, roll), (left swivel, roll)): the turns that keep shoulder, forearm and wrist inside what an
    arm can do. The hand's place and the blade's line never move. Neighbouring frames are chosen together by how far each joint
    really turns between them, so an elbow travels and never flips: the game blends between frames, and a flip there throws
    the hand and the blade off their line. A coarse search over every turn, then a fine one around what it chose."""
    frames = [clip.controls(t) for t in clip.frames()]
    coarse = np.array([(a, b) for a in SWIVEL for b in ROLL], float)
    chosen = _choose(clip, frames, {side: [coarse] * len(frames) for side in ("Right", "Left")})
    for swivel, roll in ((8, 10), (3, 4)):
        near = np.array([(a * swivel, b * roll) for a in (-1, 0, 1) for b in (-1, 0, 1)], float)
        chosen = _choose(clip, frames, {side: [near + c for c in turns] for side, turns in chosen.items()})
    return list(zip(chosen["Right"], chosen["Left"]))


def _inside(world, side):
    """Studs the forearm sinks into the chest or the head."""
    fore, deepest = world[side + "LowerArm"], 0.0
    for part in ("UpperTorso", "Head"):
        half, box = np.asarray(rig.SIZES[part], float) / 2, world[part]
        for y in (0.4, 0.0, -0.4):
            p = box[:3, :3].T @ (fore[:3, 3] + fore[:3, 1] * y - box[:3, 3])
            deepest = max(deepest, float((half - np.abs(p)).min()))
    return deepest


def _cuts_itself(clip, world, side):
    """Studs a blade sinks into the arm that holds it."""
    if clip.fist or (side == "Left" and not clip.dual) or clip.haft:
        return 0.0
    a, b = ((world[side + "Hand"] @ np.array([0, clip.pivot, z, 1.0]))[:3] for z in clip.steel)
    return max(0.0, *(-rig.segment_obb_distance(world, side + part, a, b, inflate=0.0) for part in ("UpperArm", "LowerArm")))


def _turning(turn):
    return ((turn / 45) ** 2 + (np.maximum(0, turn - 50) / 8) ** 2)


def _choose(clip, frames, options):
    parts = tuple(LIMITS)
    cost, quats = {"Right": [], "Left": []}, {"Right": [], "Left": []}
    joins = {int(round(t * FPS)): get() for t, get in clip.joins}
    for i, c in enumerate(frames):
        rows = {side: ([], []) for side in options}
        still, placed, _ = clip.solve(c)  # the body under the arms is the same for every turn
        for right, left in zip(options["Right"][i], options["Left"][i]):
            local, world, diag = dict(still), dict(placed), {}
            clip.arms(turn_arms(c, right, left, clip, placed), local, world, diag)
            for side, option in (("Right", right), ("Left", left)):
                price, qs = 0.2 * (option[0] / 60) ** 2 + (_inside(world, side) / 0.12) ** 2 + (diag[side.lower() + "_excess"] / 0.04) ** 2 + (_cuts_itself(clip, world, side) / 0.08) ** 2, []
                for part in parts:
                    R = local[side + part][:3, :3]
                    if part == "Hand" and not clip.dual and (side == "Left" or clip.fist):  # what loose_wrists will leave
                        R = _held(R)
                    bend, twist = bend_twist(R)
                    price += (max(0, bend - LIMITS[part][0]) / 20) ** 2 + (max(0, abs(twist) - LIMITS[part][1]) / 20) ** 2
                    qs.append(rig.quat(R))
                    if i in joins:
                        price += float(_turning(rig.angle_of(joins[i][side + part][:3, :3].T @ R)))
                rows[side][0].append(price)
                rows[side][1].append(qs)
        for side in rows:
            cost[side].append(np.array(rows[side][0]))
            quats[side].append(np.array(rows[side][1]))
    out = {}
    for side in options:
        best, back = cost[side][0], []
        for i in range(1, len(frames)):
            dots = np.abs(np.einsum("apk,bpk->abp", quats[side][i - 1], quats[side][i]))
            turn = np.degrees(2 * np.arccos(np.clip(dots, 0, 1)))
            via = best[:, None] + _turning(turn).sum(2)
            back.append(via.argmin(0))
            best = via.min(0) + cost[side][i]
        path = [int(best.argmin())]
        for b in reversed(back):
            path.append(int(b[path[-1]]))
        out[side] = [options[side][i][k] for i, k in enumerate(reversed(path))]
    return out


# ---------------------------------------------------------------------------------------------------- geometry
def blade(world):
    """(pommel, guard, tip) world points of the welded jian."""
    H = world["RightHand"]
    return tuple((H @ np.array([0, BLADE_Y, z, 1.0]))[:3] for z in (POMMEL_Z, GUARD_Z, TIP_Z))


BODY = ["Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
        "LeftUpperArm", "LeftLowerArm", "LeftHand", "LeftFoot", "RightFoot"]


def validate(clip, baked):
    """Measured problems: unreachable targets, blade through the body, feet below ground or sliding while planted,
    contact timing/trajectory against the server's StrikeGeometry, hand pops and loop seams."""
    w = {"right_reach": 0.0, "right_pull": 0.0, "left_reach": 0.0, "leg_reach": 0.0, "sole_below_ground": 0.0,
         "planted_slide": 0.0, "blade_in_body": 0.0, "blade_below_ground": 0.0, "hand_jerk": 0.0, "loop_seam_deg": 0.0}
    hits, prev, tips, hands = [], None, [], []
    w["arm_snap_deg"] = 0.0
    if clip.natural:
        arms = [side + part for side in ("Right", "Left") for part in LIMITS]
        w["arm_snap_deg"] = max(rig.angle_of(p[1][q][:3, :3].T @ n[1][q][:3, :3]) for p, n in zip(baked, baked[1:]) for q in arms)
    for t, local, world, diag, c in baked:
        w["right_reach"] = max(w["right_reach"], diag["right_excess"])
        w["right_pull"] = max(w["right_pull"], diag["right_pull"])
        w["left_reach"] = max(w["left_reach"], diag["left_excess"])
        w["leg_reach"] = max(w["leg_reach"], diag["left_leg_excess"], diag["right_leg_excess"])
        soles = {}
        for foot in ("LeftFoot", "RightFoot"):
            pts = rig.obb_points(world, foot)
            low = min(p[1] for p in pts)
            w["sole_below_ground"] = max(w["sole_below_ground"], rig.GROUND - low)
            soles[foot] = (pts, low)
        free = any(a - 1e-6 <= t <= b + 1e-6 for a, b in clip.feet_free)
        if prev and not free:
            for foot, (pts, low) in soles.items():
                pts0, low0 = prev[foot]
                if low - rig.GROUND < 0.01 and low0 - rig.GROUND < 0.01:
                    k = int(np.argmin([p[1] for p in pts]))
                    w["planted_slide"] = max(w["planted_slide"], float(np.linalg.norm((pts[k] - pts0[k])[[0, 2]])) * FPS)
        prev = soles
        pommel, guard, tip = blade(world)
        tips.append(tip)
        hands.append(world["RightHand"][:3, 3].copy())
        w["blade_below_ground"] = max(w["blade_below_ground"], rig.GROUND - tip[1])
        for part in BODY:
            clearance = rig.segment_obb_distance(world, part, guard, tip, inflate=0.0)
            if clearance < -0.03:
                w["blade_in_body"] = max(w["blade_in_body"], -clearance)
                hits.append((round(t, 3), part))
    for k in range(1, len(hands) - 1):
        if any(abs(baked[k][0] - ct) < 0.035 for ct in clip.contacts):
            continue
        a, b, c2 = hands[k - 1], hands[k], hands[k + 1]
        jerk = float(np.linalg.norm(a - 2 * b + c2))
        v0, v1 = b - a, c2 - b
        speed = max(float(np.linalg.norm(v0)), float(np.linalg.norm(v1)))
        # A strike accelerating along its path is not a pop; a kink is: the hand turns sharply between frames.
        turn = float(np.dot(unit(v0), unit(v1))) if min(np.linalg.norm(v0), np.linalg.norm(v1)) > 0.02 else 1.0
        if jerk >= 0.75 * speed and turn < 0.7:
            w["hand_jerk"] = max(w["hand_jerk"], jerk)
    if clip.loop:
        a, b = baked[0][1], baked[-1][1]
        w["loop_seam_deg"] = max(rig.angle_of(a[p][:3, :3].T @ b[p][:3, :3]) for p in a)
    strike = strike_report(clip, baked, tips)
    w = {k: round(float(v), 4) for k, v in w.items()}
    problems = []
    if w["right_reach"] > 0.03 or w["left_reach"] > 0.05:
        problems.append("arm short of its target (R %.2f, L %.2f)" % (w["right_reach"], w["left_reach"]))
    if w["right_pull"] > 0.25:
        problems.append("sword fist pulled in %.2f (overreach)" % w["right_pull"])
    if w["leg_reach"] > 0.05:
        problems.append("leg short of its foot by %.2f" % w["leg_reach"])
    if w["sole_below_ground"] > 0.06:
        problems.append("foot %.2f below ground" % w["sole_below_ground"])
    if w["planted_slide"] > 0.6:
        problems.append("planted foot slides %.2f studs/s" % w["planted_slide"])
    if w["blade_in_body"] > 0:
        problems.append("blade %.2f into the body %s" % (w["blade_in_body"], hits[:4]))
    if w["blade_below_ground"] > 0.05:
        problems.append("blade tip %.2f below ground" % w["blade_below_ground"])
    if w["arm_snap_deg"] > 85:
        problems.append("an arm joint turns %.0f degrees in one frame" % w["arm_snap_deg"])
    if w["hand_jerk"] > 0.3:
        problems.append("hand pops %.2f" % w["hand_jerk"])
    if clip.loop and w["loop_seam_deg"] > 1.0:
        problems.append("loop seam %.1f deg" % w["loop_seam_deg"])
    problems += strike.pop("problems")
    w["strike"] = strike
    return w, problems


def strike_report(clip, baked, tips):
    """Checks the blade against the server's swept shape (StrikeGeometry.segment) during the authoritative active
    window: thrusts travel forward along the facing, slashes sweep left to right through the arc's centre line."""
    if not clip.move or clip.active is None:
        return {"problems": []}
    start, length, arc, reach = clip.active
    times = [b[0] for b in baked]
    i0 = int(np.argmin([abs(t - start) for t in times]))
    i1 = int(np.argmin([abs(t - (start + length)) for t in times]))
    a, b = tips[i0], tips[i1]
    out = {"tip_start": [round(float(x), 2) for x in a], "tip_end": [round(float(x), 2) for x in b], "problems": []}
    yaw = lambda p: math.degrees(math.atan2(p[0], -p[2]))  # +right of the facing
    if arc > 40:
        out["sweep_deg"] = round(yaw(b) - yaw(a), 1)
        if yaw(b) - yaw(a) < min(30, arc * 0.4):
            out["problems"].append("slash does not sweep left to right through the active frames (%.0f deg)" % (yaw(b) - yaw(a)))
        mid = tips[(i0 + i1) // 2]
        if abs(yaw(mid)) > arc * 0.5:
            out["problems"].append("slash midpoint %.0f deg off the facing" % yaw(mid))
    else:
        out["advance"] = round(float(a[2] - b[2]), 2)
        best = max(tips[i0:i1 + 1], key=lambda p: -p[2])
        if abs(yaw(best)) > 20:
            out["problems"].append("thrust lands %.0f deg off the facing" % yaw(best))
        if -best[2] < 4.0:
            out["problems"].append("thrust tip only %.1f studs forward at contact" % -best[2])
    reach_tip = max(float(np.linalg.norm(t[[0, 2]])) for t in tips[i0:i1 + 1])
    out["tip_reach"] = round(reach_tip, 2)
    return out


ARMS = {"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand"}
UPPER = ARMS | {"UpperTorso", "Head"}


def pose_xml(part, local, mask, indent):
    """export.py's Pose writer plus a mask: a part outside it is written with Weight 0, which Roblox treats as an
    unkeyed container (measured in Studio: a Weight-0 LowerTorso leaves the Core walk's Root transform intact)."""
    import export as zx
    pad = "\t" * indent
    M = local.get(part, np.eye(4))
    weight = 1 if mask is None or part in mask else 0
    kids = "".join(pose_xml(k, local, mask, indent + 1) for k in zx.CHILDREN.get(part, []))
    return ('%s<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>'
            '<CoordinateFrame name="CFrame">%s</CoordinateFrame><float name="Weight">%d</float>'
            '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>\n%s%s</Item>\n'
            % (pad, zx.ref(), part, zx.cframe(M) if part != "HumanoidRootPart" else zx.cframe(np.eye(4)), weight, kids, pad))


def write_rbxmx(clip, baked, path, keep_times=()):
    """KeyframeSequence in the format the Zhao clips were published with (export.py's writer), masked if the clip is."""
    import export as zx  # tools/animation/general_zhao/export.py
    zx._ref[0] = 0
    idx = zx.decimate([(b[0], b[1]) for b in baked], list(clip.contacts) + list(keep_times))
    body = "".join('\t<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                   '<float name="Time">%.6f</float></Properties>\n%s\t</Item>\n'
                   % (zx.ref(), baked[i][0], pose_xml("HumanoidRootPart", baked[i][1], clip.mask, 2)) for i in idx)
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
           '<Item class="KeyframeSequence" referent="%s"><Properties><string name="Name">%s</string>'
           '<bool name="Loop">%s</bool><token name="Priority">%d</token><float name="AuthoredHipHeight">2.192423</float>'
           '</Properties>\n%s</Item>\n</roblox>\n' % (zx.ref(), clip.name, "true" if clip.loop else "false",
                                                    zx.PRIORITY[clip.priority], body))
    path.write_text(xml)
    return len(idx)


def frames_json(clip, baked, path):
    frames = [{"t": round(t, 4), "parts": {p: [round(float(x), 5) for x in M.ravel()] for p, M in world.items()}}
              for t, local, world, diag, c in baked]
    path.write_text(json.dumps({"name": clip.name, "length": clip.length, "contacts": clip.contacts, "frames": frames,
                                "blade": {"y": BLADE_Y, "pommel": POMMEL_Z, "guard": GUARD_Z, "tip": TIP_Z}}))
