--!nonstrict
-- Expansion card M1-03: the grave-robber camp at the Canyon Tomb. The offline half of its acceptance: the two foe
-- rows, the captain's two perilous moves (run through AIService's real signature code), the reward (the real
-- WorldService kill and miniboss paths against the real ProfileStore: 60 every kill, 400 once, nothing without a
-- tenth of the damage), the camp's place, ground, budget and streaming, and the ledger's read path (locked until
-- the captain falls, a discovery, no Essence). Acceptance 8 is the Studio Play probe tools/probes/m1_03_grave_robbers.luau.
-- Run from the project root: python3 tools/lune_compat.py tools/test_grave_robbers.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Roster = require("../src/shared/GuardRoster")
local Camp = require("../src/shared/GraveRobberCamp")
local DamageShare = require("../src/shared/DamageShare")
local Scaling = require("../src/shared/PartyScaling")
local Progression = require("../src/shared/ProgressionRules") -- P-02: WorldService scales pay by region
local PAY_REGION = "AridBasin" -- the Canyon Tomb camp, AridBasin
local ThreatCode = require("../src/shared/ThreatCode")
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

local captain = World.Mobs.GraveRobberCaptain
local digger = World.Mobs.GraveRobberDigger

-------------------------------------------------------------------------------------------------
-- 1-3. The rows, the lesson and the moveset
-------------------------------------------------------------------------------------------------
check("the captain row exists", captain ~= nil and captain.Id == "GraveRobberCaptain")
check("the digger row exists", digger ~= nil and digger.Id == "GraveRobberDigger")
check("the captain has two knots", captain.Knots == 2)
check("the digger is a common foe with one knot (no Knots, no Reward)", digger.Knots == nil and digger.Reward == nil and digger.Signature == nil
	and digger.Signatures == nil)
check("the captain fights on the Guandao moveset", captain.Weapon == "Guandao")
check("the digger fights on an existing moveset", digger.Weapon == "Dao")
local guard
for _, row in Roster.Guards do
	if row.Id == "GraveRobberCaptain" then guard = row end
end
check("the roster row is Built, in the Saltreach, captain-and-crew, lesson Sweep", guard ~= nil and guard.Status == "Built"
	and guard.Region == "AridBasin" and guard.Archetype == "CaptainAndCrew" and guard.Lesson == "Sweep" and guard.Flag == "GraveRobberCaptain")
local sweep, salt
for _, sig in captain.Signatures or {} do
	if sig.Id == "LowSweep" then sweep = sig elseif sig.Id == "ThrownSalt" then salt = sig end
