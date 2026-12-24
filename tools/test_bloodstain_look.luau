--!nonstrict
-- The bloodstain's look (BloodstainLook) on Lune's datatypes: nothing solid or glowing-flat is left of the old disc, it lies with the ground,
-- nobody's body is taken for the ground, it costs little, and WorldService still owns the prompt, the owner, the tag and the map mark.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end
local made, hits = {}, {}
local function new(class) local o = { ClassName = class }; table.insert(made, o); return o end
local function numbers(a, b) return { Min = a, Max = b or a } end
local function seeded(seed) local n = seed; return { NextNumber = function(_, a, b) n = (n * 16807) % 2147483647; return a + (b - a) * (n / 2147483647) end } end
local asked, burnt = 0, nil
local function module(textures)
	return luau.load(fs.readFile("src/shared/BloodstainLook.luau"), { debugName = "BloodstainLook", environment = {
		script = { Parent = { PresentationAssets = { Textures = textures } } }, require = function(m) return m end,
		Instance = { new = new }, Vector3 = V3, Vector2 = roblox.Vector2, CFrame = CF, Color3 = roblox.Color3, Enum = roblox.Enum, Random = { new = seeded }, NumberRange = { new = numbers },
		NumberSequence = { new = function(k) return k end }, NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }, ColorSequence = { new = function(a, b) return { a, b or a } end },
		RaycastParams = { new = function() return {} end },
		workspace = { GetAttribute = function(_, name) return if name == "AsuraNoBlood" then burnt else nil end, Raycast = function(_, from, way, params)
			asked += 1
			for _, h in hits do
				if not table.find(params.FilterDescendantsInstances, h.Body) and h.Position.Y <= from.Y and h.Position.Y >= from.Y + way.Y then return h end
			end
			return nil
		end } } })()
end
local function ground(y, normal) return { Position = V3.new(4, y, -9), Normal = normal, Instance = { FindFirstAncestorOfClass = function() return nil end } } end
local function person(y, held)
	local model = { FindFirstChildOfClass = function(_, c) return c == "Humanoid" end, FindFirstAncestorOfClass = function() return nil end }
	local inner = if held then { FindFirstChildOfClass = function() return nil end, FindFirstAncestorOfClass = function() return model end } else model
	return { Position = V3.new(4, y, -9), Normal = V3.yAxis, Body = model, Instance = { FindFirstAncestorOfClass = function() return inner end } }
end
local all = { Smoke = "s", GithubFlame = "f", BloodStain = "b", Ember = "e" }
local Look = module(all)

local slope = V3.new(0.4, 1, 0.2).Unit
hits = { person(11), person(10.5, true), ground(8, slope) }
local lies = Look.ground(V3.new(4, 11, -9))
check("it lies on the ground, not on the bodies standing there", math.abs(lies.Position.Y - 8) < 0.1 and asked == 3, lies.Position.Y)
check("it tilts with a slope", (lies.UpVector - slope).Magnitude < 1e-4 and math.abs(lies.RightVector:Dot(slope)) < 1e-4)
hits = { ground(8, V3.new(1, 0.1, 0).Unit) }
check("against a wall it still lies flat", (Look.ground(V3.new(4, 11, -9)).UpVector - V3.yAxis).Magnitude < 1e-4)
hits = {}
check("with no ground in reach it stays at the feet, as before", (Look.ground(V3.new(4, 11, -9)).Position - V3.new(4, 8.2, -9)).Magnitude < 1e-4)

local function lay(seed, textures)
	table.clear(made)
	local part = { CFrame = lies }
	;(if textures then module(textures) else Look).lay(part, seed)
	return table.clone(made), part
end
local first = lay(3)
local parts, decals, emitters, lights = {}, {}, {}, {}
for _, o in first do table.insert(if o.ClassName == "Part" then parts elseif o.ClassName == "Decal" then decals elseif o.ClassName == "ParticleEmitter" then emitters else lights, o) end
local solid, clear, bound = 0, true, 0
for _, p in parts do
	if p.Transparency < 1 or p.Material ~= nil or p.Shape ~= nil then solid += 1 end
	clear = clear and p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch and not p.CastShadow
	bound = math.max(bound, (p.CFrame.Position - lies.Position).Magnitude)
	check("every patch lies in the ground's own plane", (p.CFrame.UpVector - lies.UpVector).Magnitude < 1e-3)
