"""Grave-Robber Digger: the camp's idle dig loop, on the opening cast's R15 template rig (castlib).

python tools/animation/grave_robbers/dig_clip.py   ->  assets/animations/grave_robbers/GraveRobberDigger_Dig.rbxmx

One bite per loop, read left to right: set over the grave, lift the spade (anticipation, the chest rising),
drive it in (the bite: a "Dig" KeyframeMarker whose value names the held blade part, so Footsteps.dig plays the
earth there), lever back, lift the load, toss it to the right, settle, breathe. Feet stay planted the whole loop;
arms and legs move only by joint rotation (castlib's solver), the pelvis is the one part that translates.
The spade itself is a server prop welded to the right hand (GraveRobberCamp.DigSpade); SPADE_GRIP below is where
the left hand rides on it at the bite, printed so the weld and the clip agree.
"""
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "opening_cast"))
import castlib as C  # noqa: E402
from castlib import Clip, pose  # noqa: E402
import numpy as np  # noqa: E402

BLADE_PART = "SpadeBlade"  # GraveRobberCamp.DigSpade's blade part: the marker's value
LENGTH = 3.0
BITE = 0.85
FEET = {"lf": (-0.55, -0.35, 0, -12, 0), "rf": (0.55, 0.45, 0, 24, 0)}  # wide, right foot back, both planted
LOOK = {"look": (0.1, -3.0, -4.0), "lookW": 0.7}
ELBOWS = {"relb": (0.6, -1, 0.6), "lelb": (-0.5, -1, 0.3)}


def key(pel, chest, rh, lh):
    return pose(pel=pel, pelR=(0, -8, 0), chest=chest, neck=(6, 0, 0), rh=rh, lh=lh, **FEET, **LOOK, **ELBOWS)


# A stock R15 body: the hand targets are the hand parts' centres (the digger wears no lean cast mesh).
BODY = C.Body("Digger", C.REST["RightHand"][:3, 3], C.REST["LeftHand"][:3, 3])


def dig(lh_on_haft=None, right=None):
    """The loop's keys; `lh_on_haft` (key time -> root-space point) puts the left hand on the spade's haft and
    `right` (key time -> (relb, rflex)) turns the right wrist so the haft points at it."""
    keys = [
        (0.00, key((0, -0.25, 0.00), (-12, 8, 0), (0.25, -0.15, -0.75), (0.05, 0.55, -0.45)), "inout"),   # set over the pit
        (0.55, key((0, -0.04, 0.04), (4, 10, 0), (0.25, 0.66, -0.48), (0.05, 1.10, -0.30)), "inout"),      # lift high, chest up: anticipation
        (0.70, key((0, -0.31, -0.02), (-14, 7, 0), (0.235, -0.30, -0.79), (0.05, 0.35, -0.60)), "in"),     # mid-drive: the hands stay on the haft
        (BITE, key((0, -0.58, -0.08), (-32, 4, 0), (0.22, -1.25, -1.10), (0.05, -0.40, -0.90)), "in"),     # drive the hips down: the bite
        (1.15, key((0, -0.50, 0.06), (-14, 4, 0), (0.30, -0.95, -0.40), (0.10, 0.05, -0.15)), "inout"),    # pry: haft pulled back to the hip
        (1.235, key((0, -0.45, 0.045), (-13.5, 0.5, 0), (0.3375, -0.70, -0.5125), (0.075, 0.0675, -0.1625)), "inout"),  # out of the pry
        (1.32, key((0, -0.40, 0.03), (-13, -3, 0), (0.375, -0.45, -0.625), (0.05, 0.085, -0.175)), "inout"), # mid-lift: the hands stay on the haft
        (1.50, key((0, -0.30, 0.00), (-12, -10, 0), (0.45, 0.05, -0.85), (0.00, 0.12, -0.20)), "inout"),    # level the haft: loaded blade at the waist
        (1.68, key((0, -0.26, 0.01), (-9, -32, 0), (0.75, 0.22, -0.60), (0.22, 0.28, -0.15)), "inout"),    # mid-swing into the toss
        (1.85, key((0, -0.22, 0.02), (-4, -55, 0), (1.00, 0.40, -0.30), (0.45, 0.45, -0.05)), "out"),      # shoulders round, arms past the right hip: toss
        (2.25, key((0, -0.24, 0.00), (-8, -30, 0), (0.80, 0.20, -0.45), (0.35, 0.35, -0.20)), "inout"),    # follow-through slows, blade still out
        (2.45, key((0, -0.24, 0.00), (-9, -12, 0), (0.53, 0.04, -0.595), (0.205, 0.455, -0.33)), "inout"),  # mid-return
        (2.65, key((0, -0.24, 0.00), (-10, 6, 0), (0.26, -0.12, -0.74), (0.06, 0.56, -0.46)), "inout"),    # settle into the next wind-up
    ]
    if lh_on_haft:
        keys = [(t, dict(c, lh=tuple(lh_on_haft[t])), e) for t, c, e in keys]
    if right:
        keys = [(t, dict(c, relb=tuple(right[t][0]), rflex=float(right[t][1])), e) for t, c, e in keys]
    return Clip("GraveRobberDigger_Dig", LENGTH, keys, loop=True, priority="Idle", slot="GraveRobberDigger.Dig",
                body=BODY, notes="Idle dig at the graves: one bite per loop, Dig marker at the bite.")


