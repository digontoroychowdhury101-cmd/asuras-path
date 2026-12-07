"""Measure GLB motion in intrinsic XYZ degrees (R = Rx @ Ry @ Rz).

Quaternions are XYZW. Rest deltas are inverse(rest) * local, in rest-local
axes. Each Euler series is unwrapped independently across 360-degree seams.
"""

import argparse
import json
import struct
from pathlib import Path

import numpy as np


CONVENTION = "Intrinsic XYZ degrees (Rx @ Ry @ Rz); rest delta = inverse(rest) * local"
IDENTITY = np.array([0.0, 0.0, 0.0, 1.0])
TYPES = {5126: "<f4", 5123: "<u2", 5125: "<u4"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
TRANSLATION_BONES = {"root", "pelvis", "hips"}
MEASUREMENTS = Path(__file__).resolve().parents[3] / "work/reference_anim/out/measurements"


def unit(quaternion):
    norm = np.linalg.norm(quaternion, axis=-1, keepdims=True)
    if np.any(~np.isfinite(norm) | (norm == 0)):
        raise ValueError("Invalid quaternion")
    return quaternion / norm


def multiply(left, right):
    a, w = left[..., :3], left[..., 3:]
    b, v = right[..., :3], right[..., 3:]
    return np.concatenate((w * b + v * a + np.cross(a, b),
                           w * v - (a * b).sum(axis=-1, keepdims=True)), axis=-1)


def rotation_matrix(quaternion):
    x, y, z, w = np.moveaxis(unit(quaternion), -1, 0)
    return np.stack((
        1 - 2 * (y*y + z*z), 2 * (x*y - w*z), 2 * (x*z + w*y),
        2 * (x*y + w*z), 1 - 2 * (x*x + z*z), 2 * (y*z - w*x),
        2 * (x*z - w*y), 2 * (y*z + w*x), 1 - 2 * (x*x + y*y),
    ), axis=-1).reshape(quaternion.shape[:-1] + (3, 3))


def matrix_quaternion(matrix):
    # The symmetric eigenproblem is stable for 180-degree rest rotations.
    a, b, c = matrix[0]
    d, e, f = matrix[1]
    g, h, i = matrix[2]
    k = np.array([[a-e-i, b+d, c+g, h-f], [b+d, e-a-i, f+h, c-g],
                  [c+g, f+h, i-a-e, d-b], [h-f, c-g, d-b, a+e+i]])
    _, vectors = np.linalg.eigh(k)
    result = vectors[:, -1]
    return result if result[3] >= 0 else -result


def euler(quaternion):
    matrix = rotation_matrix(quaternion)
    cos_y = np.hypot(matrix[..., 0, 0], matrix[..., 0, 1])
    gimbal = cos_y < 1e-9
    x = np.where(gimbal, np.arctan2(matrix[..., 2, 1], matrix[..., 1, 1]),
                 np.arctan2(-matrix[..., 1, 2], matrix[..., 2, 2]))
    y = np.arctan2(matrix[..., 0, 2], cos_y)
    z = np.where(gimbal, 0.0, np.arctan2(-matrix[..., 0, 1], matrix[..., 0, 0]))
    return np.stack((x, y, z), axis=-1)


def rest_trs(node):
    if "matrix" not in node:
        return (np.array(node.get("translation", [0, 0, 0]), dtype=float),
                unit(np.array(node.get("rotation", IDENTITY), dtype=float)),
                np.array(node.get("scale", [1, 1, 1]), dtype=float))
    matrix = np.asarray(node["matrix"], dtype=float).reshape(4, 4).T
    basis = matrix[:3, :3]
    scale = np.linalg.norm(basis, axis=0)
    if np.any(scale == 0) or not np.allclose(matrix[3], [0, 0, 0, 1]):
        raise ValueError("Invalid node matrix")
    if np.linalg.det(basis) < 0:
        scale[0] *= -1
    rotation = basis / scale
    if not np.allclose(rotation.T @ rotation, np.eye(3), atol=1e-6):
        raise ValueError("Shear in node matrix")
    return matrix[:3, 3], matrix_quaternion(rotation), scale


def read_glb(path):
    with path.open("rb") as source:
        header = source.read(12)
        if len(header) != 12:
            raise ValueError("Truncated GLB header")
        magic, version, size = struct.unpack("<4sII", header)
        if magic != b"glTF" or version != 2 or size != path.stat().st_size:
            raise ValueError("Invalid GLB v2 header")
        chunks = []
        for expected in (0x4E4F534A, 0x004E4942):
            header = source.read(8)
            if len(header) != 8:
                raise ValueError("Missing GLB chunk header")
            length, kind = struct.unpack("<II", header)
            if kind != expected or length % 4 or length > size - source.tell():
                raise ValueError("Invalid GLB chunk")
            chunks.append(source.read(length))
        return json.loads(chunks[0].decode("utf-8")), chunks[1]


class Motion:
    def __init__(self, path):
        self.document, self.data = read_glb(Path(path))
        self.nodes = self.document["nodes"]
        self.names = [node.get("name", f"node_{i}") for i, node in enumerate(self.nodes)]
        self.joints = sorted({joint for skin in self.document.get("skins", [])
                              for joint in skin["joints"]})
        self.rest = [rest_trs(node) for node in self.nodes]
        self.parents = {}
        for parent, node in enumerate(self.nodes):
            for child in node.get("children", []):
                if not 0 <= child < len(self.nodes) or child in self.parents:
                    raise ValueError("Invalid node parentage")
                self.parents[child] = parent
        self.order = []
        pending = [index for index in reversed(range(len(self.nodes))) if index not in self.parents]
        while pending:
            index = pending.pop()
            self.order.append(index)
            pending.extend(reversed(self.nodes[index].get("children", [])))
        if len(self.order) != len(self.nodes):
            raise ValueError("Cyclic node hierarchy")
        self.animations = self.document.get("animations", [])

    def accessor(self, index):
        accessor = self.document["accessors"][index]
        view = self.document["bufferViews"][accessor["bufferView"]]
        if (view["buffer"] != 0 or "uri" in self.document["buffers"][0]
                or "sparse" in accessor):
            raise ValueError("Animation data must use a dense embedded accessor")
        dtype = np.dtype(TYPES[accessor["componentType"]])
        width = WIDTHS[accessor["type"]]
        count = accessor["count"]
        start = view.get("byteOffset", 0)
        length = view["byteLength"]
        offset = accessor.get("byteOffset", 0)
        packed = width * dtype.itemsize
        stride = view.get("byteStride", packed)
        end = offset + (count - 1) * stride + packed
        if (count < 1 or min(start, length, offset) < 0 or stride < packed
                or end > length or start + length > len(self.data)):
            raise ValueError(f"Animation accessor {index} exceeds its buffer view")
        values = np.ndarray((count, width), dtype=dtype, buffer=self.data,
                            offset=start + offset, strides=(stride, dtype.itemsize)).astype(float)
        if accessor.get("normalized", False):
            values /= np.iinfo(dtype).max
        if not np.isfinite(values).all():
            raise ValueError(f"Nonfinite values in accessor {index}")
        return values

    def tracks(self, animation):
        tracks = {}
        for channel in animation["channels"]:
            sampler = animation["samplers"][channel["sampler"]]
            target = channel["target"]
            key = target["node"], target["path"]
            mode = sampler.get("interpolation", "LINEAR")
            times = self.accessor(sampler["input"]).ravel()
            values = self.accessor(sampler["output"])
            if times[0] < 0 or np.any(np.diff(times) <= 0) or key in tracks:
                raise ValueError("Invalid animation timestamps or duplicate channel")
            if mode not in {"STEP", "LINEAR", "CUBICSPLINE"}:
                raise ValueError(f"Unknown interpolation {mode}")
            shape = (len(times), 3, -1) if mode == "CUBICSPLINE" else (len(times), -1)
            values = values.reshape(shape)
            width = {"translation": 3, "rotation": 4, "scale": 3}.get(key[1])
            if width is not None and width != values.shape[-1]:
                raise ValueError(f"Unexpected {key[1]} sampler width")
            tracks[key] = mode, times, values
        return tracks

    def local_trs(self, tracks, times):
        samples = {}
        for index in self.order:
            transformations = []
            for prop, rest in zip(("translation", "rotation", "scale"), self.rest[index]):
                track = tracks.get((index, prop))
                samples_for_prop = (sample(track, times, prop == "rotation") if track
                                    else np.broadcast_to(rest, (len(times), len(rest))))
                transformations.append(samples_for_prop)
            samples[index] = transformations
        return samples

    def world(self, local):
        world = {}
        for index in self.order:
            translation, rotation, scale = local[index]
            matrix = np.broadcast_to(np.eye(4), (len(translation), 4, 4)).copy()
            matrix[:, :3, :3] = rotation_matrix(rotation) * scale[:, None, :]
            matrix[:, :3, 3] = translation
            parent = self.parents.get(index)
            world[index] = matrix if parent is None else world[parent] @ matrix
        return world


def sample(track, times, rotation=False):
    mode, keys, values = track
    left = np.clip(np.searchsorted(keys, times, side="right") - 1, 0, len(keys) - 1)
    if mode == "STEP" or len(keys) == 1:
        result = values[left, 1] if mode == "CUBICSPLINE" else values[left]
        return unit(result) if rotation else result
    left = np.minimum(left, len(keys) - 2)
    right = left + 1
    step = (keys[right] - keys[left])[:, None]
    t = np.clip((times - keys[left])[:, None] / step, 0, 1)
    if mode == "CUBICSPLINE":
        _, a, out_tangent = np.moveaxis(values[left], 1, 0)
        in_tangent, b, _ = np.moveaxis(values[right], 1, 0)
        t2, t3 = t*t, t*t*t
        result = ((2*t3 - 3*t2 + 1)*a + (t3 - 2*t2 + t)*step*out_tangent
                  + (-2*t3 + 3*t2)*b + (t3 - t2)*step*in_tangent)
        return unit(result) if rotation else result
    a, b = values[left], values[right]
    if not rotation:
        return a + t * (b - a)
    a, b = unit(a), unit(b)
    dot = (a*b).sum(axis=-1, keepdims=True)
    b = np.where(dot < 0, -b, b)
    angle = np.arccos(np.clip(abs(dot), 0, 1))
    close = angle < 1e-6
    denominator = np.where(close, 1.0, np.sin(angle))
    curved = (np.sin((1-t)*angle)*a + np.sin(t*angle)*b) / denominator
    return unit(np.where(close, a + t*(b-a), curved))


def frame_times(tracks, fps):
    duration = max((times[-1] for _, times, _ in tracks.values()), default=0.0)
    times = np.arange(int(np.ceil(duration * fps))) / fps
    # Exported float32 durations can sit just above a 30 fps grid line.
    tolerance = min(float(np.spacing(np.float32(duration))), 0.25 / fps)
    times = times[times < duration - tolerance]
    return duration, np.r_[times, duration]


def degrees_series(quaternions):
    return np.degrees(np.unwrap(euler(quaternions), axis=0))


def axis_stats(values, times, duration):
    statistics = {}
    for axis, series in zip("XYZ", values.T):
        minimum, maximum = int(series.argmin()), int(series.argmax())
        statistics[axis] = dict(min=float(series[minimum]), max=float(series[maximum]),
                                range=float(series[maximum]-series[minimum]),
                                min_phase=float(times[minimum]/duration) if duration else 0.0,
                                max_phase=float(times[maximum]/duration) if duration else 0.0)
    return statistics


def formatted(values, decimals=3):
    return np.round(values, decimals).tolist()


def report(motion, fps, selected, include_frames, collect):
    print(CONVENTION)
    print(f"Clips: {len(motion.animations)} | Bones (unique skin joints): {len(motion.joints)}"
          f" | Nodes: {len(motion.nodes)} | FPS: {fps:g}")
    skeleton, clips = [], []
    depths = {}
    for index in motion.order:
        parent = motion.parents.get(index)
        depth = depths[index] = 0 if parent is None else depths[parent] + 1
        t, q, s = motion.rest[index]
        angles = np.degrees(euler(q))
        print(f"{'  '*depth}{index}: {motion.names[index]}{' [bone]' if index in motion.joints else ''}"
              f" T={formatted(t, 6)} Q={formatted(q, 6)} XYZ={formatted(angles)} S={formatted(s, 6)}")
        if collect:
            skeleton.append(dict(index=index, parent=parent, name=motion.names[index],
                                 bone=index in motion.joints, translation=t.tolist(),
                                 quaternion_xyzw=q.tolist(), euler_xyz_degrees=angles.tolist(), scale=s.tolist()))
    found = False
    for index, animation in enumerate(motion.animations):
        name = animation.get("name", f"animation_{index}")
        if selected is not None and selected != name:
            continue
        found = True
        tracks = motion.tracks(animation)
        duration, times = frame_times(tracks, fps)
        animated = sorted({node for node, _ in tracks})
        translations = [motion.names[node] for node, prop in tracks if prop == "translation"]
        exceptions = [name for name in translations if name.casefold() not in TRANSLATION_BONES]
        moving = []
        for (node, prop), (mode, _, keys) in tracks.items():
            if prop == "translation":
                values = keys[:, 1] if mode == "CUBICSPLINE" else keys
                if np.max(np.ptp(values, axis=0)) > 1e-5:
                    moving.append(motion.names[node])
        print(f"\nClip {name!r} | {duration:.6f} s | {len(tracks)} channels | "
              f"{len(set(motion.joints).intersection(animated))} animated bones")
        print("Animated nodes:", ", ".join(motion.names[node] for node in animated))
        print("Translation keys:", ", ".join(translations) or "none")
        print("Translation exceptions:", ", ".join(exceptions) or "none")
        print("Translation keyed-value variation > 0.00001:", ", ".join(moving) or "none")
        channels = []
        for (node, prop), (mode, keys, _) in tracks.items():
            print(f"  {motion.names[node]}[{node}].{prop}: {mode}, {len(keys)} keys")
            if collect:
                channels.append(dict(node=node, path=prop, interpolation=mode, keys=len(keys)))
        if include_frames:
            print("  Frame times (s):", formatted(times, 6))
        clip = dict(name=name, duration=duration, channels=channels, animated_nodes=animated,
                    translation_nodes=translations, translation_exceptions=exceptions,
                    translation_value_variation=moving, seconds=times.tolist(), bones=[])
        local = motion.local_trs(tracks, times)
        for node in motion.joints:
            q = local[node][1]
            delta = multiply(motion.rest[node][1] * [-1, -1, -1, 1], q)
            raw, relative = degrees_series(q), degrees_series(delta)
            stats = axis_stats(raw, times, duration), axis_stats(relative, times, duration)
            label = f"  {motion.names[node]}[{node}]"
            for kind, group, frames in zip(("local", "rest delta"), stats, (raw, relative)):
                extrema = " ".join(f"{axis}={s['min']:.3f}@{s['min_phase']:.3f}.."
                                   f"{s['max']:.3f}@{s['max_phase']:.3f} range={s['range']:.3f}"
                                   for axis, s in group.items())
                print(f"{label} {kind}: {extrema}")
                if include_frames:
                    print(f"{label} {kind} frames:", formatted(frames))
            if collect:
                clip["bones"].append(dict(node=node, local=raw.tolist(), rest_delta=relative.tolist(),
                                          local_stats=stats[0], rest_delta_stats=stats[1]))
        if collect:
            clips.append(clip)
    if selected is not None and not found:
        raise ValueError(f"Unknown clip {selected!r}")
    return dict(convention=CONVENTION, fps=fps, clip_count=len(motion.animations),
                bone_count=len(motion.joints), skeleton=skeleton, clips=clips)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("--clip")
    parser.add_argument("--fps", type=float, default=30)
    parser.add_argument("--summary", action="store_true", help="Omit per-frame arrays on stdout")
    parser.add_argument("--json", type=Path, metavar="OUT")
    args = parser.parse_args()
    if not np.isfinite(args.fps) or args.fps <= 0:
        parser.error("--fps must be positive and finite")
    try:
        output = args.json.resolve() if args.json else None
        if output and MEASUREMENTS not in output.parents:
            raise ValueError("--json must name a file under work/reference_anim/out/measurements/")
        result = report(Motion(args.glb), args.fps, args.clip, not args.summary, output is not None)
        if output:
            output.parent.mkdir(parents=True, exist_ok=True)
            with output.open("x", encoding="utf-8") as destination:
                json.dump(result, destination, allow_nan=False, separators=(",", ":"))
                destination.write("\n")
    except (OSError, ValueError, KeyError, TypeError, IndexError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
