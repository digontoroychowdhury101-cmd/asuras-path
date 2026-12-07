"""Map the Quaternius mannequin to Roblox and measure torso-relative swing.

R6 uses the shortest rotation from the rest shoulder-to-wrist or hip-to-ankle
direction to the sampled direction. Measure both in the pelvis frame and express
the answer in Roblox character axes. Motor6D C0/C1 local frames make the axis
signs joint-specific. Check R6 and R15 signs in Studio before use.
"""

import argparse
import json
import sys
from pathlib import Path

import numpy as np

# Isolated Python omits the script directory. Keep bytecode out of the workspace.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from gltf_motion import Motion, frame_times, matrix_quaternion, rotation_matrix


# Rest toe and ankle positions establish +Z forward and +Y up in these files.
GLTF_TO_ROBLOX = np.diag([-1.0, 1.0, -1.0])
R15 = {
    "Root": "root", "LowerTorso": "pelvis", "UpperTorso": "spine_02", "Head": "Head",
    "LeftUpperArm": "upperarm_l", "LeftLowerArm": "lowerarm_l", "LeftHand": "hand_l",
    "RightUpperArm": "upperarm_r", "RightLowerArm": "lowerarm_r", "RightHand": "hand_r",
    "LeftUpperLeg": "thigh_l", "LeftLowerLeg": "calf_l", "LeftFoot": "foot_l",
    "RightUpperLeg": "thigh_r", "RightLowerLeg": "calf_r", "RightFoot": "foot_r",
}
R6_SEGMENTS = {
    "Left Arm": ("upperarm_l", "hand_l"), "Right Arm": ("upperarm_r", "hand_r"),
    "Left Leg": ("thigh_l", "foot_l"), "Right Leg": ("thigh_r", "foot_r"),
}
STUDY = {
    "Idle_Loop": ("idle", "pelvis Y", 1), "Walk_Loop": ("walk", "pelvis Y", 1),
    "Jog_Fwd_Loop": ("jog", "pelvis Y", 1), "Sprint_Loop": ("sprint", "pelvis Y", 1),
    "Jump_Start": ("jump", "pelvis Y", 1),
    "Sword_Regular_A": ("light attack", "world chest yaw", 1),
    "Sword_Heavy_Combo": ("heavy attack", "chest pitch", 1),
    "Sword_Block": ("block", "world chest yaw", 1),
    "Hit_Chest": ("hit-react", "right arm forward", 1), "Death01": ("death", "pelvis down", -1),
}


def directions(world, ids, first, last):
    return world[ids[last]][:, :3, 3] - world[ids[first]][:, :3, 3]


def normalized(vector):
    length = np.linalg.norm(vector, axis=-1, keepdims=True)
    if np.any(length < 1e-10):
        raise ValueError("Zero-length skeletal segment")
    return vector / length


def torso_directions(world, rest, ids, frame, first, last):
    index = ids[frame]
    to_local = np.linalg.inv(world[index][:, :3, :3])
    to_roblox = GLTF_TO_ROBLOX @ rest[index][0, :3, :3]
    vector = directions(world, ids, first, last)
    return normalized((to_roblox @ to_local @ vector[..., None])[..., 0])


def shortest_swing(rest, current):
    dot = np.clip(current @ rest, -1, 1)
    cross = np.cross(rest, current)
    quaternions = np.column_stack((cross, 1 + dot))
    antiparallel = np.linalg.norm(quaternions, axis=1) < 1e-10
    if antiparallel.any():
        basis = np.eye(3)[np.argmin(abs(rest))]
        quaternions[antiparallel] = np.r_[normalized(np.cross(rest, basis)), 0.0]
    quaternions = normalized(quaternions)
    if not np.allclose((rotation_matrix(quaternions) @ rest), current, atol=1e-7):
        raise ValueError("R6 swing fails to align its endpoint direction")
    return quaternions


def forward_degrees(direction):
    return np.degrees(np.arcsin(np.clip(-direction[..., 2], -1, 1)))


def range_of(series):
    return float(np.ptp(series))