def world_at(clip, t):
    return clip.solve({name: clip.channel(name, t) for name in clip.base})[1]


def haft_point(world, grip):
    """The left hand's spot on the haft: `grip` (RightHand space) carried by the right hand, in root space."""
    return (world["RightHand"] @ np.append(grip, 1))[:3]


def markers_xml(xml, times, value):
    """Add a KeyframeMarker named Dig to the keyframe at each time (as baize_export writes Footfall)."""
    out = xml
    for t in times:
        tag = '<float name="Time">%.6f</float></Properties>\n' % t
        assert out.count(tag) == 1, ("no keyframe at", t)
        item = ('\t\t<Item class="KeyframeMarker" referent="RBXDIG%d"><Properties><string name="Name">Dig</string>'
                '<string name="Value">%s</string></Properties></Item>\n' % (int(t * 1000), value))
        out = out.replace(tag, tag + item)
    return out


def main():
    first = dig()
    hand = world_at(first, BITE)["RightHand"]
    grip = hand[:3, :3].T @ (world_at(first, BITE)["LeftHand"][:3, 3] - hand[:3, 3])
    grip = grip / np.linalg.norm(grip) * GRIP_SPAN  # hands a forearm apart on the haft, not bunched
    # The spade rides the right hand rigidly: per key, turn the right elbow and wrist so the haft points at the
    # authored left hand, then put the left hand on the haft.
    right = {t: fit_right(first, t, c["lh"], grip) for t, c, _ in first.keys}
    turned = dig(right=right)
    clip = dig({t: haft_point(world_at(turned, t), grip) for t, _, _ in first.keys}, right)
    baked = clip.bake()
    stats, problems = C.validate(clip, baked)
    print("stats", stats)
    assert not problems, problems
    drift = max(float(np.linalg.norm(b[2]["LeftHand"][:3, 3] - haft_point(b[2], grip))) for b in baked)
    assert drift < 0.15, ("left hand leaves the haft by", drift)
    times = [min((b[0] for b in baked), key=lambda t: abs(t - BITE))]
    out = C.ROOT / "assets/animations/grave_robbers"
    out.mkdir(parents=True, exist_ok=True)
    path = out / (clip.name + ".rbxmx")
    C.J.write_rbxmx(clip, baked, path, keep_times=times)
    path.write_text(markers_xml(path.read_text(), times, BLADE_PART))
    # Frames for dig_strip.py (and preview_blender.py, filed under "monk").
    clip.contacts = times
    C.frames_json(clip, baked, C.ROOT / "work/opening_cast_bake/monk" / (clip.name + ".json"))
    spade = spade_parts(grip)
    tips = [float((b[2]["RightHand"] @ np.append(spade["tip"], 1))[1] - C.rig.GROUND) for b in baked]
    bite_depth = tips[[b[0] for b in baked].index(times[0])]
    print("OK", path.relative_to(C.ROOT), "bite", times, "grip", grip.round(4).tolist(), "left hand drift %.3f" % drift,
          "blade tip above ground: bite %.2f, loop min %.2f max %.2f" % (bite_depth, min(tips), max(tips)))
    (C.ROOT / "work/expansion/m103").mkdir(parents=True, exist_ok=True)
    (C.ROOT / "work/expansion/m103/dig_spade.json").write_text(json.dumps({k: np.asarray(v).round(4).tolist() for k, v in spade.items()}))


def fit_right(clip, t, want, grip):
    """The right elbow pole and wrist flex at key `t` that carry the haft's grip point nearest `want`."""
    c0 = {name: clip.channel(name, t) for name in clip.base}
    best = None
    for yaw in range(0, 360, 30):
        for drop in (-1.0, -0.5, 0.0):
            pole = (math.cos(math.radians(yaw)), drop, math.sin(math.radians(yaw)))
            for flex in range(-40, 41, 10):
                world = clip.solve(dict(c0, relb=pole, rflex=float(flex)))[1]
                miss = float(np.linalg.norm(haft_point(world, grip) - np.asarray(want, float)))
                if best is None or miss < best[0]:
                    best = (miss, pole, flex)
    print("key %.2f: haft misses the left hand's mark by %.2f" % (t, best[0]))
    return best[1], best[2]


def spade_parts(grip):
    """The spade in RightHand space: the haft runs from the right hand through the left hand, the
    blade beyond the right hand. Returned as centre points, the haft axis, the blade's broad axis and the tip."""
    d = grip / np.linalg.norm(grip)
    across = np.cross(d, [1.0, 0.0, 0.0])
    across /= np.linalg.norm(across)
    return {"axis": d, "across": across, "haft_from": -d * HAFT_BELOW, "haft_to": d * HAFT_ABOVE,
            "blade_centre": -d * (HAFT_BELOW + BLADE_LEN / 2), "tip": -d * (HAFT_BELOW + BLADE_LEN)}


HAFT_BELOW, HAFT_ABOVE, BLADE_LEN = 1.85, 2.0, 0.75
GRIP_SPAN = 1.2  # the left hand this far up the haft from the right  # studs along the haft from the right hand


if __name__ == "__main__":
    main()
