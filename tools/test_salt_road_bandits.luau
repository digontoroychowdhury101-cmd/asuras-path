--!nonstrict
-- Expansion card M1-04: salt-road bandits and the toll captain. The offline half of its acceptance: the two foe
-- rows, the toll captain's thrust lesson (unique in the Saltreach; run through AIService's real signature code and
-- CombatRules.applyArea), the reward (the real WorldService kill and miniboss paths against the real ProfileStore:
-- 60 every kill, 400 once, flag TollCaptain, nothing without a tenth of the damage), the camp's placement on a built
-- Saltreach caravan road, ground, clearance, budget and streaming, and the cargo-list note's read path (one line
-- struck out, locked until the captain falls, a discovery, no Essence).
-- Run from the project root: python3 tools/lune_compat.py tools/test_salt_road_bandits.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Roster = require("../src/shared/GuardRoster")
local Camp = require("../src/shared/SaltRoadCamp")
local DamageShare = require("../src/shared/DamageShare")
local Scaling = require("../src/shared/PartyScaling")
local Progression = require("../src/shared/ProgressionRules") -- P-02: WorldService scales pay by region
local PAY_REGION = "AridBasin" -- the Saltreach toll road, AridBasin
local ThreatCode = require("../src/shared/ThreatCode")
local Combat = require("../src/simulation/CombatRules")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Vector3 = roblox.Vector3

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

local captain = World.Mobs.TollCaptain
local bandit = World.Mobs.SaltRoadBandit

-------------------------------------------------------------------------------------------------
-- 1-2. The rows, the lesson uniqueness, and the moveset
-------------------------------------------------------------------------------------------------
check("the toll captain row exists", captain ~= nil and captain.Id == "TollCaptain")
check("the salt-road bandit row exists", bandit ~= nil and bandit.Id == "SaltRoadBandit")
check("the toll captain has two knots", captain ~= nil and captain.Knots == 2)
check("the bandit is a common foe with one knot (no Knots, no Reward)", bandit ~= nil and bandit.Knots == nil
	and bandit.Reward == nil and bandit.Signature == nil and bandit.Signatures == nil)
check("the toll captain fights on the Guandao moveset", captain ~= nil and captain.Weapon == "Guandao")
check("the bandit fights on an existing moveset", bandit ~= nil and bandit.Weapon == "Dao")

local guard
local saltreachLessons: { [string]: string } = {}
for _, row in Roster.Guards do
	if row.Id == "TollCaptain" then guard = row end
	if row.Region == "AridBasin" then
		check("Saltreach lesson unique: " .. row.Id .. " (" .. row.Lesson .. ")", saltreachLessons[row.Lesson] == nil, saltreachLessons[row.Lesson])
		saltreachLessons[row.Lesson] = row.Id
	end
end
check("the roster row is Built, in the Saltreach, captain-and-crew, lesson Thrust", guard ~= nil and guard.Status == "Built"
	and guard.Region == "AridBasin" and guard.Archetype == "CaptainAndCrew" and guard.Lesson == "Thrust" and guard.Flag == "TollCaptain")
check("GraveRobberCaptain keeps Sweep while TollCaptain owns Thrust in Saltreach",
	saltreachLessons.Sweep == "GraveRobberCaptain" and saltreachLessons.Thrust == "TollCaptain")

local thrust
for _, sig in (captain and captain.Signatures) or {} do
	if sig.Id == "TollThrust" then thrust = sig end
