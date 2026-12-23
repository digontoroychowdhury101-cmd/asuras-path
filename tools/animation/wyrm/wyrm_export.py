"""Write Skarn's (the Azure Wyrm's) baked clips as Roblox KeyframeSequences keyed on his skin bones.

    python tools/animation/wyrm/wyrm_export.py        # every bake in work/wyrm_anim/bake/ -> assets/animations/azure_wyrm/

Same file shape as tools/animation/titan/titan_export.py: each Keyframe holds one pose tree that mirrors the worn skin,
the containers in data/layout.json (the skin's "model" MeshPart, then RootPart, as the 8 Dec Edit query of
ServerStorage.AsuraAssets.AsuraBoss_AzureWyrm_P1 found), then his 46-bone hierarchy from data/rest.json. A container,
and any bone the clip leaves at rest, has Weight 0 (an unkeyed joint), so a clip drives only the bones it moves.

Every limb pose is rotation only (tools/test_animation_rigidity.py). Root alone carries a position: the hover's heave,
the takeoff's spring, the landing's settle. wyrm_clips.py already writes it in Root's own rest frame in studs at
scale 1. Keys are the 30 fps bake thinned where slerp (and lerp, for Root) between kept keys stays within TOL_DEG and
TOL_STUDS; contact frames are always kept. File names are the AsuraBossAnimations keys: AzureWyrm_P1_<Clip>.rbxmx.
"""
import json
import math
import re
from pathlib import Path

import numpy as np

from wyrm_clips import TAKEOFF_BEAT  # where Takeoff hands over to the beat (BossFlight TakeoffBeat)

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
BAKE = ROOT / "work" / "wyrm_anim" / "bake"
OUT = ROOT / "assets" / "animations" / "azure_wyrm"
PRIORITY = {"Idle": 0, "Movement": 1, "Action": 2, "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000}
TOL_DEG = 0.2
TOL_STUDS = 0.01
LOOK = "AzureWyrm"
PHASE = 1
_ref = [0]


def ref():
    _ref[0] += 1
    return "RBX%08X" % _ref[0]


def qmat(q):
    w, x, y, z = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def slerp(a, b, u):
    a, b = np.array(a), np.array(b)
    d = float(np.dot(a, b))
    if d < 0:
        b, d = -b, -d
    if d > 0.9995:
        q = a + (b - a) * u
        return q / np.linalg.norm(q)
    th = math.acos(d)
    return (math.sin((1 - u) * th) * a + math.sin(u * th) * b) / math.sin(th)


def qangle(a, b):
    return math.degrees(2 * math.acos(min(1.0, abs(float(np.dot(a, b))))))


def thin(frames, bones, keep_times):
    keep = [0]
    n = len(frames)
    i = 0
    while i < n - 1:
        j = i + 2
        while j < n:
            ok = True
            for k in range(i + 1, j):
                if any(abs(frames[k]["t"] - c) < 1e-6 for c in keep_times):
                    ok = False
                    break
                u = (frames[k]["t"] - frames[i]["t"]) / (frames[j]["t"] - frames[i]["t"])
                a, b = np.array(frames[i]["root"]), np.array(frames[j]["root"])
                if np.linalg.norm(a + (b - a) * u - np.array(frames[k]["root"])) > TOL_STUDS:
                    ok = False
                    break
                for bone in bones:
                    if qangle(slerp(frames[i]["q"][bone], frames[j]["q"][bone], u), np.array(frames[k]["q"][bone])) > TOL_DEG:
                        ok = False
                        break
                if not ok:
                    break
            if not ok:
                break
            j += 1
        i = j - 1
        keep.append(i)
    return sorted(set(keep + [n - 1]))


def cframe(R, p=(0.0, 0.0, 0.0)):
    vals = list(p) + [R[i, j] for i in range(3) for j in range(3)]
    tags = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
    return "".join("<%s>%.6f</%s>" % (t, 0.0 if abs(x) < 5e-7 else x, t) for t, x in zip(tags, vals))


def pose_xml(name, children, frame, moving, indent):
    pad = "\t" * indent
    keyed = name in moving
    R = qmat(frame["q"][name]) if keyed and name in frame["q"] else np.eye(3)
    p = tuple(float(x) for x in frame["root"]) if name == "Root" and keyed else (0.0, 0.0, 0.0)
    kids = "".join(pose_xml(k, children, frame, moving, indent + 1) for k in children.get(name, []))
    return ('%s<Item class="Pose" referent="%s"><Properties><string name="Name">%s</string>'
            '<CoordinateFrame name="CFrame">%s</CoordinateFrame><float name="Weight">%d</float>'
            '<token name="EasingStyle">0</token><token name="EasingDirection">0</token></Properties>\n%s%s</Item>\n'
            % (pad, ref(), name, cframe(R, p), 1 if keyed else 0, kids, pad))


def tree(moving, lead):
    rest = json.loads((HERE / "data" / "rest.json").read_text())["bones"]
    parent = {b["name"]: b["parent"] for b in rest}
    need = set()
    for b in moving:
        while b:
            need.add(b)
            b = parent[b]
    children = {}
    for b in rest:  # rest is parents-first, so siblings keep the rig's order
        if b["name"] in need:
            children.setdefault(b["parent"] or lead[-1], []).append(b["name"])
    for outer, inner in zip(lead, lead[1:]):
        children[outer] = [inner]
    return children


def export(path, lead):
    clip = json.loads(path.read_text())
    moving = clip["bones"]
    name = "%s_P%d_%s" % (LOOK, PHASE, clip["name"])
    children = tree(moving, lead)
    _ref[0] = 0
    rot = [b for b in moving if b in clip["frames"][0]["q"]]
    idx = thin(clip["frames"], rot, clip["contacts"])
    body = "".join('\t<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                   '<float name="Time">%.6f</float></Properties>\n%s\t</Item>\n'
                   % (ref(), clip["frames"][i]["t"], pose_xml(lead[0], children, clip["frames"][i], set(moving), 2)) for i in idx)
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
           '<Item class="KeyframeSequence" referent="%s"><Properties><string name="Name">%s</string>'
           '<bool name="Loop">%s</bool><token name="Priority">%d</token></Properties>\n%s</Item>\n</roblox>\n'
           % (ref(), name, "true" if clip["loop"] else "false", PRIORITY[clip["priority"]], body))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (name + ".rbxmx")).write_text(xml)
    heave = max(float(np.linalg.norm(f["root"])) for f in clip["frames"])
    return name, {"phase": PHASE, "clip": clip["name"], "length": clip["length"], "loop": clip["loop"],
                  "priority": clip["priority"], "contacts": clip["contacts"], "keyframes": len(idx), "bones": len(moving),
                  "travel": clip.get("travel"), "root_peak_studs": round(heave, 3)}


