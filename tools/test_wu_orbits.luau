--!strict
local Roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local Catalog = require("../src/shared/BossAttackCatalog")
local Orbits = Scene.load("src/shared/WuOrbits.luau", { script = { Parent = { BossAttackCatalog = Catalog } } })
local Bones = Scene.load("src/shared/CreatureBones.luau", {})
local V3 = Roblox.Vector3

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function near(a: Vector3, b: Vector3, tolerance: number): boolean
	return (a - b).Magnitude <= tolerance
end

local now, epoch = 1780000000.4, 1780000000
local anchors = { Chest = 3.4, Low = -1.3, StaffOrb = V3.new(1.8, 3.2, -0.4), Scale = 1 }
local rests = {
	{ V3.new(3.5, 2, 0), V3.new(1, 1.4, 2.8), V3.new(-3, 1.7, 1.4), V3.new(-2.7, 1.2, -2), V3.new(1.3, 1.6, -2.9) },
	{ V3.new(3.8, 1.2, 0), V3.new(1.2, 1.7, 3.1), V3.new(-3.4, 1.3, 1.2), V3.new(-2.1, 1.1, -2.7), V3.new(1.7, 1.9, -3.1) },
}
local idle = Orbits.state(nil, 0)
check("unknown attacks use the idle state", Orbits.state("Unknown", 2).Name == "IdleOrbit")
for _, move in Catalog.Wu do
	check(move.Kind .. " resolves to " .. move.Id, Orbits.attackName(move.Kind) == move.Id)
end

for phase, restPositions in rests do
	local positions: { Vector3 } = {}
	for i, rest in restPositions do
		local first = Orbits.pose(i, now, epoch, rest, anchors, idle)
		local second = Orbits.pose(i, now, epoch, rest, anchors, Orbits.state("Unknown", 1))
		check(`P{phase} prop {i} is deterministic`, near(first, second, 0))
		check(`P{phase} prop {i} advances with server time`, not near(first, Orbits.pose(i, now + 1, epoch, rest, anchors, idle), 0.5))
		local radius = V3.new(rest.X, 0, rest.Z).Magnitude
		local angle = math.atan2(first.Z / 0.82, first.X)
		local expected = 0.52 * (now - epoch) + 2 * math.pi * (i - 1) / 5
		check(`P{phase} prop {i} has its own equal angular phase`, math.abs(math.sin(angle - expected)) < 1e-5 and math.cos(angle - expected) > 0.9999)
		check(`P{phase} prop {i} keeps its rest radius and height`, math.abs(V3.new(first.X, 0, first.Z / 0.82).Magnitude - radius) < 1e-5
			and math.abs(first.Y - rest.Y) <= 0.081)
		for j, previous in positions do
			check(`P{phase} props {j} and {i} are distinct`, not near(first, previous, 1))
		end
		positions[i] = first
	end
end

local cases = {
	{ Move = "SoulSpears", Boundaries = { 0, 1, 1.25, 1.41, 2.01 }, States = { "Gather", "Aim", "Launch", "Return" } },
	{ Move = "StarlessSingularity", Boundaries = { 0, 1.8, 5.8, 6.4 }, States = { "StarlessSingularity", "StarlessSingularity", "Return" } },
	{ Move = "BloodflameRitual", Boundaries = { 0, 2.5, 3.5, 4.1 }, States = { "BloodflameRitual", "BloodflameRitual", "Return" } },
	{ Move = "Transition", Boundaries = { 0, 0.55, 1.5 }, States = { "Transition", "Transition" } },
}
local function stateAt(move: string, elapsed: number): any
	if move == "Transition" then return Orbits.transition(elapsed, 0.55, 1.5) or idle end
	return Orbits.state(move, elapsed)
end

local function positionAt(move: string, elapsed: number, i: number, rest: Vector3): Vector3
	return Orbits.pose(i, now + elapsed, epoch, rest, anchors, stateAt(move, elapsed))