def r6_motion(registry, ids, rest, fps, clip, include_frames):
    for animation in registry.animations:
        name = animation["name"]
        if clip is not None and name != clip:
            continue
        tracks = registry.tracks(animation)
        duration, times = frame_times(tracks, fps)
        world = registry.world(registry.local_trs(tracks, times))
        row = dict(name=name, duration=duration, frame_count=len(times), limbs={})
        if include_frames:
            row["seconds"] = times.tolist()
        for limb, (first, last) in R6_SEGMENTS.items():
            reference = torso_directions(rest, rest, ids, "pelvis", first, last)[0]
            sampled = torso_directions(world, rest, ids, "pelvis", first, last)
            swing = shortest_swing(reference, sampled)
            angles = np.degrees(2*np.arctan2(np.linalg.norm(swing[:, :3], axis=1), swing[:, 3]))
            summary = dict(max_swing_degrees=round(float(angles.max()), 3),
                           forward_range_degrees=round(range_of(forward_degrees(sampled)), 3))
            if include_frames:
                summary["rest_direction"] = reference.tolist()
                summary["swing_xyzw"] = swing.tolist()
            row["limbs"][limb] = summary
        yield row


def world_rotations(registry, local):
    result = {}
    for index in registry.order:
        parent = registry.parents.get(index)
        rotation = rotation_matrix(local[index][1])
        result[index] = rotation if parent is None else result[parent] @ rotation
    return result


def anatomical_delta(current, home):
    return GLTF_TO_ROBLOX @ current @ home.T @ GLTF_TO_ROBLOX.T


def angular_span(matrices):
    quaternions = np.array([matrix_quaternion(matrix) for matrix in matrices])
    smallest_dot = np.min(abs(quaternions @ quaternions.T))
    return float(np.degrees(2*np.arccos(np.clip(smallest_dot, 0, 1))))


def bend(world, ids, first, joint, last):
    before = normalized(directions(world, ids, first, joint))
    after = normalized(directions(world, ids, joint, last))
    return np.degrees(np.arccos(np.clip((before*after).sum(axis=1), -1, 1)))


def peak_beats(series, phases):
    """Find a dip before maximum and an opposite overshoot past the final value."""
    maximum = int(series.argmax())
    threshold = 0.03 * np.ptp(series)
    minima = np.flatnonzero((series[1:-1] <= series[:-2]) & (series[1:-1] < series[2:])) + 1
    dips = minima[(minima < maximum) & (series[minima] < series[0] - threshold)]
    rebounds = minima[(minima > maximum) & (series[minima] < series[-1] - threshold)]
    dip = float(phases[dips[-1]]) if len(dips) else None
    overshoot = float(phases[rebounds[0]]) if len(rebounds) else None
    return dip, float(phases[maximum]), overshoot


