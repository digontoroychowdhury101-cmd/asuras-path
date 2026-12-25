--!nonstrict
-- The Twins' oath: the fallen brother's light reaches the survivor inside the shot and before his clip takes it in, whoever
-- falls first, and nothing outlives the fight. The real TwinOath and SkillKit on recording stubs; nothing is seen here
-- (tools/qa/vfx_preview/twin_oath.luau draws it). TwinsPresentation's side is in test_twins_entrance.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Entrance = require("../src/shared/TwinsPresentationData").Entrance
local Handoff = require("../src/shared/BossHandoff")
local passed, failed = 0, 0
local function check(name: string, ok: any) if ok then passed += 1 else failed += 1; print("FAIL " .. name) end end

local V3, Instance = roblox.Vector3, roblox.Instance
local jobs, cancelled, now = {}, 0, 0
local task = { delay = function(t, f) local j = { At = now + t, Run = f }; table.insert(jobs, j); return j end, cancel = function() cancelled += 1 end }
local shared = { AsurasPath = { Shared = { PresentationAssets = {}, EffectsPreference = { MinRamp = 0.35, flash = function(x) return x end } } } }
local beat, clockAt, linkOff = nil, os.clock, function() end
local service = { PreSimulation = { Connect = function(_, f) beat(f); return { Disconnect = function() linkOff() end } end } }
local base = { game = { GetService = function(_, n) return if n == "ReplicatedStorage" then shared elseif n == "RunService" then service else {} end }, task = task,
	os = { clock = function() return clockAt() end }, RaycastParams = { new = function() return {} end },
	Vector3 = V3, CFrame = roblox.CFrame, Instance = Instance, workspace = { Raycast = function() return nil end, CurrentCamera = { CFrame = roblox.CFrame.new(0, 6, 40) } } }
local function load(name, siblings)
	local env = table.clone(base); env.script = { Parent = siblings }
	return Scene.load("src/client/Controllers/" .. name .. ".luau", env)
end
local Kit = table.clone(load("SkillKit", {}))
Kit.folder = function(trove) return Kit.add(trove, Instance.new("Folder")) end
Kit.tween = function() end

-- What the oath asks for, with the time it asked.
local drives, heard, held, arcs, bows = {}, {}, {}, {}, {}
local Fx = { TEX = { Bolt = { "a", "b", "c" }, Streak = "s", Band = "h", Spark = "k", Smoke = "m", Crack = "x", CrackGlow = "g" }, SOFT = 0, HOT = 0 }
function Fx.seq() return 0 end
function Fx.count(n) return n end
function Fx.floor(_, at) return V3.new(at.X, 0, at.Z) end
function Fx.flatUnit(v) return if v.Magnitude > 0 then v.Unit else V3.new(0, 0, 1) end
function Fx.turn(v) return v end
function Fx.holder(cast, name, at)
	local p = Instance.new("Part"); p.Name, p.CFrame, p.Parent = name, roblox.CFrame.new(at), cast.Bag.Folder
	table.insert(held, name)
	return p
end
function Fx.burst(host) local e = Instance.new("ParticleEmitter"); e.Parent = host; return e end
function Fx.mark() end
function Fx.glow() end
function Fx.preload() end
function Fx.show() end
function Fx.strip(host, name, texture)
	table.insert(held, name)
	if name == "OathArc" then arcs[host.Name] = (arcs[host.Name] or 0) + 1 end
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent, beam.Parent = host, host, host
	local gone = function() end
	local strip = { A = { Destroy = gone }, B = { Destroy = gone }, Beam = { Texture = texture, Destroy = function() end } }
	if name == "OathArc" then table.insert(bows, { Host = host.Name, Beam = strip.Beam }) end
	return strip
end
function Fx.drive(cast, seconds, update) -- its first and last frames, so every path is laid out once at each end
	table.insert(drives, { At = now, Length = seconds })
	update(0); update(0.5); update(1)
