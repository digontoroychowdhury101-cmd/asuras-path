--!nonstrict
-- Expansion card M1-05: stair deserters and the quartermaster. The offline half of its acceptance: the two foe
-- rows (DeserterQuartermaster with Knots = 2, StairDeserter common foe), the quartermaster's fast-string deflect
-- lesson (unique in the Ashen Stair; run through real CombatRules and real AIService combo-continue code), the
-- reward (real WorldService kill and miniboss paths against real ProfileStore: 60 every kill, 400 once, flag
-- DeserterQuartermaster, nothing without a tenth of the damage), placement at the built Pass Foot guard post
-- clear of SaltRoadCamp and every site, toll-post props budget and terrain seating, and the garrison toll ledger
-- read path (locked until the quartermaster falls, discovery StairTollLedger, no Essence).
-- Run from the project root: python3 tools/lune_compat.py tools/test_stair_deserters.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Roster = require("../src/shared/GuardRoster")
local Biome = require("../src/shared/BiomeDressing")
local SaltCamp = require("../src/shared/SaltRoadCamp")
local DamageShare = require("../src/shared/DamageShare")
local Scaling = require("../src/shared/PartyScaling")
local Progression = require("../src/shared/ProgressionRules") -- P-02: WorldService scales pay by region
local PAY_REGION = "MountainAscent" -- the Ashen Stair, MountainAscent
local Weapons = require("../src/simulation/WeaponSchema")
local Combat = require("../src/simulation/CombatRules")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Vector3 = roblox.Vector3

local postPath = "src/shared/StairDeserterPost.luau"
local servicePath = "src/server/Services/StairDeserterPostService.luau"
local Post = if fs.isFile(postPath) then require("../src/shared/StairDeserterPost") else nil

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

local captain = World.Mobs.DeserterQuartermaster
local deserter = World.Mobs.StairDeserter
local site = Overworld.Minibosses.DeserterQuartermaster

-------------------------------------------------------------------------------------------------
-- 1-2. The rows, the FastString lesson uniqueness in the Ashen Stair, and the moveset
-------------------------------------------------------------------------------------------------
check("the deserter quartermaster row exists", captain ~= nil and captain.Id == "DeserterQuartermaster")
check("the stair deserter row exists", deserter ~= nil and deserter.Id == "StairDeserter")
check("the quartermaster has two knots", captain ~= nil and captain.Knots == 2)
check("the stair deserter is a common foe with one knot (no Knots, no Reward)", deserter ~= nil and deserter.Knots == nil
	and deserter.Reward == nil and deserter.Signature == nil and deserter.Signatures == nil)
check("the quartermaster fights on the Jian blade moveset", captain ~= nil and captain.Weapon == "Jian")
check("the stair deserter fights on an existing moveset", deserter ~= nil and deserter.Weapon == "Dao")
check("the quartermaster commits to its light string without heavy or art attacks",
	captain ~= nil and captain.AI.ComboContinueChance == 1 and captain.AI.HeavyChance == 0 and captain.AI.ArtChance == 0)
check("the quartermaster's posture capacity is above the deserter's and at most 100",
	captain and deserter and captain.Stats.PostureCapacity > deserter.Stats.PostureCapacity and captain.Stats.PostureCapacity <= 100)

local guard
local stairLessons: { [string]: string } = {}
for _, row in Roster.Guards do
	if row.Id == "DeserterQuartermaster" then guard = row end
	if row.Region == "MountainAscent" then
		check("Ashen Stair lesson unique: " .. row.Id .. " (" .. row.Lesson .. ")", stairLessons[row.Lesson] == nil, stairLessons[row.Lesson])
		stairLessons[row.Lesson] = row.Id
	end
end
check("the roster row is Built, in the Ashen Stair, VowKeeper, lesson FastString", guard ~= nil and guard.Status == "Built"
	and guard.Region == "MountainAscent" and guard.Archetype == "VowKeeper" and guard.Lesson == "FastString"
	and guard.Flag == "DeserterQuartermaster")
check("ChainedRockBrute keeps Grab while DeserterQuartermaster owns FastString in the Ashen Stair",
	stairLessons.Grab == "ChainedRockBrute" and stairLessons.FastString == "DeserterQuartermaster")

