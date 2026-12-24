"""The Oath-Bound Monk's new body in Studio, built from his two uploaded files.

    python tools/animation/opening_cast/listener_template.py body FINALDIR     # writes body.json: what the files hold, and the ids Roblox gave them (work/pipeline/uploads.json)
    python tools/animation/opening_cast/listener_template.py ids               # his 31 move ids from published.json into AnimationCatalog's NEW_MONK
    python tools/animation/opening_cast/listener_template.py edit STUDIO_ID    # into ServerStorage.AsuraAssets in Edit, to be saved. The game shows him from then on (BossSkin.resolve)
    build(True) gives the Luau for a Play: there he lives in that Play's library only and is gone at Stop (tools/qa/listener_take.py)

Nobody has read back a boned file uploaded this way before, so nothing about it is assumed: the import's place, turn and size are worked out from the pieces' own centres
and from the skeleton, and it stops, with the names and numbers, if any piece, bone, map or limb is not within 0.01 studs of the model that was checked.
"""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = ROOT / "assets/animations/opening_cast/listener"
NAME = "AsuraBoss_CorruptWanderingMonk_V1"
FILES = {"robe": "Listener_v1_Robe.glb", "props": "Listener_v1_Props.glb"}

LUAU = r"""local BODY = game:GetService("HttpService"):JSONDecode([==[%s]==])
local NAME, PLAY = "%s", %s
local V = function(t) return Vector3.new(t[1], t[2], t[3]) end
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsRunning() == PLAY, "STOP: wrong mode")
local library = game:GetService("ServerStorage"):FindFirstChild("AsuraAssets")
assert(library, "STOP: no AsuraAssets")
assert(not library:FindFirstChild(NAME), "STOP: " .. NAME .. " is in the library already")
local LIMIT, notes = 0.01, {}

local function load(what)
	local model = game:GetService("InsertService"):LoadAsset(BODY.ids[what])
	local parts, bones = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") then table.insert(parts, d) elseif d:IsA("Bone") then table.insert(bones, d) end
	end
	return model, parts, bones
end
-- The turn about Y and the move that lay the import on the model that was checked, and how far the worst point still is.
local function fit(points)
	local best, worst = nil, math.huge
	for quarter = 0, 3 do
		local turn, move, far = CFrame.Angles(0, quarter * math.pi / 2, 0), Vector3.zero, 0
		for _, p in points do move += (p[2] - turn * p[1]) / #points end
		local at = CFrame.new(move) * turn
		for _, p in points do far = math.max(far, (at * p[1] - p[2]).Magnitude) end
		if far < worst then best, worst = at, far end
	end
	return best, worst
end
local function settle(what, model, pairsOf)
	local points = pairsOf()
	local here, there = 0, 0
	for i = 2, #points do
		here += (points[i][1] - points[1][1]).Magnitude
		there += (points[i][2] - points[1][2]).Magnitude
	end
	local scale = there / here
	if math.abs(scale - 1) > 0.001 then
		model:ScaleTo(model:GetScale() * scale)
		points = pairsOf()
	end
	local at, worst = fit(points)
	local _, yaw = at:ToOrientation()
	table.insert(notes, string.format("%%s: came at %%.4f of his size, turned %%.0f degrees, worst point %%.4f studs off", what, 1 / scale, math.deg(yaw), worst))
	assert(worst < LIMIT, "STOP: " .. table.concat(notes, "; "))
	return at
end
local function checkBox(p, rest, info)
	local _, _, _, a, b, c, d, e, f, g, h, i = rest:GetComponents()
	local s = p.Size
	local size = Vector3.new(math.abs(a) * s.X + math.abs(b) * s.Y + math.abs(c) * s.Z, math.abs(d) * s.X + math.abs(e) * s.Y + math.abs(f) * s.Z, math.abs(g) * s.X + math.abs(h) * s.Y + math.abs(i) * s.Z)
	local off = math.max((rest.Position - V(info.centre)).Magnitude, (size - V(info.size)).Magnitude)
	assert(off < LIMIT * 2, string.format("STOP: %%s is %%.4f studs off in place or size (size %%s)", p.Name, off, tostring(size)))
	local s_ = p:FindFirstChildOfClass("SurfaceAppearance")
	assert(s_, "STOP: " .. p.Name .. " has no surface")
	for _, map in { "ColorMapContent", "NormalMapContent", "RoughnessMapContent", "MetalnessMapContent" } do
		local content = (s_ :: any)[map]
		assert(content and content.Uri and content.Uri ~= "", "STOP: " .. p.Name .. " has no " .. map)
	end
end

-- where a stock limb rests from the root, by its joints: BossRigs.apply moves the pivots and never the limbs
local rig = game:GetService("Players"):CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
local function restOf(limb)
	if limb.Name == "HumanoidRootPart" then return CFrame.identity end
	for _, j in limb:GetChildren() do
		if j:IsA("Motor6D") and j.Part1 == limb then return restOf(j.Part0) * j.C0 * j.C1:Inverse() end
		if j:IsA("AnimationConstraint") and j.Attachment1 and j.Attachment1.Parent == limb then
			return restOf(j.Attachment0.Parent) * j.Attachment0.CFrame * j.Attachment1.CFrame:Inverse()
		end
	end
	error("STOP: " .. limb.Name .. " hangs from no joint")
end
local rest = {}
for name, at in BODY.rest do
	rest[name] = restOf(rig:FindFirstChild(name))
	local off = (rest[name].Position - V(at)).Magnitude
	assert(off < LIMIT, string.format("STOP: the game's %%s rests %%.4f studs from where his moves were made", name, off))
end
rig:Destroy()

local template = Instance.new("Model")
template.Name = NAME
local count = 0
local function take(p, name, at, bone, limbRest)
	local place = at * p.CFrame
	checkBox(p, place, BODY.pieces[name])
	p.Name = name
	p.CFrame = place
	local bind = Instance.new("Attachment")
	bind.Name, bind.CFrame, bind.Parent = "AsuraBind", place:Inverse() * limbRest, p
	p:SetAttribute("AsuraBone", bone)
	p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, true, false, false, false, true
	pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end) -- Edit only
	p.Parent = template
	count += 1
end

-- his 14 stiff pieces, each on its own limb
local props, parts = load("props")
local seen, names = {}, {}
for _, p in parts do seen[p.Name] = (seen[p.Name] or 0) + 1; table.insert(names, p.Name) end
for name in BODY.pieces do
	assert(name == BODY.robe or seen[name] == 1, "STOP: no single piece called " .. name .. ". It came with: " .. table.concat(names, ", "))
end
assert(#parts == 14, "STOP: " .. #parts .. " stiff pieces, not 14")
local at = settle("stiff pieces", props, function()
	local points = {}
	for _, p in parts do table.insert(points, { p.Position, V(BODY.pieces[p.Name].centre) }) end
	return points
end)
for _, p in parts do
	local limb = string.gsub(p.Name, "^Listener_", "")
	take(p, p.Name, at, limb, rest[limb])
end

-- his skirt: one mesh and its skeleton, on the root (BossCloth turns every bone)
local robe, meshes, bones = load("robe")
assert(#meshes == 1, "STOP: the skirt came as " .. #meshes .. " meshes")
local found, bonesSeen = {}, 0
for _, b in bones do
	if BODY.bones[b.Name] then assert(not found[b.Name], "STOP: two bones called " .. b.Name); found[b.Name] = b; bonesSeen += 1 end
end
assert(found.Root and bonesSeen == BODY.boneCount, string.format("STOP: %%d of his %%d bones came", bonesSeen, BODY.boneCount))
for name, b in found do
	if name == "Root" then continue end
	assert(b.Parent == found.Root, "STOP: " .. name .. " hangs from " .. tostring(b.Parent) .. ", not from Root")
	assert(b.CFrame.UpVector.Y > 0.9999 and b.CFrame.LookVector.Z < -0.9999, "STOP: " .. name .. " came turned") -- BossCloth takes every bone as straight in Root
end
local lie = settle("skirt", robe, function()
	local points = {}
	for name, b in found do table.insert(points, { b.WorldPosition, V(BODY.bones[name]) }) end
	return points
end)
local skirt = meshes[1]
local holder = found.Root:FindFirstAncestorWhichIsA("BasePart")
assert(holder, "STOP: the skeleton is in no part")
local joints = {}
for _, d in robe:GetDescendants() do if d:IsA("Motor6D") or d:IsA("Weld") then table.insert(joints, d) end end
take(skirt, BODY.robe, lie, "HumanoidRootPart", CFrame.identity)
skirt:SetAttribute("AsuraSkinned", "true")
skirt.DoubleSided = true -- a lifted panel shows its lining
local how = "bones in the mesh"
if holder ~= skirt then
	holder.CFrame = lie * holder.CFrame
	holder.Transparency, holder.Anchored, holder.Massless, holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = 1, true, true, false, false, false, false
	holder.Parent = template
	local jointed = false
	for _, j in joints do
		if (j.Part0 == holder and j.Part1 == skirt) or (j.Part0 == skirt and j.Part1 == holder) then j.Parent, jointed = skirt, true end
	end
	if not jointed then -- without a joint to the bones' part the skirt draws frozen
		local j = Instance.new("Motor6D")
		j.Name, j.Part0, j.Part1, j.C0, j.Parent = "SkirtMotor6D", holder, skirt, holder.CFrame:ToObjectSpace(skirt.CFrame), skirt
	end
	how = "bones in " .. holder.Name .. (if jointed then ", joint as imported" else ", joint added")
end
props:Destroy()
robe:Destroy()
template.WorldPivot = CFrame.identity
template:SetAttribute("AsuraCastVersion", 1)
template.Parent = library
local size = template:GetExtentsSize()
return string.format("BUILT %%s: %%d pieces, %%d bones (%%s), %%.2f studs tall; %%s", NAME, count, bonesSeen, how, size.Y, table.concat(notes, "; "))
"""