end

for _, case in cases do
	for i, boundary in case.Boundaries do
		local continuous = true
		for _, restPositions in rests do
			for index, rest in restPositions do
				continuous = continuous and near(positionAt(case.Move, boundary - 0.0001, index, rest),
					positionAt(case.Move, boundary + 0.0001, index, rest), 0.005)
			end
		end
		check(`{case.Move} is continuous at {boundary}s`, continuous)
		local nextBoundary = case.Boundaries[i + 1]
		if nextBoundary then
			check(`{case.Move} reports {case.States[i]} after {boundary}s`, stateAt(case.Move, (boundary + nextBoundary) / 2).Name == case.States[i])
		end
	end
	local bounded = true
	for frame = 0, 160 do
		for _, restPositions in rests do
			for i, rest in restPositions do
				local pose = positionAt(case.Move, frame / 20, i, rest)
				bounded = bounded and V3.new(pose.X, 0, pose.Z).Magnitude <= (if case.Move == "SoulSpears" then 8.3 else 7.1) -- the charms follow spears of 36 studs/s that far
					and pose.Y >= anchors.Low - 0.001 and pose.Y <= anchors.Chest + 0.001
			end
			end
		end
	check(case.Move .. " stays within the cosmetic radius and height bounds", bounded)
end

local rest = rests[1][1]
local function ellipseAngle(position: Vector3): number
	return math.atan2(position.Z / 0.82, position.X)
end

local star = positionAt("StarlessSingularity", 2, 1, rest)
check("singularity tightens the radius to 45 percent", math.abs(V3.new(star.X, 0, star.Z / 0.82).Magnitude - rest.X * 0.45) < 1e-5)
local starAdvance = ellipseAngle(positionAt("StarlessSingularity", 2.1, 1, rest)) - ellipseAngle(star)
check("singularity advances faster than idle", starAdvance > 0.1 and starAdvance < 0.11)
local ritual = positionAt("BloodflameRitual", 3, 1, rest)
check("ritual uses the enlarged low ring", math.abs(V3.new(ritual.X, 0, ritual.Z).Magnitude - rest.X * 1.8) < 1e-5 and math.abs(ritual.Y - anchors.Low) < 1e-5)
check("ritual holds each anchor still through its duration", near(ritual, positionAt("BloodflameRitual", 3.4, 1, rest), 1e-5))
check("spears release forward from the aiming fan", positionAt("SoulSpears", 1.4, 3, rests[1][3]).Z < positionAt("SoulSpears", 1.25, 3, rests[1][3]).Z - 3)
check("phase swap meets at the staff orb", near(anchors.StaffOrb, positionAt("Transition", 0.55, 1, rest), 1e-5))

local haloTiltBounded, haloGaps = true, true
for frame = 0, 400 do
	local time = frame / 20
	local tilt = Orbits.haloTilt(time)
	haloTiltBounded = haloTiltBounded and tilt.Magnitude <= math.rad(4) and tilt.Y == 0
	for i = 1, 8 do
		local angle = (i - 1) * math.pi / 4
		local radial = V3.new(math.cos(angle), math.sin(angle), 0)
		local offset = Orbits.haloOffset(i, time, radial)
		-- The two edges start two degrees inside each side of the section's sector.
		for _, edge in { angle - math.rad(20.5), angle + math.rad(20.5) } do
			local tip = V3.new(math.cos(edge), math.sin(edge), 0) + offset
			local deviation = math.atan2(tip.Y, tip.X) - angle
			local wrapped = (deviation + math.pi) % (2 * math.pi) - math.pi
			haloGaps = haloGaps and math.abs(wrapped) <= math.rad(20.5) + 1e-6
		end
	end
end
check("halo root precesses within four degrees without yaw", haloTiltBounded)
check("all eight halo arcs stay inside disjoint angular sectors", haloGaps)
check("halo sections breathe with independent lag", not near(Orbits.haloOffset(1, 0, V3.xAxis), Orbits.haloOffset(2, 0, V3.xAxis), 0.001))

