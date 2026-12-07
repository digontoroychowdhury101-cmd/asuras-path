"""Author three original loops in the family KeyframeSequence format.

Positive X pitch moves a hanging limb toward -Z in the authored neutral frame.
The contact model uses nominal joint spacing; check C0/C1 on the target rigs.
"""

from itertools import count
import math
from pathlib import Path
import xml.etree.ElementTree as ET

import numpy as np


ROOT = Path(__file__).resolve().parents[3]
TEMPLATE = ROOT / "assets/animations/families/Catalyst_Idle.rbxmx"
OUT = ROOT / "work/reference_anim/out"
PROBE_ROOTS = {"HumanoidRootPart", "LowerTorso", "Torso", "root", "Root", "RootPart"}
TRANSLATABLE_POSES = PROBE_ROOTS | {"Glaive"}
COMPONENTS = tuple("XYZ") + tuple(f"R{row}{column}" for row in range(3) for column in range(3))
R6_TREE = (("HumanoidRootPart", (("Torso", tuple((name, ()) for name in
            ("Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg"))),)),)

STEP = 1.35  # Ground travel per step in the nominal in-place contact model, in studs.
THIGH, SHIN = 0.86, 0.86
R15_HIP = THIGH + SHIN
R6_LEG, R6_HALF_DEPTH = 2.0, 0.50
DOWN = np.array([0.0, -1.0, 0.0])
ZERO = np.zeros(3)
IDENTITY = np.eye(3)

# Walk_Loop pairs 27.653 degrees of shoulder swing with a 0.338 elbow ratio.
# One fifth of a cycle separates the source peaks. Keep a smaller, late arm accent.
ARM_RANGE = 26.0
ELBOW_RANGE = ARM_RANGE * 0.338
ARM_PEAK = 0.055  # The nominal thigh leads its opposite arm by about 0.20 cycles.
# Walk_Loop has a 0.053-unit bob, with the rise after the early weight dip.
WALK_BOB = ((0.0, -0.010), (0.14, -0.032), (0.58, 0.035), (1.0, -0.010))


def rx(angle):
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(angle):
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rz(angle):
    c, s = math.cos(angle), math.sin(angle)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def smooth(value):
    return value * value * (3 - 2 * value)


def curve(knots, t):
    for (start, a), (end, b) in zip(knots, knots[1:]):
        if start <= t <= end:
            return a + (b - a) * smooth((t - start) / (end - start))
    raise ValueError(f"Phase outside curve: {t}")


def leg_angles(hip_to_ankle):
    x, y, z = hip_to_ankle
    distance_squared = float(hip_to_ankle @ hip_to_ankle)
    cosine = (distance_squared - THIGH**2 - SHIN**2) / (2 * THIGH * SHIN)
    if not -1 <= cosine <= 1:
        raise ValueError("Authored ankle is outside the nominal leg reach")
    flex = math.acos(cosine)
    pitch = math.atan2(-z, math.hypot(x, y))
    correction = math.atan2(SHIN * math.sin(flex), THIGH + SHIN * math.cos(flex))
    return rz(math.atan2(x, -y)) @ rx(pitch + correction), rx(-flex)


def r15_leg(rotations, side, hip, pelvis, ankle, foot_pitch):
    sign = -1 if side == "Left" else 1
    offset = np.array([sign * 0.48, 0.0, 0.0])
    thigh, shin = leg_angles(ankle - hip - pelvis @ offset)
    rotations[side + "UpperLeg"] = pelvis.T @ thigh
    rotations[side + "LowerLeg"] = shin
    rotations[side + "Foot"] = (thigh @ shin).T @ rx(foot_pitch)


def idle(phase):
    # Idle_Loop measures 5.272 degrees of chest pitch and 0.0085 units of bob.
    # This breath crests at 1.7 s, pauses briefly, and spends longer on the exhale.
    breath = curve(((0.0, 0.0), (0.425, 1.0), (0.49, 0.94), (1.0, 0.0)), phase)
    shoulder = curve(((0.0, 0.0), (0.48, 1.0), (0.60, 0.81), (1.0, 0.0)), phase)
    hip = np.array([0.0, 1.692 + 0.012 * breath, 0.0])
    chest = -1.0 - 3.3 * breath
    rotations = {"UpperTorso": rx(math.radians(chest)),
                 "Head": rx(math.radians(-0.8 * chest + 0.5 * shoulder))}
    for side, sign in (("Left", -1), ("Right", 1)):
        rotations[side + "UpperArm"] = (rz(math.radians(sign * (5.0 + 1.1 * shoulder)))
                                        @ rx(math.radians(-2.0 + sign * 0.7 + 1.3 * shoulder)))
        rotations[side + "LowerArm"] = rx(math.radians(7.0 + 1.4 * shoulder))
        r15_leg(rotations, side, hip, IDENTITY, np.array([sign * 0.48, 0.0, 0.0]), 0.0)
    return rotations, {"LowerTorso": hip - [0.0, R15_HIP, 0.0]}