if captain then
	local lights = Weapons.get(captain.Weapon).Light
	check("the quartermaster's light string has four strikes", #lights == 4, #lights)
	for index, move in lights do
		check(move.Id .. ": fast deflectable strike (Startup <= 12, Deflectable, blockable)",
			move.Deflectable == true and move.Unblockable == false and move.Startup <= 12, move.Startup)
		check(move.Id .. ": chains through the string",
			(index < #lights and move.ComboWindow > 0) or (index == #lights and move.ComboWindow == 0))
	end
else
	check("the quartermaster's light string has four strikes", false, "missing row")
end

-------------------------------------------------------------------------------------------------
-- 2. Real CombatRules + real AIService fast-string linking and deflect-timing lesson
-------------------------------------------------------------------------------------------------
if captain then
	local Settings = require("../src/shared/CombatSettings")
	local Tempo = require("../src/simulation/Tempo")
	local Spacing = require("../src/shared/MobSpacing")
	local AnimationRules = require("../src/shared/BossAnimationRules")
	local lights = Weapons.get(captain.Weapon).Light
	local ai = read("src/server/Services/AIService.luau")
	local function section(first: string, after: string): string
		local start = assert(string.find(ai, first, 1, true), first)
		return string.sub(ai, start, assert(string.find(ai, after, start + #first, true), after) - 1)
	end

	local fightSource = table.concat({
		section("local PLAYER_REACTION", "local NOISE_LIFETIME"),
		section("local Telegraph = {}", "AIService.Telegraph ="),
		section("local function publishTelegraph(", "local function react("),
		section("local function yields(", "-- Boss multi-phase manager"),
		"return function(agent, self, target, now)",
		section("\tlocal pending = agent.Pending", "\tlocal target = if agent.Target"),
		section("\tif now < agent.NextThink", "\tlocal homeDistance"),
		"decide(agent, self, target, now)\nend",
	}, "\n")

	local function runFight(answers: { string }, limit: number)
		local foe = Combat.new(-1, captain.Weapon, 0)
		local defender = Combat.new(41, "Jian", 0)
		Combat.applyStats(foe, captain.Stats, true)
		defender.Qi = 0
		local cuts, warnings, events = {}, {}, {}
		local intent
		local selfEntity = {
			Id = foe.Id, Fighter = foe, Root = { Position = Vector3.zero },
			Model = {
				GetScale = function() return captain.Scale end,
				SetAttribute = function(_, name, value)
					if name == "AsuraTelegraph" then table.insert(warnings, value) end
				end,
			},
		}
		local targetEntity = {
			Id = defender.Id, Fighter = defender,
			Root = { Position = Vector3.new(0, 0, 5), CFrame = { LookVector = -Vector3.zAxis } },
			Model = { GetScale = function() return 1 end, GetAttribute = function() return nil end },
		}
		local agent = {
			Id = foe.Id, Kind = "Mob", Definition = captain.Id, Profile = captain.AI, Target = defender.Id,
			NextThink = 0, RecomposeUntil = 0, DeflectAt = math.huge,
			Rng = { NextNumber = function(_, low) return low or 0.5 end },
		}
		local clock = 0
		local aiTick = luau.load(fightSource, { environment = {
			Combat = Combat, Weapons = Weapons, Settings = Settings, Tempo = Tempo, World = World,
			Schema = require("../src/simulation/MoveSchema"), Spacing = Spacing, AnimationRules = AnimationRules, turns = {},
			Characters = {
				GetEntity = function(id) return if id == defender.Id then targetEntity else selfEntity end,
				Now = function() return clock end, Face = function() end, StopMoving = function() end,
				PushIntent = function(_, action) intent = action end,
			},
			leadPoint = function(e) return e.Root.Position end,
			reachOf = function() return lights[1].Reach end,
			apart = function(_, s, t) return (t.Root.Position - s.Root.Position).Magnitude end,
			fitBody = function() end,
			meleeAnswer = function() end,
			closeIn = function() end,
			moveTo = function() end,
			strafePoint = function() return Vector3.zero end,
			flat = function(v) return Vector3.new(v.X, 0, v.Z) end,
			flatUnit = function(v) return Vector3.new(v.X, 0, v.Z).Unit end,
			math = math, table = table, type = type, typeof = typeof,
		} })()

		local impactedStart
		local pressAccepted = false
		for frame = 0, Tempo.TickRate * 12 do
			local now = Tempo.tickTime(frame)
			-- CharacterService runs the AI before stepping fighters, draining intents, and resolving contacts.
			clock = now
			aiTick(agent, selfEntity, targetEntity, now)
			Combat.step(foe, now, Tempo.TickSeconds, events)
			Combat.step(defender, now, Tempo.TickSeconds, events)
			if intent == "Light" then Combat.tryAttack(foe, intent, now) end
			intent = nil

			local move = foe.Move
			if not move then continue end
			local plannedImpact = foe.MoveStart + move.Timing.StartupSeconds
			local answer = answers[#cuts + 1]
			if foe.State == "Startup" and now + Tempo.TickSeconds * 2 >= plannedImpact then
				if answer == "Deflect" and not pressAccepted then
					pressAccepted = Combat.tryDeflect(defender, now, now)
				elseif answer == "Block" then
					Combat.setGuard(defender, true, now)
				end
			end
			if foe.State ~= "Active" or impactedStart == foe.MoveStart then continue end
			impactedStart = foe.MoveStart
			local hp, qi = defender.ActiveHP, defender.Qi
			local result = if answer == "Skip" then "Skip"
				else Combat.resolveHit(foe, defender, now, { Facing = true, Region = "Torso" }, events)
			table.insert(cuts, {
				Move = move, At = now, PlannedImpact = plannedImpact, Ready = Combat.defendableAt(defender, now),
				Answer = result, PressAccepted = pressAccepted,
				HP = defender.ActiveHP - hp, Qi = defender.Qi - qi,
				FoeState = foe.State, Recoiled = foe.Move == nil,
				FoePosture = foe.Posture, DefenderPosture = defender.Posture, DeflectWindow = defender.DeflectWindow,
			})
			pressAccepted = false
			if #cuts == limit or foe.State == "StanceBroken" then break end
		end
		return cuts, warnings
	end

	local impacts, warnings = runFight({}, #lights)
	local minGap, minMargin = math.huge, math.huge
	check("a full hit string lands all four cuts", #impacts == #lights, #impacts)
	for index, move in lights do
		local cut = impacts[index]
		check(move.Id .. ": links and lands as Hit", cut and cut.Move == move and cut.Answer == "Hit" and cut.HP < 0)
		local warning = cut and string.format("Light|%s|%.3f", move.Id, cut.PlannedImpact)
		check(move.Id .. ": publishes its telegraph with the scheduled impact", warning ~= nil and warnings[index] == warning, warnings[index])

		if index > 1 and cut then
			local previous = impacts[index - 1]
			local gap = cut.At - previous.At
			local margin = cut.At - (previous.Ready + previous.DeflectWindow)
			minGap = math.min(minGap, gap)
			minMargin = math.min(minMargin, margin)
			check(move.Id .. ": follows the previous impact by at least 0.20 seconds", gap >= 0.20 - 1e-6, gap)
			check(move.Id .. ": leaves a full deflect window after the light-hitstun cancel",
				math.abs(previous.Ready - previous.At - Settings.Stun.LightDefendCancel) < 1e-6 and margin >= -1e-6, margin)
		end

		local answers = table.create(index, "Skip")
		answers[index] = "Deflect"
		local deflected = runFight(answers, index)[index]
		check(move.Id .. ": a clean deflect saves HP and awards Qi",
			deflected and deflected.PressAccepted and deflected.Answer == "Deflected" and deflected.HP == 0 and deflected.Qi > 0)
		check(move.Id .. ": a clean deflect builds posture and interrupts the chain",
			deflected and deflected.FoePosture > 0 and deflected.FoeState == "Blockstun" and deflected.Recoiled)

		answers[index] = "Block"
		local blocked = runFight(answers, index)[index]
		check(move.Id .. ": held block absorbs without recoiling the attacker",
			blocked and blocked.Answer == "Blocked" and blocked.DefenderPosture > 0 and blocked.FoeState ~= "Blockstun")
	end

	-- Each deflect interrupts the chain. Let the AI reopen after recoil while both fighters' timers run.
	local maxDeflects = 12
	local deflects = runFight(table.create(maxDeflects, "Deflect"), maxDeflects)
	local clean = 0
	for _, cut in deflects do
		if cut.PressAccepted and cut.Answer == "Deflected" then clean += 1 end
	end
	local broken = deflects[#deflects] and deflects[#deflects].FoeState == "StanceBroken"
	check("the quartermaster breaks within 12 clean deflects at its real reopen cadence",
		broken and clean == #deflects and clean <= maxDeflects, clean)
	print(string.format("quartermaster: %d clean deflects%s; minimum impact gap %.3f s; minimum defendable margin %.3f s",
		clean, if broken then " to break" else " without a break", minGap, minMargin))

	-- AnimationCatalog & WeaponModels support Jian for the quartermaster blade stand-in until M1-07.
	local Catalog = require("../src/shared/AnimationCatalog")
	for index = 1, 4 do
		local slot = Catalog.weapon(captain.Weapon, "Light" .. index)
		check("AnimationCatalog has published clip for " .. captain.Weapon .. ".Light" .. index, slot ~= nil and slot.Custom ~= nil)
	end
	check("WeaponModels defines the Jian blade model", has(read("src/server/Services/WeaponModels.luau"), "Jian = {"))
else
	check("combat string and AI combo checks run", false, "missing captain")
end

-------------------------------------------------------------------------------------------------
-- 3. The reward: real WorldService kill and miniboss paths, real ProfileStore (60/kill, 400 once)
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B = 2201, 2202
local FOE = -55
local data: { [string]: any } = {}
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "stairpost", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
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

if captain and deserter then
	local sessions = { [A] = session(A), [B] = session(B) }
	local start = store:Souls(A).essence
	local startB = store:Souls(B).essence
	local gourd = store:Souls(A).inventory.elixirs.max
	local unbanked: { number } = {}
	for _ = 1, 3 do
		local ledger = DamageShare.new()
		ledger:record("Hit", A, 95, true)
		ledger:record("Hit", B, 5, true)
		killer(sessions, captain, ledger)(A)
		table.insert(unbanked, sessions[A].Unbanked)
	end
	check("the quartermaster pays 150 Essence on every kill", unbanked[1] == 150 and unbanked[2] == 300 and unbanked[3] == 450,
		table.concat(unbanked, ","))
	check("the quartermaster's 1000 reward is banked once", store:Souls(A).essence == start + 1000, store:Souls(A).essence - start)
	check("the DeserterQuartermaster reward flag is saved", store:Souls(A).world.minibosses.DeserterQuartermaster == true)
	check("the reward banner fires once", banners == 1, banners)
	check("no gourd charge is granted (default guard reward D7)",
		captain.Reward.ElixirCapacity == false and store:Souls(A).inventory.elixirs.max == gourd)
	check("a twentieth of the damage earns neither the 150 nor the 1000", sessions[B].Unbanked == 0 and store:Souls(B).essence == startB
		and not (store:Souls(B).world.minibosses or {}).DeserterQuartermaster)

	-- Later visit: fresh session, store refuses a second 400 claim.
	local again = { [A] = session(A) }
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 100, true)
	killer(again, captain, ledger)(A)
	check("a later visit pays 150 again and not 1000", again[A].Unbanked == 150 and store:Souls(A).essence == start + 1000)
	check("a later visit remembers the DeserterQuartermaster flag", again[A].Minibosses.DeserterQuartermaster == true)

	-- A stair deserter pays its own Essence and no miniboss reward.
	local crew = { [A] = session(A) }
	local d = DamageShare.new()
	d:record("Hit", A, 100, true)
	killer(crew, deserter, d)(A)
	check("a stair deserter pays its Essence and nothing else",
		crew[A].Unbanked == 100 and store:Souls(A).essence == start + 1000)
else
	check("quartermaster and deserter reward checks run", false, "missing rows")
end

-------------------------------------------------------------------------------------------------
-- 4. The garrison toll ledger: counts coins for the garrison, locked before defeat, discovery, 0 Essence
-------------------------------------------------------------------------------------------------
check("StairDeserterPost shared module exists", Post ~= nil)
if Post then
	local first = assert(string.find(world, "function WorldService.ReadFind(", 1, true))
	local after = assert(string.find(world, "\nend\n", first, true))
	local published = 0
	local sessions = { [A] = session(A), [B] = session(B) }
	local env = {
		WorldService = {}, sessions = sessions,
		publishDiscoveries = function() published += 1 end,
		enqueue = function(_s, _label, run) local ok = run(store); assert(ok) end,
	}
	local ReadFind = luau.load(string.sub(world, first, after + 4) .. "\nreturn WorldService.ReadFind", { environment = env })()
	local essence = store:Souls(B).essence
	check("before the quartermaster falls the toll ledger is locked", ReadFind(B, Post.Discovery, Post.Flag) == "Locked"
		and sessions[B].Discoveries[Post.Discovery] == nil and not (store:Souls(B).world.discoveries or {})[Post.Discovery])
	sessions[A].Minibosses[Post.Flag] = true
	local before = store:Souls(A).essence
	check("after the quartermaster falls the first reading is a find", ReadFind(A, Post.Discovery, Post.Flag) == "Read")
	check("the find is saved as discovery StairTollLedger",
		Post.Discovery == "StairTollLedger" and store:Souls(A).world.discoveries[Post.Discovery] == true and published == 1)
	check("reading the toll ledger pays no Essence",
		store:Souls(A).essence == before and sessions[A].Unbanked == 0 and store:Souls(B).essence == essence)
	check("a second reading is known, not found again", ReadFind(A, Post.Discovery, Post.Flag) == "Known" and published == 1)
	check("no session reads nothing", ReadFind(9999, Post.Discovery, Post.Flag) == "NoSession")
	check("the discovery id is a save identifier", string.match(Post.Discovery, "^[%w_]+$") ~= nil and #Post.Discovery <= 64)
	check("the post opens on the DeserterQuartermaster flag",
		captain ~= nil and Post.Flag == captain.Reward.Flag and Post.Captain == captain.Id)
	check("the toll ledger is not a walk-up discovery", (function()
		for _, poi in Overworld.POIs do
			if poi.Id == Post.Discovery then return false end
		end
		return Overworld.Landmarks[Post.Discovery] == nil
	end)())
	local lines = Post.Ledger.Lines
	check("the toll ledger is a short tally", #lines >= 5 and #lines <= 10 and #Post.Ledger.Title > 0)
	local text = string.lower(Post.ledgerText())
	check("the toll ledger counts coins for the garrison", has(text, "coins") and has(text, "garrison") and has(text, "tally"))
	for _, line in lines do
		check("toll-ledger line is one short line with no em dash or bang: " .. line,
			#line <= 110 and not has(line, "\n") and not has(line, "!") and not has(line, "\226\128\148"))
	end
	check("the refusal is one line", #Post.Refusal <= 80 and not has(Post.Refusal, "\n"))
end

-------------------------------------------------------------------------------------------------
-- Placement: at the built Pass Foot guard post, clear of SaltRoadCamp, encounters, altars, arenas
-------------------------------------------------------------------------------------------------
local function normalYAt(x: number, z: number): number
	local hx = (Overworld.heightAt(x + 2, z) - Overworld.heightAt(x - 2, z)) / 4
	local hz = (Overworld.heightAt(x, z + 2) - Overworld.heightAt(x, z - 2)) / 4
	return 1 / math.sqrt(hx * hx + 1 + hz * hz)
end

local guardPost
for _, placement in Biome.plan("MountainAscent").Placements do
	if placement.Id == "Climb_GuardPost_PassFoot" then guardPost = placement end
end
check("Pass Foot guard post is built in BiomeDressing", guardPost ~= nil and guardPost.Piece == "Ash_Guard_Post")
check("the quartermaster is an Overworld miniboss in the Ashen Stair",
	site ~= nil and site.Region == "MountainAscent" and site.Id == "DeserterQuartermaster")

if Post and guardPost then
	check("Post.GuardPost names Climb_GuardPost_PassFoot", Post.GuardPost == "Climb_GuardPost_PassFoot")
	check("the post frame's height is heightAt there", math.abs(Overworld.heightAt(Post.Frame.X, Post.Frame.Z) - Post.Frame.Y) < 0.05)
	check("the post frame sits inside MountainAscent",
		Overworld.regionAt(Post.Frame.X, Post.Frame.Y + 2, Post.Frame.Z) == "MountainAscent")
	local _, _, chanW, chasmW = Overworld.sampleAt(Post.Frame.X, Post.Frame.Z)
	check("the post frame is off channels and chasms", chanW == 0 and chasmW == 0)
	check("the post frame sits on standable ground (normal Y >= MinNormalY)",
		normalYAt(Post.Frame.X, Post.Frame.Z) >= Post.MinNormalY, normalYAt(Post.Frame.X, Post.Frame.Z))
	local gpDist = math.sqrt((Post.Frame.X - guardPost.X) ^ 2 + (Post.Frame.Z - guardPost.Z) ^ 2)
	local gpRad = Biome.Pieces[guardPost.Piece].Radius * guardPost.Scale
	check("the toll box sits beside Pass Foot guard post (outside its radius, within 60 studs)",
		gpDist - gpRad >= 15 and gpDist <= 60, gpDist)
	local saltDist = math.sqrt((Post.Frame.X - SaltCamp.Frame.X) ^ 2 + (Post.Frame.Z - SaltCamp.Frame.Z) ^ 2)
	check("the post is far from M1-04 SaltRoadCamp (>= 500 studs)", saltDist >= 500, saltDist)
end

local homes: { [string]: any } = {}
if Post then
	for _, h in Post.Homes do homes[h.Spawn] = h end
end
if Post and site and guardPost then
	local placements = { { Spawn = site.Spawn, Mob = "DeserterQuartermaster", Placement = site.Placement, Radius = site.Radius } }
	for _, crew in site.Crew do table.insert(placements, crew) end
	check("one quartermaster and two stair deserters", #placements == 3 and #Post.Homes == 3)
	local gpRad = Biome.Pieces[guardPost.Piece].Radius * guardPost.Scale
	local ring = Overworld.Rings.Ring_OctagonOfAsh
	local altar = Overworld.Altars.Altar_MountainRefuge
	local gr = Overworld.Minibosses.GraveRobberCaptain.Placement
	local tc = Overworld.Minibosses.TollCaptain.Placement
	for _, entry in placements do
		local home = homes[entry.Spawn]
		local x, z = 0, 0
		if home then x, z = Post.toWorld(home.At[1], home.At[2]) end
		check(entry.Spawn .. ": the Overworld spot is the post's home", home ~= nil and home.Mob == entry.Mob
			and math.abs(entry.Placement.X - x) < 0.02 and math.abs(entry.Placement.Z - z) < 0.02)
		check(entry.Spawn .. ": yaw is the post's", home ~= nil
			and math.abs(((entry.Placement.Yaw - (Post.Frame.Yaw + home.Yaw)) + 180) % 360 - 180) < 0.02)
		check(entry.Spawn .. ": Y is heightAt", math.abs(entry.Placement.Y - Overworld.heightAt(entry.Placement.X, entry.Placement.Z)) < 0.05)
		check(entry.Spawn .. ": inside MountainAscent",
			Overworld.regionAt(entry.Placement.X, entry.Placement.Y + 2, entry.Placement.Z) == "MountainAscent")
		check(entry.Spawn .. ": standable slope (normal Y >= MinNormalY)",
			normalYAt(entry.Placement.X, entry.Placement.Z) >= Post.MinNormalY, normalYAt(entry.Placement.X, entry.Placement.Z))
		local _, _, cW, chW = Overworld.sampleAt(entry.Placement.X, entry.Placement.Z)
		check(entry.Spawn .. ": dry ground off channels and chasms", cW == 0 and chW == 0)
		local spawn = World.spawnById(entry.Spawn)
		check(entry.Spawn .. ": a live spawn of the right foe", spawn ~= nil and spawn.Mob == entry.Mob and spawn.Region == "MountainAscent")
		check(entry.Spawn .. ": stands 3 above the written voxel surface", spawn ~= nil
			and math.abs(spawn.Placement.Y - (Overworld.heightAt(entry.Placement.X, entry.Placement.Z) + 2 + 3)) < 0.05)
		check(entry.Spawn .. ": the captain's home", (entry.Mob == "DeserterQuartermaster") == (entry.Spawn == site.Spawn))

		local dPost = math.sqrt((entry.Placement.X - guardPost.X) ^ 2 + (entry.Placement.Z - guardPost.Z) ^ 2)
		check(entry.Spawn .. ": beside Climb_GuardPost_PassFoot (outside radius, within 60 studs)",
			dPost - gpRad >= 15 and dPost <= 60, dPost)
		local dSalt = math.sqrt((entry.Placement.X - tc.X) ^ 2 + (entry.Placement.Z - tc.Z) ^ 2)
		check(entry.Spawn .. ": clear of M1-04 TollCaptain (>= 500 studs)", dSalt >= 500, dSalt)
		local dGrave = math.sqrt((entry.Placement.X - gr.X) ^ 2 + (entry.Placement.Z - gr.Z) ^ 2)
		check(entry.Spawn .. ": clear of M1-03 GraveRobberCaptain (>= 500 studs)", dGrave >= 500, dGrave)
		local dRing = math.sqrt((entry.Placement.X - ring.X) ^ 2 + (entry.Placement.Z - ring.Z) ^ 2)
		check(entry.Spawn .. ": clear of Ring_OctagonOfAsh (>= 150 studs)", dRing >= 150, dRing)
		local dAltar = math.sqrt((entry.Placement.X - altar.Placement.X) ^ 2 + (entry.Placement.Z - altar.Placement.Z) ^ 2)
		check(entry.Spawn .. ": clear of Altar_MountainRefuge (>= 150 studs)", dAltar >= 150, dAltar)
		local minEnc = math.huge
		for _, enc in Overworld.EncounterSpots do
			local d = math.sqrt((entry.Placement.X - enc.Placement.X) ^ 2 + (entry.Placement.Z - enc.Placement.Z) ^ 2)
			if d < minEnc then minEnc = d end
		end
		check(entry.Spawn .. ": clear of every ordinary encounter (>= 140 studs)", minEnc >= 140, minEnc)
	end
end
check("the crew is not in the ordinary encounters", (function()
	for _, spot in Overworld.EncounterSpots do
		if homes[spot.Spawn] then return false end
	end
	return true
end)())

-------------------------------------------------------------------------------------------------
-- Clearance from every site (re-derived from the sources, as work/m1_05/SPOT.md tabulates): the four rows
-- (quartermaster, both deserters, toll box) keep clear of altars, landmarks, POIs, ordinary encounters, every other
-- guard and crew (M1-03's and M1-04's included), arenas and rings, dressing and the road.
-------------------------------------------------------------------------------------------------
check("the toll box has a footprint in the post kit", Post ~= nil and Post.Box ~= nil)
if Post and Post.Box and site then
	local function dist(ax: number, az: number, bx: number, bz: number): number
		return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
	end
	local rows: { { Name: string, X: number, Z: number, Reach: number } } = {}
	table.insert(rows, { Name = site.Spawn, X = site.Placement.X, Z = site.Placement.Z, Reach = site.Radius })
	for _, crew in site.Crew do
		table.insert(rows, { Name = crew.Spawn, X = crew.Placement.X, Z = crew.Placement.Z, Reach = crew.Radius })
	end
	local boxX, boxZ = Post.toWorld(Post.Box.At[1], Post.Box.At[2])
	table.insert(rows, { Name = "toll box", X = boxX, Z = boxZ, Reach = Post.Box.Radius })
	check("the toll box is a solid stone base under 3 studs in radius", Post.Box.Radius < 3 and Post.Box.Radius > 0)
	local seat
	for _, prop in Post.Props do if prop.Name == "StoneSeat" then seat = prop end end
	check("the box circle holds the stone base it stands for", seat ~= nil and seat.Solid == true
		and Post.Box.Radius >= math.sqrt(seat.Size[1] ^ 2 + seat.Size[3] ^ 2) / 2 - 0.01, seat and seat.Size[1])
	local function nearest(label: string, threshold: number, items: { any })
		for _, row in rows do
			local worst, worstId = math.huge, ""
			for _, item in items do
				local d = dist(row.X, row.Z, item.X, item.Z) - (item.Reach or 0) - row.Reach
				if d < worst then worst, worstId = d, item.Id end
			end
			check(string.format("%s: clear of %s (>= %d studs, nearest %s)", row.Name, label, threshold, worstId), worst >= threshold, worst)
		end
	end
	local altars, landmarks, pois, encounters, guards, rings, arenas = {}, {}, {}, {}, {}, {}, {}
	for id, a in Overworld.Altars do table.insert(altars, { Id = id, X = a.Placement.X, Z = a.Placement.Z }) end
	for id, l in Overworld.Landmarks do table.insert(landmarks, { Id = id, X = l.Position.X, Z = l.Position.Z }) end
	for _, p in Overworld.POIs do table.insert(pois, { Id = p.Id, X = p.Position.X, Z = p.Position.Z }) end
	for _, e in Overworld.EncounterSpots do
		table.insert(encounters, { Id = e.Spawn, X = e.Placement.X, Z = e.Placement.Z, Reach = e.Radius })
	end
	for id, m in Overworld.Minibosses do
		if id ~= site.Id then
			table.insert(guards, { Id = id, X = m.Placement.X, Z = m.Placement.Z, Reach = m.Radius })
			for _, crew in m.Crew or {} do
				table.insert(guards, { Id = crew.Spawn, X = crew.Placement.X, Z = crew.Placement.Z, Reach = crew.Radius })
			end
		end
	end
	local training = Overworld.Training
	table.insert(guards, { Id = training.Spawn, X = training.Placement.X, Z = training.Placement.Z, Reach = training.Radius })
	for id, r in Overworld.Rings do table.insert(rings, { Id = id, X = r.X, Z = r.Z, Reach = 27 }) end -- apothem 20 + band 7 (test_cutover)
	for id, ra in Overworld.ReservedArenas do
		table.insert(arenas, { Id = id, X = ra.Arena.Center.X, Z = ra.Arena.Center.Z, Reach = math.max(ra.Arena.Size.X, ra.Arena.Size.Z) / 2 })
	end
	for id, court in Overworld.Courts do
		table.insert(arenas, { Id = id, X = court.Arena.Center.X, Z = court.Arena.Center.Z, Reach = math.max(court.Arena.Size.X, court.Arena.Size.Z) / 2 })
	end
	nearest("every altar", 150, altars)
	nearest("every landmark", 250, landmarks)
	nearest("every POI", 100, pois)
	nearest("every ordinary encounter", 140, encounters)
	nearest("every other guard and crew (M1-03 and M1-04 included)", 160, guards)
	nearest("every PvP ring", 100, rings)
	nearest("every boss arena and court", 80, arenas)
	check("M1-03's and M1-04's camps are among the guards checked",
		Overworld.Minibosses.TollCaptain ~= nil and Overworld.Minibosses.GraveRobberCaptain ~= nil)

	-- Dressing: no placed piece (scaled radius) within 12 studs of a row.
	local dressing = {}
	for _, pl in Biome.plan("MountainAscent").Placements do
		local piece = Biome.Pieces[pl.Piece]
		if piece and pl.X and pl.Z then
			table.insert(dressing, { Id = pl.Id or pl.Piece, X = pl.X, Z = pl.Z, Reach = piece.Radius * pl.Scale })
		end
	end
	check("the Ashen Stair dressing plan is read", #dressing > 100, #dressing)
	nearest("every placed dressing piece", 12, dressing)

	local roadClearance = {}
	for _, road in Overworld.terrainData().Roads do
		for i = 1, #road.Points - 1 do
			local a, b = road.Points[i], road.Points[i + 1]
			local abx, abz = b[1] - a[1], b[2] - a[2]
			local len2 = abx * abx + abz * abz
			for _, row in rows do
				local t = if len2 > 0 then math.clamp(((row.X - a[1]) * abx + (row.Z - a[2]) * abz) / len2, 0, 1) else 0
				local d = dist(row.X, row.Z, a[1] + abx * t, a[2] + abz * t)
				roadClearance[row.Name] = math.min(roadClearance[row.Name] or math.huge, d)
			end
		end
	end
	local campClearance = math.min(roadClearance["toll box"], roadClearance[site.Spawn])
	check("the toll post and quartermaster keep 30 studs off a road centerline", campClearance >= 30, campClearance)
	for _, crew in site.Crew do
		local clearance = roadClearance[crew.Spawn]
		check(crew.Spawn .. ": keeps 20 studs off a road centerline", clearance >= 20, clearance)
	end

	-- The fighters do not start inside the toll box's stone base.
	for _, row in rows do
		if row.Name ~= "toll box" then
			local d = dist(row.X, row.Z, boxX, boxZ) - Post.Box.Radius - row.Reach
			check(row.Name .. ": the fight starts clear of the toll box's stone base (>= 2.5 studs)", d >= 2.5, d)
		end
	end
end

-------------------------------------------------------------------------------------------------
-- Existing foes are unchanged: no engine or cue file knows about this card, and no old row was touched
-------------------------------------------------------------------------------------------------
do
	local ai = read("src/server/Services/AIService.luau")
	check("AIService carries no deserter-specific code (the string is plain AI tuning on an existing moveset)",
		not has(ai, "Deserter") and not has(ai, "Quartermaster"))
	for _, path in { "src/client/Controllers/GameFeelController.luau", "src/client/Controllers/SanguineDispatch.luau",
		"src/shared/CombatSettings.luau", "src/simulation/CombatRules.luau", "src/simulation/WeaponSchema.luau" } do
		check(path .. " carries no deserter-specific code", not has(read(path), "Deserter") and not has(read(path), "Quartermaster"))
	end
end

-------------------------------------------------------------------------------------------------
-- 5. The post's props: budget (<= 250 parts, <= 4 sounds, <= 1 steady light), no Neon, no gore, room to fight
-------------------------------------------------------------------------------------------------
if Post then
	local props = Post.Props
	check("the post stays within 250 parts", #props <= Post.MaxParts and Post.MaxParts == 250, #props)
	check("the post stays within 4 sounds", #Post.Sounds <= Post.MaxSounds and Post.MaxSounds == 4, #Post.Sounds)
	local names: { [string]: any } = {}
	for _, row in props do names[row.Name] = row end
	local assetsSrc = read("src/shared/PresentationAssets.luau")
	for _, bed in Post.Sounds do
		check(bed.Name .. ": sound sits on a post part", names[bed.On] ~= nil)
		check(bed.Name .. ": sound is a project audio slot", has(assetsSrc, bed.Key .. ' = "rbxassetid://'))
		check(bed.Name .. ": quiet and short-reaching", bed.Volume <= 0.4 and bed.Reach <= 60)
	end
	local page, bottom, lid = names[Post.LedgerPart], names.TollBoxBottom, names.TollBoxLid
	check("the toll ledger rests inside the open toll box",
		page ~= nil and bottom ~= nil and lid ~= nil and page.At[2] > bottom.At[2]
		and math.abs(page.At[1] - bottom.At[1]) < bottom.Size[1] / 2
		and math.abs(page.At[3] - bottom.At[3]) < bottom.Size[3] / 2)
	check("the stray hinge coin sits in the toll box", names.HingeCoin ~= nil)
	check("the one steady light sits on a post part", names[Post.Light.On] ~= nil and Post.Light.Brightness > 0 and Post.Light.Brightness <= 1.5)

	local MATERIALS = { Slate = true, Rock = true, Wood = true, WoodPlanks = true, Metal = true, Fabric = true,
		Glass = true, SmoothPlastic = true, Basalt = true, Sandstone = true, Cobblestone = true }
	for i, row in props do
		local label = string.format("%s #%d", row.Name, i)
		check(label .. ": colour and material are known", Post.Colors[row.Color] ~= nil and MATERIALS[row.Material] == true, row.Material)
		check(label .. ": not Neon, nothing that glows by material", row.Material ~= "Neon" and row.Material ~= "ForceField")
		check(label .. ": shape is a block, cylinder or ball", row.Shape == nil or row.Shape == "Cylinder" or row.Shape == "Ball")
		check(label .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
		local gx = if row.Anchor then row.Anchor[1] else row.At[1]
		local gz = if row.Anchor then row.Anchor[2] else row.At[3]
		local wx, wz = Post.toWorld(gx, gz)
		check(label .. ": anchor sits on standable mountain ground (normal Y >= MinNormalY)",
			normalYAt(wx, wz) >= Post.MinNormalY, normalYAt(wx, wz))
		local lower = string.lower(row.Name)
		for _, word in { "bone", "skull", "skeleton", "corpse", "body", "blood", "gore", "flesh", "rib" } do
			check(label .. ": no gore (" .. word .. ")", not has(lower, word))
		end
	end

	-- Room to fight: no solid prop stands within a home's radius plus a body's width.
	for _, home in Post.Homes do
		for i, row in props do
			if row.Solid then
				local dx, dz = row.At[1] - home.At[1], row.At[3] - home.At[2]
				local half = math.sqrt(row.Size[1] ^ 2 + row.Size[3] ^ 2) / 2
				check(string.format("%s keeps clear of %s #%d", home.Spawn, row.Name, i),
					math.sqrt(dx * dx + dz * dz) - half >= home.Radius + 1.5, math.sqrt(dx * dx + dz * dz) - half)
			end
		end
	end
	-- Homes are far enough apart that the crew does not start inside one another.
	for i = 1, #Post.Homes do
		for j = i + 1, #Post.Homes do
			local a, b = Post.Homes[i], Post.Homes[j]
			check(a.Spawn .. " and " .. b.Spawn .. " stand apart (>= 8 studs)",
				math.sqrt((a.At[1] - b.At[1]) ^ 2 + (a.At[2] - b.At[2]) ^ 2) >= 8)
		end
	end
end

-------------------------------------------------------------------------------------------------
-- 5. The service: streaming with MountainAscent, nothing flashing, wired into WorldService & Rojo
-------------------------------------------------------------------------------------------------
local hasService = fs.isFile(servicePath)
check("StairDeserterPostService exists", hasService)
if hasService and Post then
	local service = read(servicePath)
	check("the post is one Atomic model", has(service, "m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic"))
	check("the post is raised near the Ashen Stair and taken down after",
		has(service, "if near <= Post.Activate then")
		and has(service, "if os.clock() - (idleSince :: number) >= Post.UnloadAfter then")
		and Post.Region == "MountainAscent")
	check("the post waits for the written ground under the quartermaster", has(service, 'map:GetAttribute("SiteReady_Spawn_" .. captain)'))
	check("the service uses modern task library and RaycastParams",
		has(service, "task.wait(") and has(service, "task.spawn(") and has(service, "RaycastParams.new()")
		and not has(service, "FindPartOnRay") and not has(service, "BodyVelocity") and not has(service, "BodyGyro"))
	check("the service makes nothing that flashes (no tweens, no Neon, no particles)",
		not has(service, "TweenService") and not has(service, "Neon") and not has(service, "ParticleEmitter")
		and not has(service, "Flicker") and not has(service, "math.random"))
	check("the ledger read goes through ReadFind with the quartermaster's flag",
		has(service, "worldApi.ReadFind(player.UserId, Post.Discovery, Post.Flag)"))
	check("a locked ledger refuses with a toast", has(service, 'action = "Refused", message = Post.Refusal'))
	check("the ledger shows only to its reader", has(service, 'local playerGui = player:FindFirstChildOfClass("PlayerGui")'))
end
local project = read("default.project.json")
check("default.project.json maps StairDeserterPost", has(project, '"StairDeserterPost": {\n            "$path": "src/shared/StairDeserterPost.luau"'))
check("default.project.json maps StairDeserterPostService",
	has(project, '"StairDeserterPostService": {\n            "$path": "src/server/Services/StairDeserterPostService.luau"'))
check("WorldService starts StairDeserterPostService and stops it on destroy (Bootstrap untouched)",
	has(world, 'FindFirstChild("StairDeserterPostService")') and has(world, "table.insert(disconnectors, service.Destroy)"))
check("Bootstrap.server.luau does not wire StairDeserterPostService",
	not has(read("src/server/Bootstrap.server.luau"), "StairDeserterPostService"))
check("the dressing keeps the quartermaster's and deserters' fighting ground clear",
	captain ~= nil and deserter ~= nil
	and require("../src/shared/SliceDressing").MobLeash.DeserterQuartermaster == captain.AI.LeashRange
	and require("../src/shared/SliceDressing").MobLeash.StairDeserter == deserter.AI.LeashRange)
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))

-------------------------------------------------------------------------------------------------
-- 4 & 5 (live service path). Real StairDeserterPostService: terrain raycast seating, Atomic model,
-- prompt, distance check, refusal toast, per-player card, walk-off, idle unload, and teardown.
-------------------------------------------------------------------------------------------------
if hasService and Post and site then
	local task = require("@lune/task")
	local I = roblox.Instance
	local map = I.new("Folder")
	map.Name = Overworld.Root
	local workspaceFolder = I.new("Folder")
	map.Parent = workspaceFolder
	local terrain = I.new("Folder")
	terrain.Name = "Terrain"
	local fired: { any } = {}
	local dialogue = { Name = "DialogueIntent", FireClient = function(_, player, payload) table.insert(fired, { player, payload }) end }
	local sharedRoot = { FindFirstChild = function(_, name) return if name == "Net" then { FindFirstChild = function() return dialogue end } else nil end }
	local players: { any } = {}
	local function newPlayer(userId: number, lx: number, lz: number)
		local character = I.new("Model")
		local root = I.new("Part")
		root.Name = "HumanoidRootPart"
		local x, z = Post.toWorld(lx, lz)
		root.Position = Vector3.new(x, Overworld.heightAt(x, z) + Post.FloorLift + 3, z)
		root.Parent = character
		local gui = I.new("PlayerGui")
		local player = { UserId = userId, Character = character, Parent = nil, Gui = gui,
			FindFirstChildOfClass = function(_, class) return if class == "PlayerGui" then gui else nil end }
		table.insert(players, player)
		return player, root
	end
	local pageRow
	for _, row in Post.Props do
		if row.Name == Post.LedgerPart then pageRow = row end
	end
	local reader, readerRoot = newPlayer(A, pageRow.At[1] - 2, pageRow.At[3] + 3)
	local helper = newPlayer(B, pageRow.At[1] + 2, pageRow.At[3] + 3)
	local stranger = newPlayer(3203, pageRow.At[1] - 30, pageRow.At[3] - 10)
	local PlayersStub = { GetPlayers = function() return players end, PlayerRemoving = { Connect = function() return { Disconnect = function() end } end } }
	for _, p in players do p.Parent = PlayersStub end

	local rayCount = 0
	local fakeClock = 100
	local results: { [number]: string } = { [A] = "Read", [B] = "Locked", [3203] = "Read" }
	local asked: { number } = {}
	local WorldStub = {
		ReadFind = function(userId, id, flag)
			table.insert(asked, userId)
			assert(id == Post.Discovery and flag == Post.Flag)
			local r = results[userId]
			if r == "Read" then results[userId] = "Known" end
			return r
		end,
		RegisterInteractable = function() return function() end end,
	}
	local services = {
		Players = PlayersStub,
		Workspace = {
			WaitForChild = function(_, name) return if name == Overworld.Root then map else nil end,
			FindFirstChildOfClass = function(_, class) return if class == "Terrain" then terrain else nil end,
			Raycast = function(_, origin, dir, params)
				rayCount += 1
				assert(dir.Y < 0 and params.FilterDescendantsInstances[1] == terrain)
				return { Instance = terrain, Position = Vector3.new(origin.X, Overworld.heightAt(origin.X, origin.Z) + 1.5, origin.Z),
					Normal = Vector3.new(0, 0.95, 0.31) }
			end,
		},
		ReplicatedStorage = { WaitForChild = function() return { Shared = {}, FindFirstChild = sharedRoot.FindFirstChild } end },
	}
	local env: any = setmetatable({
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { WaitForChild = function(_, name) return name end } },
		require = function(target)
			if target == "WorldService" then return WorldStub end
			return nil
		end,
		Instance = I, Vector3 = Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
		Enum = roblox.Enum, RaycastParams = roblox.RaycastParams, task = task,
		os = { clock = function() return fakeClock end },
		warn = function(...) print("warn", ...) end, pcall = pcall, tostring = tostring,
	}, { __index = _G })
	local source = read(servicePath)
	source = source:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld")
		:gsub("require%(Shared%.Shared%.StairDeserterPost%)", "__Post")
		:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap")
		:gsub("require%(Shared%.Shared%.PresentationAssets%)", "__Assets")
	env.__Overworld, env.__Post = Overworld, Post
	env.__InputMap = { applyPrompt = function() end }
	env.__Assets = { Audio = { VesperTorch = "rbxassetid://1", AshenStairWind = "rbxassetid://2" } }
	local Service = luau.load(source, { environment = env })()

	Service.Start(WorldStub)
	task.wait(0.1)
	check("the post stays down before SiteReady_Spawn_ is set", Service.Model() == nil)
	map:SetAttribute("SiteReady_Spawn_" .. site.Spawn, true)
	task.wait(0.6)
	local model = Service.Model()
	check("the service raises the post near the Ashen Stair once the ground is ready", model ~= nil and model.Parent == map)
	check("seating cast downward terrain rays with RaycastParams", rayCount >= 1, rayCount)
	local parts, sounds, prompts, lights = 0, 0, 0, 0
	local neonCount, emitterCount = 0, 0
	for _, d in model:GetDescendants() do
		if d.ClassName == "Part" then
			parts += 1
			if d.Material == roblox.Enum.Material.Neon then neonCount += 1 end
		elseif d.ClassName == "Sound" then sounds += 1
		elseif d.ClassName == "ProximityPrompt" then prompts += 1
		elseif d.ClassName == "PointLight" then lights += 1
		elseif d.ClassName == "ParticleEmitter" or d.ClassName == "Beam" then emitterCount += 1 end
	end
	check("the raised post holds every prop, every sound, one light and one prompt",
		parts == #Post.Props and sounds == #Post.Sounds and lights == 1 and prompts == 1,
		string.format("%d %d %d %d", parts, sounds, lights, prompts))
	check("built model contains zero Neon parts and zero particles or beams", neonCount == 0 and emitterCount == 0)
	check("the raised post streams atomically", model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic)
	local page = model:FindFirstChild(Post.LedgerPart)
	check("the toll ledger seats onto the terrain ray hit height",
		page ~= nil and math.abs(page.Position.Y - (Post.Frame.Y + 1.5 + pageRow.At[2])) < 0.05, page and page.Position.Y)

	check("a player out of reach reads nothing",
		Service.Read(stranger) == "TooFar" and #asked == 0 and stranger.Gui:FindFirstChild(Post.Discovery) == nil)
	check("a helper without the quartermaster's reward is refused",
		Service.Read(helper) == "Locked" and #fired == 1 and fired[1][1] == helper
		and fired[1][2].action == "Refused" and fired[1][2].message == Post.Refusal
		and helper.Gui:FindFirstChild(Post.Discovery) == nil)
	check("the reader who earned it reads the toll ledger", Service.Read(reader) == "Read")
	local gui = reader.Gui:FindFirstChild(Post.Discovery)
	check("the ledger opens in the reader's own PlayerGui only",
		gui ~= nil and gui.ClassName == "BillboardGui" and helper.Gui:FindFirstChild(Post.Discovery) == nil)
	check("the ledger sits over TollLedger inside the box", gui ~= nil and gui.Adornee == page and gui.ResetOnSpawn == false)
	local card = gui and gui:FindFirstChild("Card")
	local title = card and card:FindFirstChild("Title")
	local body = card and card:FindFirstChild("Lines")
	local limit = body and body:FindFirstChildOfClass("UITextSizeConstraint")
	check("the ledger shows the title and every tally line",
		title ~= nil and title.Text == Post.Ledger.Title and body ~= nil and body.Text == Post.ledgerText())
	check("the lines scale to fit, never below 14",
		body ~= nil and body.TextScaled == true and body.TextWrapped == true and limit ~= nil
		and limit.MinTextSize >= 14 and limit.MinTextSize == Post.Page.MinBody and limit.MaxTextSize == Post.Page.Body)
	check("the card is the layout's size",
		gui ~= nil and gui.Size.X.Offset == Post.Page.Width and gui.Size.Y.Offset == Post.Page.Height)
	local L = Post.Page
	local inner = L.Width - 2 * L.Pad
	local bodyHeight = L.Height - 2 * L.Pad - L.TitleHeight - L.Gap
	local function rows(size: number): number
		local perRow = math.floor(inner / (0.5 * size))
		local n = 0
		for _, line in Post.Ledger.Lines do n += math.ceil(#line / perRow) end
		return n
	end
	check("the ledger lines fit the card at full size", rows(L.Body) * 1.25 * L.Body <= bodyHeight, rows(L.Body) * 1.25 * L.Body)
	check("a second reading is known and shows the ledger again",
		Service.Read(reader) == "Known" and reader.Gui:FindFirstChild(Post.Discovery) ~= nil and #reader.Gui:GetChildren() == 1)

	-- Walking away closes the open card; leaving MountainAscent past UnloadAfter tears the model down.
	readerRoot.Position = readerRoot.Position + Vector3.new(0, 0, 40)
	task.wait(0.6)
	check("walking off closes the ledger card", reader.Gui:FindFirstChild(Post.Discovery) == nil)
	for _, p in players do
		p.Character.HumanoidRootPart.Position = Vector3.new(0, 50, 0)
	end
	task.wait(0.6)
	fakeClock += Post.UnloadAfter + 1
	task.wait(0.6)
	check("leaving the Ashen Stair unloads the post after UnloadAfter", Service.Model() == nil and model.Parent == nil)
	Service.Destroy()
	check("stopping the service keeps the post down", Service.Model() == nil)
end

local partCount = if Post then #Post.Props else 0
local soundCount = if Post then #Post.Sounds else 0

do -- Roblox culls a BillboardGui by the CAMERA's distance to its adornee, not the reader's. The camera trails the
	-- reader by its boom (CameraController BASE_OFFSET, up to MAX_DISTANCE), so the toll ledger page must stay drawn from the farthest
	-- spot where the server's sweep still keeps it open (Post.ReadDistance + PAGE_LEAVE) plus that boom. The note is closed by the
	-- time this runs, so the check evaluates the service's own MaxDistance line.
	local src = read("src/server/Services/StairDeserterPostService.luau")
	local cam = read("src/client/Controllers/CameraController.luau")
	local ox, oy = string.match(cam, "local BASE_OFFSET = Vector3%.new%(([%d%.]+), ([%d%.]+), [%d%.]+%)")
	local maxBoom = tonumber(string.match(cam, "local MIN_DISTANCE, MAX_DISTANCE = [%d%.]+, ([%d%.]+)"))
	local leave = tonumber(string.match(src, "local PAGE_LEAVE = ([%d%.]+)"))
	local boom = if ox and oy and maxBoom then math.sqrt(tonumber(ox) ^ 2 + tonumber(oy) ^ 2 + maxBoom ^ 2) else nil
	local need = if Post and boom and leave then Post.ReadDistance + leave + boom else nil
	local expr = string.match(src, "gui%.MaxDistance = ([^\r\n]+)")
	local okSet, set = pcall(function()
		return luau.load("return " .. (expr :: string), { environment = { math = math, Post = Post, PAGE_LEAVE = leave } })()
	end)
	local closes = has(src, "> Post.ReadDistance + PAGE_LEAVE then") and has(src, "os.clock() >= entry.Until")
	check("the toll ledger page is still drawn with the camera behind a reader at the walk-off edge, and the sweep closes it",
		Post ~= nil and need ~= nil and okSet and type(set) == "number" and set >= need and closes,
		string.format("MaxDistance %s, camera can be %s studs off", tostring(set), tostring(need)))
end

print(string.format("stair deserters: %d parts, %d sounds; %d passed, %d failed", partCount, soundCount, passed, failed))
if failed > 0 then
	process.exit(1)
end