def study_rows(registry, ids, rest, fps, clip):
    rest_local = registry.local_trs({}, np.array([0.0]))
    home = world_rotations(registry, rest_local)
    chest, pelvis, head, root = (ids[name] for name in ("spine_03", "pelvis", "Head", "root"))
    for animation in registry.animations:
        name = animation["name"]
        if name not in STUDY or (clip is not None and clip != name):
            continue
        category, signal, sign = STUDY[name]
        tracks = registry.tracks(animation)
        duration, times = frame_times(tracks, fps)
        phases = times / duration
        local = registry.local_trs(tracks, times)
        world = registry.world(local)
        orientations = world_rotations(registry, local)
        pelvis_y = world[pelvis][:, 1, 3] - world[root][:, 1, 3]
        arm = forward_degrees(torso_directions(world, rest, ids, "spine_03", "upperarm_r", "lowerarm_r"))
        leg = forward_degrees(torso_directions(world, rest, ids, "pelvis", "thigh_l", "calf_l"))
        pelvis_in_root = np.swapaxes(orientations[root], -1, -2) @ orientations[pelvis]
        pelvis_home = home[root][0].T @ home[pelvis][0]
        # Express root-relative pelvis and pelvis-relative chest yaw in anatomical axes.
        pelvis_frame = GLTF_TO_ROBLOX @ home[root][0]
        pelvis_delta = pelvis_frame @ pelvis_in_root @ pelvis_home.T @ pelvis_frame.T
        chest_in_pelvis = np.swapaxes(orientations[pelvis], -1, -2) @ orientations[chest]
        chest_home = home[pelvis][0].T @ home[chest][0]
        chest_frame = GLTF_TO_ROBLOX @ home[pelvis][0]
        chest_delta = chest_frame @ chest_in_pelvis @ chest_home.T @ chest_frame.T
        pelvis_yaw, chest_yaw = (np.degrees(np.unwrap(np.arctan2(m[:, 0, 2], m[:, 2, 2])))
                                 for m in (pelvis_delta, chest_delta))
        chest_world = anatomical_delta(orientations[chest], home[chest][0])
        chest_pitch = np.degrees(np.unwrap(np.arctan2(chest_world[:, 2, 1], chest_world[:, 1, 1])))
        chest_world_yaw = np.degrees(np.unwrap(np.arctan2(chest_world[:, 0, 2], chest_world[:, 2, 2])))
        elbow = bend(world, ids, "upperarm_r", "lowerarm_r", "hand_r")
        knee = bend(world, ids, "thigh_l", "calf_l", "foot_l")
        arm_range, leg_range = range_of(arm), range_of(leg)
        offset = float(phases[arm.argmax()] - phases[leg.argmax()])
        if category in {"idle", "walk", "jog", "sprint"}:
            offset = (offset + 0.5) % 1 - 0.5
        signal_values = {"pelvis Y": pelvis_y, "pelvis down": pelvis_y, "right arm forward": arm,
                         "chest pitch": chest_pitch, "world chest yaw": chest_world_yaw}
        dip, peak, overshoot = peak_beats(sign * signal_values[signal], phases)
        yield dict(category=category, clip=name, seconds=duration, upper_arm_degrees=arm_range,
                   upper_leg_degrees=leg_range, arm_peak=float(phases[arm.argmax()]),
                   opposite_leg_peak=float(phases[leg.argmax()]), arm_minus_leg_phase=offset,
                   chest_yaw_degrees=range_of(chest_yaw), pelvis_yaw_degrees=range_of(pelvis_yaw),
                   yaw_correlation=float(np.corrcoef(chest_yaw, pelvis_yaw)[0, 1]),
                   pelvis_y_range=range_of(pelvis_y), head_span_degrees=angular_span(orientations[head]),
                   spine_span_degrees=angular_span(orientations[chest]),
                   chest_pitch_degrees=range_of(chest_pitch), elbow_range=range_of(elbow),
                   knee_range=range_of(knee), elbow_ratio=range_of(elbow)/arm_range,
                   knee_ratio=range_of(knee)/leg_range, signal=signal, dip=dip, peak=peak, overshoot=overshoot)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("--rig", choices=("r15", "r6", "both"), default="both")
    parser.add_argument("--clip")
    parser.add_argument("--fps", type=float, default=30)
    parser.add_argument("--frames", action="store_true", help="Include every R6 swing quaternion")
    parser.add_argument("--study", action="store_true", help="Print measurements used in the study notes")
    args = parser.parse_args()
    if not np.isfinite(args.fps) or args.fps <= 0:
        parser.error("--fps must be positive and finite")
    try:
        registry = Motion(args.glb)
        ids = {registry.names[index]: index for index in registry.joints}
        if len(ids) != len(registry.joints):
            raise ValueError("Duplicate bone name")
        if args.clip and not any(args.clip == clip.get("name") for clip in registry.animations):
            raise ValueError(f"Unknown clip {args.clip!r}")
        rest = registry.world(registry.local_trs({}, np.array([0.0])))
        if args.study:
            for row in study_rows(registry, ids, rest, args.fps, args.clip):
                print(json.dumps(row, allow_nan=False))
            return
        left_toe = directions(rest, ids, "foot_l", "ball_l")[0]
        right_toe = directions(rest, ids, "foot_r", "ball_r")[0]
        if left_toe[2] <= 0 or right_toe[2] <= 0:
            raise ValueError("Rest toe directions do not match the +Z-facing mannequin")
        result = dict(fps=args.fps, pack_facing="+Z", roblox_facing="-Z", up="+Y",
                      gltf_to_roblox=GLTF_TO_ROBLOX.tolist(),
                      foot_to_ball_left=left_toe.tolist(), foot_to_ball_right=right_toe.tolist())
        if args.rig in {"r15", "both"}:
            result["r15"] = {target: dict(bone=source, index=ids[source]) for target, source in R15.items()}
            result["spine_chain"] = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]
        if args.rig in {"r6", "both"}:
            result["r6"] = {"Torso": "pelvis", "Head": "Head", **R6_SEGMENTS}
            result["r6_motion"] = list(r6_motion(registry, ids, rest, args.fps, args.clip, args.frames))
        print(json.dumps(result, indent=2, allow_nan=False))
    except (OSError, ValueError, KeyError, TypeError, IndexError, np.linalg.LinAlgError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
