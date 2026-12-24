--!nonstrict
-- BossBones' stride pace (Studio queue 22b, 8 Dec 2026: the Titan's root reached a client in 1.8-stud steps about 7.5 times
-- a second with a velocity of 0, so his velocity-paced stride stood still while his body was carried along). A gait marked
-- Measured (CreatureBones.Gaits) paces the stride by the root's actual travel; every other boss keeps its velocity pace.
-- Runs BossBones itself on stand-in instances (no Studio): what a client draws still needs a Studio Play check.
local process = require("@lune/process")
local Scene = require("./rig_scene")
local CF, V3 = Scene.CF, Scene.V3
local Bones = Scene.load("src/shared/CreatureBones.luau", {})
local workspaceStub = { CurrentCamera = nil }
local Motion = Scene.load("src/client/Controllers/CreatureMotion.luau", { game = { GetService = function() return workspaceStub end } })

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

local TITAN = "AsuraBoss_SlumberingTitan_P1"
local gait = Bones.Gaits[TITAN]
local DT = 1 / 60

-- 1. The measure on its own (scale-1 studs).
local m = gait.Measured
check("the Titan's gait is measured", m ~= nil and m.Window > 0 and m.Top > 0 and m.Jump > 0)
do
	-- 22b's root: a 0.6-stud step (1.8 at scale 3) every 8 frames is 4.5 studs a second, with no velocity at all
	local track, x, sum, n, low, high = {}, 0, 0, 0, math.huge, 0
	for frame = 1, 60 * 4 do
		if frame % 8 == 0 then x += 0.6 end
		local vx = Bones.measure(m, track, frame * DT, x, 0)
		if frame > 60 then sum += vx; n += 1; low = math.min(low, vx); high = math.max(high, vx) end
	end
	local mean = sum / n
	print(string.format("measured pace of 4.5 studs/s in 0.6-stud steps: mean %.2f, %.2f to %.2f", mean, low, high))
	check("stepped travel reads its true pace on average", math.abs(mean - 4.5) < 0.45, mean)
	check("stepped travel never reads still or doubled", low > 4.5 * 0.5 and high < 4.5 * 1.5, low .. " " .. high)
	local smooth = {}
	local v = 0
	for frame = 1, 60 do v = Bones.measure(m, smooth, frame * DT, frame * DT * 3, 0) end
	check("smooth travel reads its pace", math.abs(v - 3) < 1e-6, v)
	local fast = {}
	for frame = 1, 60 do v = Bones.measure(m, fast, frame * DT, frame * DT * 20, 0) end
	check("a pace above the gait's top speed is capped", math.abs(v - m.Top) < 1e-6, v)
	local tp = {}
	for frame = 1, 30 do Bones.measure(m, tp, frame * DT, 0, 0) end
	v = Bones.measure(m, tp, 31 * DT, m.Jump + 2, 0)
	check("a teleport is not a step: the pace stays still", v == 0 and #tp == 1, v)
	-- 22d: 2.2 client root updates a second at his chase, each about 16 studs (5.3 at scale 1)
	check("the teleport cut reads 10 (22d's chase steps are steps)", m.Jump == 10, m.Jump)
	check("the top speed covers his 11.8-stud chase", m.Top >= 11.8, m.Top)
	local chase, sum2, n2, zero, cx = {}, 0, 0, 0, 0
	for frame = 1, 60 * 6 do
		if frame % 27 == 0 then cx += 5.3 end
		local pace = Bones.measure(m, chase, frame * DT, cx, 0)
		if frame > 60 then sum2 += pace; n2 += 1; if pace == 0 then zero += 1 end end
	end
	local mean2 = sum2 / n2
	print(string.format("22d chase cadence (5.3 every 0.45 s = 11.8/s): mean %.2f, still on %d of %d frames", mean2, zero, n2))
	check("22d's chase cadence keeps a pace (no teleport reset)", mean2 > 11.8 * 0.75, mean2)
	check("22d's chase cadence rarely reads still", zero < n2 * 0.2, zero .. "/" .. n2)
	local still = {}
	for frame = 1, 60 do v = Bones.measure(m, still, frame * DT, 2, 0) end
	check("a root at rest reads still", v == 0)
end

-- 2. BossBones on stand-in instances.
local function load(map: any)
	local heartbeat = nil
	local tagged = {}
	local services = {
		CollectionService = {
			GetInstanceAddedSignal = function() return { Connect = function() end } end,
			GetInstanceRemovedSignal = function() return { Connect = function() end } end,
			GetTagged = function() return tagged end,
		},
		RunService = { Heartbeat = { Connect = function(_, fn) heartbeat = fn; return { Disconnect = function() heartbeat = nil end } end } },
		Workspace = { CurrentCamera = { CFrame = CF.new(0, 20, 60) } },
		ReplicatedStorage = { WaitForChild = function() return { Shared = { CreatureBones = map, BossFlight = Scene.load("src/shared/BossFlight.luau", {}) } } end },
		Players = { GetPlayers = function() return {} end, GetPlayerByUserId = function() return nil end },
	}
	local module = Scene.load("src/client/Controllers/BossBones.luau", {
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { CreatureMotion = Motion, WyrmLayer = Scene.load("src/client/Controllers/WyrmLayer.luau", {}),
			GaitVelocity = Scene.load("src/client/Controllers/GaitVelocity.luau", {}) } },
		workspace = { GetServerTimeNow = function() return 0 end },
	})
	return function(skin)
		table.insert(tagged, skin)
		module.start()
		return function(dt) heartbeat(dt) end
	end