def body(final):
    """What his two files hold, in the axes the game uses."""
    import numpy as np
    for p in ("tools/blender/opening_cast", "tools/blender/shen_import", "tools/blender/bull_import", "tools/animation/opening_cast"):
        sys.path.insert(0, str(ROOT / p))
    import listener_rig as L
    import listener_skin as S
    listed = json.loads((main_checkout() / "work/pipeline/uploads.json").read_text(encoding="utf-8"))
    out = {"robe": S.ROBE, "ids": {}, "sha256": {}, "pieces": {}, "bones": {}, "rest": {}}
    for what, file in FILES.items():
        data = (Path(final) / file).read_bytes()
        sha = hashlib.sha256(data).hexdigest()
        out["sha256"][what] = sha
        if listed.get(sha, {}).get("ok"):
            out["ids"][what] = int(listed[sha]["id"])
        pieces, g = S.meshes(Path(final) / file)
        for name, (P, _, _, F) in pieces.items():
            V = P[np.unique(F)]
            lo, hi = V.min(0), V.max(0)
            out["pieces"][name] = {"centre": ((lo + hi) / 2).round(5).tolist(), "size": (hi - lo).round(5).tolist()}
        if what == "robe":
            nodes = g.json["nodes"]
            top = nodes[g.json["skins"][0]["skeleton"]]
            out["bones"][top["name"]] = top.get("translation", [0, 0, 0])
            for child in top["children"]:
                assert not nodes[child].get("children") and "rotation" not in nodes[child], nodes[child]["name"]
                out["bones"][nodes[child]["name"]] = nodes[child]["translation"]
    out["boneCount"] = len(out["bones"])
    out["rest"] = {k: np.asarray(L.REST[k])[:3, 3].round(5).tolist() for k in L.rig.ORDER if k != "HumanoidRootPart"}
    assert len(out["pieces"]) == 15 and out["boneCount"] == 71 and len(out["rest"]) == 15, (len(out["pieces"]), out["boneCount"], len(out["rest"]))
    (HERE / "body.json").write_text(json.dumps(out, indent=1) + "\n", encoding="utf-8", newline="\n")
    print("body.json:", len(out["pieces"]), "pieces,", out["boneCount"], "bones, ids", out["ids"] or "not back yet")


