--!nonstrict
-- A spell or a blow aimed at any part of a boss finds him (24 Dec 2026). Before, a spell measured
-- to his root, one point 17 studs up inside Skarn and Cairn. The real SpellEffects, SpellGeometry, LagCompensation and hurt shapes, on a flat floor.
-- The player stands four studs clear of the head, the tail, the flank or a foot, and again far off for the long spells; he looks at that part, or at
-- the middle of the boss as the lock does. Prints one line per boss and place. No Studio.
-- Run from the project root: python3 tools/lune_compat.py tools/test_big_bodies.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local Combat = require("../src/simulation/CombatRules")
local Spells = require("../src/simulation/SpellSchema")
local SpellRules = require("../src/simulation/SpellRules")
local Strike = require("../src/simulation/StrikeGeometry")
local Weapons = require("../src/simulation/WeaponSchema")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local Trajectories = require("../src/shared/StrikeTrajectories")
local V3, CF = Scene.V3, Scene.CF
local passed, failed = 0, 0
local function check(name, ok, got)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if got ~= nil then " (" .. tostring(got) .. ")" else "")) end
end

-- The world: a floor at y = 0 and, for one check, a wall across Z.
local wall
local Workspace = { Raycast = function(_, a, d)
	if wall and (a.Z - wall) * (a.Z + d.Z - wall) < 0 then return { Position = a + d * ((wall - a.Z) / d.Z), Normal = V3.new(0, 0, 1) } end
	if d.Y < 0 and a.Y >= 0 and a.Y + d.Y <= 0 then return { Position = a + d * (-a.Y / d.Y), Normal = V3.new(0, 1, 0) } end
	return nil
end }
local people, struck, now = {}, {}, 0
local Characters = { Entities = function() return people end, GetActor = function(id) return people[id] end, GetEntity = function(id) return people[id] end,
	IsHostile = function(a, b) return (a > 0) ~= (b > 0) end, Cue = function() end, Now = function() return now end,
	Teleport = function(id, at) people[id].Root.Position, people[id].Root.CFrame = at.Position, at end,
	ApplyArea = function(_, id, _, posture) if posture > 0 then table.insert(struck, id) end; return "Hit" end } -- a burn's tick has no posture and is no blow
local Shared = { Shared = { WorldDefinitions = World }, Simulation = { SpellSchema = Spells, SpellRules = SpellRules, CombatRules = Combat } }
local env = { game = { GetService = function(_, name) return if name == "Workspace" then Workspace else { WaitForChild = function() return Shared end } end },
	RaycastParams = { new = function() return {} end }, script = { Parent = { CharacterService = Characters } } }
local Lag = Scene.load("src/server/LagCompensation.luau", {})
env.script.Parent.LagCompensation = Lag
local Geometry = Scene.load("src/server/Services/SpellGeometry.luau", env)
local Effects = Scene.load("src/server/Services/SpellEffects.luau", { game = env.game, script = { Parent = { CharacterService = Characters, SpellGeometry = Geometry } } })
-- CharacterService's own ScaleEnemy gives each body its hurt shape.
local server = fs.readFile("src/server/CharacterService.luau")
local from = assert(string.find(server, "function Service.ScaleEnemy(", 1, true))
local Service = luau.load("local Service = {}\n" .. string.sub(server, from, assert(string.find(server, "function Service.Tint(", from, true)) - 1) .. "\nreturn Service",
	{ debugName = "ScaleEnemy", environment = { entities = people, Lag = Lag, Vector3 = V3, CFrame = CF } })()

local function body(id, kind, position, look)
	local attributes = {}
	local e = { Id = id, Kind = kind, Ordinary = kind == "Enemy", Fighter = Combat.new(id, "Jian", 0), History = Lag.newHistory(),
		Root = { Position = position, CFrame = CF.lookAt(position, position + look), Parent = true },
		Model = { ScaleTo = function() end, GetScale = function() return 1 end, GetAttribute = function(_, k) return attributes[k] end, SetAttribute = function(_, k, v) attributes[k] = v end } }
	people[id] = e
	return e
end
local BOSS = -7
local ROSTER = { { "Skarn", World.Bosses.AzureWyrm.Scale, "WyrmSculpt" }, { "Cairn", World.Bosses.SlumberingTitan.Scale, "TitanSculpt" },
	{ "Drust", World.Bosses.VenerableBaize.Scale, "BaizeP1Sculpt" }, { "Drust, second form", World.Bosses.VenerableBaize.Scale, "BaizeSculpt" },
	{ "Anselm", World.Bosses.GrandmasterShen.Scale }, { "Voss", World.Bosses.TwinSentinels.Scale }, { "the Bulwark", World.Bosses.TwinSentinels.Partner.Scale },
	{ "Hester", World.Bosses.SovereignWu.Scale } }