end
local Audio = { preload = function() end, play = function(key) table.insert(heard, { Key = key, At = now }); return nil end }
local Oath = load("TwinOath", { SkillKit = Kit, SpellFx = Fx, SpatialAudio = Audio })

local function body(look, x, weapon)
	local m = Instance.new("Model"); m:SetAttribute("AsuraLookKey", look)
	local function part(name, at) local p = Instance.new("Part"); p.Name, p.Size, p.CFrame, p.Parent = name, V3.new(1, 1, 1), roblox.CFrame.new(at), m; return p end
	local root = part("HumanoidRootPart", V3.new(x, 4, 0)); part("UpperTorso", V3.new(x, 5, 0)); part("RightHand", V3.new(x + 1, 4, -1))
	for i, name in { "LeftFoot", "LeftLowerLeg", "LeftUpperLeg", "RightFoot", "RightLowerLeg", "RightUpperLeg", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "Head" } do part(name, V3.new(x + (i % 3) * 0.4, 1 + i * 0.3, 0)) end
	part(weapon .. "_1", V3.new(x + 1, 4, -2)); part(weapon .. "_2", V3.new(x + 1, 5, -8))
	return { Model = m, Root = root }
end
local entities, me = {}, { Root = { Position = V3.new(0, 3, 12) } }
local state = { Get = function(_, id) return entities[id] end, Own = function() return me end }
local world = Instance.new("Folder")
local function run(swears, fell, scene)
	table.clear(jobs); table.clear(drives); table.clear(heard); table.clear(held); now, cancelled = 0, 0
	entities = { [-9] = body("GeneralZhao", -12, "Voss_GuandaoBlade"), [-10] = body("IronBull", 12, "Bull_Weapon") }
	for _, e in entities do e.Model.Parent = world end
	local running = Oath.begin({ Kind = "BossEnrage", Source = swears, Data = { boss = "TwinSentinels", members = { -9, -10 }, oath = scene } }, state)
	return running, fell
end
local function play(upTo) -- runs what is scheduled, in order, up to a time
	while true do
		local first
		for _, j in jobs do if j.At <= upTo and not j.Done and (not first or j.At < first.At) then first = j end end
		if not first then return end
		first.Done, now = true, first.At
		first.Run()
	end
end

