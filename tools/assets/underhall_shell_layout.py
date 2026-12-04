"""Plan the Titan Underhall shell in studs, with Z up and +Y north.

The origin is the hall floor centre. Yaw t is rotation about +Z in degrees,
counter-clockwise seen from above. It maps (lx, ly) to
(lx*cos(t) - ly*sin(t), lx*sin(t) + ly*cos(t)), so local -Y faces
(sin(t), -cos(t)). A wall yaw is derived from its inward normal.
"""

import json
import math
import random
from pathlib import Path

SLICE_WIDTH = 48
HAUNCH_Z = 38
HAUNCH_REACH = 22
CEILING_Z = 65
OCULUS_CENTRE = (8, 72)
OCULUS_RADIUS = 22
OCULUS_CLEARANCE = 24
# Outer radius of Underhall_SinkholeLip: half the 88 stud bbox in
# assets/source/landmarks/titan_underhall_kit/manifest.json (bbox_min/max -44..44 in X and Y).
LIP_OUTER_RADIUS = 44
COLLAR_GAP = OCULUS_RADIUS + 1  # A collar tile's closest point stays this far from the centre.
WALL_X = (-132, 132)
WALL_Y = (-126, 126)
CEILING_X = (-110, 110)
CEILING_Y = (-104, 104)
TEMPLE_FLOOR_SIZE = (240, 240)
TUNNEL_Y = -20  # East-wall descent tunnel axis in hall space.
TUNNEL_Z = 45
DEFAULT_SEED = "underhall-shell"

WALL = "Underhall_ShellWall"
HAUNCH = "Underhall_ShellHaunch"
CEILING = "Underhall_ShellCeiling"
LIP = "Underhall_SinkholeLip"
VARIANT_NAMES = {
    (WALL, False, False): WALL,
    (WALL, True, False): f"{WALL}_M",
    (HAUNCH, False, False): HAUNCH,
    (HAUNCH, True, False): f"{HAUNCH}_M",
    (CEILING, False, False): CEILING,
    (CEILING, True, False): f"{CEILING}_MX",
    (CEILING, False, True): f"{CEILING}_MY",
    (CEILING, True, True): f"{CEILING}_MXY",
    (LIP, False, False): LIP,
}
YAW_CONVENTION = (
    "Yaw rotates about +Z in degrees, counter-clockwise seen from above. "
    "Local -Y maps to (sin(t), -cos(t))."
)
ROBLOX_CONVENTION = (
    "Landmark kit import turns glTF 180 degrees about +Y (tools/assets/glb_split.py). "
    "Blender (x, y, z) maps to Roblox (-x, z, y) in studs relative to the hall origin. "
    "Blender +Z yaw keeps its sign about Roblox +Y. "
    "CFrame stores the authored pivot position followed by the row-major rotation matrix."
)
OUTPUT = (
    Path(__file__).resolve().parents[2]
    / "outputs/boss-integration-2026-12-03/titan-underhall/shell_layout.json"
)


def _centres(start, end):
    count = math.ceil((end - start) / SLICE_WIDTH)
    if count == 1:
        return [(start + end) / 2]
    first = start + SLICE_WIDTH / 2
    last = end - SLICE_WIDTH / 2
    steps = count - 1
    return [(first * (steps - index) + last * index) / steps for index in range(count)]


def _roblox_yaw(blender_yaw_deg):
    # The axis mapping takes Blender +Z to Roblox +Y and preserves handedness.
    return blender_yaw_deg


def _roblox_placement(position, blender_yaw_deg):
    x, y, z = position
    roblox_position = [-x, z, y]
    yaw_deg = _roblox_yaw(blender_yaw_deg)
    radians = math.radians(yaw_deg)
    cosine, sine = math.cos(radians), math.sin(radians)
    return {
        "position": roblox_position,
        "yaw_deg": yaw_deg,
        "cframe": [
            *roblox_position,
            cosine, 0, sine,
            0, 1, 0,
            -sine, 0, cosine,
        ],
    }


def _instance(piece, position, yaw_deg, mirror_x, mirror_y=None):
    return {
        "piece": piece,
        "position": position,
        "yaw_deg": yaw_deg,
        "mirror_x": mirror_x,
        "mirror_y": mirror_y,
        "variant": VARIANT_NAMES[piece, mirror_x, bool(mirror_y)],
        "roblox": _roblox_placement(position, yaw_deg),
    }