end
check("no solid shape is seen, only pictures", solid == 0 and #decals >= 5, solid)
check("nothing of it can be bumped into or hit", clear)
check("it stays within reach of its prompt", bound < 3.5, bound)
local same, bright = 0, 0
for i, a in decals do
	bright = math.max(bright, a.Color3.R)
	for j = i + 1, #decals do
		local p, q = a.Parent, decals[j].Parent
		if (p.Size - q.Size).Magnitude < 0.3 or math.abs(p.Size.X - p.Size.Z) < 0.05 then same += 1 end
	end
end
check("no two patches are alike and none is as wide as it is long", same == 0, same)
check("the blood is dark, not a red lamp", bright <= 0.25, bright)
local alive, slowest = 0, math.huge
for _, e in emitters do alive += e.Rate * e.Lifetime.Max; if e.Name == "Breath" then slowest = e.Lifetime.Min end end
check("fewer than twenty sprites live at a time", alive < 20, alive)
check("one light, no shadow", #lights == 1 and lights[1].Shadows == false and lights[1].Brightness < 1)
check("the ember swells and goes out slowly", slowest >= 4, slowest)
local again, other = lay(3), lay(8)
check("the same death looks the same to everyone", #again == #first and (again[1].CFrame.Position - first[1].CFrame.Position).Magnitude < 1e-6 and (again[1].Size - first[1].Size).Magnitude < 1e-6)
burnt = true
local soot = lay(3)
burnt = nil
local red, lit = 0, {}
for _, o in soot do
	if o.ClassName == "Decal" and (o.Color3.R > 2.6 * math.max(o.Color3.G, o.Color3.B) or o.Texture == "b") then red += 1 end
	if o.ClassName == "PointLight" then lit = o end
end
check("without blood the place is burnt: no red patch, no splash", red == 0, red)
local alike = #soot == #first
for n, o in soot do if o.ClassName ~= first[n].ClassName or (o.ClassName == "Part" and (o.Size - first[n].Size).Magnitude > 1e-6) or o.Rate ~= first[n].Rate then alike = false end end
check("and it is as large and at least as lit as before, so it is found as easily", alike and lit.Range == lights[1].Range and lit.Brightness >= lights[1].Brightness and lit.Brightness < 1)
check("another player's lies differently", (other[1].Size - first[1].Size).Magnitude > 0.01)
check("without its pictures it draws nothing and breaks nothing", #lay(3, { Smoke = "", GithubFlame = "", BloodStain = "", Ember = "" }) == 0)

local world = string.gsub(fs.readFile("src/server/Services/WorldService.luau"), "\r\n", "\n")
local from = string.find(world, "local function placeStain", 1, true)
local place = string.sub(world, from, string.find(world, "\nend\n", from, true))
for _, kept in { 'part.Name = "Bloodstain_" .. s.UserId', 'SetAttribute("Owner", s.UserId)', 'SetAttribute("Essence", stain.essence)', 'prompt.HoldDuration = 0.6', "prompt.MaxActivationDistance = INTERACT_RADIUS",
	"player == s.Player and s.Stain == part", "CollectionService:AddTag(part, TAG_STAIN)", "s.StainDeath = stain.death", 'SetAttribute("AsuraBloodstain", Vector3.new(stain.x, stain.y, stain.z))' } do
	check("unchanged: " .. kept, string.find(place, kept, 1, true) ~= nil)
end
check("the glowing disc is gone", not string.find(place, "Neon", 1, true) and not string.find(place, "Cylinder", 1, true) and string.find(place, "BloodstainLook.lay(part", 1, true) ~= nil)
print(string.format("bloodstain look: %d passed, %d failed", passed, failed))
if failed > 0 then error("failed") end
