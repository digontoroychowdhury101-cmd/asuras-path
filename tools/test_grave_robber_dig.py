"""M1-03: the camp diggers' idle dig clip (tools/animation/grave_robbers/dig_clip.py).

It loops, bites once on a "Dig" KeyframeMarker whose value names the spade's blade part (GraveRobberCamp.Dig.Blade,
which Footsteps.dig looks up), lifts before that bite, and moves limbs by joint rotation only (the animation rules).
"""
import math
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLIP = ROOT / "assets/animations/grave_robbers/GraveRobberDigger_Dig.rbxmx"
ROOTS = {"HumanoidRootPart", "LowerTorso"}  # the only poses that may translate

failed = 0


def check(name, ok):
    global failed
    print(("PASS " if ok else "FAIL ") + name)
    failed += 0 if ok else 1


def prop(item, name):
    return item.find("Properties/*[@name='%s']" % name)


sequence = ET.parse(CLIP).getroot().find("Item[@class='KeyframeSequence']")
check("the clip is a looping KeyframeSequence", sequence is not None and prop(sequence, "Loop").text == "true")
markers = sequence.findall(".//Item[@class='KeyframeMarker']")
camp = (ROOT / "src/shared/GraveRobberCamp.luau").read_text(encoding="utf-8")
blade = re.search(r'Blade = \{ Name = "(\w+)"', camp).group(1)
check("one Dig marker, naming the spade's blade part (%s)" % blade, len(markers) == 1
      and prop(markers[0], "Name").text == "Dig" and prop(markers[0], "Value").text == blade)
bite = [float(prop(k, "Time").text) for k in sequence.findall("Item[@class='Keyframe']") if k.find("Item[@class='KeyframeMarker']") is not None]
check("the bite comes after an anticipation lift (t > 0.5 s)", len(bite) == 1 and bite[0] > 0.5)
worst = 0.0
for pose in sequence.iter("Item"):
    if pose.get("class") != "Pose" or prop(pose, "Name").text in ROOTS:
        continue
    frame = prop(pose, "CFrame")
    worst = max(worst, math.hypot(*(float(frame.find(a).text) for a in "XYZ")))
check("no limb joint translates (worst %.4f studs)" % worst, worst < 0.01)
print("grave robber dig: %d failed" % failed)
sys.exit(1 if failed else 0)