local cloth = Orbits.RestSpring
local impulse = V3.new(0, 0, 60)
local run = Orbits.stepCloth(cloth, impulse, impulse * 60, 2)
local capped = Orbits.stepCloth(cloth, impulse, impulse * 60, 1 / 20)
check("a long frame steps the cloth spring by at most 1/20s", near(run.Angles, capped.Angles, 0) and near(run.Velocity, capped.Velocity, 0))
local clothBounded = true
local chains = Orbits.Rigs.AsuraBoss_SovereignWu_P1.Chains
for frame = 1, 120 do
	local velocity = if frame == 1 then impulse else V3.zero
	local acceleration = if frame == 1 then impulse * 60 elseif frame == 2 then -impulse * 60 else V3.zero
	cloth = Orbits.stepCloth(cloth, velocity, acceleration, 1 / 60)
	for _, chain in chains do
		for link in chain.Bones do
			local angles = Orbits.clothAngles(cloth, frame / 60, chain, link, 1)
			clothBounded = clothBounded and angles.Magnitude <= math.rad(18) + 1e-6
		end
	end
end
local robe = chains[1]
check("a 60 studs/s teleport moves the robe and each link stays within 18 degrees", run.Angles.Magnitude > 0.005 and clothBounded)
check("the hem swings farther than the first link", Orbits.clothAngles(run, 0, robe, 3, 0).Magnitude > Orbits.clothAngles(run, 0, robe, 1, 0).Magnitude)
check("the cloth spring settles after a teleport", cloth.Angles.Magnitude < 0.0001)
local crown = Orbits.stepCrown(Orbits.RestSpring, V3.new(5, 20, 0), 1 / 20)
check("head rotation drives a bounded crown swing", crown.Angles.Magnitude > 0.005 and Orbits.crownAngles(crown, 0.1, 3).Magnitude <= math.rad(6) + 1e-6)
check("hover reaches 0.12 studs at a quarter period", math.abs(Orbits.hover(0.8, 1) - 0.12) < 1e-6)
check("hover repeats after 3.2 seconds", math.abs(Orbits.hover(0.5, 2) - Orbits.hover(3.7, 2)) < 1e-6)

for phase, template in { "AsuraBoss_SovereignWu_P1", "AsuraBoss_SovereignWu_P2" } do
	local rig = Orbits.Rigs[template]
	local map = Bones.Maps[template]
	check(`P{phase} has a body map`, map ~= nil and #map > 0)
	local owned: { [string]: boolean } = {}
	for _, name in rig.BoneNames do owned[name] = true end
	local expected: { [string]: boolean } = { Root = true, StaffOrb = true }
	for _, side in { "Front", "Back", "Left", "Right" } do
		for i = 1, 3 do expected[`Robe{side}{i}`] = true end
	end
	for _, side in { "L", "R" } do
		for i = 1, 2 do expected[`{side}_Sleeve{i}`] = true end
	end
	if phase == 1 then
		for i = 1, 5 do
			expected[string.format("Charm_%02d", i)] = true
			expected[string.format("CrownString_%02d", i)] = true
		end
	else
		expected.HaloRoot = true
		for i = 1, 5 do expected[string.format("BloodOrb_%02d", i)] = true end
		for i = 1, 8 do expected[string.format("Halo_%02d", i)] = true end
	end
	local exact = #rig.BoneNames == (if phase == 1 then 28 else 32)
	for name in expected do exact = exact and owned[name] == true end
	check(`P{phase} has the exact owned bone set`, exact)
	local disjoint = true
	for _, link in map or {} do disjoint = disjoint and not (owned[link.Bone] == true) end
	check(`P{phase} orbit and body maps are disjoint`, disjoint)
end

print(string.format("wu orbits: %d passed, %d failed", passed, failed))
if failed > 0 then error("Wu orbit checks failed") end
