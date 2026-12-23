"""Check exported animation poses for joint translation and scale."""

import math
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict
from pathlib import Path


ANIMATIONS = Path(__file__).resolve().parents[1] / "assets" / "animations"
TRANSLATION_LIMIT = 0.01  # studs
COLUMN_TOLERANCE = 1e-3
TRANSLATABLE_POSES = {
    "HumanoidRootPart",  # Roblox rig root
    "LowerTorso",  # R15 pelvis
    "Torso",  # R6 torso and hips
    "root",  # lowercase root alias
    "Root",  # custom rig root alias
    "RootPart",  # custom root part alias
    "Glaive",  # independently keyed held weapon
}


def check_clip(path):
    worst_translation = (0.0, "")
    worst_scale = (0.0, "")
    poses = ET.parse(path).findall(".//Item[@class='Pose']")
    if not poses:
        raise ValueError("No poses found")
    for pose in poses:
        name = pose.findtext("Properties/*[@name='Name']")
        frame = pose.find("Properties/CoordinateFrame[@name='CFrame']")
        if name is None or frame is None:
            raise ValueError("Pose is missing Name or CFrame")
        components = {component.tag: float(component.text) for component in frame}
        if not all(math.isfinite(value) for value in components.values()):
            raise ValueError(f"{name} has a non-finite CFrame")
        # Hester's held staff leaves her hand and falls in Death, and only there
        if name not in TRANSLATABLE_POSES and not (name == "Staff" and path.stem.endswith("_Death")):
            distance = math.hypot(*(components[axis] for axis in "XYZ"))
            worst_translation = max(worst_translation, (distance, name))
        for column in range(3):
            length = math.hypot(*(components[f"R{row}{column}"] for row in range(3)))
            worst_scale = max(worst_scale, (abs(length - 1.0), name))

    problems = []
    distance, pose = worst_translation
    if distance > TRANSLATION_LIMIT:
        problems.append(f"{pose} translates {distance:.6f} studs")
    error, pose = worst_scale
    if error > COLUMN_TOLERANCE:
        problems.append(f"{pose} rotation column length differs from 1 by {error:.6f}")
    return problems


def main():
    checked = defaultdict(int)
    failed = defaultdict(int)
    for path in sorted(ANIMATIONS.rglob("*.rbxmx")):
        folder = path.parent.relative_to(ANIMATIONS.parent.parent).as_posix()
        checked[folder] += 1
        try:
            problems = check_clip(path)
        except (ET.ParseError, OSError, ValueError, TypeError, KeyError) as error:
            problems = [str(error)]
        if problems:
            failed[folder] += 1
            print(f"FAIL {ascii(path.name)}: " + ", ".join(ascii(problem) for problem in problems))

    total = sum(checked.values())
    failures = sum(failed.values())
    for folder, count in sorted(checked.items()):
        print(f"{ascii(folder)}: clips={count} failures={failed[folder]}")
    print(f"Total: clips={total} failures={failures}")
    return 1 if failures or not total else 0


if __name__ == "__main__":
    sys.exit(main())