def walk_r15(phase):
    half_step = (phase * 2) % 1
    wave = 2 * math.pi * (phase - 0.06)
    hip = np.array([-0.035 * math.cos(wave), 1.56 + curve(WALK_BOB, half_step), 0.0])
    # Reference waist/pelvis yaw ranges are 10.579/4.000 degrees. Use a restrained
    # counter-turn and leave only a fraction of the turn in the head.
    yaw = math.sin(wave)
    pelvis = ry(math.radians(2.0 * yaw))
    chest = ry(math.radians(-5.1 * yaw)) @ rx(math.radians(2 + 0.9 * math.cos(2 * wave)))
    gaze = ry(math.radians(1.2 * math.sin(wave - 0.25)))
    rotations = {"LowerTorso": pelvis, "UpperTorso": chest, "Head": (pelvis @ chest).T @ gaze}
    for side, sign, offset in (("Left", -1, 0.0), ("Right", 1, 0.5)):
        leg_phase = (phase + offset) % 1
        if leg_phase < 0.5:
            ankle_z = STEP * (2 * leg_phase - 0.5)
            lift, foot = 0.0, 0.0
        else:
            swing = 2 * leg_phase - 1
            crest = math.sin(math.pi * swing)**2
            travel = smooth(swing - 0.08 * crest)
            ankle_z = STEP * (0.5 + swing - 2 * travel)
            # Walk_Loop's knee/upper-leg range ratio is 1.279. Set the swing
            # clearance to give that amount of flexion on the nominal leg.
            lift = 0.40 * crest * (1 + 1.9 * (0.5 - swing))
            foot = math.radians(-12 * math.sin(2 * math.pi * swing) * crest)
        r15_leg(rotations, side, hip, pelvis, np.array([sign * 0.48, lift, ankle_z]), foot)
        arm = math.cos(2 * math.pi * (leg_phase - 0.5 - ARM_PEAK))
        elbow = math.cos(2 * math.pi * (leg_phase - 0.55 - ARM_PEAK))
        rotations[side + "UpperArm"] = rz(math.radians(sign * 5.0)) @ rx(math.radians(3.0 + ARM_RANGE * arm / 2))
        rotations[side + "LowerArm"] = rx(math.radians(11.0 + ELBOW_RANGE * elbow / 2))
        rotations[side + "Hand"] = rx(math.radians(-2.0 * elbow))
    return rotations, {"LowerTorso": hip - [0.0, R15_HIP, 0.0]}


def rocker(plant_phase):
    # A rectangular R6 leg rocks from the fixed heel edge to the fixed toe edge.
    foreaft = STEP * (plant_phase - 0.5)
    edge = R6_HALF_DEPTH if foreaft < 0 else -R6_HALF_DEPTH
    radius = math.hypot(R6_LEG, edge)
    pitch = math.atan2(edge, R6_LEG) - math.asin((foreaft + edge) / radius)
    return pitch, R6_LEG * math.cos(pitch) + edge * math.sin(pitch)


def walk_r6(phase):
    half_step = (2 * phase) % 1
    stance_sign = -1 if phase < 0.5 else 1
    _, supporting_hip = rocker(half_step)
    # Bank onto the planted leg to lift the free hip without shortening its leg.
    roll = -stance_sign * math.radians(8.0) * math.sin(math.pi * half_step)**2
    torso = rz(roll) @ rx(math.radians(1.8 + 1.0 * math.sin(4 * math.pi * phase)))
    offset = np.array([stance_sign * 0.5, 0.0, 0.0])
    hips = np.array([offset[0], supporting_hip, 0.0]) - torso @ offset
    rotations = {"Torso": torso, "Head": torso.T @ rx(math.radians(0.8 * math.sin(2 * math.pi * phase)))}
    swing_limit, _ = rocker(0.0)
    for side, sign, offset in (("Left", -1, 0.0), ("Right", 1, 0.5)):
        leg_phase = (phase + offset) % 1
        if leg_phase < 0.5:
            pitch, _ = rocker(2 * leg_phase)
            leg = rx(pitch)
        else:
            swing = 2 * leg_phase - 1
            pitch = swing_limit * (2 * smooth(swing) - 1)
            leg = rx(pitch)
        rotations[side + " Leg"] = torso.T @ leg
        # The collapsed source arm span is 35.436 degrees. Show the wrist line
        # with a wider shoulder arc because the rig cannot add elbow flexion.
        arc = 16 * math.cos(2 * math.pi * (leg_phase - 0.5 - ARM_PEAK))
        rotations[side + " Arm"] = rz(math.radians(sign * 4.0)) @ rx(math.radians(4 + arc))
    return rotations, {"Torso": hips - [0.0, R6_LEG, 0.0]}


