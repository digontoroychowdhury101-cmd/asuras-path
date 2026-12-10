"""Upload the Slumbering Titan's clips from the open Studio (Edit) and record the read-back ids, then register them.

    python tools/animation/titan/titan_publish.py STUDIO_ID [SlumberingTitan_P1_Idle ...]  # upload (hold studio.lock)
    python tools/animation/titan/titan_publish.py --register                               # merge ids into AsuraBossAnimations

A copy of tools/animation/wu/wu_publish.py with the Titan's paths and look (kept separate so either can change alone).
Each clip is rebuilt in Studio from assets/animations/slumbering_titan/<name>.rbxmx, uploaded with
AssetService:CreateAssetAsync, and read back with KeyframeSequenceProvider. A clip counts as published only when the
read-back keyframe count equals the count sent. Results merge into assets/animations/slumbering_titan/published.json as
{name: {id, keyframes, length}}. --register then writes them into
assets/animations/general_zhao/AsuraBossAnimations.model.json as Animation children, replacing any SlumberingTitan_ ones.
BossAppearance.bindAnimations copies each child named <Look>_... onto the actor as AsuraBossAnimation_<name>.
"""
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
BASE = ROOT / "assets" / "animations" / "slumbering_titan"
FOLDER = ROOT / "assets" / "animations" / "general_zhao" / "AsuraBossAnimations.model.json"
TAGS = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]

BUILD = """local FRAMES = {%s}
local PRIORITIES = {[0]=Enum.AnimationPriority.Idle, [1]=Enum.AnimationPriority.Movement, [2]=Enum.AnimationPriority.Action,
	[3]=Enum.AnimationPriority.Action2, [4]=Enum.AnimationPriority.Action3, [5]=Enum.AnimationPriority.Action4, [1000]=Enum.AnimationPriority.Core}
local seq = Instance.new("KeyframeSequence")
seq.Name, seq.Loop, seq.Priority = "%s", %s, PRIORITIES[%d]
local function pose(spec, parent)
	local p = Instance.new("Pose")
	p.Name = spec[1]
	local c = spec[2]
	p.CFrame = CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
	p.EasingStyle, p.EasingDirection = Enum.PoseEasingStyle.Linear, Enum.PoseEasingDirection.In
	p.Weight = spec[4]
	for _, child in spec[3] do pose(child, p) end
	p.Parent = parent
end
local MARKS = 0
for _, f in FRAMES do
	local k = Instance.new("Keyframe")
	k.Time = f[1]
	pose(f[2], k)
	for _, m in f[3] or {} do
		local mk = Instance.new("KeyframeMarker")
		mk.Name, mk.Value = m[1], m[2]
		mk.Parent = k
		MARKS += 1
	end
	k.Parent = seq
end
"""

PUBLISH = """local AssetService = game:GetService("AssetService")
local ok, result, id = pcall(function()
	return AssetService:CreateAssetAsync(seq, Enum.AssetType.Animation, { Name = seq.Name, Description = "Asura's Path Slumbering Titan boss clip" })
end)
if not ok then return { error = tostring(result) } end
if result ~= Enum.CreateAssetResult.Success then return { error = tostring(result) } end
local back = game:GetService("KeyframeSequenceProvider"):GetKeyframeSequenceAsync("rbxassetid://" .. id)
local last, marks = 0, 0
for _, k in back:GetKeyframes() do
	last = math.max(last, k.Time)
	marks += #k:GetMarkers()
end
return { name = seq.Name, id = id, keyframes = #back:GetKeyframes(), sent = #FRAMES, length = last, loop = back.Loop, priority = tostring(back.Priority),
	markers = marks, markers_sent = MARKS }
"""


def pose_lua(item):
    props = item.find("Properties")
    name = props.find("string[@name='Name']").text
    cf = props.find("CoordinateFrame[@name='CFrame']")
    nums = ",".join("%.5f" % float(cf.find(t).text) for t in TAGS)
    kids = ",".join(pose_lua(k) for k in item.findall("Item[@class='Pose']"))
    weight = props.find("float[@name='Weight']").text
    return '{"%s",{%s},{%s},%s}' % (name, nums, kids, weight)


def script(name):
    seq = ET.parse(BASE / (name + ".rbxmx")).getroot().find("Item")
    props = seq.find("Properties")
    loop = props.find("bool[@name='Loop']").text == "true"
    priority = int(props.find("token[@name='Priority']").text)
    def marks(kf):
        return ",".join('{"%s","%s"}' % (m.find("Properties/string[@name='Name']").text, m.find("Properties/string[@name='Value']").text)
                        for m in kf.findall("Item[@class='KeyframeMarker']"))
    frames = ["{%.5f,%s,{%s}}" % (float(kf.find("Properties/float[@name='Time']").text), pose_lua(kf.find("Item[@class='Pose']")), marks(kf))
              for kf in seq.findall("Item[@class='Keyframe']")]
    return BUILD % (",".join(frames), name, "true" if loop else "false", priority) + PUBLISH


def publish(studio, wanted):
    sys.path.insert(0, str(ROOT / "tools"))
    from studio_mcp import Client  # noqa: E402
    manifest = json.loads((BASE / "manifest.json").read_text())["clips"]
    out_path = BASE / "published.json"
    published = json.loads(out_path.read_text()) if out_path.exists() else {}
    client = Client()
    failed = 0
    try:
        for name in wanted or sorted(manifest):
            ok, text = client.call("execute_luau", {"code": script(name), "datamodel_type": "Edit", "studio_id": studio})
            try:
                result = json.loads(text[text.index("{"):text.rindex("}") + 1])
            except ValueError:
                result = {"error": text[:300]}
            if not ok or "error" in result or result.get("keyframes") != result.get("sent") \
                    or result.get("markers", 0) != result.get("markers_sent", 0):
                failed += 1
                print("FAIL", name, result)
                continue
            published[name] = {"id": "rbxassetid://%s" % result["id"], "keyframes": result["keyframes"], "length": result["length"]}
            out_path.write_text(json.dumps(published, indent=2, sort_keys=True) + "\n")
            print("OK", name, published[name]["id"], result["keyframes"], "keyframes")
    finally:
        client.close()
    return failed


def register():
    published = json.loads((BASE / "published.json").read_text())
    manifest = json.loads((BASE / "manifest.json").read_text())["clips"]
    missing = sorted(set(manifest) - set(published))
    if missing:
        raise SystemExit("not published: " + ", ".join(missing))
    data = json.loads(FOLDER.read_text())
    data["children"] = [c for c in data["children"] if not c["name"].startswith("SlumberingTitan_")]
    for name in sorted(manifest):
        data["children"].append({"name": name, "className": "Animation", "properties": {"AnimationId": published[name]["id"]}})
    FOLDER.write_text(json.dumps(data, indent=2) + "\n")
    print(len(data["children"]), "animations,", len(manifest), "SlumberingTitan")


if __name__ == "__main__":
    if sys.argv[1:2] == ["--register"]:
        register()
    else:
        sys.exit(1 if publish(sys.argv[1], sys.argv[2:]) else 0)
