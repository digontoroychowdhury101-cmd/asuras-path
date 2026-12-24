"""listener_template.py's builder on make-believe imports (offline shim, not Studio): wherever, however turned and at whatever size his two files arrive, every piece ends
on its limb where the checked model has it, and a wrong import is refused by name.

    python tools/test_listener_template.py
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "tools/animation/opening_cast")]
import listener_template as T  # noqa: E402

DATA = json.loads((T.HERE / "body.json").read_text(encoding="utf-8"))


def lua(v):
    if isinstance(v, dict):
        return "{" + ",".join(f"[{json.dumps(k)}]={lua(x)}" for k, x in v.items()) + "}"
    return "{" + ",".join(map(lua, v)) + "}" if isinstance(v, list) else json.dumps(v)


SUITE = r"""local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local CF, V3, Instance = Scene.CF, Scene.V3, roblox.Instance
local BODY = %s
local CODE = %s
local V = function(t) return V3.new(t[1], t[2], t[3]) end
local function world(o) local c = o.CFrame; local p = o.Parent; while p and p:IsA("Bone") do c = p.CFrame * c; p = p.Parent end return if p and p:IsA("BasePart") then p.CFrame * c else c end
roblox.implementProperty("Bone", "WorldPosition", function(b) return world(b).Position end)
roblox.implementMethod("Model", "ScaleTo", function(model, size) -- rig_scene's leaves bones alone; the engine scales them too
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.Size *= size end
		if d:IsA("BasePart") or d:IsA("Bone") then d.CFrame = CF.new(d.CFrame.Position * size) * d.CFrame.Rotation end
	end
end)
local passed, failed = 0, 0
local function check(name, ok, why) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. ": " .. tostring(why)) end end

-- the import `at` a place and turn, `size` times as large, its bones in a hidden part or in the mesh; `spoil` breaks one thing
local function import(what, at, size, hidden, spoil)
	local model, holder = Instance.new("Model"), nil
	for name, info in BODY.pieces do
		if (name == BODY.robe) ~= (what == "robe") then continue end
		local p = Instance.new("MeshPart")
		p.Name, p.Size, p.CFrame, p.Parent = name, V(info.size) * size, at * CF.new(V(info.centre) * size), model
		local s = Instance.new("SurfaceAppearance")
		for _, m in { "Color", "Normal", "Roughness", "Metalness" } do s[m .. "MapContent"] = { Uri = "rbxassetid://1" } end
		s.Parent = p
		holder = p
	end
	if what == "robe" then
		local mesh = holder
		if hidden then
			holder = Instance.new("Part"); holder.Name, holder.Size, holder.CFrame, holder.Parent = "RootPart", V3.new(1, 1, 1), at * CF.new(0.3, 0, 0), model
			local j = Instance.new("Motor6D"); j.Part0, j.Part1, j.Parent = holder, mesh, holder
		end
		local root = Instance.new("Bone"); root.Name, root.CFrame, root.Parent = "Root", holder.CFrame:Inverse() * at * CF.new(V(BODY.bones.Root) * size), holder
		for name, b in BODY.bones do
			if name ~= "Root" then local c = Instance.new("Bone"); c.Name, c.CFrame, c.Parent = name, CF.new((V(b) - V(BODY.bones.Root)) * size), root end
		end
	end
	if spoil then spoil(model) end
	return model
end
local function rig()
	local m = Instance.new("Model")
	local root = Instance.new("Part"); root.Name, root.CFrame, root.Parent = "HumanoidRootPart", CF.new(0, 3, 0), m
	for name, at in BODY.rest do
		local limb = Instance.new("Part"); limb.Name, limb.CFrame, limb.Parent = name, CF.new(9, 9, 9), m -- never posed: only the joints tell
		local a0, a1, j = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("AnimationConstraint")
		a0.CFrame, a0.Parent, a1.CFrame, a1.Parent = CF.new(V(at)) * CF.new(0, 0.2, 0), root, CF.new(0, 0.2, 0), limb
		j.Attachment0, j.Attachment1, j.Parent = a0, a1, limb
	end
	return m
end
local function build(at, size, hidden, spoil, library)
	library = library or Instance.new("Folder")
	local services = {
		HttpService = { JSONDecode = function() return BODY end }, RunService = { IsStudio = function() return true end, IsRunning = function() return true end },
		ServerStorage = { FindFirstChild = function() return library end }, Players = { CreateHumanoidModelFromDescription = rig },
		InsertService = { LoadAsset = function(_, id) return import(if id == BODY.ids.robe then "robe" else "props", at, size, hidden, spoil) end },
	}
	local env = { game = { GetService = function(_, name) return services[name] end }, Instance = Instance, Vector3 = V3, CFrame = CF,
		Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end }) }
	for k, v in { math = math, table = table, string = string, tostring = tostring, assert = assert, error = error, pcall = pcall, typeof = typeof } do env[k] = v end
	local ok, text = pcall(function() return luau.load(CODE, { debugName = "builder", environment = env })() end)
	return ok, tostring(text), library
end

local LEGS = { "Sk_LeftLowerLeg", "Sk_LeftUpperLeg", "Sk_RightLowerLeg", "Sk_RightUpperLeg" }
local function legless(m) for _, b in m:GetDescendants() do if table.find(LEGS, b.Name) then b:Destroy() end end end -- as Roblox does it: no vertex, no bone
local Skirt = Scene.load("src/shared/ListenerClothData.luau", {})