def main_checkout():
    sys.path.insert(0, str(ROOT / "tools/assets"))
    import upload_approved
    return upload_approved.main_checkout()


def build(play):
    data = json.loads((HERE / "body.json").read_text(encoding="utf-8"))
    if set(data["ids"]) != set(FILES):
        raise SystemExit("his body has no ids yet: upload, then run this with 'body FINALDIR'")
    return LUAU % (json.dumps(data, separators=(",", ":")), NAME, "true" if play else "false")


def ids():
    """published.json's ids into the catalog, by key."""
    book = json.loads((HERE / "published.json").read_text(encoding="utf-8"))
    want = {k.split(".", 1)[1]: v["id"] for k, v in book.items()}
    assert len(want) == 31 and len(set(want.values())) == 31 and all(re.fullmatch(r"rbxassetid://\d+", v) for v in want.values()), len(want)
    path = ROOT / "src/shared/AnimationCatalog.luau"
    text = path.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in text else "\n"
    table = "local NEW_MONK: { [string]: string } = {" + nl + "".join(f'\t{k} = "{want[k]}",{nl}' for k in sorted(want)) + "}" + nl
    text, n = re.subn(r"local NEW_MONK: \{ \[string\]: string \} = \{(?:[^}]*)\}\r?\n", lambda _: table, text)
    assert n == 1, n
    path.write_bytes(text.encode("utf-8"))
    print(len(want), "ids in NEW_MONK")


def main():
    what = sys.argv[1]
    if what == "body":
        return body(sys.argv[2])
    if what == "ids":
        return ids()
    assert what == "edit", __doc__
    sys.path.insert(0, str(ROOT / "tools"))
    from studio_mcp import Client
    c = Client()
    ok, text = c.call("execute_luau", {"code": build(False), "datamodel_type": "Edit", "studio_id": sys.argv[2]})
    c.close()
    print("OK" if ok else "ERR", text)
    if "BUILT" not in text:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