end
check("the captain carries its thrust through M1-03's Signatures list", captain ~= nil and captain.Signature == nil
	and captain.Signatures ~= nil and #captain.Signatures == 1 and thrust ~= nil)
check("the thrust is a linear corridor answered by Deflect (blockable/deflectable, dodgeable)", thrust ~= nil
	and thrust.Shockwave.Answer == "Deflect" and thrust.Shockwave.Unblockable == false
	and thrust.Shockwave.HalfWidth ~= nil and thrust.Shockwave.HalfWidth > 0 and thrust.Shockwave.HalfWidth < 5
	and thrust.Shockwave.Kind == "Thrust")
check("the answer is a code the threat mark knows", thrust ~= nil and ThreatCode.answer(thrust.Shockwave.Answer) == "Deflect")
check("the thrust windup is readable (at least 0.65 s)", thrust ~= nil and thrust.Shockwave.Windup >= 0.65)

-------------------------------------------------------------------------------------------------
-- 2. AIService's real signature code: linear thrust aim, lock, corridor hit/miss, and CombatRules answer
-------------------------------------------------------------------------------------------------
local ai = read("src/server/Services/AIService.luau")
if captain and thrust then
	local first = assert(string.find(ai, "local function scheduleShockwave", 1, true))
	local after = assert(string.find(ai, "-- Agent loop", first, true))
	local entities: { [number]: any } = {}
	local hits: { { target: number, unblockable: boolean } } = {}
	local attributes: { [string]: any } = {}
	local draws = { Number = 0, Integer = 0 }
	local function body(id: number, kind: string, x: number, y: number, z: number)
		local e = { Id = id, Kind = kind, Root = { Position = Vector3.new(x, y, z) }, Fighter = { State = "Idle" },
			Model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end } }
		entities[id] = e
		return e
	end
	local self = body(-1, "Mob", 0, 3, 0)
	local player = body(1, "Player", 0, 3, 10)
	local clock = 0
	local env = {
		Characters = {
			Now = function() return clock end,
			Cue = function() end, GetEntity = function(id) return entities[id] end, StopMoving = function() end,
			SetGuard = function() end, Face = function() end,
			Entities = function() return { entities[1] } end,
			ApplyArea = function(_, target, _dmg, _post, unblockable) table.insert(hits, { target = target, unblockable = unblockable }) end,
		},
		Schema = { isStunned = function(state) return state == "Hitstun" end },
		Telegraph = { shockwave = function(wave, t) return t, t + wave.Windup end },
		World = World,
		math = math, table = table, string = string, pairs = pairs, next = next,
	}
	local fns = luau.load(string.sub(ai, first, after - 1) .. "\nreturn { update = updateSignature }", { environment = env })()
	local update = fns.update
	fns = { update = function(agent, mob, e, t: number) clock = t; return update(agent, mob, e, t) end }
	local function agentFor()
		return { Id = -1, Kind = "Mob", Mode = "Combat", Target = 1, NextSpecial = 0, Shockwave = nil, Pending = nil,
			Rng = { NextNumber = function(_, a, _b) draws.Number += 1; return a end, NextInteger = function(_, a, _b) draws.Integer += 1; return a end } }
	end

	-- Straight ahead within pole reach: hits, with unblockable = false.
	hits = {}
	local agent = agentFor()
	local beforeDraws = draws.Number
	check("the thrust starts within pole reach", fns.update(agent, captain, self, 10))
	check("single-entry Signatures draws one interval and no pick", draws.Number - beforeDraws == 1 and draws.Integer == 0)
	check("AsuraSignature is TollThrust", attributes.AsuraSignature == "TollThrust")
	fns.update(agent, captain, self, 10 + thrust.Shockwave.Windup + 0.01)
	check("a player standing in the thrust lane is hit", #hits == 1 and hits[1].target == 1 and hits[1].unblockable == false, #hits)

	-- Early sidestep: aim tracks until the lock (0.35 s before impact), then hits if still on that line.
	hits, agent = {}, agentFor()
	player.Root.Position = Vector3.new(0, 3, 10)
	fns.update(agent, captain, self, 30)
	player.Root.Position = Vector3.new(6, 3, 8)
	fns.update(agent, captain, self, 30 + thrust.Shockwave.Windup * 0.3)
	fns.update(agent, captain, self, 30 + thrust.Shockwave.Windup + 0.01)
	check("the thrust tracks early movement before the lock", #hits == 1, #hits)

	-- Late sidestep out of the narrow corridor after the lock: misses cleanly.
	hits, agent = {}, agentFor()
	player.Root.Position = Vector3.new(0, 3, 10)
	fns.update(agent, captain, self, 50)
	fns.update(agent, captain, self, 50 + thrust.Shockwave.Windup - 0.2)
	player.Root.Position = Vector3.new(thrust.Shockwave.HalfWidth + 1.5, 3, 10)
	fns.update(agent, captain, self, 50 + thrust.Shockwave.Windup + 0.01)
	check("a late sidestep past HalfWidth clears the thrust corridor", #hits == 0, #hits)

	-- Behind the captain after the lock: misses cleanly (forward corridor, not a full circle).
	hits, agent = {}, agentFor()
	player.Root.Position = Vector3.new(0, 3, 10)
	fns.update(agent, captain, self, 70)
	fns.update(agent, captain, self, 70 + thrust.Shockwave.Windup - 0.2)
	player.Root.Position = Vector3.new(0, 3, -4)
	fns.update(agent, captain, self, 70 + thrust.Shockwave.Windup + 0.01)
	check("standing behind the captain clears the forward thrust", #hits == 0, #hits)

	-- Beyond pole length: does not start.
	agent = agentFor()
	player.Root.Position = Vector3.new(0, 3, thrust.Range + 4)
	check("beyond pole reach the thrust does not start", not fns.update(agent, captain, self, 90) and agent.Shockwave == nil)

	-- Real CombatRules.applyArea verification: timed deflect, held block, and dodge i-frames all answer it.
	local src = Combat.new(-1, "Guandao", 0)
	local def = Combat.new(1, "Jian", 0)
	Combat.tryDeflect(def, 10.05)
	check("a timed deflect answers the thrust (Deflected)",
		Combat.applyArea(src, def, 10.1, thrust.Shockwave.Damage, thrust.Shockwave.Posture, thrust.Shockwave.Unblockable, true, {}) == "Deflected")
	local blk = Combat.new(2, "Jian", 0)
	Combat.setGuard(blk, true, 10.0)
	check("a held block absorbs the thrust (Blocked)",
		Combat.applyArea(src, blk, 10.1, thrust.Shockwave.Damage, thrust.Shockwave.Posture, thrust.Shockwave.Unblockable, true, {}) == "Blocked")
	local dod = Combat.new(3, "Jian", 0)
	dod.InvulnerableUntil = 10.2
	check("a dodge with i-frames evades the thrust (Whiff)",
		Combat.applyArea(src, dod, 10.1, thrust.Shockwave.Damage, thrust.Shockwave.Posture, thrust.Shockwave.Unblockable, true, {}) == "Whiff")
end

-------------------------------------------------------------------------------------------------
-- 3. The reward: real WorldService kill and miniboss paths, real ProfileStore (60/kill, 400 once)
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B = 2101, 2102
local FOE = -44
local data: { [string]: any } = {}
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "saltroad", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
assert(store:Load(A))
assert(store:Load(B))

local function session(userId: number)
	local attributes = {}
	return { UserId = userId, Player = { Parent = true, SetAttribute = function(_, key, value) attributes[key] = value end },
		Unbanked = 0, PendingOre = 0, PendingMastery = {}, Leaving = false, Attributes = attributes, Minibosses = {},
		MaxElixirs = 3, Elixirs = 3, Discoveries = {}, Queue = {} }
end
local banners = 0
local function killer(sessions: any, mob: any, ledger: any)
	local first = assert(string.find(world, "local MINIBOSS_SHARE", 1, true))
	local after = assert(string.find(world, "\nlocal function onBossDefeated(", first, true))
	local bodies: { [number]: any } = { [FOE] = { Root = { Position = Vector3.zero } } }
	for id in sessions do
		bodies[id] = { Root = { Position = Vector3.new(4, 0, 0) }, Fighter = { State = "Idle", Weapon = "Jian" }, Model = { Parent = true } }
	end
	local agent = { Kind = "Mob", Essence = Progression.regionEssence(mob.Essence, PAY_REGION), Definition = mob.Id, Ledger = ledger, Region = PAY_REGION }
	local handlers = luau.load(string.sub(world, first, after) .. "\nreturn { onPartyKill, onEvent }", { environment = {
		PartyScaling = Scaling,
		Progression = Progression,
		PartyService = { PartyIdOf = function() return nil end },
		Characters = { GetEntity = function(id) return bodies[id] end, GetFighter = function(id) return bodies[id].Fighter end,
			IsInDuel = function() return false end, Cue = function(kind) if kind == "MinibossReward" then banners += 1 end end },
		AI = { GetAgent = function() return agent end, Earned = function(_, userId, killerId) return ledger:earned(userId, killerId) end },
		World = World, sessions = sessions, MAX_SAFE_INTEGER = 9007199254740991,
		flush = function() end, publish = function() end, souls = function(id) return store:Souls(id) end,
		enqueue = function(_s, _label, run) run(store) end,
		math = math, string = string, table = table, pairs = pairs, next = next,
	} })()
	return function(source: number)
		for _, handler in handlers do
			handler({ Kind = "KO", Target = FOE, Source = source })
		end
	end
end

if captain and bandit then
	local sessions = { [A] = session(A), [B] = session(B) }
	local start = store:Souls(A).essence
	local startB = store:Souls(B).essence
	local unbanked: { number } = {}
	for _ = 1, 3 do
		local ledger = DamageShare.new()
		ledger:record("Hit", A, 95, true)
		ledger:record("Hit", B, 5, true)
		killer(sessions, captain, ledger)(A)
		table.insert(unbanked, sessions[A].Unbanked)
	end
	check("the toll captain pays 120 Essence on every kill", unbanked[1] == 120 and unbanked[2] == 240 and unbanked[3] == 360,
		table.concat(unbanked, ","))
	check("the toll captain's 800 reward is banked once", store:Souls(A).essence == start + 800, store:Souls(A).essence - start)
	check("the TollCaptain reward flag is saved", store:Souls(A).world.minibosses.TollCaptain == true)
	check("the reward banner fires once", banners == 1, banners)
	check("no gourd charge is granted (default guard reward D7)", captain.Reward.ElixirCapacity == false)
	check("a twentieth of the damage earns neither the 120 nor the 800", sessions[B].Unbanked == 0 and store:Souls(B).essence == startB
		and not (store:Souls(B).world.minibosses or {}).TollCaptain)

	-- Later visit: fresh session, store refuses a second 400 claim.
	local again = { [A] = session(A) }
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 100, true)
	killer(again, captain, ledger)(A)
	check("a later visit pays 120 again and not 800", again[A].Unbanked == 120 and store:Souls(A).essence == start + 800)
	check("a later visit remembers the TollCaptain flag", again[A].Minibosses.TollCaptain == true)

	-- A bandit pays its own Essence and no miniboss reward.
	local crew = { [A] = session(A) }
	local d = DamageShare.new()
	d:record("Hit", A, 100, true)
	killer(crew, bandit, d)(A)
	check("a bandit pays its Essence and nothing else", crew[A].Unbanked == 80 and store:Souls(A).essence == start + 800)
end

-------------------------------------------------------------------------------------------------
-- 4. The cargo-list note: one line struck out, locked before the captain falls, discovery, no Essence
-------------------------------------------------------------------------------------------------
do
	local first = assert(string.find(world, "function WorldService.ReadFind(", 1, true))
	local after = assert(string.find(world, "\nend\n", first, true))
	local published = 0
	local sessions = { [A] = session(A), [B] = session(B) }
	local env = {
		WorldService = {}, sessions = sessions,
		publishDiscoveries = function() published += 1 end,
		enqueue = function(s, _label, run) local ok = run(store); assert(ok) end,
	}
	local ReadFind = luau.load(string.sub(world, first, after + 4) .. "\nreturn WorldService.ReadFind", { environment = env })()
	local essence = store:Souls(B).essence
	check("before the captain falls the cargo list is locked", ReadFind(B, Camp.Discovery, Camp.Flag) == "Locked"
		and sessions[B].Discoveries[Camp.Discovery] == nil and not (store:Souls(B).world.discoveries or {})[Camp.Discovery])
	sessions[A].Minibosses[Camp.Flag] = true
	local before = store:Souls(A).essence
	check("after the captain falls the first reading is a find", ReadFind(A, Camp.Discovery, Camp.Flag) == "Read")
	check("the find is saved as a discovery", store:Souls(A).world.discoveries[Camp.Discovery] == true and published == 1)
	check("reading pays no Essence", store:Souls(A).essence == before and sessions[A].Unbanked == 0 and store:Souls(B).essence == essence)
	check("a second reading is known, not found again", ReadFind(A, Camp.Discovery, Camp.Flag) == "Known" and published == 1)
	check("no session reads nothing", ReadFind(9999, Camp.Discovery, Camp.Flag) == "NoSession")
	check("the discovery id is a save identifier", string.match(Camp.Discovery, "^[%w_]+$") ~= nil and #Camp.Discovery <= 64)
	check("the camp opens on the TollCaptain flag", captain ~= nil and Camp.Flag == captain.Reward.Flag and Camp.Captain == captain.Id)
	check("the cargo list is not a walk-up discovery", (function()
		for _, poi in Overworld.POIs do
			if poi.Id == Camp.Discovery then return false end
		end
		return Overworld.Landmarks[Camp.Discovery] == nil
	end)())
	local lines = Camp.Note.Lines
	check("the cargo list is a short list", #lines >= 5 and #lines <= 10 and #Camp.Note.Title > 0)
	check("the cargo list names exactly one struck line", type(Camp.Note.StruckIndex) == "number"
		and Camp.Note.StruckIndex >= 1 and Camp.Note.StruckIndex <= #lines)
	local rich = Camp.noteRichText()
	local _, strikeCount = string.gsub(rich, "<s>.-</s>", "")
	check("the rich text strikes through exactly one line", strikeCount == 1, strikeCount)
	local text = string.lower(Camp.noteText())
	check("the cargo list covers ore, salt, escort pay and selling back", has(text, "ore") and has(text, "salt")
		and has(text, "escort") and has(text, "sell"))
	for _, line in lines do
		check("cargo-list line is one short line with no em dash or bang: " .. line,
			#line <= 110 and not has(line, "\n") and not has(line, "!") and not has(line, "\226\128\148"))
	end
	check("the refusal is one line", #Camp.Refusal <= 80 and not has(Camp.Refusal, "\n"))
end

-------------------------------------------------------------------------------------------------
-- Placement: on a BUILT Saltreach caravan road, clear of every obstacle and BowlStore (>= 160 studs)
-------------------------------------------------------------------------------------------------
local D = Overworld.terrainData()
local road
for _, r in D.Roads do
	if r.A .. ">" .. r.B == Camp.Road then road = r end
end
check("the chosen caravan road is a built terrainData road", road ~= nil)
if road then
	local a, b = road.Points[Camp.Segment], road.Points[Camp.Segment + 1]
	check("segment indices exist on the road", a ~= nil and b ~= nil)
	if a and b then
		local mx, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local yaw = math.deg(math.atan2((b[1] - a[1]) / seg, (b[2] - a[2]) / seg))
		check("the camp frame is the road segment's midpoint", math.abs(mx - Camp.Frame.X) < 0.05 and math.abs(mz - Camp.Frame.Z) < 0.05,
			string.format("%.3f %.3f", mx, mz))
		check("the camp frame turns with the road", math.abs(yaw - Camp.Frame.Yaw) < 0.05, yaw)
	end
end
check("the frame's height is heightAt there", math.abs(Overworld.heightAt(Camp.Frame.X, Camp.Frame.Z) - Camp.Frame.Y) < 0.05)
do
	local _, roadW = Overworld.sampleAt(Camp.Frame.X, Camp.Frame.Z)
	check("the camp frame stands on the built roadbed (roadW >= 0.9)", roadW >= 0.9, roadW)
	check("the camp frame sits inside AridBasin", Overworld.regionAt(Camp.Frame.X, Camp.Frame.Y + 2, Camp.Frame.Z) == "AridBasin")
end

local site = Overworld.Minibosses.TollCaptain
check("the toll captain is an Overworld miniboss in the Saltreach", site ~= nil and site.Region == "AridBasin" and site.Id == "TollCaptain")
local homes: { [string]: any } = {}
for _, h in Camp.Homes do homes[h.Spawn] = h end
if site then
	local placements = { { Spawn = site.Spawn, Mob = "TollCaptain", Placement = site.Placement, Radius = site.Radius } }
	for _, crew in site.Crew do table.insert(placements, crew) end
	check("one toll captain and two bandits", #placements == 3 and #Camp.Homes == 3)
	local OddCorners = require("../src/shared/OddCorners")
	local HiddenWalls = require("../src/shared/HiddenWalls")
	local bowlStore, saltWall
	for _, r in OddCorners.Rooms do if r.Id == "BowlStore" then bowlStore = r.Site end end
	for _, w in HiddenWalls.Walls do if w.Id == "SaltreachHiddenRoom" then saltWall = w end end
	for _, entry in placements do
		local home = homes[entry.Spawn]
		local x, z = 0, 0
		if home then x, z = Camp.toWorld(home.At[1], home.At[2]) end
		check(entry.Spawn .. ": the Overworld spot is the camp's home", home ~= nil and home.Mob == entry.Mob
			and math.abs(entry.Placement.X - x) < 0.02 and math.abs(entry.Placement.Z - z) < 0.02)
		check(entry.Spawn .. ": yaw is the camp's", home ~= nil and math.abs(((entry.Placement.Yaw - (Camp.Frame.Yaw + home.Yaw)) + 180) % 360 - 180) < 0.02)
		check(entry.Spawn .. ": Y is heightAt", math.abs(entry.Placement.Y - Overworld.heightAt(entry.Placement.X, entry.Placement.Z)) < 0.05)
		local _, rW = Overworld.sampleAt(entry.Placement.X, entry.Placement.Z)
		check(entry.Spawn .. ": stands on the built road", rW >= 0.9, rW)
		local spawn = World.spawnById(entry.Spawn)
		check(entry.Spawn .. ": a live spawn of the right foe", spawn ~= nil and spawn.Mob == entry.Mob and spawn.Region == "AridBasin")
		check(entry.Spawn .. ": stands 3 above the written voxel surface", spawn ~= nil
			and math.abs(spawn.Placement.Y - (Overworld.heightAt(entry.Placement.X, entry.Placement.Z) + 2 + 3)) < 0.05)
		check(entry.Spawn .. ": the captain's home", (entry.Mob == "TollCaptain") == (entry.Spawn == site.Spawn))
		-- Spacing: clear of BowlStore (>= 160 for test_odd_corners, >= 100 per BOARD.md:817), SaltreachHiddenRoom, M1-03 camp.
		if bowlStore then
			local bd = math.sqrt((entry.Placement.X - bowlStore.X) ^ 2 + (entry.Placement.Z - bowlStore.Z) ^ 2)
			check(entry.Spawn .. ": clear of BowlStore (>= 160 studs)", bd >= 160, bd)
		end
		if saltWall then
			local wd = math.sqrt((entry.Placement.X - saltWall.X) ^ 2 + (entry.Placement.Z - saltWall.Z) ^ 2)
			check(entry.Spawn .. ": clear of SaltreachHiddenRoom (>= 200 studs)", wd >= 200, wd)
		end
		local gr = Overworld.Minibosses.GraveRobberCaptain.Placement
		local gd = math.sqrt((entry.Placement.X - gr.X) ^ 2 + (entry.Placement.Z - gr.Z) ^ 2)
		check(entry.Spawn .. ": far from M1-03 Canyon Tomb camp (>= 500 studs)", gd >= 500, gd)
	end
end
check("the crew is not in the ordinary encounters", (function()
	for _, spot in Overworld.EncounterSpots do
		if homes[spot.Spawn] then return false end
	end
	return true
end)())

-------------------------------------------------------------------------------------------------
-- 5. The camp's props: budget (<= 250 parts, <= 4 sounds, <= 1 steady light), no Neon, no gore, room to fight
-------------------------------------------------------------------------------------------------
local props = Camp.Props
check("the camp stays within 250 parts", #props <= Camp.MaxParts and Camp.MaxParts == 250, #props)
check("the camp stays within 4 sounds", #Camp.Sounds <= Camp.MaxSounds and Camp.MaxSounds == 4, #Camp.Sounds)
local names: { [string]: boolean } = {}
for _, row in props do names[row.Name] = true end
for _, bed in Camp.Sounds do
	check(bed.Name .. ": sound sits on a camp part", names[bed.On] == true)
	check(bed.Name .. ": sound is a project audio slot", has(read("src/shared/PresentationAssets.luau"), bed.Key .. ' = "rbxassetid://'))
	check(bed.Name .. ": quiet and short-reaching", bed.Volume <= 0.4 and bed.Reach <= 60)
end
check("the cargo list is a camp part", names[Camp.NotePart] == true)
check("the one steady light sits on a camp part", names[Camp.Light.On] == true and Camp.Light.Brightness <= 1.5)
local MATERIALS = { Sandstone = true, Fabric = true, Metal = true, Sand = true, Wood = true, Salt = true, SmoothPlastic = true, Rock = true,
	WoodPlanks = true, Slate = true, Basalt = true }
local worstGround = 0
for i, row in props do
	local label = string.format("%s #%d", row.Name, i)
	check(label .. ": colour and material are known", Camp.Colors[row.Color] ~= nil and MATERIALS[row.Material] == true, row.Material)
	check(label .. ": not Neon, nothing that glows by material", row.Material ~= "Neon" and row.Material ~= "ForceField")
	check(label .. ": shape is a block, cylinder or ball", row.Shape == nil or row.Shape == "Cylinder" or row.Shape == "Ball")
	check(label .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
	local x, z = Camp.toWorld(row.At[1], row.At[3])
	local dy = math.abs(Overworld.heightAt(x, z) - Camp.Frame.Y)
	worstGround = math.max(worstGround, dy)
	check(label .. ": on gentle road ground (<= 0.8 studs of frame)", dy <= 0.8, dy)
	local lower = string.lower(row.Name)
	for _, word in { "bone", "skull", "skeleton", "corpse", "body", "blood", "gore", "flesh", "rib" } do
		check(label .. ": no gore (" .. word .. ")", not has(lower, word))
	end
end
check("the road under the camp is gentle", worstGround <= 0.8, worstGround)

-- Room to fight: no solid prop stands within a home's radius plus a body's width.
for _, home in Camp.Homes do
	for i, row in props do
		if row.Solid then
			local dx, dz = row.At[1] - home.At[1], row.At[3] - home.At[2]
			local half = math.sqrt(row.Size[1] ^ 2 + row.Size[3] ^ 2) / 2
			check(string.format("%s keeps clear of %s #%d", home.Spawn, row.Name, i), math.sqrt(dx * dx + dz * dz) - half >= home.Radius + 1.5)
		end
	end
end
-- Homes are far enough apart that the crew does not start inside one another.
for i = 1, #Camp.Homes do
	for j = i + 1, #Camp.Homes do
		local a, b = Camp.Homes[i], Camp.Homes[j]
		check(a.Spawn .. " and " .. b.Spawn .. " stand apart", math.sqrt((a.At[1] - b.At[1]) ^ 2 + (a.At[2] - b.At[2]) ^ 2) >= 6)
	end
end

-------------------------------------------------------------------------------------------------
-- 5. The service: streaming with AridBasin, nothing flashing, wired into WorldService & default.project.json
-------------------------------------------------------------------------------------------------
local service = read("src/server/Services/SaltRoadCampService.luau")
check("the camp is one Atomic model", has(service, "m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic"))
check("the camp is raised near the Saltreach and taken down after", has(service, "if near <= Camp.Activate then")
	and has(service, "if os.clock() - (idleSince :: number) >= Camp.UnloadAfter then") and Camp.Region == "AridBasin")
check("the camp waits for the written ground under the captain", has(service, 'map:GetAttribute("SiteReady_Spawn_" .. captain)'))
check("the service uses modern task library and RaycastParams", has(service, "task.wait(") and has(service, "task.spawn(")
	and has(service, "RaycastParams.new()") and not has(service, "FindPartOnRay") and not has(service, "BodyVelocity") and not has(service, "BodyGyro"))
check("the service makes nothing that flashes (no tweens, no Neon, no particles)", not has(service, "TweenService")
	and not has(service, "Neon") and not has(service, "ParticleEmitter") and not has(service, "Flicker") and not has(service, "math.random"))
check("the note read goes through ReadFind with the captain's flag", has(service, "worldApi.ReadFind(player.UserId, Camp.Discovery, Camp.Flag)"))
check("a locked note refuses with a toast", has(service, 'action = "Refused", message = Camp.Refusal'))
check("the note shows only to its reader", has(service, 'local playerGui = player:FindFirstChildOfClass("PlayerGui")'))
local project = read("default.project.json")
check("default.project.json maps SaltRoadCamp", has(project, '"SaltRoadCamp": {\n            "$path": "src/shared/SaltRoadCamp.luau"'))
check("default.project.json maps SaltRoadCampService",
	has(project, '"SaltRoadCampService": {\n            "$path": "src/server/Services/SaltRoadCampService.luau"'))
check("WorldService starts SaltRoadCampService and stops it on destroy (Bootstrap untouched)",
	has(world, 'FindFirstChild("SaltRoadCampService")') and has(world, "table.insert(disconnectors, service.Destroy)"))
check("the dressing keeps the captain's and bandit's fighting ground clear",
	captain ~= nil and bandit ~= nil
	and require("../src/shared/SliceDressing").MobLeash.TollCaptain == captain.AI.LeashRange
	and require("../src/shared/SliceDressing").MobLeash.SaltRoadBandit == bandit.AI.LeashRange)
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))

-------------------------------------------------------------------------------------------------
-- 4 (player path). The real SaltRoadCampService: raised by its sweep, prompt path (Service.Read),
-- distance check, refusal toast, per-player card with struck line, and teardown.
-------------------------------------------------------------------------------------------------
if site then
	local task = require("@lune/task")
	local I = roblox.Instance
	local map = I.new("Folder")
	map.Name = Overworld.Root
	map:SetAttribute("SiteReady_Spawn_" .. site.Spawn, true)
	local workspaceFolder = I.new("Folder")
	map.Parent = workspaceFolder
	local fired: { any } = {}
	local dialogue = { Name = "DialogueIntent", FireClient = function(_, player, payload) table.insert(fired, { player, payload }) end }
	local sharedRoot = { FindFirstChild = function(_, name) return if name == "Net" then { FindFirstChild = function() return dialogue end } else nil end }
	local players: { any } = {}
	local function newPlayer(userId: number, lx: number, lz: number)
		local character = I.new("Model")
		local root = I.new("Part")
		root.Name = "HumanoidRootPart"
		local x, z = Camp.toWorld(lx, lz)
		root.Position = Vector3.new(x, Overworld.heightAt(x, z) + Camp.FloorLift + 3, z)
		root.Parent = character
		local gui = I.new("PlayerGui")
		local player = { UserId = userId, Character = character, Parent = "Players", Gui = gui,
			FindFirstChildOfClass = function(_, class) return if class == "PlayerGui" then gui else nil end }
		table.insert(players, player)
		return player, root
	end
	local noteRow
	for _, row in Camp.Props do
		if row.Name == Camp.NotePart then noteRow = row end
	end
	local reader, readerRoot = newPlayer(A, noteRow.At[1] - 2, noteRow.At[3] + 3)
	local helper = newPlayer(B, noteRow.At[1] + 2, noteRow.At[3] + 3)
	local stranger = newPlayer(3103, noteRow.At[1] - 30, noteRow.At[3] - 10)
	local results: { [number]: string } = { [A] = "Read", [B] = "Locked", [3103] = "Read" }
	local asked: { number } = {}
	local WorldStub = {
		ReadFind = function(userId, id, flag)
			table.insert(asked, userId)
			assert(id == Camp.Discovery and flag == Camp.Flag)
			local r = results[userId]
			if r == "Read" then results[userId] = "Known" end
			return r
		end,
		RegisterInteractable = function() return function() end end,
	}
	local PlayersStub = { GetPlayers = function() return players end, PlayerRemoving = { Connect = function() return { Disconnect = function() end } end } }
	local services = { Players = PlayersStub, Workspace = { WaitForChild = function(_, name) return if name == Overworld.Root then map else nil end,
		FindFirstChildOfClass = function() return nil end, Raycast = function() return nil end },
		ReplicatedStorage = { WaitForChild = function() return { Shared = {}, FindFirstChild = sharedRoot.FindFirstChild } end } }
	local env: any = setmetatable({
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { WaitForChild = function(_, name) return name end } },
		require = function(target)
			if target == "WorldService" then return WorldStub end
			return nil
		end,
		Instance = I, Vector3 = Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
		Enum = roblox.Enum, RaycastParams = roblox.RaycastParams, task = task, os = os, warn = function(...) print("warn", ...) end, pcall = pcall, tostring = tostring,
	}, { __index = _G })
	local source = read("src/server/Services/SaltRoadCampService.luau")
	source = source:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld"):gsub("require%(Shared%.Shared%.SaltRoadCamp%)", "__Camp")
		:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap"):gsub("require%(Shared%.Shared%.PresentationAssets%)", "__Assets")
	env.__Overworld, env.__Camp = Overworld, Camp
	env.__InputMap = { applyPrompt = function() end }
	env.__Assets = { Audio = { VesperTorch = "rbxassetid://1", Wind = "rbxassetid://2" } }
	local Service = luau.load(source, { environment = env })()
	Service.Start(WorldStub)
	task.wait(0.1)
	local model = Service.Model()
	check("the service raises the camp near the Saltreach once the ground is ready", model ~= nil and model.Parent == map)
	local parts, sounds, prompts, lights = 0, 0, 0, 0
	for _, d in model:GetDescendants() do
		if d.ClassName == "Part" then parts += 1 elseif d.ClassName == "Sound" then sounds += 1
		elseif d.ClassName == "ProximityPrompt" then prompts += 1 elseif d.ClassName == "PointLight" then lights += 1 end
	end
	check("the raised camp holds every prop, both sounds, one light and one prompt",
		parts == #Camp.Props and sounds == #Camp.Sounds and lights == 1 and prompts == 1,
		string.format("%d %d %d %d", parts, sounds, lights, prompts))
	check("the raised camp streams atomically", model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic)

	check("a player out of reach reads nothing", Service.Read(stranger) == "TooFar" and #asked == 0 and stranger.Gui:FindFirstChild("SaltRoadCargoList") == nil)
	check("a helper without the captain's reward is refused", Service.Read(helper) == "Locked" and #fired == 1 and fired[1][1] == helper
		and fired[1][2].action == "Refused" and fired[1][2].message == Camp.Refusal and helper.Gui:FindFirstChild("SaltRoadCargoList") == nil)
	check("the reader who earned it reads the cargo list", Service.Read(reader) == "Read")
	local gui = reader.Gui:FindFirstChild("SaltRoadCargoList")
	check("the note opens in the reader's own PlayerGui only", gui ~= nil and gui.ClassName == "BillboardGui"
		and helper.Gui:FindFirstChild("SaltRoadCargoList") == nil)
	local page = model:FindFirstChild(Camp.NotePart)
	check("the note sits over the cargo list on the cart", gui ~= nil and gui.Adornee == page and gui.ResetOnSpawn == false)
	local card = gui and gui:FindFirstChild("Card")
	local title = card and card:FindFirstChild("Title")
	local body = card and card:FindFirstChild("Lines")
	local limit = body and body:FindFirstChildOfClass("UITextSizeConstraint")
	check("the note shows the title and every line with rich strikethrough", title ~= nil and title.Text == Camp.Note.Title
		and body ~= nil and body.Text == Camp.noteRichText() and body.RichText == true)
	check("the lines scale to fit, never below 14", body ~= nil and body.TextScaled == true and body.TextWrapped == true and limit ~= nil
		and limit.MinTextSize >= 14 and limit.MinTextSize == Camp.Page.MinBody and limit.MaxTextSize == Camp.Page.Body)
	check("the card is the layout's size", gui ~= nil and gui.Size.X.Offset == Camp.Page.Width and gui.Size.Y.Offset == Camp.Page.Height)
	local L = Camp.Page
	local inner = L.Width - 2 * L.Pad
	local bodyHeight = L.Height - 2 * L.Pad - L.TitleHeight - L.Gap
	local function rows(size: number): number
		local perRow = math.floor(inner / (0.5 * size))
		local n = 0
		for _, line in Camp.Note.Lines do n += math.ceil(#line / perRow) end
		return n
	end
	check("the lines fit the card at full size", rows(L.Body) * 1.25 * L.Body <= bodyHeight, rows(L.Body) * 1.25 * L.Body)
	check("a second reading is known and shows the note again", Service.Read(reader) == "Known" and reader.Gui:FindFirstChild("SaltRoadCargoList") ~= nil
		and #reader.Gui:GetChildren() == 1)
	readerRoot.Position = readerRoot.Position + Vector3.new(0, 0, 40)
	task.wait(0.6)
	check("walking off closes the note", reader.Gui:FindFirstChild("SaltRoadCargoList") == nil)
	Service.Destroy()
	check("stopping the service takes the camp down", Service.Model() == nil and model.Parent == nil)
end

-------------------------------------------------------------------------------------------------
-- 2 (the look). FighterAnimations seats the captain's borrowed thrust clip; GameFeel/Sanguine skip shockwave rupture
-------------------------------------------------------------------------------------------------
if captain and thrust then
	local Catalog = require("../src/shared/AnimationCatalog")
	local Weapons = require("../src/simulation/WeaponSchema")
	local Timing = require("../src/simulation/AnimationTiming")
	local Trajectories = require("../src/shared/StrikeTrajectories")
	local anim = read("src/client/Controllers/FighterAnimations.luau")
	local first = assert(string.find(anim, "local function signatureTime", 1, true))
	local after = assert(string.find(anim, "\nfunction Animations.new", first, true))
	local MOVES = {}
	for _, spec in Weapons.Weapons do
		for index, move in spec.Light do MOVES[move.Id] = { Key = "Light" .. math.min(index, 4), Move = move } end
		MOVES[spec.Heavy.Id] = { Key = "Heavy", Move = spec.Heavy }
		MOVES[spec.RunningAttack.Id] = { Key = "Running", Move = spec.RunningAttack }
		MOVES[spec.WeaponArt.Id] = { Key = "WeaponArt", Move = spec.WeaponArt }
	end
	local now = 100
	local env = {
		World = World, Catalog = Catalog, MOVES = MOVES, Trajectories = Trajectories, Timing = Timing,
		Workspace = { GetServerTimeNow = function() return now end },
		track = function(_, slot) return if slot and slot.Custom then { Length = 1.8 } else nil end,
		math = math, string = string, tonumber = tonumber, type = type,
	}
	local signatureTime = luau.load(string.sub(anim, first, after) .. "\nreturn signatureTime", { environment = env })()
	local attributes: { [string]: any } = {}
	local function actor(definition: string)
		return { Definition = definition, Model = { GetAttribute = function(_, k) return attributes[k] end } }
	end
	local slot = Catalog.character(thrust.Clip.Character, thrust.Clip.Key)
	check("TollThrust borrows an authored thrust clip", slot ~= nil and slot.Custom ~= nil and MOVES[thrust.Clip.Move] ~= nil)
	attributes.AsuraSignature = thrust.Id
	attributes.AsuraTelegraph = string.format("Perilous|Shockwave|%.3f", now + thrust.Shockwave.Windup)
	local t, chosen, phases = signatureTime(actor("TollCaptain"), "Idle")
	check("TollThrust clip starts with the telegraph", t ~= nil and math.abs(t) < 1e-6 and chosen == slot and phases ~= nil, t)
	check("TollThrust contact frame lands at impact", phases ~= nil
		and math.abs(Timing.clipTime(phases, thrust.Shockwave.Windup) - phases.ClipContact) < 1e-6 and phases.Startup == thrust.Shockwave.Windup)
	check("TollThrust plays nothing outside Idle", signatureTime(actor("TollCaptain"), "Startup") == nil)

	-- GameFeelController: Thrust plays a heavy whoosh only (no earthquake kick, ring, or rupture).
	local feel = read("src/client/Controllers/GameFeelController.luau")
	local feelFirst = assert(string.find(feel, "function Controller.OnCue", 1, true))
	local feelAfter = assert(string.find(feel, "\nfunction Controller.PostAnimate", feelFirst, true))
	local calls: { string } = {}
	local feelEnv = {
		Vector3 = Vector3, Color3 = roblox.Color3, math = math, tonumber = tonumber, Controller = {},
		Audio = { at = function(name) table.insert(calls, "audio:" .. name) end },
		Players = { LocalPlayer = { GetAttribute = function() return nil end } },
		saltPuff = function() table.insert(calls, "puff") end,
	}
	local Controller = luau.load(string.sub(feel, feelFirst, feelAfter) .. "\nreturn Controller", { environment = feelEnv })()
	local own = { Root = { Position = Vector3.new(0, 3, 2) }, Model = {} }
	local self = {
		Folder = "fx",
		State = { Own = function() return own end, Get = function() return nil end },
		Camera = { Impulse = function() table.insert(calls, "kick") end },
		Vfx = { ring = function() table.insert(calls, "ring") end, rupture = function() table.insert(calls, "rupture") end },
	}
	Controller.OnCue(self, { Kind = "Shockwave", Source = -1, Data = { radius = 14, x = 0, y = 3, z = 0, kind = "Thrust" } })
	check("the thrust plays its whoosh only: no kick, ring or rupture", #calls == 1 and calls[1] == "audio:GithubWhooshHeavy", table.concat(calls, ","))
	check("Sanguine magic impact skips the thrust while keeping M1-03's salt check",
		has(read("src/client/Controllers/SanguineDispatch.luau"), 'elseif kind == "Shockwave" and d.kind == "Thrust" then return')
		and has(read("src/client/Controllers/SanguineDispatch.luau"), 'elseif kind == "Shockwave" and d.kind ~= "Salt" then Magic.impact('))
end


do -- Roblox culls a BillboardGui by the CAMERA's distance to its adornee, not the reader's. The camera trails the
	-- reader by its boom (CameraController BASE_OFFSET, up to MAX_DISTANCE), so the cargo list page must stay drawn from the farthest
	-- spot where the server's sweep still keeps it open (Camp.ReadDistance + PAGE_LEAVE) plus that boom. The note is closed by the
	-- time this runs, so the check evaluates the service's own MaxDistance line.
	local src = read("src/server/Services/SaltRoadCampService.luau")
	local cam = read("src/client/Controllers/CameraController.luau")
	local ox, oy = string.match(cam, "local BASE_OFFSET = Vector3%.new%(([%d%.]+), ([%d%.]+), [%d%.]+%)")
	local maxBoom = tonumber(string.match(cam, "local MIN_DISTANCE, MAX_DISTANCE = [%d%.]+, ([%d%.]+)"))
	local leave = tonumber(string.match(src, "local PAGE_LEAVE = ([%d%.]+)"))
	local boom = if ox and oy and maxBoom then math.sqrt(tonumber(ox) ^ 2 + tonumber(oy) ^ 2 + maxBoom ^ 2) else nil
	local need = if boom and leave then Camp.ReadDistance + leave + boom else nil
	local expr = string.match(src, "gui%.MaxDistance = ([^\r\n]+)")
	local okSet, set = pcall(function()
		return luau.load("return " .. (expr :: string), { environment = { math = math, Camp = Camp, PAGE_LEAVE = leave } })()
	end)
	local closes = has(src, "> Camp.ReadDistance + PAGE_LEAVE then") and has(src, "os.clock() >= entry.Until")
	check("the cargo list page is still drawn with the camera behind a reader at the walk-off edge, and the sweep closes it",
		need ~= nil and okSet and type(set) == "number" and set >= need and closes,
		string.format("MaxDistance %s, camera can be %s studs off", tostring(set), tostring(need)))
end

print(string.format("salt road bandits: %d parts, %d sounds; %d passed, %d failed", #props, #Camp.Sounds, passed, failed))
if failed > 0 then
	process.exit(1)
end