for _, case in { { -10, -9, "IronBull", "ThunderclapPalm", "a" }, { -9, -10, "GeneralZhao", "EmberCataclysm", "s" } } do
	local running = run(case[1])
	local look, hit = case[3], Oath.Hit[case[3]]
	check(look .. " swears: the light starts", running ~= nil and Oath.fallen({ Source = case[1], Data = { members = { -9, -10 } } }) == case[2])
	play(hit - 0.01)
	local strands, latest = 0, 0
	for _, d in drives do if d.At > 0 and d.At < 1 then strands += 1; latest = math.max(latest, d.At + d.Length - 0.36) end end
	check(look .. " swears: five strands leave", strands == 5)
	check(look .. " swears: the last is in before the clip takes it", latest <= hit)
	check(look .. " swears: it is heard leaving, in the giver's own voice", #heard == 1 and heard[1].Key == case[4] .. "Cast")
	check(look .. " swears: it is climbing him as he swears", table.find(held, "OathClimb") ~= nil)
	play(hit + 0.6)
	check(look .. " swears: it strikes on the clip's beat", heard[2] and heard[2].Key == case[4] .. "Impact" and math.abs(heard[2].At - hit) < 1e-6 and table.find(held, "OathClimb"))
	check(look .. " swears: nothing is thrown out of him, no fan and no wreath", not table.find(held, "OathThrow") and not table.find(held, "OathArm"))
	check(look .. " swears: only lightning crawls over the weapon", (table.find(held, "OathArc") ~= nil) == (case[4] == "ThunderclapPalm"))
	local far = entities[case[1]].Model:GetChildren()
	local last = far[#far]
	check(look .. " swears: he carries it at the weapon's far end", last:FindFirstChildOfClass("PointLight") ~= nil and last:FindFirstChildOfClass("ParticleEmitter") ~= nil)
	check(look .. " swears: the shot holds for half a second after it is in", Handoff.Shots.Enrage >= hit + 0.5)
	local function climbs() local c = 0; for _, n in held do if n == "OathClimb" then c += 1 end end; return c end
	local soon = climbs()
	play(hit + 2)
	check(look .. " swears: it climbs him in nine uneven lines", climbs() == 9 and soon < 9)
	play(hit + 40)
	check(look .. " swears: and stays in him: a line now and then for as long as he fights", climbs() >= 9 + 7 and climbs() <= 9 + 30)
	Oath.clear(running)
	check(look .. " swears: the end of the fight takes it off him", last:FindFirstChildOfClass("PointLight") == nil and last:FindFirstChildOfClass("ParticleEmitter") == nil)
	local before = #held
	play(1e3)
	check(look .. " swears: nothing more is drawn after the end", #held == before)
end

-- The survivors' clips take the light in at these times.
check("the Bulwark's beat is maul on shield", Oath.Hit.IronBull == Entrance.IronBull.Contact)
check("Voss's beat is his release", string.find(fs.readFile("tools/animation/general_zhao/clips.py"), '(1.66, "ImpactFX", "OathRelease")', 1, true) ~= nil and Oath.Hit.GeneralZhao == 1.66)

run(-9); entities[-10] = nil
check("a brother outside this client's world draws nothing", Oath.begin({ Source = -9, Data = { members = { -9, -10 } } }, state) == nil)
local gone = run(-9) -- his body leaves this client's world while the light is on its way
entities[-9].Model:FindFirstChild("UpperTorso"):Destroy(); entities[-9].Root = nil
check("his body leaving the world on the way breaks nothing", pcall(play, 1e3))
Oath.clear(gone)
check("a cue with no members names nobody", Oath.fallen({ Source = -9, Data = {} }) == nil)
Oath.clear(nil)

-- What he carries: with the oath as one scene (Data.oath) the storm also stands in the Bulwark's horns and runs over him more often; without it, as always.
do
	local function carried(id: number, scene: number?): (number, number, any)
		table.clear(arcs); table.clear(bows)
		local running, hit = run(id, nil, scene), Oath.Hit[if id == -9 then "GeneralZhao" else "IronBull"]
		play(hit + 2)
		local soon = 0
		for _, n in held do if n == "OathClimb" then soon += 1 end end
		play(hit + 60)
		local all = 0
		for _, n in held do if n == "OathClimb" then all += 1 end end
		local head = entities[id].Model.Head:FindFirstChildOfClass("ParticleEmitter")
		local on = table.clone(arcs)
		Oath.clear(running)
		return all - soon, (on.Head or 0), head
	end
	local lines, horns, motes = carried(-10)
	check("switched off: the storm stays on the Bulwark's maul, nothing in his horns", horns == 0 and motes == nil and arcs.Bull_Weapon_2 ~= nil)
	check("switched off: a line over him every 1.4 to 3.8 s", lines >= 57 / 3.8 - 1 and lines <= 57 / 1.4 + 1, lines)
	local more, some, lit = carried(-10, Handoff.Look)
	check("as one scene: it stands in his horns and runs over him about twice as often", some >= 40 and lit ~= nil and more >= 57 / 2 - 1 and more > lines, more)
	local bowed, straight = 0, 0
	for _, arc in bows do
		local bow, pieces = arc.Beam.CurveSize0, arc.Beam.Segments
		if arc.Host == "Head" and bow > 0 and pieces >= 8 then bowed += 1 elseif arc.Host ~= "Head" and bow == 0 and pieces == 1 then straight += 1 end
	end
	check("the arcs in his horns bow, the ones on his maul stay straight", bowed == some and straight > 0 and bowed + straight == #bows, bowed)
	local a, noHorns, none = carried(-9)
	local b, still, nor = carried(-9, Handoff.Look)
	check("Voss carries his embers the same either way", noHorns == 0 and still == 0 and none == nil and nor == nil and math.max(a, b) <= 57 / 1.4 + 1)
	for _, hit in Oath.Hit do check("the scene holds for half a second after the light is in", Handoff.Shots.Oath >= Handoff.Look + hit + 0.5) end
end

-- Voss lets go: he sinks where he kneels by turning his joints alone, whichever way his clip has bent him, and the glaive tips over on its butt.
do
	local CF = roblox.CFrame
	local JOINTS = { -- parent, part, joint, where it sits in each (tools/animation/general_zhao/rig.py)
		{ "LowerTorso", "UpperTorso", "Waist", V3.new(0, 0.2, 0), V3.new(0, -0.849, 0) }, { "UpperTorso", "Head", "Neck", V3.new(0, 0.849, 0), V3.new(0, -0.5758, 0) },
		{ "UpperTorso", "RightUpperArm", "RightShoulder", V3.new(0.9716, 0.5975, 0), V3.new(-0.5005, 0.4189, 0) }, { "RightUpperArm", "RightLowerArm", "RightElbow", V3.new(0, -0.355, 0), V3.new(0, 0.2747, 0) },
		{ "RightLowerArm", "RightHand", "RightWrist", V3.new(0, -0.5322, 0), V3.new(0, 0.1316, 0) },
		{ "UpperTorso", "LeftUpperArm", "LeftShoulder", V3.new(-0.9716, 0.5975, 0), V3.new(0.5005, 0.4189, 0) }, { "LeftUpperArm", "LeftLowerArm", "LeftElbow", V3.new(0, -0.355, 0), V3.new(0, 0.2747, 0) },
	}
	for name, lean in { ["leaning back, his head up"] = { Waist = 25, Neck = 20, RightShoulder = 30, RightElbow = 60, LeftShoulder = 30, LeftElbow = 60 }, ["folded forward"] = { Waist = -44, Neck = -34, RightShoulder = -20 } } do
		local model, parts, joints = Instance.new("Model"), {}, {}
		local function part(n, at) local p = Instance.new("Part"); p.Name, p.Size, p.CFrame, p.Parent = n, V3.one, at, model; parts[n] = p; return p end
		part("LowerTorso", CF.new(0, 1, 0))
		for _, j in JOINTS do
			local p = part(j[2], CF.new())
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.CFrame, a0.Parent, a1.CFrame, a1.Parent = CF.new(j[4]), parts[j[1]], CF.new(j[5]), p
			table.insert(joints, { J = j, Made = { Parent = p, Attachment0 = a0, Transform = CF.new(), IsA = function(_, c) return c == "AnimationConstraint" end } })
		end
		local function pose() for _, j in joints do parts[j.J[2]].CFrame = parts[j.J[1]].CFrame * CF.new(j.J[4]) * j.Made.Transform * CF.new(j.J[5]):Inverse() end end
		local function clip() for _, j in joints do j.Made.Transform = CF.Angles(math.rad(lean[j.J[3]] or 0), 0, 0) end end
		clip(); pose()
		local real = getmetatable(model) -- the joints are stand-ins: Transform cannot be set outside Studio
		local seen = { GetScale = function() return 1 end, GetDescendants = function() local l = model:GetDescendants(); return l end }
		function seen.FindFirstChild(_, n)
			local p = parts[n]
			if not p then return nil end
			return setmetatable({ FindFirstChild = function(_, k) for _, j in joints do if j.J[2] == n and j.J[3] == k then return j.Made end end; return nil end }, { __index = p })
		end
		-- the glaive stands in his fist: along the hand's front, its butt 1.74 behind
		local hand = parts.RightHand
		hand.CFrame = CF.lookAt(hand.Position, hand.Position + V3.new(0.05, 1, 0.1))
		local blade = Instance.new("Part"); blade.Name = "Glaive"; blade:SetAttribute("AsuraRole", "Weapon"); blade.CFrame = hand.CFrame * CF.new(-0.21, -0.03, -8); blade.Parent = model
		local butt = (hand.CFrame * CF.new(-0.21, -0.03, 1.74)).Position
		local costume = Instance.new("Part"); costume.Name = "GuandaoBlade"; costume:SetAttribute("AsuraRole", "Weapon"); costume.Transparency, costume.CFrame, costume.Parent = 1, blade.CFrame, model
		local grips = {}
		for _, kind in { "WeldConstraint", "Weld" } do local g = Instance.new(kind); g.Part0, g.Part1, g.Parent = hand, blade, blade; table.insert(grips, g) end
		local snapshot, step, clockNow = { State = "KO" }, nil, 0
		entities = { [-9] = { Model = seen, Root = { CFrame = CF.new() }, Snapshot = snapshot } }
		beat = function(f) step = f end
		clockAt = function() return clockNow end
		seen.FindFirstChild = (function(old) return function(self, n) if n == "RightHand" then return hand end; return old(self, n) end end)(seen.FindFirstChild)
		table.clear(drives); table.clear(heard)
		Oath.letGo(-9, state)
		local most, was = 0, parts.Head.CFrame.LookVector
		for i = 0, 120 do
			clockNow = i / 60
			clip() -- the Animator writes his clip again every frame
			step()
			pose()
			most, was = math.max(most, math.deg(math.acos(math.clamp(was:Dot(parts.Head.CFrame.LookVector), -1, 1)))), parts.Head.CFrame.LookVector
		end
		local face, chest = parts.Head.CFrame.LookVector, parts.UpperTorso.CFrame.UpVector
		check(name .. ": his head sinks", face.Y < -0.75 and face.Z < 0, tostring(face))
		check(name .. ": his chest leans forward and no further", chest.Y > 0.9 and chest.Z < -0.2)
		check(name .. ": both arms hang", -parts.RightUpperArm.CFrame.UpVector.Y < -0.9 and -parts.LeftUpperArm.CFrame.UpVector.Y < -0.85)
		local moved = 0
		for _, j in joints do moved = math.max(moved, j.Made.Transform.Position.Magnitude) end
		check(name .. ": he only turns at his joints", moved < 1e-6)
		check(name .. ": he sinks, he does not snap", most < 6, string.format("%.1f degrees in a frame", most))
		local lies = blade.Position - butt
		check(name .. ": the glaive lies on the floor, still as long, on the spot where it stood", math.abs(lies.Y) < 1.2 and math.abs(lies.Magnitude - 9.74) < 0.01 and blade.Anchored == true)
		check(name .. ": nothing holds it to his hand any more, and the hidden one stays with him", not grips[1].Enabled and not grips[2].Enabled and costume.Anchored == false)
		check(name .. ": it is heard as it strikes", #heard == 1)
		snapshot.State = "Idle"
		local left = false
		linkOff = function() left = true end
		clip(); step()
		check(name .. ": a body that stands again is let go", left and math.abs(joints[1].Made.Transform.LookVector.Y - math.sin(math.rad(lean.Waist))) < 1e-3)
	end
end

local ball = require("./boss_effects_scene").new().cue("BossEnrage", { boss = "TwinSentinels", affinity = "Lightning+Iron" })
check("the old glowing ball is gone", #ball == 0)
check("TwinOath is mapped into the place", string.find(fs.readFile("default.project.json"), "src/client/Controllers/TwinOath.luau", 1, true) ~= nil)

print(string.format("twin oath: %d passed, %d failed", passed, failed))
if failed > 0 then error("twin oath regression failed") end