end

-- a skin under its actor, with every bone the template's map, gait and hover name
local function scene(template: string, scale: number)
	local root = { Position = V3.new(0, 5, 0), CFrame = CF.new(0, 5, 0), AssemblyLinearVelocity = V3.new(0, 0, 0), Anchored = false, Parent = true }
	function root:IsA(c) return c == "BasePart" end
	local actor = { attrs = {} }
	function actor:IsA(c) return c == "Model" end
	function actor:FindFirstChild(n) return if n == "HumanoidRootPart" then root else nil end
	function actor:GetAttribute(n) return self.attrs[n] end
	function actor:GetScale() return scale end
	local names = {}
	for _, l in Bones.Maps[template] do names[l.Bone] = true end
	local g = Bones.Gaits[template]
	if g then
		names[g.Hips] = true
		for n in g.Flex do names[n] = true end
	end
	local h = Bones.Hover[template]
	if h then names[h.Hips] = true end
	local list, byName, i = {}, {}, 0
	for n in names do
		i += 1
		local bone = { Name = n, CFrame = CF.identity, Transform = CF.identity, WorldCFrame = CF.new(i * 0.5, 5 - i * 0.1, i * 0.2) }
		function bone:IsA(c) return c == "Bone" end
		table.insert(list, bone)
		byName[n] = bone
	end
	local skin = { Parent = actor, attrs = { Template = template } }
	function skin:IsA(c) return c == "Model" end
	function skin:GetAttribute(n) return self.attrs[n] end
	function skin:GetDescendants() return list end
	return skin, root, byName
end

-- moves the root forward (-Z, his look) `step` studs every `every` frames for `seconds`; `velocity` is what replication reports
local function walk(run, root, bone, seconds, step, every, velocity)
	local turned, frames, prev = 0, 0, nil
	for frame = 1, math.floor(seconds * 60) do
		if every > 0 and frame % every == 0 then
			root.Position += V3.new(0, 0, -step)
			root.CFrame = CF.new(root.Position)
		end
		root.AssemblyLinearVelocity = velocity
		run(DT)
		local t = bone.Transform
		if frame > 30 then
			frames += 1
			local _, angle = (prev:Inverse() * t):ToAxisAngle()
			if math.deg(math.abs(angle)) > 0.01 then turned += 1 end
		end
		prev = t
	end
	return turned, frames
end

do -- the Titan, stepping as in 22b with no velocity: his legs keep walking
	local skin, root, bone = scene(TITAN, 3)
	local run = load(Bones)(skin)
	local turned, frames = walk(run, root, bone.L_Thigh, 4, 1.8, 8, V3.new(0, 0, 0))
	print(string.format("Titan, root in 1.8-stud steps with no velocity: L_Thigh turns on %d of %d frames", turned, frames))
	check("the Titan's stride advances while his body moves without velocity", turned >= 0.95 * frames, turned .. "/" .. frames)
end

do -- the same Titan without Measured is today's pace: the stride stands still (22b's frozen leg)
	local unmeasured = table.clone(gait)
	unmeasured.Measured = nil
	local map = setmetatable({ Gaits = { [TITAN] = unmeasured } }, { __index = Bones })
	local skin, root, bone = scene(TITAN, 3)
	local run = load(map)(skin)
	local turned, frames = walk(run, root, bone.L_Thigh, 4, 1.8, 8, V3.new(0, 0, 0))
	check("without Measured the stride reads velocity, as before (22b's frozen leg)", turned == 0, turned .. "/" .. frames)