for name, case in {
	["as the 3D Importer does it"] = { CF.new(12, 5, -3) * CF.Angles(0, math.pi, 0), 1, true },
	["straight, bones in the mesh"] = { CF.new(), 1, false },
	["quarter turned and 2.5 times his size"] = { CF.new(-40, 0, 8) * CF.Angles(0, math.pi / 2, 0), 2.5, true },
	["as film 294 got him, without the four empty bones"] = { CF.new(4, 1, 9) * CF.Angles(0, math.pi, 0), 1, true, legless },
} do
	local ok, text, library = build(case[1], case[2], case[3], case[4])
	local t = library:FindFirstChild(%s)
	check(name .. ": built", ok and t ~= nil and string.find(text, "BUILT", 1, true), text)
	if not t then continue end
	local n, worst = 0, 0
	for _, p in t:GetChildren() do
		if not p:IsA("MeshPart") then continue end
		n += 1
		local bone = p:GetAttribute("AsuraBone")
		local limb = if bone == "HumanoidRootPart" then CF.new() else CF.new(V(BODY.rest[bone]))
		worst = math.max(worst, ((limb * p.AsuraBind.CFrame:Inverse()).Position - V(BODY.pieces[p.Name].centre)).Magnitude) -- as BossSkin places it
	end
	check(name .. ": 15 pieces where the checked model has them", n == 15 and worst < 0.001, n .. " pieces, " .. worst)
	local skirt = t:FindFirstChild(BODY.robe)
	check(name .. ": the skirt is skinned, on the root and lined", skirt:GetAttribute("AsuraSkinned") == "true" and skirt:GetAttribute("AsuraBone") == "HumanoidRootPart" and skirt.DoubleSided == true)
	local has, off = {}, 0
	for _, b in t:GetDescendants() do
		if b:IsA("Bone") then has[b.Name] = (has[b.Name] or 0) + 1; off = math.max(off, (world(b).Position - V(BODY.bones[b.Name])).Magnitude) end
	end
	local lost = {}
	for _, b in Skirt.bones do if has[b.name] ~= 1 then table.insert(lost, b.name) end end -- what BossCloth looks for, or it waits for ever
	for _, limb in Skirt.limbs do if has["Sk_" .. limb] ~= 1 then table.insert(lost, "Sk_" .. limb) end end
	check(name .. ": every bone the cloth asks for is there once, in its place", #lost == 0 and off < 0.001, table.concat(lost, ", ") .. " " .. off)
	local root = t:FindFirstChild("RootPart")
	check(name .. ": its bones' part is hidden and jointed", (root ~= nil) == case[3] and (not root or root.Transparency == 1 and skirt:FindFirstChildOfClass("Motor6D") ~= nil))
	local again, why = build(case[1], case[2], case[3], case[4], library)
	check(name .. ": a second one is refused", not again and string.find(why, "already", 1, true), why)
end
for want, spoil in {
	["Listener_LeftHand"] = function(m) local p = m:FindFirstChild("Listener_LeftHand"); if p then p.Name = "Hand.001" end end,
	["stiff pieces"] = function(m) local p = m:FindFirstChild("Listener_Head"); if p then p.CFrame *= CF.new(0, 0.05, 0) end end,
	["RoughnessMapContent"] = function(m) local p = m:FindFirstChild("Listener_RightFoot"); if p then p:FindFirstChildOfClass("SurfaceAppearance").RoughnessMapContent = { Uri = "" } end end,
	["missing bone Cl_Robe_S0_2, which carries"] = function(m) for _, b in m:GetDescendants() do if b.Name == "Cl_Robe_S0_2" then b:Destroy() end end end,
	["in place or size"] = function(m) local p = m:FindFirstChild(BODY.robe); if p then p.Size *= 1.1 end end,
	["Listener_Head has no ColorMapContent; missing bone Cl_Robe_S0_2"] = function(m) -- two faults, one answer
		for _, b in m:GetDescendants() do if b.Name == "Cl_Robe_S0_2" then b:Destroy() end end
		local p = m:FindFirstChild("Listener_Head"); if p then p:FindFirstChildOfClass("SurfaceAppearance").ColorMapContent = { Uri = "" } end
	end,
} do
	local ok, why, library = build(CF.new(3, 0, 0), 1, true, spoil)
	check("refused, and says " .. want, not ok and string.find(why, "STOP", 1, true) and string.find(why, want, 1, true), why)
	check("nothing left behind: " .. want, #library:GetChildren() == 0)
end
print(string.format("test_listener_template: %%d passed, %%d failed", passed, failed))
if failed > 0 then error("failed") end
"""


def main():
    ready = dict(DATA, ids={"robe": 1, "props": 2})
    code = T.LUAU % ("{}", T.NAME, "true")
    case = ROOT / "tools/_listener_template_case.luau"
    case.write_text(SUITE % (lua(ready), "[====[" + code + "]====]", json.dumps(T.NAME)), encoding="utf-8")
    try:
        r = subprocess.run([sys.executable, str(ROOT / "tools/lune_compat.py"), str(case)], capture_output=True, text=True)
    finally:
        case.unlink()
    print(r.stdout[-1800:] + r.stderr[-800:])
    return r.returncode


if __name__ == "__main__":
    sys.exit(main())