def tree_from(item):
    return tuple((child.findtext("Properties/*[@name='Name']"), tree_from(child))
                 for child in item.findall("Item[@class='Pose']"))


def item(parent, kind, name, ids):
    result = ET.SubElement(parent, "Item", {"class": kind, "referent": f"RBX{next(ids):08X}"})
    properties = ET.SubElement(result, "Properties")
    prop(properties, "string", "Name", name)
    return result, properties


def prop(parent, tag, name, value):
    ET.SubElement(parent, tag, {"name": name}).text = str(value)


def emit_poses(parent, tree, rotations, translations, ids):
    for name, children in tree:
        pose, properties = item(parent, "Pose", name, ids)
        frame = ET.SubElement(properties, "CoordinateFrame", {"name": "CFrame"})
        values = np.r_[translations.get(name, ZERO), rotations.get(name, IDENTITY).ravel()]
        for field, value in zip(COMPONENTS, values):
            ET.SubElement(frame, field).text = f"{0.0 if abs(value) < 5e-10 else value:.9f}"
        prop(properties, "float", "Weight", 1)
        prop(properties, "token", "EasingStyle", 0)
        prop(properties, "token", "EasingDirection", 0)
        emit_poses(pose, children, rotations, translations, ids)


def write_clip(path, duration, count_frames, build_pose, tree, header, defaults):
    root = ET.Element("roblox")
    ids = count(1)
    sequence, properties = item(root, "KeyframeSequence", path.stem, ids)
    for field in defaults:
        properties.append(field)
    for frame in range(count_frames + 1):
        phase = (frame % count_frames) / count_frames
        rotations, translations = build_pose(phase)
        frame_item, properties = item(sequence, "Keyframe", "Keyframe", ids)
        prop(properties, "float", "Time", f"{frame * duration / count_frames:.9f}")
        emit_poses(frame_item, tree, rotations, translations, ids)
    ET.indent(root, space="\t")
    xml = ET.tostring(root, encoding="unicode")
    path.write_text(xml.replace("<roblox>", header, 1) + "\n", encoding="utf-8")


def nominal_contacts(rotations, translations, phase, kind):
    errors, heights = [], []
    if kind == "r6":
        torso = rotations["Torso"]
        hips = translations["Torso"] + [0.0, R6_LEG, 0.0]
        for side, x, offset in (("Left", -0.5, 0.0), ("Right", 0.5, 0.5)):
            p = (phase + offset) % 1
            leg = torso @ rotations[side + " Leg"]
            hip = hips + torso @ [x, 0, 0]
            sole = np.array([[-0.5, 0.5, -0.5, 0.5], [-R6_LEG] * 4,
                             [R6_HALF_DEPTH, R6_HALF_DEPTH, -R6_HALF_DEPTH, -R6_HALF_DEPTH]])
            corners = (leg @ sole).T + hip
            heights.append(float(min(corners[:, 1])))
            if p < 0.5:
                edge_index = 0 if p < 0.25 else 1
                edge_z = (1 - 2 * edge_index) * R6_HALF_DEPTH
                target = [x, 0.0, STEP * (2*p - 0.5) + edge_z]
                edge = corners[2*edge_index:2*edge_index+2].mean(axis=0)
                errors.append(np.linalg.norm(edge - target))
    else:
        pelvis = rotations["LowerTorso"]
        hips = translations["LowerTorso"] + [0.0, R15_HIP, 0.0]
        for side, sign, offset in (("Left", -1, 0.0), ("Right", 1, 0.5)):
            p = (phase + offset) % 1
            x = sign * 0.48
            thigh = pelvis @ rotations[side + "UpperLeg"]
            shin = thigh @ rotations[side + "LowerLeg"]
            ankle = hips + pelvis @ [x, 0, 0] + thigh @ (THIGH * DOWN) + shin @ (SHIN * DOWN)
            foot = shin @ rotations[side + "Foot"]
            sole_offsets = np.array([[0, 0], [0, 0], [0.27, -0.40]])
            heights.append(float(min((foot @ sole_offsets)[1]) + ankle[1]))
            if kind == "idle" or p < 0.5:
                z = 0.0 if kind == "idle" else STEP * (2*p - 0.5)
                errors.append(np.linalg.norm(ankle - [x, 0.0, z]))
                errors.append(np.linalg.norm(foot - IDENTITY))
    return max(errors), min(heights)