local PLACES = { { "head", V3.new(0, 0, -1) }, { "tail", V3.new(0, 0, 1) }, { "flank", V3.new(1, 0, 0) }, { "foot", V3.new(-1, 0, 0) } }

local function stand(boss)
	table.clear(people)
	local e = body(BOSS, "Enemy", V3.new(0, Bodies.RootHeight * boss[2], 0), V3.new(0, 0, -1))
	e.Ordinary = false
	Service.ScaleEnemy(BOSS, boss[2], if boss[3] then Bodies.Shapes[boss[3]] else nil)
	Lag.record(e.History, 0, e.Root.CFrame, V3.zero)
	return e
end
local function clearance(e, at) -- how far the skin lies from a standing man's chest
	local best = math.huge
	for _, c in e.History.Profile.Capsules do
		local distance = Lag.segmentSegment(at, at, e.Root.CFrame:PointToWorldSpace(c.A), e.Root.CFrame:PointToWorldSpace(c.B))
		best = math.min(best, math.sqrt(distance) - c.Radius)
	end
	return best
end
-- Which part each place names, and the spot on the floor `gap` studs clear of the whole body, straight out from it.
local function spot(e, place, gap)
	local middle, most = nil, -math.huge
	for _, c in e.History.Profile.Capsules do
		local at = (c.A + c.B) / 2
		local worth = if place[1] == "head" then (if c.Region == "Head" then 0 else -1) elseif place[1] == "foot" then (if c.Region == "LeftLeg" then 0 else -1)
			elseif place[1] == "tail" then at.Z else -math.abs(at.Z) - (if c.Region == "Torso" then 0 else 100)
		if worth > most then middle, most = at, worth end
	end
	local floor = V3.new(middle.X, 3, middle.Z)
	local out = 0
	repeat out += 0.25 until clearance(e, floor + place[2] * out) >= gap or out > 200
	return floor + place[2] * out
end

