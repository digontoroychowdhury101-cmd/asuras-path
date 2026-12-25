--!nonstrict
-- Skarn's weather (SkarnWeather) through his real cues: SkarnStorm, WyrmEffects and SpellFx are the game's own, the ground warning, the floor
-- and the engine stand in. Nothing is there without AsuraStorm; the hush lifts and drops; the wind reaches what it carries; the calm place, the
-- marks and the caught bolt stay where they belong and inside their budgets, and nothing is left behind. How it looks is for
-- tools/qa/vfx_preview/storm.luau and Studio.
-- Run: python3 tools/lune_compat.py tools/test_skarn_weather.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox") :: any
local Scene = require("./rig_scene")
local V3, CF, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end

-- the engine
local now, emitted, low = 1000, {}, false
local function signal()
	local s = { Links = {} }
	function s.Connect(_, fn) local l = { Fn = fn }; function l.Disconnect() l.Off = true end; table.insert(s.Links, l); return l end
	return s
end
local function live(s): number local n = 0; for _, l in s.Links do if not l.Off then n += 1 end end; return n end
local Heartbeat, RenderStepped = signal(), signal()
local function frame()
	now += 1 / 60
	for _, s in { Heartbeat, RenderStepped } do
		local on = {}
		for _, l in s.Links do if not l.Off then table.insert(on, l) end end
		s.Links = on
		for _, l in table.clone(on) do if not l.Off then l.Fn(1 / 60) end end
	end
end
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return now end)
roblox.implementMethod("ParticleEmitter", "Emit", function(self, n) table.insert(emitted, { E = self, N = n, T = now }) end)
roblox.implementProperty("Attachment", "WorldCFrame", function(a) return if a.Parent and a.Parent.CFrame then a.Parent.CFrame * a.CFrame else a.CFrame end,
	function(a, v) a.CFrame = if a.Parent and a.Parent.CFrame then a.Parent.CFrame:Inverse() * v else v end)
local world, camera = Instance.new("Workspace"), Instance.new("Camera")
camera.CFrame, camera.Parent, world.CurrentCamera = CF.lookAt(V3.new(3, 9, 12), V3.new(0, 4, -12)), world, camera

local function part(name, at, size, parent)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Parent = name, size or V3.one, CF.new(at), parent
	return p
end
local player = Instance.new("Model")
player.Parent = world
part("HumanoidRootPart", V3.new(0, 3, 0), V3.new(2, 2, 1), player)
part("RightHand", V3.new(1, 3.6, -1.4), nil, player)
part("LeftHand", V3.new(0.2, 3.4, -1.4), nil, player)
part("AsuraWeapon", V3.new(1, 4, -3.4), V3.new(0.12, 0.28, 4.2), player)

-- Skarn, 45 studs from the player and in the air, with the joints his signs run along
local he = Instance.new("Model")
he:SetAttribute("AsuraEncounter", "AzureWyrm")
he.Parent = world
local root = part("HumanoidRootPart", V3.new(0, 30, -45), V3.new(4, 4, 4), he)
local skin = Instance.new("Model")
skin.Name, skin.Parent = "AsuraBossSkin", he
local JOINTS = { Hips = { 0, -1, -3.5 }, Spine1 = { 0, -0.9, -0.6 }, Spine3 = { 0, -0.3, 5.2 }, Neck2 = { 0, 1, 12.2 }, Neck3 = { 0, 1.3, 15.4 }, Neck4 = { 0, 0.7, 18.6 }, Head = { 0, -0.3, 22.3 }, Jaw = { 0, -1.6, 22.5 }, Tail2 = { 0, -1.5, -7 },
	L_UpperArm = { 2.3, -0.6, 8.4 }, L_Forearm = { 3.8, -2.2, 9 }, L_ForePaw = { 4.4, -4.6, 10.2 }, R_UpperArm = { -2.3, -0.6, 9.6 }, R_Forearm = { -3.6, -2.6, 13.3 }, R_ForePaw = { -3.9, -4.8, 16 } }