end

do -- an anchored flight (a leap or orbit, BossMotion) carries the body: no stride while it flies, and no burst on landing
	local skin, root, bone = scene(TITAN, 3)
	local run = load(Bones)(skin)
	root.Anchored = true
	local turned, frames = walk(run, root, bone.L_Thigh, 2, 30 / 60, 1, V3.new(0, 0, 0))
	check("no stride while his root is anchored in flight", turned == 0, turned .. "/" .. frames)
	root.Anchored = false
	run(DT) -- lands: the first frame after the flight
	local before = bone.L_Thigh.Transform
	run(DT)
	local _, angle = (before:Inverse() * bone.L_Thigh.Transform):ToAxisAngle()
	check("landing does not count the flight as a stride", math.deg(math.abs(angle)) < 0.01, math.deg(math.abs(angle)))
end

do -- the Titan walking smoothly with a true velocity still walks
	local skin, root, bone = scene(TITAN, 3)
	local run = load(Bones)(skin)
	local turned, frames = walk(run, root, bone.L_Thigh, 3, 10 / 60, 1, V3.new(0, 0, -10))
	check("a smoothly walking Titan's legs walk", turned >= 0.95 * frames, turned .. "/" .. frames)
end

-- every other mapped boss keeps its velocity pace: moving its root with no velocity poses it exactly as standing still
local others = 0
for template in Bones.Maps do
	if template == TITAN then continue end
	if Bones.Gaits[template] and Bones.Gaits[template].Measured then continue end
	others += 1
	local skinA, rootA, bonesA = scene(template, 2)
	local skinB, _, bonesB = scene(template, 2)
	local runA, runB = load(Bones)(skinA), load(Bones)(skinB)
	local same = true
	for _ = 1, 120 do
		rootA.Position += V3.new(0, 0, -0.3)
		rootA.CFrame = CF.new(rootA.Position)
		runA(DT); runB(DT)
		for name, a in bonesA do
			local b = bonesB[name]
			if (a.Transform.Position - b.Transform.Position).Magnitude > 1e-9 or (a.Transform.LookVector - b.Transform.LookVector).Magnitude > 1e-9 then same = false end
		end
	end
	check(template .. " still paces by velocity (root travel alone changes nothing)", same)
end
check("the other mapped bosses were checked", others >= 4, others)

-- 3. The roster: the Titan walks the whole way (22d: the shared gap closer's anchored Lunge was the glide).
local World = require("../src/shared/WorldDefinitions")
local titanBoss = World.Bosses.SlumberingTitan
local closers = 0
for _, phase in titanBoss.Phases do if phase.GapCloser ~= nil then closers += 1 end end
check("the Titan has no gap closer in any phase", closers == 0, closers)
-- Walking time between specials (8 Dec 19:11): at least 3 s of walking after each attack ends (BossTactics Rest).
local rest = titanBoss.Phases[1].Rest or 0
check("the Titan rests at least 3 s between specials", rest >= 3, rest)
-- Combat's pacing knobs (mass pass at scale 5.8, 10 Dec): his run plants at 11.5 studs/s at playback 1 (21.9 at the 1.9
-- ceiling) and his turn clips cover 27-63 deg/s; WorldTremor lets him go when its 5.1 s clip ends while the rings travel on.
check("the Titan's speed cap is 11.5, where his run plants at playback 1 (1.984 x 5.8)", titanBoss.MoveSpeedCap == 11.5 and titanBoss.Scale == 5.8, titanBoss.MoveSpeedCap)
check("the Titan's turn rate is within his turn clips' range (27-63)", titanBoss.TurnRate ~= nil and titanBoss.TurnRate >= 27 and titanBoss.TurnRate <= 63, titanBoss.TurnRate)
local tremor
for _, m in titanBoss.Phases[1].Attacks do if m.Id == "WorldTremor" then tremor = m end end
check("WorldTremor lets him go at its clip's end (Hold 5.1, past the windup)", tremor ~= nil and tremor.Hold == 5.1 and tremor.Hold >= tremor.Windup, tremor and tremor.Hold)
for _, id in { "VenerableBaize", "SovereignWu", "TwinSentinels" } do
	local p = World.Bosses[id] and World.Bosses[id].Phases[1]
	check(id .. " keeps its gap closer", p ~= nil and p.GapCloser ~= nil and p.GapCloser.Range > 0)
end

print(string.format("boss bones pace: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end
