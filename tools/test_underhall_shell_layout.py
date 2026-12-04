"""Check Titan Underhall shell coverage and placement without engine tools."""

import json
import math
import sys
from collections import Counter, defaultdict
from itertools import product
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/assets"))
import underhall_shell_layout as layout  # noqa: E402


def coverage_gaps(centres, width, start, end):
    gaps = []
    covered_to = start
    half = width / 2
    for centre in sorted(centres):
        left, right = centre - half, centre + half
        if left > covered_to:
            gaps.append((covered_to, min(left, end)))
        covered_to = max(covered_to, right)
        if covered_to >= end:
            break
    if covered_to < end:
        gaps.append((covered_to, end))
    return gaps


def oculus_distance(centre, half=24):
    cx, cy = centre
    closest_x = min(max(8, cx - half), cx + half)
    closest_y = min(max(72, cy - half), cy + half)
    return math.hypot(closest_x - 8, closest_y - 72)


def check_ceiling_coverage(check, plan, tiles):
    """Sample the ceiling footprint inside the haunch line on a 2 stud grid."""
    consts = plan["constants"]
    ox, oy = consts["oculus_centre"]
    inner, outer = consts["oculus_radius"], consts["lip_outer_radius"]
    half = consts["slice_width"] / 2
    # Lip outer radius is half the 88 stud bbox in the kit manifest.
    manifest = json.loads((ROOT / "assets/source/landmarks/titan_underhall_kit/manifest.json")
                          .read_text(encoding="utf-8"))["pieces"]["Underhall_SinkholeLip"]
    check("lip outer radius matches the kit manifest bbox",
          outer == (manifest["bbox_max"][0] - manifest["bbox_min"][0]) / 2 == 44)
    footprints = [(t["position"][0] - half, t["position"][0] + half,
                   t["position"][1] - half, t["position"][1] + half) for t in tiles]
    (x0, x1), (y0, y1) = consts["ceiling_x"], consts["ceiling_y"]
    uncovered, intruding, samples = [], [], 0
    for ix in range(int((x1 - x0) / 2) + 1):
        for iy in range(int((y1 - y0) / 2) + 1):
            x, y = x0 + 2 * ix, y0 + 2 * iy
            samples += 1
            inside = any(a <= x <= b and c <= y <= d for a, b, c, d in footprints)
            distance = math.hypot(x - ox, y - oy)
            if distance >= outer and not inside:
                uncovered.append((x, y))
            if distance < inner and inside:
                intruding.append((x, y))
    check(f"every sample at or beyond the lip outer radius {outer} is under a ceiling tile "
          f"({samples} samples, {len(uncovered)} uncovered)", not uncovered)
    check(f"no ceiling tile covers the oculus opening of radius {inner} ({len(intruding)} intruding)",
          not intruding)


def rotation_rows(cframe):
    return tuple(cframe[start:start + 3] for start in (3, 6, 9))


def roblox_wall_centre_dot(wall):
    cframe = wall["roblox"]["cframe"]
    x, _, z = cframe[:3]
    # The landmark import maps the wall's authored local -Y to model -Z.
    local_face = (0, 0, -1)
    face_x, _, face_z = (math.sumprod(row, local_face) for row in rotation_rows(cframe))
    return math.sumprod((face_x, face_z), (-x, -z)) / math.hypot(x, z)


def is_orthonormal(rows):
    return all(
        math.isclose(math.sumprod(a, b), float(i == j), abs_tol=1e-12)
        for i, a in enumerate(rows) for j, b in enumerate(rows)
    )


def determinant(rows):
    a, b, c = rows
    cross = (b[1] * c[2] - b[2] * c[1], b[2] * c[0] - b[0] * c[2], b[0] * c[1] - b[1] * c[0])
    return math.sumprod(a, cross)