def plan(seed=DEFAULT_SEED) -> dict:
    rng = random.Random(seed)
    half = SLICE_WIDTH / 2
    walls, haunches, ceiling = [], [], []
    corners, tunnel_haunches, omitted = [], [], []
    runs = (
        ("south", 0, WALL_X, WALL_Y[0], (0, 1), ("west", "east")),
        ("north", 0, WALL_X, WALL_Y[1], (0, -1), ("west", "east")),
        ("east", 1, WALL_Y, WALL_X[1], (-1, 0), ("south", "north")),
        ("west", 1, WALL_Y, WALL_X[0], (1, 0), ("south", "north")),
    )
    for side, axis, bounds, line, (nx, ny), neighbours in runs:
        yaw = round(math.degrees(math.atan2(nx, -ny))) % 360
        centres = _centres(*bounds)
        for index, centre in enumerate(centres):
            xy = [line, line]
            xy[axis] = centre
            mirror_x = bool(rng.getrandbits(1))
            walls.append(_instance(WALL, [*xy, 0], yaw, mirror_x))
            haunch = _instance(HAUNCH, [*xy, HAUNCH_Z], yaw, mirror_x)
            haunches.append(haunch)

            span = [centre - half, centre + half]
            if index in (0, len(centres) - 1):
                end = int(index != 0)
                corner = bounds[end]
                corners.append({
                    "slice": f"{side}[{index}]",
                    "perpendicular_wall": neighbours[end],
                    "axis": "xy"[axis],
                    "slice_span": span,
                    "overlap_span": [corner, corner],
                })
            if side == "east" and span[0] <= TUNNEL_Y <= span[1]:
                tunnel_haunches.append({"position": haunch["position"], "mirror_x": mirror_x})

    columns = [(x, bool(rng.getrandbits(1))) for x in _centres(*CEILING_X)]
    rows = [(y, bool(rng.getrandbits(1))) for y in _centres(*CEILING_Y)]
    ox, oy = OCULUS_CENTRE
    for row, (cy, mirror_y) in enumerate(rows):
        for column, (cx, mirror_x) in enumerate(columns):
            dx = max(abs(ox - cx) - half, 0)
            dy = max(abs(oy - cy) - half, 0)
            distance = math.hypot(dx, dy)
            if distance < OCULUS_CLEARANCE:
                omitted.append({
                    "centre": [cx, cy],
                    "column": column,
                    "row": row,
                    "closest_point_distance": distance,
                    "mirror_x": mirror_x,
                    "mirror_y": mirror_y,
                })
            else:
                ceiling.append(_instance(CEILING, [cx, cy, CEILING_Z], 0, mirror_x, mirror_y))

    # The grid tiles skipped above leave a hole wider than the oculus. A collar of the same
    # ceiling pieces, shifted outward, closes it so only the opening itself stays empty.
    # Tiles overlap each other, the kept tiles and the lip's rock ring. None covers the opening.
    half_x = half
    south = oy - COLLAR_GAP - half
    west = ox - COLLAR_GAP - half
    east = ox + COLLAR_GAP + half
    north_edge = CEILING_Y[1] - half
    collar_centres = [
        (west, oy), (east, oy),              # beside the opening
        (west, north_edge), (east, north_edge),  # up to the haunch line
        (ox - 4, south), (ox + 44, south),   # below the opening
    ]
    collar = []
    for cx, cy in collar_centres:
        mirror_x = columns[min(range(len(columns)), key=lambda i: abs(columns[i][0] - cx))][1]
        mirror_y = rows[min(range(len(rows)), key=lambda i: abs(rows[i][0] - cy))][1]
        closest = math.hypot(max(abs(ox - cx) - half_x, 0), max(abs(oy - cy) - half, 0))
        assert closest >= COLLAR_GAP, (cx, cy, closest)
        tile = _instance(CEILING, [cx, cy, CEILING_Z], 0, mirror_x, mirror_y)
        tile["collar"] = True
        tile["closest_point_distance"] = closest
        collar.append(tile)

    lip = _instance(LIP, [*OCULUS_CENTRE, 0], 0, False)
    return {
        "seed": seed,
        "constants": {
            "slice_width": SLICE_WIDTH,
            "haunch_z": HAUNCH_Z,
            "haunch_reach": HAUNCH_REACH,
            "ceiling_z": CEILING_Z,
            "oculus_centre": list(OCULUS_CENTRE),
            "oculus_radius": OCULUS_RADIUS,
            "oculus_clearance": OCULUS_CLEARANCE,
            "lip_outer_radius": LIP_OUTER_RADIUS,
            "collar_gap": COLLAR_GAP,
            "wall_x": list(WALL_X),
            "wall_y": list(WALL_Y),
            "ceiling_x": list(CEILING_X),
            "ceiling_y": list(CEILING_Y),
            "temple_floor_size": list(TEMPLE_FLOOR_SIZE),
            "tunnel_y": TUNNEL_Y,
            "tunnel_z": TUNNEL_Z,
        },
        "yaw_convention": YAW_CONVENTION,
        "roblox_convention": ROBLOX_CONVENTION,
        "variants": [
            {"name": name, "piece": piece, "mirror_x": mirror_x, "mirror_y": mirror_y}
            for (piece, mirror_x, mirror_y), name in VARIANT_NAMES.items()
        ],
        "rules": [
            YAW_CONVENTION,
            "Rotation maps (lx, ly) to (lx*cos(t) - ly*sin(t), lx*sin(t) + ly*cos(t)).",
            "Wall yaw aims local -Y into the hall. Wall slices are evenly spaced with seeded X mirrors.",
            "Each haunch uses its wall slice's X, Y, yaw and mirror, and reaches inward to the roof.",
            "Ceiling yaw is 0. Each column shares an X mirror and each row shares a Y mirror.",
            "Omit a grid tile when the closest point on its square is less than 24 studs from the oculus centre.",
            "Add a collar of ceiling tiles, flagged collar, whose closest point is at least 23 studs from the oculus centre. "
            "Only the oculus (radius 22) stays open, and the lip (outer radius 44) covers the band above it.",
            "Ceiling grid and wall slice indices are zero-based and increase along the plan axes.",
            "Corner overlap spans are measured along the named slice. Nominal wall lines meet at a point.",
            "Leave a placement gap at the east-wall tunnel mouth using the listed haunches.",
            "Place the sinkhole lip at the shaft axis at hall-floor level.",
        ],
        "instances": [*walls, *haunches, *ceiling, *collar, lip],
        "omitted_ceiling": omitted,
        "corner_overlaps": corners,
        "tunnel_mouth_haunch": tunnel_haunches,
        "counts": {
            WALL: len(walls),
            HAUNCH: len(haunches),
            CEILING: len(ceiling) + len(collar),
            "ceiling_collar": len(collar),
            LIP: 1,
            "omitted_ceiling": len(omitted),
        },
    }


def main():
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with OUTPUT.open("w", encoding="utf-8", newline="\n") as stream:
        stream.write(json.dumps(plan(), indent=2) + "\n")


if __name__ == "__main__":
    main()
