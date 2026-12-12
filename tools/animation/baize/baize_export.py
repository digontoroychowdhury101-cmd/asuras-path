"""Write Venerable Baize's baked clips as Roblox KeyframeSequences keyed on its skin bones.

    python tools/animation/baize/baize_export.py      # every bake in work/baize_anim/bake_p1/ and bake_p2/

Same file shape as tools/animation/titan/titan_export.py, whose thinning, pose and CFrame writers it reuses: each
Keyframe holds one pose tree mirroring the worn skin, the containers model > RootPart and then the bone hierarchy from
data/rest_p<n>.json. A container, and any bone the clip leaves at rest, has Weight 0, so a clip drives only the bones it
moves. Limb poses are rotation only (tools/test_animation_rigidity.py); Root alone carries a position, in studs at
scale 1 (the bake's studs_per_unit).

Layout: model > RootPart is the measured layout of the Titan, Wu and Wyrm skins, which came through the same GLB
pipeline. Baize's own is not yet probed in Studio; confirm it at B5 (Spine1 30 and Head 20 probe) before trusting a clip.

Files: assets/animations/venerable_baize/VenerableBaize_P<n>_<Clip>.rbxmx, plus manifest.json.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "titan"))
import titan_export as te  # noqa: E402

ROOT = HERE.parents[2]
OUT = ROOT / "assets" / "animations" / "venerable_baize"
LOOK = "VenerableBaize"
LEAD = ["model", "RootPart"]


def tree(moving, phase):
    rest = json.loads((HERE / "data" / ("rest_p%d.json" % phase)).read_text())["bones"]
    parent = {b["name"]: b["parent"] for b in rest}
    need = set()
    for b in moving:
        while b:
            need.add(b)
            b = parent[b]
    children = {}
    for b in rest:  # parents first, so siblings keep the rig's order
        if b["name"] in need:
            children.setdefault(b["parent"] or LEAD[-1], []).append(b["name"])
    for outer, inner in zip(LEAD, LEAD[1:]):
        children[outer] = [inner]
    return children


def export(path):
    clip = json.loads(path.read_text())
    phase, moving, spu = clip["phase"], clip["bones"], clip["studs_per_unit"]
    name = "%s_P%d_%s" % (LOOK, phase, clip["name"])
    children = tree(moving, phase)
    te._ref[0] = 0
    rot_bones = [b for b in moving if b in clip["frames"][0]["q"]]
    markers = clip.get("markers", [])  # footfalls: KeyframeMarker children of the keyframe at their time (as titan_export)
    idx = te.thin(clip["frames"], rot_bones, list(clip["contacts"]) + [m["t"] for m in markers], spu)

    def marks(t):
        return "".join('\t\t<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">%s</string>'
                       '<string name="Value">%s</string></Properties></Item>\n' % (te.ref(), m["name"], m["value"])
                       for m in markers if abs(m["t"] - t) < 1e-6)
    body = "".join('\t<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                   '<float name="Time">%.6f</float></Properties>\n%s%s\t</Item>\n'
                   % (te.ref(), clip["frames"][i]["t"], te.pose_xml(LEAD[0], children, clip["frames"][i], set(moving), spu, 2),
                      marks(clip["frames"][i]["t"]))
                   for i in idx)
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">\n'
           '<Item class="KeyframeSequence" referent="%s"><Properties><string name="Name">%s</string>'
           '<bool name="Loop">%s</bool><token name="Priority">%d</token></Properties>\n%s</Item>\n</roblox>\n'
           % (te.ref(), name, "true" if clip["loop"] else "false", te.PRIORITY[clip["priority"]], body))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / (name + ".rbxmx")).write_text(xml)
    return name, {"phase": phase, "clip": clip["name"], "length": clip["length"], "loop": clip["loop"],
                  "priority": clip["priority"], "contacts": clip["contacts"], "keyframes": len(idx),
                  "bones": len(moving), "rate": clip.get("rate"), "turn_rate": clip.get("turn_rate"),
                  **({"markers": [[m["t"], m["name"], m["value"]] for m in markers]} if markers else {})}


def main():
    clips = {}
    for phase in (1, 2):
        for path in sorted((ROOT / "work" / "baize_anim" / ("bake_p%d" % phase)).glob("*.json")):
            name, entry = export(path)
            clips[name] = entry
            print("%-36s %5.2fs %3d keys %2d bones" % (name, entry["length"], entry["keyframes"], entry["bones"]))
    layout = {"lead": LEAD, "source": "Assumed from the Titan, Wu and Wyrm skins (same GLB pipeline); probe Baize at B5."}
    (OUT / "manifest.json").write_text(json.dumps({"look": LOOK, "layout": layout, "clips": clips}, indent=1, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