def main():
    results = []

    def check(label, passed):
        results.append(bool(passed))
        print(f"{'PASS' if passed else 'FAIL'} {label}")

    plan = layout.plan()
    pieces = defaultdict(list)
    for instance in plan["instances"]:
        pieces[instance["piece"]].append(instance)
    walls = pieces["Underhall_ShellWall"]
    haunches = pieces["Underhall_ShellHaunch"]
    all_ceiling = pieces["Underhall_ShellCeiling"]
    ceiling = [t for t in all_ceiling if not t.get("collar")]
    collar = [t for t in all_ceiling if t.get("collar")]
    omitted = plan["omitted_ceiling"]
    runs = {
        "south": (0, -126, -132, 132, 180, (0, 1)),
        "north": (0, 126, -132, 132, 0, (0, -1)),
        "east": (1, 132, -126, 126, 270, (-1, 0)),
        "west": (1, -132, -126, 126, 90, (1, 0)),
    }
    check("24 walls at floor level", len(walls) == 24 and all(w["position"][2] == 0 for w in walls))
    red_gaps = {}
    for side, (axis, line, start, end, yaw, normal) in runs.items():
        slices = [wall for wall in walls if wall["position"][1 - axis] == line]
        centres = [wall["position"][axis] for wall in slices]
        check(f"{side} wall has six slices and covers [{start}, {end}]",
              len(centres) == 6 and not coverage_gaps(centres, 48, start, end))

        inward = []
        centre_dots = []
        for wall in slices:
            x, y, _ = wall["position"]
            radians = math.radians(wall["yaw_deg"])
            face_x, face_y = math.sin(radians), -math.cos(radians)
            normal_dot = face_x * normal[0] + face_y * normal[1]
            centre_dots.append((-x * face_x - y * face_y) / math.hypot(x, y))
            inward.append(wall["yaw_deg"] == yaw and normal_dot > 0.9)
        min_centre_dot = min(centre_dots, default=0)
        # The end slices see the centre diagonally, so their radial dots are below 0.9.
        check(f"{side} wall yaw {yaw} points inward (minimum centre dot {min_centre_dot:.3f})",
              bool(inward) and all(inward) and min_centre_dot > 0)
        roblox_dot = min((roblox_wall_centre_dot(wall) for wall in slices), default=0)
        check(f"{side} Roblox wall face points inward (minimum centre dot {roblox_dot:+.3f})",
              roblox_dot > 0)
        if side in ("south", "north"):
            red_gaps[side] = coverage_gaps(centres, 40, start, end)

    print("Red run: use width 40 with the real six-slice centres, without re-planning.")
    for side, gaps in red_gaps.items():
        positions = ", ".join(f"{start:g} to {end:g}" for start, end in gaps)
        check(f"red run detects {side} wall gaps at X {positions or '(none)'}", bool(gaps))

    wall_keys = Counter((w["position"][0], w["position"][1], w["yaw_deg"], w["mirror_x"]) for w in walls)
    haunch_keys = Counter((h["position"][0], h["position"][1], h["yaw_deg"], h["mirror_x"]) for h in haunches)
    check("one matching haunch at Z 38 per wall",
          wall_keys == haunch_keys and all(count == 1 for count in wall_keys.values())
          and all(h["position"][2] == 38 for h in haunches))

    grid = [(t["position"][:2], t["mirror_x"], t["mirror_y"]) for t in ceiling]
    grid += [(t["centre"], t["mirror_x"], t["mirror_y"]) for t in omitted]
    columns, rows = defaultdict(set), defaultdict(set)
    for (x, y), mirror_x, mirror_y in grid:
        columns[x].add(mirror_x)
        rows[y].add(mirror_y)
    check("kept and omitted tiles form a complete 5 by 5 grid",
          len(columns) == len(rows) == 5
          and Counter(tuple(xy) for xy, _, _ in grid) == Counter(product(columns, rows)))
    check("ceiling rectangle is covered before omission",
          not coverage_gaps(columns, 48, -110, 110) and not coverage_gaps(rows, 48, -104, 104))
    check("one X mirror per ceiling column", all(len(flags) == 1 for flags in columns.values()))
    check("one Y mirror per ceiling row", all(len(flags) == 1 for flags in rows.values()))
    check("all ceiling pivots at Z 65 and yaw 0",
          all(t["position"][2] == 65 and t["yaw_deg"] == 0 for t in ceiling))
    check("omitted tiles are within the oculus clearance and record their distances",
          bool(omitted) and all(oculus_distance(t["centre"]) < 24
          and math.isclose(t["closest_point_distance"], oculus_distance(t["centre"])) for t in omitted))
    check("kept ceiling tiles clear the oculus", all(oculus_distance(t["position"][:2]) >= 24 for t in ceiling))
    check("collar tiles keep 23 studs from the oculus centre and record their distances",
          bool(collar) and all(oculus_distance(t["position"][:2]) >= 23
          and math.isclose(t["closest_point_distance"], oculus_distance(t["position"][:2]))
          and t["position"][2] == 65 and t["yaw_deg"] == 0 for t in collar))
    check_ceiling_coverage(check, plan, all_ceiling)
    column_centres, row_centres = sorted(columns), sorted(rows)
    check("omitted grid indices identify their centres",
          all(t["centre"] == [column_centres[t["column"]], row_centres[t["row"]]] for t in omitted))

    lip = pieces["Underhall_SinkholeLip"]
    check("one sinkhole lip at the floor-level shaft axis",
          len(lip) == 1 and lip[0]["position"] == [8, 72, 0] and lip[0]["yaw_deg"] == 0)
    check("wall, haunch and lip Y mirrors are null",
          all(t["mirror_y"] is None for t in walls + haunches + lip))

    corners = plan["corner_overlaps"]
    check("eight wall end slices record their corner contacts",
          len(corners) == 8 and {c["slice"] for c in corners} ==
          {f"{side}[{index}]" for side in runs for index in (0, 5)})

    tunnel = plan["tunnel_mouth_haunch"]
    tunnel_y = plan["constants"]["tunnel_y"]
    expected_tunnel = [
        {"position": h["position"], "mirror_x": h["mirror_x"]}
        for h in haunches if h["position"][0] == 132 and abs(h["position"][1] - tunnel_y) <= 24
    ]
    check("all listed east-wall tunnel haunches cover Y -20",
          tunnel_y == layout.TUNNEL_Y == -20 and bool(tunnel) and tunnel == expected_tunnel)

    check("piece counts match their instance lists",
          plan["counts"] == {**{piece: len(items) for piece, items in pieces.items()},
                             "ceiling_collar": len(collar), "omitted_ceiling": len(omitted)})

    expected_variants = {
        "Underhall_ShellWall": ("Underhall_ShellWall", False, False),
        "Underhall_ShellWall_M": ("Underhall_ShellWall", True, False),
        "Underhall_ShellHaunch": ("Underhall_ShellHaunch", False, False),
        "Underhall_ShellHaunch_M": ("Underhall_ShellHaunch", True, False),
        "Underhall_ShellCeiling": ("Underhall_ShellCeiling", False, False),
        "Underhall_ShellCeiling_MX": ("Underhall_ShellCeiling", True, False),
        "Underhall_ShellCeiling_MY": ("Underhall_ShellCeiling", False, True),
        "Underhall_ShellCeiling_MXY": ("Underhall_ShellCeiling", True, True),
        "Underhall_SinkholeLip": ("Underhall_SinkholeLip", False, False),
    }
    variants = {v["name"]: (v["piece"], v["mirror_x"], v["mirror_y"]) for v in plan["variants"]}
    check("catalog lists each named variant once with its base piece and mirror axes",
          len(plan["variants"]) == len(expected_variants) and variants == expected_variants
          and all(isinstance(v[axis], bool) for v in plan["variants"] for axis in ("mirror_x", "mirror_y")))
    check("every instance resolves to the variant for its piece and mirror flags",
          all(variants.get(i["variant"]) == (i["piece"], i["mirror_x"], bool(i["mirror_y"]))
              for i in plan["instances"]))

    roblox_placements = []
    for instance in plan["instances"]:
        x, y, z = instance["position"]
        roblox = instance["roblox"]
        roblox_placements.append((roblox, [-x, z, y]))
    check("every Roblox position and CFrame position use the landmark axes",
          all(len(r["cframe"]) == 12 and r["position"] == r["cframe"][:3] == expected
              for r, expected in roblox_placements))
    rotations = [(r["yaw_deg"], rotation_rows(r["cframe"])) for r, _ in roblox_placements]
    check("every Roblox yaw agrees with its CFrame rotation",
          all(math.isclose(math.remainder(yaw - math.degrees(math.atan2(rows[0][2], rows[0][0])), 360),
                           0, abs_tol=1e-12) for yaw, rows in rotations))
    check("every Roblox rotation matrix is orthonormal", all(is_orthonormal(rows) for _, rows in rotations))
    check("every Roblox rotation matrix has determinant +1",
          all(math.isclose(determinant(rows), 1, abs_tol=1e-12) for _, rows in rotations))

    repeat = layout.plan()
    check("default plan is deterministic as a dict", plan == repeat)
    check("default plan is deterministic as JSON", json.dumps(plan) == json.dumps(repeat))

    passed = sum(results)
    failed = len(results) - passed
    print(f"{passed} passed, {failed} failed")
    return int(failed > 0)


if __name__ == "__main__":
    if sys.argv[1:] == ["--flip-roblox-yaw"]:
        print("Red run with the Roblox yaw sign flipped.")
        with patch.object(layout, "_roblox_yaw", new=lambda yaw: -yaw):
            sys.exit(main())
    sys.exit(main())