for name, at in JOINTS do
	local b = Instance.new("Bone")
	b.Name, b.TransformedWorldCFrame, b.Parent = name, CF.new(root.Position + V3.new(at[1], at[2], at[3])), skin
end
local skarn = { Id = 2, Model = he, Root = root }

-- the modules
local comfort = { MinRamp = 0.35, MinRecut = 0.35, reduced = function() return low end, reducedMotion = function() return low end, reducedFlashes = function() return low end, flash = function(x) return if low then x * 0.35 else x end }
local services = { RunService = { Heartbeat = Heartbeat, RenderStepped = RenderStepped }, Workspace = world, Debris = { AddItem = function() end }, ContentProvider = { PreloadAsync = function() end },
	Players = { LocalPlayer = { Character = player }, GetPlayerByUserId = function(_, id) return if id == 7 then { Character = player } else nil end } }
local shared = { EffectsPreference = comfort, PresentationAssets = { Textures = { GithubWind = "wind", Leaf = "leaf", Rune = "rune", Shockwave = "shock", GithubFlame = "flame" } } }
function shared.FindFirstChild(_, name) return shared[name] end
services.ReplicatedStorage = { AsurasPath = { Shared = shared } }
local waves, siblings = {}, {}
local function load(path: string)
	return Scene.load(path, { game = { GetService = function(_, name) return services[name] end }, workspace = world, Random = roblox.Random, Instance = Instance,
		task = { spawn = function(fn, ...) fn(...) end, delay = function() end },
		script = { Parent = setmetatable({ FindFirstChild = function(_, name) return siblings[name] end }, { __index = siblings }) } })
end
local function module(m) return setmetatable({ IsA = function() return true end }, { __index = m }) end -- stands for its own ModuleScript
siblings.CombatSurfaces = { ground = function(_, p) return { Position = V3.new(p.X, 0, p.Z) } end }
siblings.GroundWarning = module({ on = function() return true end, wave = function(...) table.insert(waves, { ... }) end,
	patch = function(at, _, _, _, _, _, track) -- as the real one lays itself: attachments on one part, some with a soft patch on them
		local p = part("GroundWarning", at, nil, camera)
		track(p)
		for i = 0, 60 do
			local a = Instance.new("Attachment")
			a.Position, a.Parent = V3.new(0, 0, i * 3), p
			if i % 3 == 0 then
				local e = Instance.new("ParticleEmitter")
				e.Size, e.Parent = roblox.NumberSequence.new({ roblox.NumberSequenceKeypoint.new(0, 9), roblox.NumberSequenceKeypoint.new(1, 11) }), a
			end
		end
	end })
local sounds = {}
siblings.SpatialAudio = module({ preload = function() end, at = function(key) table.insert(sounds, key); return nil end })
siblings.SpellFx = load("src/client/Controllers/SpellFx.luau")
shared.SkarnStorm = load("src/shared/SkarnStorm.luau")
siblings.SkarnWeather = module(load("src/client/Controllers/SkarnWeather.luau"))
local Wyrm = load("src/client/Controllers/WyrmEffects.luau")

local hear
shared.SkarnStorm.listen({ OnCue = function(_, fn) hear = fn; return function() end end, Get = function(_, id) return if id == 2 then skarn else nil end, Entities = { [2] = skarn } }, V3.new(0, 0, 0))
local tracked = {}
-- One cue from the server: to the storm, and, as BossEffects passes them on, to his effects.
local function tell(kind, data)
	local cue = { Kind = kind, Source = 2, Time = now, Data = data }
	hear(cue)
	if data.stage or kind == "BossBoltBack" then
		Wyrm.cue(cue, if data.x then V3.new(data.x, data.y, data.z) else root.Position, skarn, nil, function(p, owner) table.insert(tracked, p) end, {})
	end