end
check("the captain carries two signatures, sweep and thrown salt", captain.Signature == nil and #captain.Signatures == 2 and sweep ~= nil and salt ~= nil)
check("the low sweep is perilous, answered by a dodge, and low enough to jump", sweep.Shockwave.Unblockable and sweep.Shockwave.Answer == "Dodge"
	and sweep.Shockwave.Reach ~= nil and sweep.Shockwave.Reach < 6)
check("the thrown salt is perilous and answered by a dodge", salt.Shockwave.Unblockable and salt.Shockwave.Answer == "Dodge"
	and salt.Shockwave.Thrown == true)
check("both answers are codes the threat mark knows", ThreatCode.answer(sweep.Shockwave.Answer) ~= nil and ThreatCode.answer(salt.Shockwave.Answer) ~= nil)
check("the two moves never share a range (close: sweep, far: salt)", sweep.Range < (salt.MinRange or 0))
check("both windups are readable (at least 0.65 s)", sweep.Shockwave.Windup >= 0.65 and salt.Shockwave.Windup >= 0.65)

-------------------------------------------------------------------------------------------------
-- 2-3. AIService's real signature code: the pick by range, the jumpable sweep, the thrown salt
-------------------------------------------------------------------------------------------------
local ai = read("src/server/Services/AIService.luau")
do
	local first = assert(string.find(ai, "local function scheduleShockwave", 1, true))
	local after = assert(string.find(ai, "-- Agent loop", first, true))
	local entities: { [number]: any } = {}
	local hits: { number } = {}
	local attributes: { [string]: any } = {}
	local draws = { Number = 0, Integer = 0 }
	local function body(id: number, kind: string, x: number, y: number, z: number)
		local e = { Id = id, Kind = kind, Root = { Position = Vector3.new(x, y, z) }, Fighter = { State = "Idle" },
			Model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end } }
		entities[id] = e
		return e
	end
	local self = body(-1, "Mob", 0, 3, 0)
	local player = body(1, "Player", 0, 3, 5)
	local clock = 0
	local env = {
		Characters = {
			Now = function() return clock end,
			Cue = function() end, GetEntity = function(id) return entities[id] end, StopMoving = function() end,
			SetGuard = function() end, Face = function() end,
			Entities = function() return { entities[1] } end,
			ApplyArea = function(_, target) table.insert(hits, target) end,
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
	local function run(agent, mob, t0: number, mid: (() -> ())?)
		check("a signature starts", fns.update(agent, mob, self, t0))
		local pending = agent.Shockwave
		local windup = pending.Wave.Windup
		if mid then
			mid()
			fns.update(agent, mob, self, t0 + windup * 0.3) -- before the lock: the aim follows
			fns.update(agent, mob, self, t0 + windup - 0.2) -- inside the lock: aim no longer follows
		end
		fns.update(agent, mob, self, t0 + windup + 0.01)
		return pending
	end

	-- Close in: the sweep. A grounded player is hit; one 3 studs up (mid-jump) is not.
	hits = {}
	local agent = agentFor()
	run(agent, captain, 10)
	check("close in, the captain sweeps", attributes.AsuraSignature == "LowSweep")
	check("the sweep hits a grounded player", #hits == 1 and hits[1] == 1, #hits)
	hits, agent = {}, agentFor()
	fns.update(agent, captain, self, 20)
	player.Root.Position = Vector3.new(0, 3 + 3, 5)
	fns.update(agent, captain, self, 20 + sweep.Shockwave.Windup + 0.01)
	check("the sweep passes under a jump", #hits == 0, #hits)
	-- The Warden's toll keeps its reach of 6 over the same jump.
	hits = {}
	local warden = agentFor()
	local before = draws.Number
	fns.update(warden, World.Mobs.HollowBellWarden, self, 30)
	fns.update(warden, World.Mobs.HollowBellWarden, self, 30 + World.Mobs.HollowBellWarden.Signature.Shockwave.Windup + 0.01)
	check("the Warden's toll still reaches 6 studs up", #hits == 1)
	check("the Warden's single signature draws one interval and no pick", draws.Number - before == 1 and draws.Integer == 0)
	player.Root.Position = Vector3.new(0, 3, 5)

	-- Between the ranges nothing starts.
	agent = agentFor()
	player.Root.Position = Vector3.new(0, 3, (sweep.Range + salt.MinRange) / 2)
	check("between the sweep's reach and the salt's minimum nothing starts", not fns.update(agent, captain, self, 40) and agent.Shockwave == nil)

	-- At range: thrown salt. It follows the player until the lock, then lands where it was aimed.
	hits, agent = {}, agentFor()
	player.Root.Position = Vector3.new(0, 3, 15)
	local pending = run(agent, captain, 50, function()
		player.Root.Position = Vector3.new(4, 3, 15) -- sidestep early: the aim follows
	end)
	check("at range, the captain throws salt", attributes.AsuraSignature == "ThrownSalt")
	check("the salt lands where the player stood at the lock", pending.Origin ~= nil and math.abs(pending.Origin.X - 4) < 1e-6)
	check("a player still standing there is hit", #hits == 1)
	check("the salt keeps the thrower's standing height", pending.StandY == 3)
	-- A late step out of the ring (after the lock) escapes it.
	hits, agent = {}, agentFor()
	player.Root.Position = Vector3.new(0, 3, 15)
	fns.update(agent, captain, self, 70)
	fns.update(agent, captain, self, 70 + salt.Shockwave.Windup - 0.2)
	player.Root.Position = Vector3.new(salt.Shockwave.Radius + 1, 3, 15)
	fns.update(agent, captain, self, 70 + salt.Shockwave.Windup + 0.01)
	check("a late step out of the ring escapes the salt", #hits == 0, #hits)
	check("the agent loop calls the signature code for Signatures too",
		has(ai, "if mob and (mob.Signature or mob.Signatures) and updateSignature(agent, mob, self, now) then"))
	check("a wave's Reach sets how high it reaches (6 when unset)", has(ai, "local reachY = standY + 6\n\tif wave.Reach then reachY = standY + wave.Reach end"))
end

-------------------------------------------------------------------------------------------------
-- 4. The reward: real WorldService kill and miniboss paths, real ProfileStore
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B = 2001, 2002
local FOE = -40
local data: { [string]: any } = {}
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "graverobbers", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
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

do
	local sessions = { [A] = session(A), [B] = session(B) }
	local start = store:Souls(A).essence
	local startB = store:Souls(B).essence
	local unbanked: { number } = {}
	for _ = 1, 3 do
		-- A fights the captain; B lands a twentieth. Each kill is a fresh ledger (the foe respawns).
		local ledger = DamageShare.new()
		ledger:record("Hit", A, 95, true)
		ledger:record("Hit", B, 5, true)
		killer(sessions, captain, ledger)(A)
		table.insert(unbanked, sessions[A].Unbanked)
	end
	check("the captain pays its Essence (120) on every kill", unbanked[1] == 120 and unbanked[2] == 240 and unbanked[3] == 360,
		table.concat(unbanked, ","))
	check("the captain's reward (800) is banked once", store:Souls(A).essence == start + 800, store:Souls(A).essence - start)
	check("the reward flag is saved", store:Souls(A).world.minibosses.GraveRobberCaptain == true)
	check("the reward banner fires once", banners == 1, banners)
	check("a twentieth of the damage earns neither the 120 nor the 800", sessions[B].Unbanked == 0 and store:Souls(B).essence == startB
		and not (store:Souls(B).world.minibosses or {}).GraveRobberCaptain)

	-- A later visit: the session starts without the flag in memory; the store refuses a second claim.
	local again = { [A] = session(A) }
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 100, true)
	killer(again, captain, ledger)(A)
	check("a later visit pays the 120 again and not the 800", again[A].Unbanked == 120 and store:Souls(A).essence == start + 800)
	check("a later visit remembers the flag", again[A].Minibosses.GraveRobberCaptain == true)

	-- A digger pays its own Essence and no reward.
	local crew = { [A] = session(A) }
	local d = DamageShare.new()
	d:record("Hit", A, 100, true)
	killer(crew, digger, d)(A)
	check("a digger pays its Essence and nothing else", crew[A].Unbanked == 80 and store:Souls(A).essence == start + 800)
end

-------------------------------------------------------------------------------------------------
-- 5. The ledger: locked before the captain falls, then a discovery that pays nothing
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
	check("before the captain falls the page is locked", ReadFind(B, Camp.Discovery, Camp.Flag) == "Locked"
		and sessions[B].Discoveries[Camp.Discovery] == nil and not (store:Souls(B).world.discoveries or {})[Camp.Discovery])
	sessions[A].Minibosses[Camp.Flag] = true
	local before = store:Souls(A).essence
	check("after the captain falls the first reading is a find", ReadFind(A, Camp.Discovery, Camp.Flag) == "Read")
	check("the find is saved as a discovery", store:Souls(A).world.discoveries[Camp.Discovery] == true and published == 1)
	check("reading pays no Essence", store:Souls(A).essence == before and sessions[A].Unbanked == 0 and store:Souls(B).essence == essence)
	check("a second reading is known, not found again", ReadFind(A, Camp.Discovery, Camp.Flag) == "Known" and published == 1)
	check("no session reads nothing", ReadFind(9999, Camp.Discovery, Camp.Flag) == "NoSession")
	check("the discovery id is a save identifier", string.match(Camp.Discovery, "^[%w_]+$") ~= nil and #Camp.Discovery <= 64)
	check("the camp opens on the captain's reward flag", Camp.Flag == captain.Reward.Flag and Camp.Captain == captain.Id)
	check("the ledger is not a walk-up discovery", (function()
		for _, poi in Overworld.POIs do
			if poi.Id == Camp.Discovery then return false end
		end
		return Overworld.Landmarks[Camp.Discovery] == nil
	end)())
	local lines = Camp.Ledger.Lines
	check("the page is a short list", #lines >= 5 and #lines <= 10 and #Camp.Ledger.Title > 0)
	local text = string.lower(Camp.ledgerText())
	check("the page lists what was dug up and who bought it", has(text, "bowl") and has(text, "bell") and has(text, "weigher")
		and has(text, "bazaar"))
	check("the page lists grave six, the one the camp shows open", has(text, "grave 6"))
	for _, line in lines do
		check("ledger line is one short line: " .. line, #line <= 110 and not has(line, "\n") and not has(line, "!"))
	end
	check("the refusal is one line", #Camp.Refusal <= 80 and not has(Camp.Refusal, "\n"))
end

-------------------------------------------------------------------------------------------------
-- Placement: the camp frame is the tomb forecourt, the crew stands where the camp says
-------------------------------------------------------------------------------------------------
local D = Overworld.terrainData()
local pad
for _, p in D.Pads do
	if p.Id == "CanyonTomb" then pad = p end
end
check("the Canyon Tomb forecourt pad exists", pad ~= nil)
check("the camp frame is the forecourt's centre", math.abs(pad.X - Camp.Frame.X) < 0.05 and math.abs(pad.Z - Camp.Frame.Z) < 0.05,
	string.format("%.3f %.3f", pad.X, pad.Z))
check("the frame's height is heightAt there", math.abs(Overworld.heightAt(Camp.Frame.X, Camp.Frame.Z) - Camp.Frame.Y) < 0.05)
do
	-- The tomb's yaw, as BiomeDressing places the facade: local -Z (the door) toward the road.
	local T = Overworld.TerrainDef.Pad.Tomb
	local yaw
	for _, r in D.Roads do
		if r.A == T.A and r.B == T.B then
			local run = 0
			for k = 2, #r.Points do
				local p, q = r.Points[k - 1], r.Points[k]
				local seg = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
				if run + seg >= T.D then
					yaw = math.deg(math.atan2((q[2] - p[2]) / seg, -(q[1] - p[1]) / seg))
					break
				end
				run += seg
			end
		end
	end
	check("the camp frame turns with the tomb facade", yaw ~= nil and math.abs(yaw - Camp.Frame.Yaw) < 0.05, yaw)
end
local site = Overworld.Minibosses.GraveRobberCaptain
check("the captain is an Overworld miniboss in the Saltreach", site ~= nil and site.Region == "AridBasin" and site.Id == "GraveRobberCaptain")
local homes: { [string]: any } = {}
for _, h in Camp.Homes do homes[h.Spawn] = h end
local placements = { { Spawn = site.Spawn, Mob = "GraveRobberCaptain", Placement = site.Placement, Radius = site.Radius } }
for _, crew in site.Crew do table.insert(placements, crew) end
check("one captain and three diggers", #placements == 4 and #Camp.Homes == 4)
for _, entry in placements do
	local home = homes[entry.Spawn]
	local x, z = 0, 0
	if home then
		x, z = Camp.toWorld(home.At[1], home.At[2])
	end
	check(entry.Spawn .. ": the Overworld spot is the camp's home", home ~= nil and home.Mob == entry.Mob
		and math.abs(entry.Placement.X - x) < 0.02 and math.abs(entry.Placement.Z - z) < 0.02)
	check(entry.Spawn .. ": yaw is the camp's", home ~= nil and math.abs(((entry.Placement.Yaw - (Camp.Frame.Yaw + home.Yaw)) + 180) % 360 - 180) < 0.02)
	check(entry.Spawn .. ": Y is heightAt", math.abs(entry.Placement.Y - Overworld.heightAt(entry.Placement.X, entry.Placement.Z)) < 0.05)
	local spawn = World.spawnById(entry.Spawn)
	check(entry.Spawn .. ": a live spawn of the right foe", spawn ~= nil and spawn.Mob == entry.Mob and spawn.Region == "AridBasin")
	check(entry.Spawn .. ": stands 3 above the written voxel surface", spawn ~= nil
		and math.abs(spawn.Placement.Y - (Overworld.heightAt(entry.Placement.X, entry.Placement.Z) + 2 + 3)) < 0.05)
	check(entry.Spawn .. ": the captain's home", (entry.Mob == "GraveRobberCaptain") == (entry.Spawn == site.Spawn))
end
check("the crew is not in the ordinary encounters", (function()
	for _, spot in Overworld.EncounterSpots do
		if homes[spot.Spawn] then return false end
	end
	return true
end)())
local terrainSource = read("src/server/Services/OverworldTerrain.luau")
check("the terrain readies the crew's ground too", has(terrainSource, "for _, crew in m.Crew or {} do"))

-------------------------------------------------------------------------------------------------
-- 6-7. The camp's props: budget, ground, room to fight, no gore
-------------------------------------------------------------------------------------------------
local props = Camp.Props
check("the camp stays within 250 parts", #props <= Camp.MaxParts and Camp.MaxParts == 250, #props)
check("the camp stays within 4 sounds", #Camp.Sounds <= Camp.MaxSounds and Camp.MaxSounds == 4, #Camp.Sounds)
local names: { [string]: boolean } = {}
for _, row in props do names[row.Name] = true end
for _, bed in Camp.Sounds do
	check(bed.Name .. ": sound sits on a camp part", names[bed.On] == true)
	check(bed.Name .. ": sound is a project audio slot", has(read("src/shared/PresentationAssets.luau"), bed.Key .. " = \"rbxassetid://"))
	check(bed.Name .. ": quiet and short-reaching", bed.Volume <= 0.4 and bed.Reach <= 60)
end
check("the ledger page is a camp part", names[Camp.LedgerPart] == true)
check("the light sits on a camp part and is steady", names[Camp.Light.On] == true and Camp.Light.Brightness <= 1.5)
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
	check(label .. ": on level forecourt ground", dy <= 0.5, dy)
	check(label .. ": beside the steps, clear of the road", row.At[1] >= 5 and row.At[3] <= -30 and row.At[3] >= -60)
	local lower = string.lower(row.Name)
	for _, word in { "bone", "skull", "skeleton", "corpse", "body", "blood", "gore", "flesh", "rib" } do
		check(label .. ": no gore (" .. word .. ")", not has(lower, word))
	end
end
check("the forecourt under the camp is level", worstGround <= 0.5, worstGround)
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
-- 7. The service: streaming with its region, nothing that flashes, wired into the game
-------------------------------------------------------------------------------------------------
local service = read("src/server/Services/GraveRobberCampService.luau")
check("the camp is one Atomic model", has(service, "m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic"))
check("the camp is raised near the Saltreach and taken down after", has(service, "if near <= Camp.Activate then")
	and has(service, "if os.clock() - (idleSince :: number) >= Camp.UnloadAfter then") and Camp.Region == "AridBasin")
check("the camp waits for the written ground under the captain", has(service, "map:GetAttribute(\"SiteReady_Spawn_\" .. captain)"))
check("the service makes nothing that flashes (no tweens, no Neon, no particles)", not has(service, "TweenService")
	and not has(service, "Neon") and not has(service, "ParticleEmitter") and not has(service, "Flicker") and not has(service, "math.random"))
check("the ledger read goes through ReadFind with the captain's flag", has(service, "WorldService.ReadFind(player.UserId, Camp.Discovery, Camp.Flag)"))
check("a locked page refuses with a toast", has(service, "action = \"Refused\", message = Camp.Refusal"))
check("the page shows only to its reader", has(service, "local playerGui = player:FindFirstChildOfClass(\"PlayerGui\")"))
check("ReadFind pays nothing", (function()
	local first = assert(string.find(world, "function WorldService.ReadFind(", 1, true))
	local after = assert(string.find(world, "\nend\n", first, true))
	local body = string.sub(world, first, after)
	return not has(body, "Unbanked") and not has(body, "Essence") and not has(body, "essence") and has(body, "RecordDiscovery")
end)())
local project = read("default.project.json")
check("default.project.json maps GraveRobberCamp", has(project, '"GraveRobberCamp": {\n            "$path": "src/shared/GraveRobberCamp.luau"'))
check("default.project.json maps GraveRobberCampService",
	has(project, '"GraveRobberCampService": {\n            "$path": "src/server/Services/GraveRobberCampService.luau"'))
local boot = read("src/server/Bootstrap.server.luau")
check("the server starts the camp and stops it on shutdown", has(boot, "Services:WaitForChild(\"GraveRobberCampService\", 10)")
	and has(boot, "table.insert(disconnectors, camp.Destroy)"))
check("the dressing keeps the captain's fighting ground clear", require("../src/shared/SliceDressing").MobLeash.GraveRobberCaptain
	== captain.AI.LeashRange)
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))

-------------------------------------------------------------------------------------------------
-- 5 (player path). The real GraveRobberCampService: raised by its sweep, then the prompt's own path (Service.Read)
-- with the distance check, the refusal toast and the per-player page
-------------------------------------------------------------------------------------------------
do
	local task = require("@lune/task")
	local I = roblox.Instance
	local map = I.new("Folder")
	map.Name = Overworld.Root
	map:SetAttribute("SiteReady_Spawn_" .. site.Spawn, true)
	local workspace = I.new("Folder")
	map.Parent = workspace
	local net = I.new("Folder")
	net.Name = "Net"
	local fired: { any } = {}
	local dialogue = { Name = "DialogueIntent", FireClient = function(_, player, payload) table.insert(fired, { player, payload }) end }
	local sharedRoot = { FindFirstChild = function(_, name) return if name == "Net" then { FindFirstChild = function() return dialogue end } else nil end }
	local players: { any } = {}
	local function newPlayer(userId: number, lx: number, lz: number)
		local character = I.new("Model")
		local root = I.new("Part")
		root.Name = "HumanoidRootPart"
		local x, z = Camp.toWorld(lx, lz)
		root.Position = Vector3.new(x, Camp.Frame.Y + Camp.FloorLift + 3, z)
		root.Parent = character
		local gui = I.new("PlayerGui")
		local player = { UserId = userId, Character = character, Parent = "Players", Gui = gui,
			FindFirstChildOfClass = function(_, class) return if class == "PlayerGui" then gui else nil end }
		table.insert(players, player)
		return player, root
	end
	local ledgerRow
	for _, row in Camp.Props do
		if row.Name == Camp.LedgerPart then ledgerRow = row end
	end
	local reader, readerRoot = newPlayer(A, ledgerRow.At[1] - 3, ledgerRow.At[3] - 2)
	local helper = newPlayer(B, ledgerRow.At[1] + 2, ledgerRow.At[3] - 3)
	local stranger = newPlayer(3003, ledgerRow.At[1] - 30, ledgerRow.At[3] - 10)
	local results: { [number]: string } = { [A] = "Read", [B] = "Locked", [3003] = "Read" }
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
	local Players = { GetPlayers = function() return players end, PlayerRemoving = { Connect = function() return { Disconnect = function() end } end } }
	local services = { Players = Players, Workspace = { WaitForChild = function(_, name) return if name == Overworld.Root then map else nil end,
		FindFirstChild = function() return nil end }, -- no Entities folder: the dig step finds no diggers
		ReplicatedStorage = { WaitForChild = function() return { Shared = {}, FindFirstChild = sharedRoot.FindFirstChild } end } }
	local env: any = setmetatable({
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { WaitForChild = function(_, name) return name end } },
		require = function(target)
			if target == "WorldService" then return WorldStub end
			return nil
		end,
		Instance = I, Vector3 = Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
		Enum = roblox.Enum, task = task, os = os, warn = function(...) print("warn", ...) end, pcall = pcall, tostring = tostring,
	}, { __index = _G })
	-- The module's requires resolve through Shared.Shared.<Name>; hand it the real modules.
	local source = read("src/server/Services/GraveRobberCampService.luau")
	source = source:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld"):gsub("require%(Shared%.Shared%.GraveRobberCamp%)", "__Camp")
		:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap"):gsub("require%(Shared%.Shared%.PresentationAssets%)", "__Assets")
		:gsub("require%(Shared%.Config%)", "__Config")
	env.__Overworld, env.__Camp, env.__Config = Overworld, Camp, require("../src/shared/Config")
	env.__InputMap = { applyPrompt = function() end }
	env.__Assets = { Audio = { VesperTorch = "rbxassetid://1", Wind = "rbxassetid://2" } }
	local Service = luau.load(source, { environment = env })()
	Service.Start()
	task.wait(0.1)
	local model = Service.Model()
	check("the service raises the camp near the Saltreach once the ground is ready", model ~= nil and model.Parent == map)
	local parts, sounds, prompts = 0, 0, 0
	for _, d in model:GetDescendants() do
		if d.ClassName == "Part" then parts += 1 elseif d.ClassName == "Sound" then sounds += 1 elseif d.ClassName == "ProximityPrompt" then prompts += 1 end
	end
	check("the raised camp holds every prop, both sounds and one prompt", parts == #Camp.Props and sounds == #Camp.Sounds and prompts == 1,
		string.format("%d %d %d", parts, sounds, prompts))
	check("the raised camp streams atomically", model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic)

	check("a player out of reach reads nothing", Service.Read(stranger) == "TooFar" and #asked == 0 and stranger.Gui:FindFirstChild("GraveRobberLedger") == nil)
	check("a helper without the captain's reward is refused", Service.Read(helper) == "Locked" and #fired == 1 and fired[1][1] == helper
		and fired[1][2].action == "Refused" and fired[1][2].message == Camp.Refusal and helper.Gui:FindFirstChild("GraveRobberLedger") == nil)
	check("the reader who earned it reads the page", Service.Read(reader) == "Read")
	local gui = reader.Gui:FindFirstChild("GraveRobberLedger")
	check("the page opens in the reader's own PlayerGui only", gui ~= nil and gui.ClassName == "BillboardGui"
		and helper.Gui:FindFirstChild("GraveRobberLedger") == nil)
	local page = model:FindFirstChild(Camp.LedgerPart)
	check("the page sits over the ledger page", gui ~= nil and gui.Adornee == page and gui.ResetOnSpawn == false)
	local card = gui and gui:FindFirstChild("Card")
	local title = card and card:FindFirstChild("Title")
	local body = card and card:FindFirstChild("Lines")
	local limit = body and body:FindFirstChildOfClass("UITextSizeConstraint")
	check("the page shows the title and every line", title ~= nil and title.Text == Camp.Ledger.Title and body ~= nil
		and body.Text == Camp.ledgerText())
	check("the lines scale to fit, never below 14", body ~= nil and body.TextScaled == true and body.TextWrapped == true and limit ~= nil
		and limit.MinTextSize >= 14 and limit.MinTextSize == Camp.Page.MinBody and limit.MaxTextSize == Camp.Page.Body)
	check("the card is the layout's size", gui ~= nil and gui.Size.X.Offset == Camp.Page.Width and gui.Size.Y.Offset == Camp.Page.Height)
	-- The lines fit even at the largest size: Garamond's widest average glyph is about 0.5 em and its line about 1.25 em,
	-- so this estimate overstates the rows (the real measure is a client screenshot of the open page: the server reads the card as 0x0).
	local L = Camp.Page
	local inner = L.Width - 2 * L.Pad
	local bodyHeight = L.Height - 2 * L.Pad - L.TitleHeight - L.Gap
	local function rows(size: number): number
		local perRow = math.floor(inner / (0.5 * size))
		local n = 0
		for _, line in Camp.Ledger.Lines do n += math.ceil(#line / perRow) end
		return n
	end
	check("the lines fit the card at full size", rows(L.Body) * 1.25 * L.Body <= bodyHeight, rows(L.Body) * 1.25 * L.Body)
	check("a second reading is known and shows the page again", Service.Read(reader) == "Known" and reader.Gui:FindFirstChild("GraveRobberLedger") ~= nil
		and #reader.Gui:GetChildren() == 1)
	-- Walking off closes it.
	readerRoot.Position = readerRoot.Position + Vector3.new(0, 0, 40)
	task.wait(0.6)
	check("walking off closes the page", reader.Gui:FindFirstChild("GraveRobberLedger") == nil)
	Service.Destroy()
	check("stopping the service takes the camp down", Service.Model() == nil and model.Parent == nil)
end

-------------------------------------------------------------------------------------------------
-- 3 (the look). FighterAnimations seats the captain's borrowed clips; the Warden's own clip is unchanged.
-------------------------------------------------------------------------------------------------
do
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
		return { Definition = definition, Set = definition, Model = { GetAttribute = function(_, k) return attributes[k] end } }
	end
	for _, sig in captain.Signatures do
		local slot = Catalog.character(sig.Clip.Character, sig.Clip.Key)
		check(sig.Id .. ": borrows an authored clip", slot ~= nil and slot.Custom ~= nil and MOVES[sig.Clip.Move] ~= nil)
		attributes.AsuraSignature = sig.Id
		attributes.AsuraTelegraph = string.format("Perilous|Shockwave|%.3f", now + sig.Shockwave.Windup)
		local t, chosen, phases = signatureTime(actor("GraveRobberCaptain"), "Idle")
		check(sig.Id .. ": the clip starts with the telegraph", t == 0 and chosen == slot and phases ~= nil)
		check(sig.Id .. ": its contact frame lands at the impact", phases ~= nil
			and math.abs(Timing.clipTime(phases, sig.Shockwave.Windup) - phases.ClipContact) < 1e-6 and phases.Startup == sig.Shockwave.Windup)
		check(sig.Id .. ": nothing plays outside Idle", signatureTime(actor("GraveRobberCaptain"), "Startup") == nil)
	end
	attributes.AsuraSignature = "NotAMove"
	check("an unknown signature plays nothing", signatureTime(actor("GraveRobberCaptain"), "Idle") == nil)
	local toll = World.Mobs.HollowBellWarden.Signature
	attributes.AsuraSignature = toll.Id
	attributes.AsuraTelegraph = string.format("Perilous|Shockwave|%.3f", now + 0.25)
	local t, slot, phases = signatureTime(actor("HollowBellWarden"), "Idle")
	check("the Warden still seats its own Signature clip on its windup, unphased", slot == Catalog.character("HollowBellWarden", "Signature")
		and phases == nil and math.abs(t - (toll.Shockwave.Windup - 0.25)) < 1e-6)
	check("the frame passes the clip, its slot and its phases to action()",
		has(anim, "action(actor, \"Signature\" .. tostring(raw), signatureSlot, signature, true, signaturePhases)"))
end

-------------------------------------------------------------------------------------------------
-- 3 (the landing). GameFeel: the salt is a pale puff, the Warden's toll keeps its ring, kick and rupture.
-------------------------------------------------------------------------------------------------
do
	check("the salt's cue is marked Salt", salt.Shockwave.Kind == "Salt" and sweep.Shockwave.Kind == nil
		and World.Mobs.HollowBellWarden.Signature.Shockwave.Kind == nil)
	check("the server sends the wave's kind with its cue", has(ai, "x = origin.X, y = origin.Y, z = origin.Z, kind = wave.Kind })"))
	local feel = read("src/client/Controllers/GameFeelController.luau")
	local first = assert(string.find(feel, "function Controller.OnCue", 1, true))
	local after = assert(string.find(feel, "\nfunction Controller.PostAnimate", first, true))
	local calls: { string } = {}
	local env = {
		Vector3 = Vector3, Color3 = roblox.Color3, math = math, tonumber = tonumber, Controller = {},
		Audio = { at = function(name) table.insert(calls, "audio:" .. name) end },
		Players = { LocalPlayer = { GetAttribute = function() return nil end } },
		Hits = { on = function() return false end },
		saltPuff = function(folder, _at, radius)
			table.insert(calls, "puff")
			check("the puff goes in the effects folder and stays small", folder == "fx" and radius <= 8)
		end,
	}
	local Controller = luau.load(string.sub(feel, first, after) .. "\nreturn Controller", { environment = env })()
	local own = { Root = { Position = Vector3.new(0, 3, 2) }, Model = {} }
	local self = {
		Folder = "fx",
		State = { Own = function() return own end, Get = function() return nil end },
		Camera = { Impulse = function() table.insert(calls, "kick") end },
		Vfx = { ring = function() table.insert(calls, "ring") end, rupture = function() table.insert(calls, "rupture") end },
	}
	Controller.OnCue(self, { Kind = "Shockwave", Source = -1, Data = { radius = 6, x = 0, y = 3, z = 0, kind = "Salt" } })
	check("the salt lands as a puff only: no kick, ring, rupture or impact sound", #calls == 1 and calls[1] == "puff", table.concat(calls, ","))
	calls = {}
	Controller.OnCue(self, { Kind = "Shockwave", Source = -1, Data = { radius = 9, x = 0, y = 3, z = 0 } })
	check("the Warden's toll keeps its kick, ring, rupture and impact sound", table.concat(calls, ",") == "kick,ring,rupture,audio:GithubHeavyImpact",
		table.concat(calls, ","))
	check("the Sanguine magic impact skips the salt", has(read("src/client/Controllers/SanguineDispatch.luau"),
		"elseif kind == \"Shockwave\" and d.kind ~= \"Salt\" then Magic.impact("))
	local puffAt = assert(string.find(feel, "local function saltPuff", 1, true))
	local puff = string.sub(feel, puffAt, first)
	local salt = { 226, 222, 210 }
	check("the puff is pale", has(feel, "local SALT = Color3.fromRGB(226, 222, 210)") and salt[1] > 200 and salt[2] > 200 and salt[3] > 200)
	check("the puff emits no light and tweens nothing", has(puff, "e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(SALT), 0, 1")
		and not has(puff, "Tween") and not has(puff, "Neon") and not has(puff, "PointLight") and not has(puff, "Impulse"))
	check("the puff fades out slowly (at least half a second)", has(puff, "NumberRange.new(0.6, 0.9)")
		and has(puff, "NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1)"))
	check("CombatVfx is untouched (it stays under its line cap)", not has(read("src/client/Controllers/CombatVfx.luau"), "SaltPuff"))
end

-------------------------------------------------------------------------------------------------
-- 4 (dressing). The crew's homes are kept clear like their captain's
-------------------------------------------------------------------------------------------------
check("BiomeDressing keeps the crew's ground clear", has(read("src/shared/BiomeDressing.luau"),
	"for _, crew in m.Crew or {} do -- a guard's crew (the grave-robber diggers) fights on the same cleared ground\n\t\t\thome(crew.Placement.X, crew.Placement.Z, crew.Mob)"))
check("SliceDressing keeps the crew's ground clear", has(read("src/shared/SliceDressing.luau"),
	"for _, crew in m.Crew or {} do -- a guard's crew (the grave-robber diggers) fights on the same cleared ground\n\t\t\thome(crew.Placement.X, crew.Placement.Z, crew.Mob)"))
check("the digger's leash is in MobLeash", require("../src/shared/SliceDressing").MobLeash.GraveRobberDigger == digger.AI.LeashRange)
check("the refusal suits a helper with too little damage", Camp.Refusal == "Only someone who fought the captain can read this.")


do -- Roblox culls a BillboardGui by the CAMERA's distance to its adornee, not the reader's. The camera trails the
	-- reader by its boom (CameraController BASE_OFFSET, up to MAX_DISTANCE), so the ledger page must stay drawn from the farthest
	-- spot where the server's sweep still keeps it open (Camp.ReadDistance + PAGE_LEAVE) plus that boom. The note is closed by the
	-- time this runs, so the check evaluates the service's own MaxDistance line.
	local src = read("src/server/Services/GraveRobberCampService.luau")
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
	check("the ledger page is still drawn with the camera behind a reader at the walk-off edge, and the sweep closes it",
		need ~= nil and okSet and type(set) == "number" and set >= need and closes,
		string.format("MaxDistance %s, camera can be %s studs off", tostring(set), tostring(need)))
end

-- The diggers' idle dig (Camp.Dig, GraveRobberCampService.dig): they stand at their pits and dig while no one is engaged.
for _, crew in site.Crew do
	local home = homes[crew.Spawn]
	check(crew.Spawn .. ": works its own pit (radius 0 here and in Overworld)", home ~= nil and home.Radius == 0 and crew.Radius == 0)
end
check("a digger idling or between beats digs", Camp.shouldDig("Idle", 0, 95) and Camp.shouldDig("Patrol", 0.5, 1))
for _, mode in { "Alert", "Engage", "Combat", "StanceBroken", "Return", "Cinematic", "Dead" } do
	check("a digger in " .. mode .. " does not dig", not Camp.shouldDig(mode, 0, 95))
end
check("a walking, dead or unspawned digger does not dig",
	not Camp.shouldDig("Idle", 2, 95) and not Camp.shouldDig("Idle", 0, 0) and not Camp.shouldDig(nil, 0, 95))
-- The clip file itself (loop, its one Dig marker, joint rule): tools/test_grave_robber_dig.py.
check("no clip id until the creator approves the upload", Camp.Dig.Clip == "" or string.match(Camp.Dig.Clip, "^rbxassetid://%d+$") ~= nil)
check("the service digs from its sweep and only with a clip", has(service, "\tdig()\n\tlocal page = pagePart()")
	and has(service, 'if not entities or Camp.Dig.Clip == "" then'))
check("a fight drops the spade at once", has(service, 'digger:GetAttributeChangedSignal("AsuraAIMode"):Connect(function()')
	and has(service, "stopDig(digger) -- a fight drops the spade at once"))
check("stopping hands the digger back to FighterAnimations and restores its blade",
	has(service, "digger:SetAttribute(Camp.Dig.Attribute, nil)") and has(service, "part.Transparency = transparency")
	and Camp.Dig.Attribute == "AsuraAnimationPlaying" and has(read("src/client/Controllers/FighterAnimations.luau"),
		'model:GetAttribute("AsuraAnimationPlaying") == nil'))
check("Destroy stops every dig", has(service, "for digger in digging do\n\t\tstopDig(digger)\n\tend\n\tunload()"))

print(string.format("grave robbers: %d parts, %d sounds; %d passed, %d failed", #props, #Camp.Sounds, passed, failed))
if failed > 0 then
	process.exit(1)
end