def verify(path, kind, allowed, duration_limits):
    sequence = ET.parse(path).find("Item[@class='KeyframeSequence']")
    if sequence is None or sequence.findtext("Properties/bool[@name='Loop']") != "true":
        raise ValueError("Expected a looping KeyframeSequence")
    frames = sequence.findall("Item[@class='Keyframe']")
    times = [float(frame.findtext("Properties/float[@name='Time']")) for frame in frames]
    if (not times or not all(math.isfinite(t) for t in times) or times[0] != 0
            or any(b <= a for a, b in zip(times, times[1:]))
            or not duration_limits[0] <= times[-1] <= duration_limits[1]):
        raise ValueError("Missing time zero, non-increasing times, or implausible duration")
    worst_probe = worst_strict = plant_error = 0.0
    minimum_sole = math.inf
    poses = 0
    first = None
    for time, frame in zip(times, frames):
        rotations, translations = {}, {}
        for pose in frame.findall(".//Item[@class='Pose']"):
            name = pose.findtext("Properties/string[@name='Name']")
            cframe = pose.find("Properties/CoordinateFrame[@name='CFrame']")
            values = [float(cframe.findtext(field)) for field in COMPONENTS]
            translation, matrix = np.array(values[:3]), np.array(values[3:]).reshape(3, 3)
            if not np.isfinite(values).all():
                raise ValueError(f"Nonfinite CFrame on {name}")
            if not (np.allclose(matrix.T @ matrix, IDENTITY, atol=1e-7, rtol=0)
                    and math.isclose(np.linalg.det(matrix), 1.0, abs_tol=1e-7)):
                raise ValueError(f"Non-orthonormal or reflected rotation on {name}")
            distance = np.linalg.norm(translation)
            if name not in PROBE_ROOTS:
                worst_probe = max(worst_probe, distance)
            if name not in TRANSLATABLE_POSES:
                worst_strict = max(worst_strict, distance)
            if name not in allowed and distance != 0:
                raise ValueError(f"Unexpected translation on {name}")
            translations[name], rotations[name] = translation, matrix
            poses += 1
        channels = [node.find("Properties/CoordinateFrame") for node in frame.findall(".//Item[@class='Pose']")]
        values = [[part.text for part in channel] for channel in channels]
        if first is None:
            first = values
        if time == times[-1] and values != first:
            raise ValueError("Loop end does not match time zero")
        phase = (time / times[-1]) % 1
        error, floor = nominal_contacts(rotations, translations, phase, kind)
        plant_error = max(plant_error, error)
        minimum_sole = min(minimum_sole, floor)
    if worst_probe > 0.05 or worst_strict > 0.01:
        raise ValueError(f"Limb translation {worst_probe:.6f}/{worst_strict:.6f} exceeds rigidity limits")
    if plant_error > 1e-6 or minimum_sole < -1e-6:
        raise ValueError(f"Nominal contact error {plant_error:.6f}, lowest sole {minimum_sole:.6f} studs")
    print(f"PASS {path.name}: {len(frames)} keys, {poses} poses, {times[-1]:.3f} s, "
          f"limb translation {worst_strict:.6f} studs (0.05 and 0.01 checks), "
          "XML, proper rotations and loop seam; nominal plant error "
          f"{plant_error:.2g} studs at keys")


def main():
    with TEMPLATE.open(encoding="utf-8") as template:
        header = template.readline().rstrip()
    sequence = ET.parse(TEMPLATE).find("Item[@class='KeyframeSequence']")
    r15_tree = tree_from(sequence.find("Item[@class='Keyframe']"))
    defaults = [sequence.find(f"Properties/*[@name='{name}']")
                for name in ("Loop", "Priority", "AuthoredHipHeight")]
    OUT.mkdir(parents=True, exist_ok=True)
    clips = (
        ("Study_R15_Idle_Breath", 4.0, 40, idle, r15_tree, "idle", {"LowerTorso"}, (3.8, 4.2)),
        ("Study_R15_Walk", 1.2, 48, walk_r15, r15_tree, "r15", {"HumanoidRootPart", "LowerTorso"}, (1.0, 1.3)),
        ("Study_R6_Walk", 1.2, 48, walk_r6, R6_TREE, "r6", {"Torso"}, (1.0, 1.3)),
    )
    for name, duration, intervals, builder, tree, kind, allowed, limits in clips:
        path = OUT / (name + ".rbxmx")
        write_clip(path, duration, intervals, builder, tree, header, defaults)
        verify(path, kind, allowed, limits)


if __name__ == "__main__":
    main()