end
local function brokenOff() -- BossEffects.clear
	hear({ Kind = "BossHazardCancel", Source = 2, Time = now, Data = {} })
	for _, p in tracked do p:Destroy() end
	table.clear(tracked)
end

-- reading it
local function find(name) return camera:FindFirstChild(name) end
local function all(host, class, name)
	local out = {}
	for _, o in if host then host:GetDescendants() else {} do if o.ClassName == class and (not name or o.Name == name) then table.insert(out, o) end end
	return out
end
local function light(b): number
	local most = 0
	for _, k in b.Transparency.Keypoints do most = math.max(most, 1 - (if type(k) == "number" then k else k.Value)) end
	return most
end
local function flat(a, b): number return V3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
local seen = {}
local function rising() -- every line of times runs from 0 to 1 and never back
	for _, o in camera:GetDescendants() do
		if o.ClassName ~= "ParticleEmitter" and o.ClassName ~= "Beam" then continue end
		for _, name in { "Size", "Transparency", "Squash" } do
			local s = rawget(o, name)
			local keys = if type(s) == "table" then s.Keypoints else nil
			if not keys or type(keys[1]) ~= "table" or keys[1].Time == nil then continue end
			local fine = keys[1].Time == 0 and keys[#keys].Time == 1
			for i = 2, #keys do if keys[i].Time <= keys[i - 1].Time then fine = false end end
			if not fine then seen[o.Name .. " " .. name] = true end
		end
	end
end
local function go(seconds: number, each: (() -> ())?)
	local stop = now + seconds - 1e-6
	while now < stop do frame(); rising(); if each then each() end end
end

-- 1. Without the storm: nothing is made, and nothing runs.
Wyrm.ready(root)
go(0.5)
check("without AsuraStorm nothing is made and nothing runs", #camera:GetChildren() == 0 and live(Heartbeat) == 0, #camera:GetChildren() .. " " .. live(Heartbeat))
check("and the module leaves his cues alone", siblings.SkarnWeather.cue({ Kind = "BossHazard", Source = 2, Time = now, Data = { stray = true, stage = "mark" } }, V3.zero, skarn, function() end, {}) == false)

local function fight(name: string)
	he:SetAttribute("AsuraStorm", true)
	-- 2. The wind and what it carries.
	go(0.5)
	local sky = find("SkarnWeather")
	local ems = all(sky, "ParticleEmitter")
	check(name .. "three emitters carry the weather", #ems == 3, #ems)
	local most = 0
	go(8, function()
		local n = 0
		for _, e in ems do n += e.Rate * e.Lifetime.Max end
		most = math.max(most, n)
	end)
	check(name .. "it never has more than 120 particles in the air", most > 20 and most <= 120, most)
	local rags = sky.Low:GetChildren()[1]
	check(name .. "it blows away from him", rags.Acceleration.Z > 5 and math.abs(rags.Acceleration.X) < 1, rags.Acceleration)
	local aloft = rags.Acceleration.Z
	root.CFrame = CF.new(0, 15, -45)
	now -= 1 / 60 -- the same moment, so the same gust
	frame()
	check(name .. "less of it when he stands on the ground", rags.Acceleration.Z > 0 and rags.Acceleration.Z < aloft * 0.95, rags.Acceleration.Z .. " of " .. aloft)
	root.CFrame = CF.new(0, 30, -45)

	-- 3. The hush, with its seven places.
	go(0.1)
	local points = {}
	for i = 1, 7 do points[i] = { x = i * 21 - 84, y = 0, z = -20, impact = now + 2.2 + (i - 1) * 0.24 } end
	local rate = ems[1].Rate
	tell("BossHush", { move = "DescendingThunder", start = now, finish = now + 1, radius = 10, points = points })
	frame()
	local still = find("SkarnHush")
	local beads = still and still:FindFirstChild("Beads")
	check(name .. "the hush hangs its beads, and mist creeps in on all seven places", beads ~= nil and #all(still, "Part", "Creep") == 7)
	local from = beads.Position.Y
	go(0.4)
	local slow, stopped = 0, true
	for _, e in ems do slow = math.max(slow, e.TimeScale); if e.Rate ~= 0 then stopped = false end end
	check(name .. "what is in the air hangs there and nothing new comes", slow <= 0.1 and stopped and rate > 0, slow)
	local mid = beads.Position.Y
	go(0.5)
	check(name .. "the beads rise, all through it", mid > from + 0.1 and beads.Position.Y > mid + 0.1 and beads.Position.Y < from + 0.5, beads.Position.Y - from)
	go(0.4)
	check(name .. "then they drop below where they began", beads.Position.Y < from - 1, beads.Position.Y - from)
	go(1.4)
	slow = 1
	for _, e in ems do slow = math.min(slow, e.TimeScale) end
	check(name .. "the hush leaves nothing behind, and the air moves again", find("SkarnHush") == nil and slow == 1, slow)
	go(2.5)
	check(name .. "and the wind is back", ems[1].Rate > 0)
	tell("BossIntro", {})
	go(0.3)
	check(name .. "at first sight the sky stands still too, with no places to creep to", find("SkarnHush") ~= nil and #all(find("SkarnHush"), "Part", "Creep") == 0)
	go(4)

	-- 4. The breath in, and the calm place under him.
	tell("Telegraph", { move = "HeavenlyBreathRun", kind = "Breath", stage = "mark", impact = now + 2, start = now, duration = 3, safe = 22, tugs = { now + 0.6, now + 1.3 }, radius = 180, arc = 100, width = 7,
		x = 0, y = 0, z = -45, oy = 30, fx = 0, fz = 1 })
	local under, place = find("SkarnCalm"), V3.new(0, 0, -45)
	local pale, worst, hosts, tugged = 0, 0, all(under, "Part", "Torn"), #emitted
	for _, a in all(under, "Attachment") do
		local e = a:FindFirstChildOfClass("ParticleEmitter")
		local c = e.Color.Keypoints[1]
		if (c.Value or c).R > 0.5 then
			pale += 1
			worst = math.max(worst, flat(a.WorldPosition, place) + e.Size.Keypoints[#e.Size.Keypoints].Value * 0.4)
		end
	end
	check(name .. "dry stone marks the calm place and never past its edge", pale >= 12 and worst <= 22.01, pale .. " " .. worst)
	local lie = under:FindFirstChild("Lie").Size
	check(name .. "nor does its mist", math.sqrt(lie.X ^ 2 + lie.Z ^ 2) / 2 <= 22)
	local danger = math.huge
	for _, a in all(find("GroundWarning"), "Attachment") do
		local e = a:FindFirstChildOfClass("ParticleEmitter")
		danger = math.min(danger, flat(a.WorldPosition, place) - (if e then 11 * 0.4 else 0))
	end
	check(name .. "no danger is drawn inside it", danger >= 22 and danger < 60, danger)
	go(1)
	check(name .. "the wind has turned towards him", rags.Acceleration.Z < -5, rags.Acceleration.Z)
	local up = 0
	for _, h in hosts do if h:FindFirstChildOfClass("ParticleEmitter").Acceleration.Y > 5 then up += 1 end end
	check(name .. "the mist round it is torn up towards his mouth, more on a tug", up == 10 and #emitted > tugged, up)
	go(1.2)
	local out = 0
	for _, h in hosts do if (h.CFrame.LookVector * V3.new(1, 0, 1)):Dot((h.Position - place) * V3.new(1, 0, 1)) > 0 then out += 1 end end
	check(name .. "and blown out from it as he breathes out", out == 10 and find("SkarnCalm") ~= nil, out)
	go(3.4)
	check(name .. "it is gone after the breath", find("SkarnCalm") == nil)

	-- 5. The gale.
	table.clear(waves)
	tell("BossHazard", { move = "WingSweep", stage = "strike", gale = true, impact = now, radius = 45, arc = 210, x = 0, y = 0, z = -45, fx = 0, fz = 1 })
	local wall = find("SkarnGale")
	check(name .. "the gale is a wave with a wall of spray and mist, and no strip in it", #waves == 1 and #all(wall, "ParticleEmitter") >= 6 and #all(wall, "Beam") == 0 and find("WyrmImpact") == nil)
	go(1.9)
	check(name .. "the gale leaves nothing behind", find("SkarnGale") == nil)

	-- 6. Where he comes back.
	tell("BossTeleport", { move = "StormVanish", stage = "warn", impact = now + 1.5, height = 52, x = 20, y = 0, z = -20, fx = 0, fz = 1, radius = 180 })
	check(name .. "his return is marked with water and pale air, and no danger ring", find("SkarnReturn") ~= nil and find("WyrmStormTell") ~= nil and find("WyrmWarning") == nil)
	go(1.9)
	check(name .. "the place of his return is clear again", find("SkarnReturn") == nil)

	-- 6b. His bite: nothing of a bolt, and only a faint place once it stands still.
	local jaws = { move = "Strike", kind = "Barrage", bite = true, target = 1, radius = 7.5, impact = now + 1, lock = now + 0.7, x = 0, y = 0, z = -26, fx = 0, fz = 1 }
	local heard = #sounds
	jaws.stage = "mark"; tell("Telegraph", jaws); go(0.1)
	local drip = all(find("SkarnJaws"), "ParticleEmitter")[1]
	local thin = drip.Rate
	go(0.55)
	check(name .. "the rain off his jaws thickens", thin > 0 and drip.Rate > 1.8 * thin, thin .. " " .. drip.Rate)
	go(0.05)
	check(name .. "a bite is no bolt: no mark on the ground while it still turns", find("SkarnBite") == nil and find("SkarnStray") == nil and find("WyrmWarning") == nil)
	jaws.stage = "lock"; tell("BossHazard", jaws); go(0.1)
	check(name .. "and stops while he holds his breath", drip.Rate == 0, drip.Rate)
	go(0.2)
	check(name .. "from its last moment a faint place, no strip in it", #all(find("SkarnBite"), "ParticleEmitter") == 1 and #all(find("SkarnBite"), "Beam") == 0)
	jaws.stage = "strike"; tell("BossHazard", jaws); frame()
	check(name .. "the jaws shut without lightning, to see or to hear", find("WyrmImpact") == nil and #all(camera, "Beam", "BoltCore") == 0 and #sounds == heard)
	check(name .. "water is thrown up where they shut", find("SkarnSnap") ~= nil)
	jaws.stage = "turned"; tell("BossHazard", jaws); frame()
	check(name .. "turned aside, it flies back past his head", find("SkarnTurned") ~= nil and #sounds == heard)
	go(1)
	check(name .. "the bite leaves nothing behind", find("SkarnBite") == nil and find("SkarnJaws") == nil and find("SkarnSnap") == nil and find("SkarnTurned") == nil)

	-- 7. A stray bolt, the first of a fight and any later one.
	for _, lead in { 2, 1.1 } do
		local label = string.format("%sa stray bolt marked %.1f s ahead", name, lead)
		local at = V3.new(14, 0, -12)
		local data = { move = "DescendingThunder", kind = "Barrage", stage = "mark", stray = true, impact = now + lead, radius = 9, x = at.X, y = 0, z = at.Z, fx = 0, fz = -1 }
		tell(if lead == 2 then "Telegraph" else "BossHazard", data)
		local mark = find("SkarnStray")
		local far, beams, sources, tall, first, last, early, gold = 0, 0, 0, 0, 0, 0, 0, true
		for _, b in all(mark, "Beam") do local c = b.Color.Keypoints[1]; c = c.Value or c; if c.R - c.B < 0.15 then gold = false end end
		check(label .. " is gold", gold)
		check(label .. " has no eye of the volley", find("ThunderEye") == nil and find("WyrmWarning") == nil)
		local began = now
		go(lead - 0.02, function()
			beams, sources = math.max(beams, #all(mark, "Beam")), math.max(sources, #all(mark, "ParticleEmitter"))
			for _, b in all(mark, "Beam") do
				if light(b) <= 0.01 then continue end
				local a, c = b.Attachment0.WorldPosition, b.Attachment1.WorldPosition
				far = math.max(far, flat(a, at), flat(c, at))
				if b.Name == "Streamer" then
					tall = math.max(tall, c.Y)
					if now < began + 0.2 then early = math.max(early, c.Y); first += 1 end
					if flat(c, at) > flat(a, at) + 0.01 then last += 1 end
				end
			end
		end)
		local rim = 0
		for _, b in all(mark, "Beam", "Rim") do if light(b) > 0.7 then rim += 1 end end
		check(label .. " stands all round and stays inside its true edge", rim == 8 and far <= 9.01, rim .. " " .. far)
		check(label .. " climbs from its first moment, leaning in, 2 to 5 studs", first > 0 and early > 0.5 and last == 0 and tall > 2 and tall <= 5.2, early .. " " .. tall)
		go(0.03)
		data = table.clone(data)
		data.stage, data.impact = "strike", now
		tell("BossHazard", data)
		check(label .. " strikes in its own mark", #all(camera, "Part", "SkarnStray") == 1)
		go(1.45, function() beams, sources = math.max(beams, #all(mark, "Beam")), math.max(sources, #all(mark, "ParticleEmitter")) end)
		check(label .. " keeps to 20 strips and 5 emitters", beams <= 20 and sources <= 5 and #all(mark, "Beam", "BoltCore") >= 3, beams .. " " .. sources)
		go(0.2)
		check(label .. " leaves nothing behind", find("SkarnStray") == nil)
	end
	tell("BossHazard", { move = "DescendingThunder", kind = "Leap", stage = "mark", impact = now + 1.2, radius = 10, x = -14, y = 0, z = -12, fx = 0, fz = 1 })
	local tallest = 0
	go(1.1, function() for _, b in all(find("WyrmWarning"), "Beam") do tallest = math.max(tallest, b.Attachment0.WorldPosition.Y, b.Attachment1.WorldPosition.Y) end end)
	check(name .. "one of the seven stays flat on the ground", tallest > 0 and tallest < 1.6, tallest)
	brokenOff()

	-- 8. Caught, in time and too late to gather.
	for _, late in { 0, 0.4 } do
		local label = string.format("%sa bolt caught with its cue %.1f s late", name, late)
		local start = now - late
		tell("BossBoltBack", { source = 7, start = start, impact = start + 0.45, x = 0, y = 3, z = 0 })
		local home = find("SkarnCaught")
		local beams, sources, bit, touched, near, reached = 0, 0, nil, nil, math.huge, math.huge
		local before = #emitted
		go(start + 1.3 - now, function()
			if not home.Parent then return end
			beams, sources = math.max(beams, #all(home, "Beam")), math.max(sources, #all(home, "ParticleEmitter"))
			for _, b in all(home, "Beam", "Trunk") do if light(b) > 0.1 and now < start + 0.47 then near = math.min(near, (b.Attachment0.WorldPosition - V3.new(0, 3, 0)).Magnitude) end end
			for _, b in all(home, "Beam", "Fork") do
				if light(b) <= 0.1 then continue end
				for _, bone in { "Spine3", "Neck2", "Neck3", "L_UpperArm", "R_UpperArm" } do
					local d = (b.Attachment1.WorldPosition - skin:FindFirstChild(bone).TransformedWorldCFrame.Position).Magnitude
					reached = math.min(reached, d)
					if d < 2.7 and not touched then touched = now end
				end
			end
			for i = before + 1, #emitted do if emitted[i].E.Parent and emitted[i].E.Parent.Name == "Bite" then bit = bit or emitted[i].T end end
		end)
		check(label .. " leaves from his guard", near < 7, near)
		check(label .. " ends in Skarn's body", reached < 2.7, reached)
		check(label .. " bites when the server hurts him, not before and not after", bit ~= nil and math.abs(bit - start - 0.45) <= 0.018 and touched ~= nil and touched - start > 0.38 and touched - start < 0.48, tostring(bit and bit - start) .. " " .. tostring(touched and touched - start))
		check(label .. " keeps to 30 strips and 6 emitters", beams >= 20 and beams <= 30 and sources <= 6, beams .. " " .. sources)
		check(label .. " is gone after 1.2 s", find("SkarnCaught") == nil)
	end

	-- 9. Firm: one heavy does not stop him.
	he:SetAttribute("AsuraStormFirm", true)
	go(0.15)
	local held = find("SkarnFirm")
	local shown, coloured = 0, false
	for _, b in all(held, "Beam") do
		if light(b) > 0.2 then shown += 1 end
		for _, c in b.Color.Keypoints do c = c.Value or c; if c.R - c.B > 0.05 then coloured = true end end
	end
	check(name .. "his iron crackles within a sixth of a second, and never gold", shown >= 8 and not coloured, shown)
	check(name .. "with at most 12 strips and one emitter", #all(held, "Beam") <= 12 and #all(held, "ParticleEmitter") <= 1)
	go(1)
	check(name .. "for as long as it is true", find("SkarnFirm") ~= nil and #all(held, "Beam") == 12)
	he:SetAttribute("AsuraStormFirm", nil)
	go(0.18)
	check(name .. "it is off him at once", #all(held, "Beam") == 0)
	go(1)
	check(name .. "and nothing of it stays", find("SkarnFirm") == nil)

	-- 10. Broken off in the middle of everything; then the storm goes.
	tell("Telegraph", { move = "HeavenlyBreathRun", kind = "Breath", stage = "mark", impact = now + 2, duration = 3, safe = 22, tugs = {}, radius = 180, arc = 100, width = 7, x = 0, y = 0, z = -45, oy = 30, fx = 0, fz = 1 })
	tell("BossTeleport", { move = "StormVanish", stage = "warn", impact = now + 1.5, height = 52, x = 20, y = 0, z = -20, fx = 0, fz = 1 })
	tell("BossHazard", { move = "DescendingThunder", stage = "mark", stray = true, impact = now + 1.1, radius = 9, x = 30, y = 0, z = 0, fx = 0, fz = -1 })
	tell("BossHazard", { move = "WingSweep", stage = "strike", gale = true, impact = now, radius = 45, arc = 210, x = 0, y = 0, z = -45, fx = 0, fz = 1 })
	tell("BossBoltBack", { source = 7, start = now, impact = now + 0.45, x = 0, y = 3, z = 0 })
	go(0.3)
	brokenOff()
	go(0.05)
	local rest = {}
	for _, o in camera:GetChildren() do table.insert(rest, o.Name) end
	table.sort(rest)
	check(name .. "broken off, only the wind and the player's own caught bolt go on", table.concat(rest, " ") == "SkarnCaught SkarnWeather", table.concat(rest, " "))
	go(1.2)
	he:SetAttribute("AsuraStorm", nil)
	frame()
	check(name .. "with the storm everything goes, and nothing runs", #camera:GetChildren() == 0 and live(Heartbeat) == 0, #camera:GetChildren() .. " " .. live(Heartbeat))
end
fight("")
low = true -- reduced effects, motion and flashes: the same signs, fewer grains
fight("reduced: ")
local bad = {}
for name in seen do table.insert(bad, name) end
check("every line of times rises from 0 to 1", #bad == 0, table.concat(bad, ", "))

local project = fs.readFile("default.project.json")
check("it is mapped into the place", string.find(project, "src/client/Controllers/SkarnWeather.luau", 1, true) ~= nil)
print(string.format("%s skarn weather: %d passed, %d failed", if failed == 0 then "PASS" else "FAIL", passed, failed))
if failed > 0 then error("skarn weather regression failed") end
