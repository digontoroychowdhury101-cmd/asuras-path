"""Score root-relative hurt capsules against a Baize rig's rest vertices."""

import argparse
import json
import re
import struct
from pathlib import Path

import numpy as np


BODIES = Path(__file__).resolve().parents[3] / "src/shared/BossBodies.luau"
TEMPLATE_SCALE = 5.5
PAW_HEIGHT = -3.0
PAW_MIDPOINT_Z = 0.05


def node_matrix(node):
    if "matrix" in node:
        return np.array(node["matrix"], dtype=float).reshape(4, 4, order="F")
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    rotation = np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ])
    matrix = np.eye(4)
    matrix[:3, :3] = rotation * node.get("scale", (1, 1, 1))
    matrix[:3, 3] = node.get("translation", (0, 0, 0))
    return matrix


def rest_vertices(path):
    with path.open("rb") as glb:
        magic, version, _ = struct.unpack("<4sII", glb.read(12))
        json_size, json_type = struct.unpack("<I4s", glb.read(8))
        if (magic, version, json_type) != (b"glTF", 2, b"JSON"):
            raise ValueError("expected a glTF 2.0 GLB with a JSON chunk")
        doc = json.loads(glb.read(json_size))
        bin_size, bin_type = struct.unpack("<I4s", glb.read(8))
        if bin_type != b"BIN\0":
            raise ValueError("expected an embedded GLB binary buffer")
        binary = glb.read(bin_size)

    def positions(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        if (accessor["componentType"], accessor["type"], view["buffer"]) != (5126, "VEC3", 0) or "sparse" in accessor:
            raise ValueError("expected dense float VEC3 positions in the embedded buffer")
        return np.ndarray(
            (accessor["count"], 3), dtype="<f4", buffer=binary,
            offset=view.get("byteOffset", 0) + accessor.get("byteOffset", 0),
            strides=(view.get("byteStride", 12), 4),
        )

    parts = []

    def visit(index, parent):
        node = doc["nodes"][index]
        world = parent @ node_matrix(node)
        if "mesh" in node:
            # POSITION already describes the bind geometry. Posing the joints would change the fit.
            for primitive in doc["meshes"][node["mesh"]]["primitives"]:
                points = positions(primitive["attributes"]["POSITION"])
                parts.append(points @ world[:3, :3].T + world[:3, 3])
        for child in node.get("children", ()):
            visit(child, world)

    for root in doc["scenes"][doc.get("scene", 0)]["nodes"]:
        visit(root, np.eye(4))
    if not parts:
        raise ValueError("the GLB scene contains no mesh vertices")
    return np.concatenate(parts)


def template_vertices(points, skeleton):
    bones = {bone["name"]: np.array(bone["head"]) for bone in skeleton["bones"]}
    # Use the sign of head-to-tail along Z so a turned muzzle cannot yaw the whole rig.
    facing = np.sign(bones["Head"][2] - bones["Tail8"][2])
    if facing == 0:
        raise ValueError("head and tail must have different Z positions")
    axes = np.array([-facing, 1, -facing]) * TEMPLATE_SCALE
    paws = np.array([bones[side + leg + "Toes"] for side in ("L_", "R_") for leg in ("Fore", "Hind")])
    midpoint = paws.mean(axis=0) * axes
    offset = np.array([-midpoint[0], PAW_HEIGHT - points[:, 1].min() * TEMPLATE_SCALE, PAW_MIDPOINT_Z - midpoint[2]])
    return points * axes + offset


def read_capsules(source):
    if source.lstrip().startswith(("[", "{")):
        data = json.loads(source)
    elif Path(source).is_file():
        data = json.loads(Path(source).read_text(encoding="utf-8"))
    else:
        # Read the literal c(...) entries used by Bodies.Shapes.
        shapes = BODIES.read_text(encoding="utf-8")
        block = re.search(r"\b" + re.escape(source) + r"\s*=\s*\{\s*Capsules\s*=\s*\{(.*?)\},\s*Box\s*=", shapes, re.S)
        if not block:
            raise ValueError(f"unknown capsule set: {source}")
        entries = re.findall(r'c\("([^"]+)",\s*\{([^}]+)\},\s*\{([^}]+)\},\s*([\d.]+)\)', block[1])
        data = [
            {"Region": region, "A": json.loads(f"[{a}]"), "B": json.loads(f"[{b}]"), "Radius": float(radius)}
            for region, a, b, radius in entries
        ]
    capsules = data["Capsules"] if isinstance(data, dict) else data
    if not isinstance(capsules, list) or not capsules:
        raise ValueError("expected a nonempty capsule list")
    return capsules


def capsule_distance(points, capsule):
    a = np.asarray(capsule["A"], dtype=float)
    b = np.asarray(capsule["B"], dtype=float)
    radius = float(capsule["Radius"])
    if a.shape != (3,) or b.shape != (3,) or not np.isfinite([*a, *b, radius]).all() or radius <= 0:
        raise ValueError("capsules require finite 3D endpoints and a positive radius")
    segment, relative = b - a, points - a
    length_squared = segment @ segment
    if length_squared:
        t = np.clip(np.einsum("ij,j->i", relative, segment) / length_squared, 0, 1)
        relative -= t[:, None] * segment
    return np.linalg.norm(relative, axis=1) - radius


def score(points, capsules):
    nearest = np.full(len(points), np.inf)
    nearest_surface = nearest.copy()
    for capsule in capsules:
        distance = capsule_distance(points, capsule)
        np.minimum(nearest, distance, out=nearest)
        np.minimum(nearest_surface, np.abs(distance), out=nearest_surface)
    return (
        np.count_nonzero(nearest <= 0),
        np.count_nonzero(nearest <= 0.3),
        np.count_nonzero(nearest_surface <= 0.3),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("glb", type=Path)
    parser.add_argument("skeleton", type=Path)
    parser.add_argument("capsules", nargs="?", default="BaizeSculpt",
                        help="BossBodies shape name or capsule JSON (inline or path, using A, B and Radius)")
    args = parser.parse_args()
    try:
        skeleton = json.loads(args.skeleton.read_text(encoding="utf-8"))
        points = template_vertices(rest_vertices(args.glb), skeleton)
        inside, near, surface_band = score(points, read_capsules(args.capsules))
    except (OSError, KeyError, TypeError, ValueError, struct.error) as error:
        parser.error(str(error))
    count = len(points)
    print(f"Vertices: {count:,}")
    for axis, low, high in zip("xyz", points.min(axis=0), points.max(axis=0)):
        print(f"{axis}: {low:.6f} to {high:.6f} studs")
    print(f"Inside: {inside:,}/{count:,} ({inside / count:.6%})")
    print(f"Inside or within 0.3 studs: {near:,}/{count:,} ({near / count:.6%})")
    print(f"Within 0.3 studs of a capsule surface (either side): {surface_band:,}/{count:,} ({surface_band / count:.6%})")


if __name__ == "__main__":
    main()