def contract_drift(clips):
    """What in src/shared/BossFlight.luau (the client's contacts, ground paces, edge-clip lengths) disagrees with the clips."""
    text = (ROOT / "src" / "shared" / "BossFlight.luau").read_text(encoding="utf-8")
    problems = []
    for action, body in re.findall(r"(\w+) = \{ ([\d., ]+) \}", text.split("Contacts = table.freeze({", 1)[1].split("}),", 1)[0]):
        want = [float(x) for x in body.split(",")]
        have = clips.get("%s_P%d_%s" % (LOOK, PHASE, action), {}).get("contacts")
        if have is None or len(have) != len(want) or any(abs(a - b) > 1e-6 for a, b in zip(have, want)):
            problems.append("%s contacts %s, clip %s" % (action, want, have))
    for action, pace in re.findall(r"(WalkForward|RunForward) = ([\d.]+)", text.split("Ground = table.freeze(", 1)[1].split(")", 1)[0]):
        have = clips.get("%s_P%d_%s" % (LOOK, PHASE, action), {}).get("travel")
        if have is None or abs(have - float(pace)) > 1e-3:
            problems.append("%s ground pace %s, clip %s" % (action, pace, have))
    for action in ("Takeoff", "Land"):
        want = float(re.search(action + r" = ([\d.]+)", text).group(1))
        have = clips.get("%s_P%d_%s" % (LOOK, PHASE, action), {}).get("length")
        if have is None or abs(have - want) > 1e-6:
            problems.append("%s gait window %s, clip %s" % (action, want, have))
    beat = float(re.search(r"TakeoffBeat = ([\d.]+)", text).group(1))
    if abs(beat - TAKEOFF_BEAT) > 1e-6:
        problems.append("TakeoffBeat %s, wyrm_clips.TAKEOFF_BEAT %s" % (beat, TAKEOFF_BEAT))
    return problems


def stale_bakes(bake):
    """Bakes older than wyrm_clips.py: exporting them would write old motion over committed clips (20 Dec: 14 Dec bakes)."""
    src = (HERE / "wyrm_clips.py").stat().st_mtime
    return [p.stem for p in sorted(bake.glob("*.json")) if p.stat().st_mtime < src]


def main():
    stale = stale_bakes(BAKE)
    if stale:
        raise SystemExit("bakes older than wyrm_clips.py, run 'wyrm_clips.py bake' first: " + ", ".join(stale))
    layout = json.loads((HERE / "data" / "layout.json").read_text())
    clips = {}
    for path in sorted(BAKE.glob("*.json")):
        name, entry = export(path, layout["lead"])
        clips[name] = entry
        print("%-34s %5.2fs %3d keys %2d bones  root %.2f studs" % (name, entry["length"], entry["keyframes"],
                                                                     entry["bones"], entry["root_peak_studs"]))
    (OUT / "manifest.json").write_text(json.dumps({"look": LOOK, "layout": layout, "clips": clips}, indent=1, sort_keys=True) + "\n")
    drift = contract_drift(clips)
    for line in drift:
        print("DRIFT " + line)
    if drift:
        raise SystemExit("BossFlight.luau disagrees with the clips: update its table from the manifest")
    print("BossFlight.luau matches the clips")


if __name__ == "__main__":
    main()