local ATTACKS = {}
for _, id in Spells.Order do if Spells.get(id).Damage > 0 then table.insert(ATTACKS, id) end end
check("there are twelve attack spells", #ATTACKS == 12, #ATTACKS)
local function cast(e, id, at, look, turned)
	Effects.clear(); table.clear(struck)
	people[1] = nil
	local player = body(1, "Player", at, look)
	now = 100
	Effects.release(player, id, 1, now)
	if turned then e.Root.CFrame = CF.lookAt(e.Root.Position, e.Root.Position + turned) end
	local spell = Spells.get(id)
	for _ = 1, math.ceil((spell.Pulses * spell.Delay + 1.2) * 30) do
		Effects.step(now, 1 / 30)
		if #struck > 0 and spell.Pulses == 1 then break end
		now += 1 / 30
	end
	e.Fighter.State = "Idle"
	return #struck
end

local total, missed, twice = 0, {}, 0
for _, boss in ROSTER do
	local gone = 0
	for _, place in PLACES do
		local lost = {}
		for _, id in ATTACKS do
			local spell = Spells.get(id)
			local gaps = { 4 }
			if spell.Range >= 28 then table.insert(gaps, spell.Range * 0.7) end
			for _, gap in gaps do
				for _, aim in { "part", "lock" } do
					local e = stand(boss)
					local at = spot(e, place, gap)
					local to = V3.new(e.Root.Position.X - at.X, 0, e.Root.Position.Z - at.Z)
					local hits = cast(e, id, at, if aim == "part" then -place[2] else to.Unit)
					total += 1
					if hits == 0 then gone += 1; table.insert(lost, id .. (if gap > 4 then " far" else "") .. (if aim == "lock" then " locked" else "")) end
					if hits > spell.Pulses then twice += 1 end
				end
			end
		end
		print(string.format("DBG|%-18s %-5s: %s", boss[1], place[1], if #lost == 0 then "all hit" else #lost .. " miss: " .. table.concat(lost, ", ")))
	end
	check("every attack spell finds " .. boss[1], gone == 0, gone)
end
check("one pulse hurts a boss once, however many parts it touches", twice == 0, twice)
print("DBG|casts " .. total)

-- A spell thrown away from a great body leaves it alone, and one who only turns on the spot does not carry off the place Ember Cataclysm marked.
local behind = 0
for _, boss in ROSTER do
	if not boss[3] then continue end
	for _, place in PLACES do
		local e = stand(boss)
		local at, ahead = spot(e, place, 4), -math.huge
		for _, c in e.History.Profile.Capsules do
			for _, p in { c.A, c.B } do ahead = math.max(ahead, (e.Root.CFrame:PointToWorldSpace(p) - at):Dot(place[2]) + c.Radius) end
		end
		if ahead > -0.2 then continue end -- something of him lies on that side too
		for _, id in ATTACKS do
			local spell = Spells.get(id)
			if spell.Speed <= 0 and spell.Shape ~= "Line" then continue end
			behind += 1
			check(`{id} thrown away from {boss[1]}'s {place[1]} leaves him alone`, cast(stand(boss), id, at, place[2]) == 0)
		end
	end
	local e, tail = stand(boss), PLACES[2]
	local hits = cast(e, "EmberCataclysm", spot(e, tail, 4), -tail[2], V3.new(0.64, 0, -0.77))
	check(`all three pillars find {boss[1]} though he turns 40 degrees`, hits == 3, hits)
end
check("spells thrown away from him were tried", behind >= 8, behind)

-- The blades: the server's own sweep, from three studs off the skin, feet still.
for _, boss in ROSTER do
	for _, place in PLACES do
		local tried, lost = 0, {}
		for id, weapon in Weapons.Weapons do
			if Weapons.isBossOnly(id) then continue end
			local moves = table.clone(weapon.Light)
			table.insert(moves, weapon.Heavy)
			for _, move in moves do
				if Combat.RangedEffects[move.Effect or ""] then continue end -- these are spells
				local e = stand(boss)
				local at = spot(e, place, 3)
				local frame = CF.lookAt(at, at - place[2])
				local blade = Trajectories.forFighter(move.Id, nil)
				local function segment(progress)
					local ax, ay, az, bx, by, bz
					if blade then ax, ay, az, bx, by, bz = Trajectories.segment(blade, progress, 0, 1) else ax, ay, az, bx, by, bz = Strike.segment(move, progress, 0) end
					return frame:PointToWorldSpace(V3.new(ax, ay, az)), frame:PointToWorldSpace(V3.new(bx, by, bz))
				end
				local hit, a, b = false, segment(0)
				for i = 1, 10 do
					local c, d = segment(i / 10)
					hit = hit or Lag.queryHit(a, b, c, d, if id == "Unarmed" then 0.55 else 0.3, e.History, 0) ~= nil
					a, b = c, d
				end
				tried += 1
				if not hit then lost[id] = (lost[id] or 0) + 1 end
			end
		end
		local names, n = {}, 0
		for id, count in lost do n += count; table.insert(names, id .. " " .. count) end
		table.sort(names)
		print(string.format("DBG|blades %-18s %-5s: %d of %d miss%s", boss[1], place[1], n, tried, if n > 0 then ": " .. table.concat(names, ", ") else ""))
	end
end

-- Ordinary foes keep today's measure to the last stud: a palm reaches 8, a dirge 14, a spear's edge 3.5 to the side.
for _, case in { { "ThunderclapPalm", 0, 7.9, true }, { "ThunderclapPalm", 0, 8.1, false }, { "AbbotDirge", 9, 10.6, true }, { "AbbotDirge", 10, 10, false },
	{ "HeavenlyLightningSpear", 3.4, 30, true }, { "HeavenlyLightningSpear", 3.6, 30, false }, { "BlackflameSurge", 20, 11, true }, { "BlackflameSurge", 20, 8, false } } do
	table.clear(people)
	local foe = body(-5, "Enemy", V3.new(case[2], 3, -case[3]), V3.new(0, 0, 1))
	check(string.format("an ordinary foe %.1f aside and %.1f ahead of %s is %s", case[2], case[3], case[1], if case[4] then "hurt" else "safe"), (cast(foe, case[1], V3.new(0, 3, 0), V3.new(0, 0, -1)) > 0) == case[4])
end
-- And a wall still stops every spell that is not cast at the caster's own feet.
wall = -2
for _, boss in ROSTER do
	for _, id in { "ThunderclapPalm", "HeavenlyLightningSpear", "BlackflameSurge", "AbbotDirge", "EmberCataclysm" } do
		local e = stand(boss)
		e.Root.Position += V3.new(0, 0, -40); e.Root.CFrame = CF.lookAt(e.Root.Position, e.Root.Position + V3.new(0, 0, 1))
		check(id .. " does not pass a wall to " .. boss[1], cast(e, id, V3.new(0, 3, 0), V3.new(0, 0, -1)) == 0)
	end
end
wall = nil
print(string.format("big bodies: %d passed, %d failed", passed, failed))
if failed > 0 then error("big bodies failed") end
