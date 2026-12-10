"""Write the Slumbering Titan's baked clips as Roblox KeyframeSequences keyed on his skin bones.

    python tools/animation/titan/titan_export.py      # every bake in work/titan_anim/bake/ -> assets/animations/slumbering_titan/

Same file shape as tools/animation/wu/wu_export.py (whose notes hold the measured facts): each Keyframe holds one pose
tree that mirrors the worn skin, the containers named in data/layout.json and then his bone hierarchy from
data/rest.json. A container, and any bone the clip leaves at rest, has Weight 0 (an unkeyed joint), so a clip drives
only the bones it moves.

Every limb pose is rotation only (tools/test_animation_rigidity.py). Root alone carries a position: the bob, the crouch,
the weight shift of a stomp, the kneel. titan_clips.py bakes it in Root's own rest frame in rig units; here it becomes
studs at scale 1 (STUDS_PER_UNIT). Bone.Transform applies in the bone's own frame, so the offset rides the boss's
facing. Keys are the 30 fps bake thinned where linear slerp (and lerp, for Root) between kept keys stays within
TOL_DEG and TOL_STUDS; contact frames are always kept. File names are the AsuraBossAnimations keys:
SlumberingTitan_P1_<Clip>.rbxmx.
"""
import json
import math
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
BAKE = ROOT / "work" / "titan_anim" / "bake"
OUT = ROOT / "assets" / "animations" / "slumbering_titan"
PRIORITY = {"Idle": 0, "Movement": 1, "Action": 2, "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000}
TOL_DEG = 0.2
TOL_STUDS = 0.01
LOOK = "SlumberingTitan"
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


def thin(frames, bones, keep_times, spu):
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
                lerp = np.array(frames[i]["loc"]) + (np.array(frames[j]["loc"]) - np.array(frames[i]["loc"])) * u
                if np.linalg.norm(lerp - np.array(frames[k]["loc"])) * spu > TOL_STUDS:
                    ok = False
                    break
                for b in bones:
                    if qangle(slerp(frames[i]["q"][b], frames[j]["q"][b], u), np.array(frames[k]["q"][b])) > TOL_DEG:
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


def pose_xml(name, children, frame, moving, spu, indent):
    pad = "\t" * indent
    keyed = name in moving
    R = qmat(frame["q"][name]) if keyed and name in frame["q"] else np.eye(3)
    p = tuple(float(x) * spu for x in frame["loc"]) if name == "Root" and keyed else (0.0, 0.0, 0.0)
    kids = "".join(pose_xml(k, children, frame, moving, spu, indent + 1) for k in children.get(name, []))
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
    moving, spu = clip["bones"], clip["studs_per_unit"]
    name = "%s_P%d_%s" % (LOOK, PHASE, clip["name"])
    children = tree(moving, lead)
    _ref[0] = 0
    rot_bones = [b for b in moving if b in clip["frames"][0]["q"]]
    markers = clip.get("markers", [])  # footfalls and impacts: KeyframeMarker children of the keyframe at their time
    idx = thin(clip["frames"], rot_bones, list(clip["contacts"]) + [m["t"] for m in markers], spu)

    def marks(t):
        return "".join('\t\t<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">%s</string>'
                       '<string name="Value">%s</string></Properties></Item>\n' % (ref(), m["name"], m["value"])
                       for m in markers if abs(m["t"] - t) < 1e-6)
    body = "".join('\t<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                   '<float name="Time">%.6f</float></Properties>\n%s%s\t</Item>\n'
                   % (ref(), clip["frames"][i]["t"], pose_xml(lead[0], children, clip["frames"][i], set(moving), spu, 2),
                      marks(clip["frames"][i]["t"])) for i in idx)
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
           '<Item class="KeyframeSequence" referent="%s"><Properties><string name="Name">%s</string>'
           '<bool name="Loop">%s</bool><token name="Priority">%d</token></Properties>\n%s</Item>\n</roblox>\n'
           % (ref(), name, "true" if clip["loop"] else "false", PRIORITY[clip["priority"]], body))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (name + ".rbxmx")).write_text(xml)
    return name, {"phase": PHASE, "clip": clip["name"], "length": clip["length"], "loop": clip["loop"],
                  "priority": clip["priority"], "contacts": clip["contacts"], "keyframes": len(idx), "bones": len(moving),
                  "rate": clip.get("rate"), "turn_rate": clip.get("turn_rate"),
                  **({"markers": [[m["t"], m["name"], m["value"]] for m in markers]} if markers else {})}


def main():
    layout = json.loads((HERE / "data" / "layout.json").read_text())
    clips = {}
    for path in sorted(BAKE.glob("*.json")):
        name, entry = export(path, layout["lead"])
        clips[name] = entry
        print("%-36s %5.2fs %3d keys %2d bones" % (name, entry["length"], entry["keyframes"], entry["bones"]))
    (OUT / "manifest.json").write_text(json.dumps({"look": LOOK, "layout": layout, "clips": clips}, indent=1, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
