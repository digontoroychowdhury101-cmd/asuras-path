--!nonstrict
-- Lune regression for playtest findings #8 and #9 (batch 08): remembrance ownership is a token
-- object, every current sovereign has an authored weapon-or-spell choice at Gao, the retired Ash
-- Pagoda General id migrates to General Zhao's token, and transmutation is exactly-once through
-- the real ProfileStore transactions (defeat replay, competing recipes, release/rejoin).
-- Run from the project root: lune run tools/test_boss_rewards.luau
local fs = require("@lune/fs")
local Inventory = require("../src/simulation/ArsenalInventory")
local Catalog = require("../src/shared/ArsenalCatalog")
local Narrative = require("../src/shared/NarrativeCatalog")
local World = require("../src/shared/WorldDefinitions")
local Weapons = require("../src/simulation/WeaponSchema")
local Spells = require("../src/simulation/SpellSchema")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- 1. Content: six sovereigns, each with one weapon and one spell; the 12-weapon registry is intact.
check("weapon registry still 12", #Weapons.WeaponKeys == 12)
local bossCount = 0
for id in World.Bosses do
	bossCount += 1
	check("live boss is a sovereign: " .. id, table.find(Narrative.Sovereigns, id) ~= nil)
end
check("exactly six live bosses", bossCount == 6 and World.Bosses.AshPagodaGeneral == nil and World.FogGates.Gate_AshPagoda == nil)
for _, boss in Narrative.Sovereigns do
	local kinds = {}
	for _, r in Catalog.Recipes do if r.Boss == boss then kinds[r.Kind] = (kinds[r.Kind] or 0) + 1 end end
	check(boss .. " offers one weapon and one spell", kinds.Weapon == 1 and kinds.Spell == 1)
	check(boss .. " is in the forge order", table.find(Catalog.TokenOrder, boss) ~= nil)
	local price = Catalog.Prices[boss]
	check(boss .. " names what its remembrance cost in one short line", type(price) == "string" and #price > 0 and #price <= 48)
end
for id, r in Catalog.Recipes do
	check("recipe reward exists: " .. id, if r.Kind == "Weapon" then Weapons.Weapons[r.Reward] ~= nil else Spells.ById[r.Reward] ~= nil)
	check("recipe boss is current: " .. id, World.Bosses[r.Boss] ~= nil or r.Boss == "DemonicChimera")
	check("recipe has no obsolete boss: " .. id, r.Boss ~= "AshPagodaGeneral")
end
check("Shen's intentional double token kept", table.concat(Catalog.BossTokens.GrandmasterShen, ",") == "GrandmasterShen,DemonicChimera")
for _, boss in Catalog.TokenOrder do
	local price = Catalog.Prices[boss]
	check(boss .. "'s forge cards carry a price line of at most 48 characters", type(price) == "string" and #price > 0 and #price <= 48)
	check(boss .. "'s price line names the soul first", type(price) == "string" and string.find(price, " paid with ", 1, true) ~= nil)
	check(boss .. " has a forge name", type(Catalog.SoulNames[boss]) == "string" and #Catalog.SoulNames[boss] > 0)
end
check("General's rewards now General Zhao's", Catalog.Recipes.HeavenPiercingGuandao.Boss == "TwinSentinels" and Catalog.Recipes.Thunderfall.Boss == "TwinSentinels")
check("legacy alias declared", Catalog.LegacyBosses.AshPagodaGeneral == "TwinSentinels")
check("no Ash Pagoda wording left in descriptions", not string.find(Catalog.WeaponUses.HeavenPiercingGuandao, "Ash Pagoda", 1, true))

-- 2. Ownership is the token object; a boolean is not a token (finding #8).
local i = Inventory.defaults(); i.weapons = { Unarmed = true, Jian = true }
check("unearned recipe is locked", Inventory.recipeState(i, "BaizeTessen") == "Locked")
Inventory.award(i, "VenerableBaize")
check("token object counts as owned", Inventory.owns(i, "VenerableBaize") and Inventory.recipeState(i, "BaizeTessen") == "Ready")
check("old UI test would have failed", i.remembrances.VenerableBaize ~= true)
local fake = Inventory.defaults(); fake.weapons = { Unarmed = true }; fake.remembrances.SovereignWu = true
check("boolean flag is not ownership", not Inventory.owns(fake, "SovereignWu") and Inventory.recipeState(fake, "WuSpellStaff") == "Locked")
check("boolean flag fails validation", not Inventory.validate(fake))
i.weapons.WarFan = true
check("owned reward points to the other gift", Inventory.recipeState(i, "BaizeTessen") == "Owned" and Inventory.recipeState(i, "BaizeWindSlash") == "Ready")
check("forging an owned reward refused", select(2, Inventory.forge(i, "BaizeTessen")) == "Already owned")
check("other gift forges", Inventory.forge(i, "BaizeWindSlash") and i.spells.WindSlash and Inventory.recipeState(i, "BaizeTessen") == "Spent")

-- 3. Exactly-once through real store transactions, for every sovereign.
local data: { [string]: any } = {}
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local function open(owner: string, now: number) return Store.new(db, Profiles, { owner = owner, now = function() return now end, wait = function() end, attempts = 1, leaseSeconds = 180 }) end
local store = open("rewards-a", 1000)
assert(store:Load(77))
for _, boss in Narrative.Sovereigns do
	check(boss .. " defeat commits", store:RecordBossDefeat(77, boss, World.Bosses[boss].Essence))
	local essence = store:Souls(77).essence
	local weapon, spell
	for id, r in Catalog.Recipes do if r.Boss == boss then if r.Kind == "Weapon" then weapon = id else spell = id end end end
	check(boss .. " forge commits", store:Transaction(77, function(p) assert(Inventory.forge(p.souls.inventory, spell)) end))
	check(boss .. " competing recipe rejected", not store:Transaction(77, function(p) assert(Inventory.forge(p.souls.inventory, weapon)) end))
	check(boss .. " replayed defeat grants nothing", store:RecordBossDefeat(77, boss, World.Bosses[boss].Essence) and store:Souls(77).essence == essence)
	local inv = store:Souls(77).inventory
	check(boss .. " still spent after replay", Inventory.recipeState(inv, weapon) == "Spent" and not Inventory.forge(Store.Copy(inv), weapon))
	check(boss .. " spell granted once", inv.spells[Catalog.Recipes[spell].Reward] == true)
end
check("Chimera token from Shen still forgeable", Inventory.recipeState(store:Souls(77).inventory, "CalamityBoneCleaver") == "Ready")
check("store validates", Store.ValidateSouls(store:Souls(77)))
assert(store:Release(77))
local rejoined = open("rewards-b", 2000)
local back = assert(rejoined:Load(77)).souls.inventory
for _, boss in Narrative.Sovereigns do check(boss .. " spent survives rejoin", back.spentRemembrances[boss] == true and Inventory.owns(back, boss)) end
assert(rejoined:Release(77))

-- 4. Retired Ash Pagoda General: old tokens, spent flags and defeat records migrate.
local function legacy(id: number, spent: boolean)
	local s = open("legacy-seed", 3000); assert(s:Load(id)); assert(s:Release(id))
	local souls = data["Player_" .. id].profile.souls
	souls.inventory.remembrances.AshPagodaGeneral = { Id = "BossRemembrance_AshPagodaGeneral", Kind = "BossRemembrance", Boss = "AshPagodaGeneral" }
	if spent then souls.inventory.spentRemembrances.AshPagodaGeneral = true; souls.inventory.weapons.HeavenPiercingGuandao = true end
	souls.world.bosses.AshPagodaGeneral = true
	check("seeded legacy record is accepted as stored data", Inventory.validate(souls.inventory))
	local loaded = open("legacy-load", 4000)
	local p = loaded:Load(id)
	return loaded, p
end
local l1, p1 = legacy(501, true)
check("legacy profile loads", p1 ~= nil)
local inv1 = p1.souls.inventory
check("legacy token re-keyed to General Zhao", Inventory.owns(inv1, "TwinSentinels") and inv1.remembrances.AshPagodaGeneral == nil)
check("legacy spent flag keeps the right consumed", inv1.spentRemembrances.TwinSentinels == true and Inventory.recipeState(inv1, "Thunderfall") == "Spent")
check("legacy forged weapon kept", inv1.weapons.HeavenPiercingGuandao == true)
check("later Twins victory cannot renew", l1:RecordBossDefeat(501, "TwinSentinels", 4000) and l1:Souls(501).inventory.spentRemembrances.TwinSentinels == true)
check("migrated record validates", Store.ValidateSouls(l1:Souls(501)))
local l2, p2 = legacy(502, false)
check("unspent legacy token forges exactly once", Inventory.recipeState(p2.souls.inventory, "HeavenPiercingGuandao") == "Ready"
	and l2:Transaction(502, function(p) assert(Inventory.forge(p.souls.inventory, "HeavenPiercingGuandao")) end)
	and not l2:Transaction(502, function(p) assert(Inventory.forge(p.souls.inventory, "Thunderfall")) end))
local onlyDefeat = Inventory.defaults(); Inventory.award(onlyDefeat, "AshPagodaGeneral")
check("legacy defeat record awards the canonical token", Inventory.owns(onlyDefeat, "TwinSentinels") and onlyDefeat.remembrances.AshPagodaGeneral == nil)

-- 5. UI uses the shared rule.
local tabs = fs.readFile("src/client/Controllers/ArsenalTabs.luau")
check("forge tab reads recipeState", string.find(tabs, "Inventory.recipeState(inv, id)", 1, true) ~= nil)
check("forge cards take the soul's name from SoulNames", string.find(tabs, "Catalog.SoulNames[boss]", 1, true) ~= nil)
check("a price line waits for its remembrance", string.find(tabs, 'if price and state ~= "Locked" then', 1, true) ~= nil)
check("no boolean token comparison", not string.find(tabs, "remembrances%[.-%] == true"))
local _, lines = string.gsub(tabs, "\n", "")
check("ArsenalTabs strict and under 150 lines", string.sub(tabs, 1, 9) == "--!strict" and lines < 150)

print(string.format("boss rewards: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss rewards regression failed") end

-- 6. Expansion M4-04 (Twin Sentinels, audit rank 4, decision D9): the clear's rewards in both kill orders, a wipe after
-- Zhao falls and a later clear, a double fall, two players, Iron Oath's gate, a migrated profile with the legacy alias and
-- a spent token, and the Salt Caravan cache. Appended; every line above is unchanged. Offline and end to end: the real
-- BossDuo, BossTactics, BossAttackService, BossMotion, BossHazards and EncounterHandoff; AIService's spawn, party scale,
-- KO, GetAgent and ledger code; WorldService's commit queue, flush, player death, gates, endFight, onEvent and
-- onBossDefeated (all cut from source); and the real ProfileStore on an in-memory DataStore. Numbers as the code has them
-- (BossRoster: Essence = hp x 4 = 4000; ProfileStore.RecordBossDefeat: 8 ore, 4 shards, 2 cores, one gem by count;
-- WorldService.onEvent: 250 mastery and 1 ore for the killer of a Twin whose agent pays Essence, which is Zhao only).
do
	local luau = require("@lune/luau")
	local roblox = require("@lune/roblox")
	local Combat = require("../src/simulation/CombatRules")
	local PartyScaling = require("../src/shared/PartyScaling")
	local DamageShare = require("../src/shared/DamageShare")
	local BossRules = require("../src/shared/BossEncounterRules")
	local LakeRules = require("../src/shared/ShenLakeRules")
	local HandoffRules = require("../src/shared/BossHandoff")
	local Types = require("../src/shared/BossTypes")
	local Bodies = require("../src/shared/BossBodies")
	local Progression = require("../src/shared/ProgressionRules")
	local Recovery = require("../src/server/RecoveryRules")
	local Armor = require("../src/shared/ArmorRules")
	local Overworld = require("../src/shared/Overworld")
	local V3, CF = roblox.Vector3, roblox.CFrame

	local ok4, bad4 = 0, 0
	local function check(name: string, condition: any)
		if condition then ok4 += 1 else bad4 += 1; print("FAIL M4-04 " .. name) end
	end
	local function cut(source: string, from: string, to: string): string
		local a = string.find(source, from, 1, true)
		local b = a and string.find(source, to, a + #from, true)
		assert(a and b, "slice not found: " .. from)
		return string.sub(source, a, b - 1)
	end

	-- Engine fakes (as tools/test_twins_orders.luau) ---------------------------------------------------------------
	local now = 100
	local actors, cues, warnings = {}, {}, {}
	local nextEnemy = -100
	local function model(name: string)
		local m = { Name = name, Parent = true, Attributes = {} }
		function m:SetAttribute(k, v) self.Attributes[k] = v end
		function m:GetAttribute(k) return self.Attributes[k] end
		function m:GetScale() return self.Attributes.__scale or 1 end
		return m
	end
	local function body(id: number, kind: string, name: string, weapon: string?, position)
		local root = { Position = position, CFrame = CF.new(position.X, position.Y, position.Z), Anchored = false,
			AssemblyLinearVelocity = V3.zero, Size = V3.new(2, 2, 1) }
		local m = model(name)
		function m:PivotTo(cf) root.Position, root.CFrame = cf.Position, cf end
		local e = { Id = id, Kind = kind, Model = m, Root = root, Fighter = Combat.new(id, weapon or "Jian", now), Respawning = false,
			Humanoid = { HipHeight = 2, MoveTo = function() end } }
		actors[id] = e
		return e
	end
	local Characters = {}
	function Characters.GetEntity(id) return actors[id] end
	function Characters.GetFighter(id) return actors[id] and actors[id].Fighter end
	function Characters.Entities() return actors end
	function Characters.Now() return now end
	function Characters.StopMoving() end
	function Characters.SetGuard() end
	function Characters.Face() end
	function Characters.Teleport(id, cf) local e = actors[id]; if e then e.Root.Position = cf.Position end end
	function Characters.Cue(kind, id, data) table.insert(cues, { Kind = kind, Id = id, Data = data }) end
	function Characters.ApplyBossAttack(id, target, damage, posture, kind)
		return Combat.applyBossAttack(actors[id].Fighter, actors[target].Fighter, now, damage, posture, kind, true, {})
	end
	function Characters.ApplyArea(id, target, damage, posture, unblockable)
		return Combat.applyArea(actors[id].Fighter, actors[target].Fighter, now, damage, posture, unblockable, true, {})
	end
	function Characters.RestoreFighter(id)
		local e = actors[id]
		if not e or e.Fighter.State == "KO" then return end
		Combat.restore(e.Fighter, now, true)
		e.Fighter.State, e.Fighter.StateStart, e.Fighter.StateEnd = "Idle", now, math.huge
	end
	function Characters.Cinematic(id, duration) local e = actors[id]; if e then Combat.cinematic(e.Fighter, now, duration) end end
	function Characters.ForceWeapon(id, weapon) Combat.forceWeapon(actors[id].Fighter, weapon) end
	function Characters.ApplyStats(id, stats, refill) Combat.applyStats(actors[id].Fighter, stats, refill) end
	function Characters.Tint() end
	function Characters.IsInDuel() return false end
	function Characters.RefreshProgression() end
	function Characters.SpawnEnemy(spec)
		nextEnemy -= 1
		local e = body(nextEnemy, "Enemy", spec.Name, spec.Weapon, spec.CFrame.Position)
		Combat.applyStats(e.Fighter, spec.Stats, true)
		e.Definition = spec.Definition
		return nextEnemy
	end
	Characters.Removed = {}
	function Characters.SetMotionLimits() end
	function Characters.DespawnEnemy(id)
		local e = actors[id]
		if not e then return end
		e.Model.Parent = nil
		actors[id] = nil
		for _, listener in Characters.Removed do listener(id, "Enemy") end
	end
	local function warned(...) table.insert(warnings, table.concat({ ... }, " ")) end

	-- The real boss modules -------------------------------------------------------------------------------------------
	local Services = { CharacterService = Characters }
	local Replicated = { AsurasPath = {
		Shared = { WorldDefinitions = World, BossTypes = Types, BossEncounterRules = BossRules, BossHandoff = HandoffRules, BossBodies = Bodies,
			NarrativeCatalog = require("../src/shared/NarrativeCatalog") }, -- BossDuo: the oath on the enrage banner
		Simulation = { CombatRules = Combat, WeaponSchema = Weapons } } }
	function Replicated:WaitForChild(name) return self[name] end
	local engineServices = { ReplicatedStorage = Replicated, Players = { GetPlayers = function() return {} end },
		Workspace = { Blockcast = function() return nil end, Raycast = function() return nil end } }
	local game = { GetService = function(_, name) return engineServices[name] end }
	local function loadService(name: string)
		local env = { script = { Parent = Services }, game = game, require = function(m) return m end, Vector3 = V3, CFrame = CF,
			RaycastParams = { new = function() return {} end }, Enum = { RaycastFilterType = { Exclude = "Exclude" } }, warn = warned }
		local path = "src/server/Services/" .. name .. ".luau"
		local m = luau.load(fs.readFile(path), { debugName = path, environment = env })()
		Services[name] = m
		return m
	end
	loadService("BossMotion")
	loadService("BossHazards")
	local Handoff = loadService("EncounterHandoff")
	local Attacks = loadService("BossAttackService")
	local Tactics = loadService("BossTactics")
	local Duo = loadService("BossDuo")

	-- AIService: the slices test_twins_orders uses, plus GetAgent, Earned and BossLedger.
	local agents, bossSpawns, bossAgents, bossLedgers, bossListeners = {}, {}, {}, {}, {}
	local AIService = {}
	do
		local source = fs.readFile("src/server/Services/AIService.luau")
		local chunk = table.concat({
			cut(source, "-- A miniboss (a mob with a Reward) has a fight theme.", "local function setMode("), -- the theme cues onEvent and onRemoved call
			cut(source, "local function applyPhase(", "local function beginTransition("),
			cut(source, "local function updatePartyScale(", "local function update("),
			cut(source, "local function newAgent(", "-- Spawning"),
			cut(source, "local function spawnBoss(", "-- True while any agent"),
			cut(source, "function AIService.GetAgent(", "function AIService.GetMode("),
			cut(source, "local function onEvent(", "local function onAdded("),
		}, "\n") .. "\nreturn { onEvent = onEvent, onRemoved = onRemoved }"
		local env = {
			AIService = AIService, agents = agents, bossSpawns = bossSpawns, bossAgents = bossAgents, bossLedgers = bossLedgers,
			bossListeners = bossListeners, noises = {}, sheltered = {}, spawnAgents = {},
			Characters = Characters, World = World, PartyScaling = PartyScaling, DamageShare = DamageShare, BossAttacks = Attacks,
			BossTactics = Tactics, BossDuo = Duo, Handoff = Handoff, HandoffRules = HandoffRules, Arrival = require("../src/shared/SkarnArrival"), arrivalSeen = {}, Bodies = Bodies, BossRules = BossRules,
			GuardRoster = {}, SCALE_INTERVAL = 0.25, scalingMembers = function() return {} end,
			BossAppearance = { apply = function() end, phase = function(m, set) m:SetAttribute("AsuraAnimationSet", set) end },
			Random = { new = function() return { NextNumber = function() return 0.5 end, NextInteger = function(_, a) return a end } end },
			CFrame = CF, Vector3 = V3, warn = warned,
			workspace = { GetAttribute = function() return nil end }, -- no switch is on (AsuraSkarnStorm)
			toCFrame = function(p) return CF.new(p.X, p.Y, p.Z) * CF.Angles(0, math.rad(p.Yaw or 0), 0) end,
			setMode = function(agent, mode, t) agent.Mode, agent.ModeSince = mode, t end,
			isTargetable = function() return true end, clearThreat = function() end,
		}
		local api = luau.load(chunk, { debugName = "AIService slices (M4-04)", environment = env })()
		AIService.onEvent = api.onEvent
		table.insert(Characters.Removed, api.onRemoved)
	end

	-- The real ProfileStore on an in-memory DataStore: fresh profiles, as a new player's are made.
	local data4: { [string]: any } = {}
	local db4 = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
		local updated = fn(Store.Copy(data4[key])); if updated then data4[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local function open4(owner: string)
		return Store.new(db4, Profiles, { owner = owner, now = function() return 9000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	end
	local store4 = open4("m4-04")

	-- WorldService: commit queue, flush, player death, the gates (lakeGate .. Event wiring), onEvent and onBossDefeated.
	local court = World.CourtGates.Gate_TwinSentinels
	local boss = World.Bosses.TwinSentinels
	local sessions, fights, sealed = {}, {}, {}
	local W
	do
		local source = fs.readFile("src/server/Services/WorldService.luau")
		local chunk = cut(source, "local function flushPending(", "-- Server-validated discovery") .. "\n"
			.. cut(source, "local function flush(", "-- Blocking flush used") .. "\n"
			.. cut(source, "local function onPlayerDeath(", "-- Altars, elixirs, progression") .. "\n"
			.. cut(source, "local function lakeGate", "-- Event wiring") .. "\n"
			.. cut(source, "local function onEvent(", "local function onPlayerAdded(")
			.. "\nreturn { traverseGate = traverseGate, updateGates = updateGates, endFight = endFight, flush = flush,"
			.. " onEvent = onEvent, onBossDefeated = onBossDefeated }"
		local env = {
			World = World, BossRules = BossRules, LakeRules = LakeRules, Characters = Characters, AI = AIService,
			PreStream = {}, -- a death asks for the ground at the shrine (Overworld.GroundFirst: off here)
			Overworld = require("../src/shared/Overworld"), -- updateGates reads Overworld.Courts for an open court's rim fall
			BossArenas = { ready = function() return true end, loot = function() end, still = function() end },
			EncounterHandoff = Handoff, Progression = Progression, Recovery = Recovery,
			Workspace = { SetAttribute = function() end, GetServerTimeNow = function() return now end },
			sessions = sessions, fights = fights, relicPrompts = {}, connections = {}, hasTelemetry = false, Telemetry = {},
			lake = { State = "Dormant", Since = 0, Summoners = {} }, LAKE_RELIC_DISTANCE = 14, running = true, lift = nil,
			BUSY_RETRIES = 3, MAX_SAFE_INTEGER = 9007199254740991, ALTAR_SHELTER = 4, Settings = { Respawn = { PlayerDelay = 0 } },
			Vector3 = V3, os = { clock = function() return now end }, warn = warned,
			task = { spawn = function(fn, ...) fn(...) end, wait = function() end, delay = function() end },
			setGate = function(id, v) sealed[id] = v end,
			toCFrame = function(p) return CF.new(p.X, p.Y, p.Z) end,
			inBounds = function(b, p) return World.contains(b, p.X, p.Y, p.Z) end,
			entityPosition = function(id) return actors[id] and actors[id].Root.Position end,
			session = function(id) return sessions[id] end,
			publish = function() end, destroyStain = function() end, placeStain = function() end, grantMinibossReward = function() end,
			engine = function() return store4 end,
			souls = function(id) return store4:Souls(id) end,
		}
		W = luau.load(chunk, { debugName = "WorldService rewards (M4-04)", environment = env })()
		table.insert(bossListeners, W.onBossDefeated)
	end

	-- Scenario helpers --------------------------------------------------------------------------------------------------
	local function at(p, dx: number?, dz: number?) return V3.new(p.X + (dx or 0), p.Y, p.Z + (dz or 0)) end
	-- A fresh profile, as a new player's, that has beaten Shen (the court's condition) through the same store call.
	local function join(id: number, position)
		assert(store4:Load(id))
		assert(store4:RecordBossDefeat(id, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence))
		local record = store4:Souls(id)
		local e = body(id, "Player", "Player" .. id, "Jian", position or at(court.Outside))
		local attributes = {}
		e.Player = { UserId = id, Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end }
		sessions[id] = { UserId = id, Player = e.Player, Elixirs = record.inventory.elixirs.charges, MaxElixirs = record.inventory.elixirs.max,
			Potency = record.inventory.elixirs.potency, ElixirsDirty = false, Unbanked = 0, PendingMastery = {}, PendingOre = 0,
			ActiveAltar = record.world.activeAltar, Altars = table.clone(record.world.altars), Bosses = table.clone(record.world.bosses), Unpaid = table.clone(record.world.unpaidBosses),
			Minibosses = {}, Discoveries = {}, Region = nil, Fight = nil, Stain = nil, StainDeath = 0, Leaving = false, Queue = {},
			Processing = false, LastFlush = now, Life = 1, DeathLife = 0 }
		return e
	end
	local function reset()
		if AIService.IsBossPresent(boss.Id) then AIService.DespawnBoss(boss.Id) end
		for id in table.clone(actors) do if id > 0 then actors[id] = nil end end
		table.clear(sessions); table.clear(fights); table.clear(sealed); table.clear(cues)
		now += 30
	end
	local function twins(): (any, any)
		local members = Duo.members(boss.Id)
		return actors[members[1]], actors[members[2]]
	end
	local function enter(id: number): (boolean, string)
		actors[id].Root.Position = at(court.Outside)
		return W.traverseGate(id, court)
	end
	local function hit(source: number, target: number, value: number)
		AIService.onEvent({ Kind = "Hit", Source = source, Target = target, Value = value }, nil)
	end
	-- Both subscribers see a KO, as on the live server (CharacterService.Subscribe); `worldFirst` swaps their order.
	local function ko(id: number, source: number, worldFirst: boolean?)
		local e = actors[id]
		e.Fighter.State, e.Fighter.ActiveHP, e.Fighter.PendingKO = "KO", 0, false
		local event = { Kind = "KO", Source = source, Target = id, Value = 0 }
		if worldFirst then W.onEvent(event, nil); AIService.onEvent(event, nil) else AIService.onEvent(event, nil); W.onEvent(event, nil) end
	end
	local function count(kind: string): number
		local n = 0
		for _, c in cues do if c.Kind == kind then n += 1 end end
		return n
	end
	-- The periodic flush (WorldService every FLUSH_INTERVAL, and on leave) banks what is pending.
	local function settle(id: number) local s = sessions[id]; if s and (s.PendingOre > 0 or s.Unbanked > 0 or s.ElixirsDirty) then W.flush(s) end end
	local function snap(id: number)
		local p = store4:Get(id)
		local m = p.inventory.Materials
		-- Essence counts what is held plus the recoverable bloodstain: a death drops held Essence there (RecordDeath), it pays no reward.
		local stain = p.souls.world.bloodstain
		return { Essence = p.souls.essence + (if stain then stain.essence else 0), Held = p.souls.essence, Qi = p.qiEssence, Ore = m.SpiritIronOre or 0, Shard = m.StarfallShard or 0, Core = m.DragoniteCore or 0,
			Fire = m.CrimsonFireGem or 0, Lightning = m.CelestialLightningGem or 0, Void = m.AbyssalVoidGem or 0,
			Mastery = p.weaponMastery.Jian or 0, Flag = p.souls.world.bosses.TwinSentinels == true, Defeated = p.defeatedBosses.TwinSentinels == true,
			Token = Inventory.owns(p.souls.inventory, "TwinSentinels"), Spent = p.souls.inventory.spentRemembrances.TwinSentinels == true,
			Sovereigns = (function() local n = 0 for _, b in Narrative.Sovereigns do if p.defeatedBosses[b] then n += 1 end end return n end)() }
	end
	-- What a profile gained between two snapshots, against an expectation (fields left out must not move).
	local function gained(a, b, expect): (boolean, string)
		for _, k in { "Essence", "Ore", "Shard", "Core", "Fire", "Lightning", "Void", "Mastery", "Sovereigns" } do
			local want = expect[k] or 0
			if b[k] - a[k] ~= want then return false, string.format("%s moved %d, expected %d", k, b[k] - a[k], want) end
		end
		return true, ""
	end
	local function paid(name: string, a, b, expect) local good, why = gained(a, b, expect); check(name .. (if good then "" else " (" .. why .. ")"), good) end
	-- The first Twins clear after Shen: 4,000 Essence, the boss materials with the second gem (count 1), one sovereign.
	local CLEAR = { Essence = 4000, Ore = 8, Shard = 4, Core = 2, Lightning = 1, Sovereigns = 1 }
	local CLEAR_AND_KILL = { Essence = 4000, Ore = 9, Shard = 4, Core = 2, Lightning = 1, Mastery = 250, Sovereigns = 1 }
	local KILL = { Ore = 1, Mastery = 250 }

	-- 6a. The numbers the clear is built from, as the code has them today.
	check("the Twins' clear is worth 4,000 Essence (BossRoster hp 1000 x 4)", boss.Essence == 4000 and boss.Phases[1].Stats.MaxHP == 1000)
	check("the pair is one boss id with the Bulwark as partner", boss.Partner ~= nil and boss.Partner.Name == "The Horned Bulwark" and World.Bosses.IronBull == nil
		and World.Bosses.GeneralZhao == nil)
	check("the pair carries one remembrance, not Shen's double", Catalog.BossTokens.TwinSentinels == nil)
	check("the Twins are one of the six sovereigns", table.find(Narrative.Sovereigns, "TwinSentinels") ~= nil)
	check("the legacy alias still points at the pair", Catalog.LegacyBosses.AshPagodaGeneral == "TwinSentinels" and Inventory.canonical("AshPagodaGeneral") == "TwinSentinels")

	-- 6b. Zhao first, then Ox first: each fresh profile is paid the clear once, plus Zhao's kill credit once.
	local orders = { { Name = "Zhao first", Id = 801, ZhaoFirst = true, WorldFirst = false }, { Name = "Ox first", Id = 802, ZhaoFirst = false, WorldFirst = false },
		{ Name = "Zhao first, world reads the KO first", Id = 803, ZhaoFirst = true, WorldFirst = true },
		{ Name = "Ox first, world reads the KO first", Id = 804, ZhaoFirst = false, WorldFirst = true } }
	for _, o in orders do
		reset()
		join(o.Id)
		local before = snap(o.Id)
		check(o.Name .. ": a fresh profile has no Twins flag, token or Iron Oath", not before.Flag and not before.Token and not before.Spent
			and Armor.acquireRefusal(store4:Get(o.Id), "IronOath") == Armor.Sets.IronOath.Requirement)
		local entered, why = enter(o.Id)
		check(o.Name .. ": the court opens for the Shen victor", entered and why == "FogTraversed")
		local zhao, ox = twins()
		hit(o.Id, zhao.Id, 300); hit(o.Id, ox.Id, 300)
		local first, second = if o.ZhaoFirst then zhao else ox, if o.ZhaoFirst then ox else zhao
		ko(first.Id, o.Id, o.WorldFirst)
		local mid = snap(o.Id)
		check(o.Name .. ": the first fall pays no clear", fights[court.Id] ~= nil and count("BossDefeated") == 0 and not mid.Flag and not mid.Token
			and mid.Essence == before.Essence)
		check(o.Name .. ": the first fall swears one oath", count("BossEnrage") == 1)
		local s = sessions[o.Id]
		check(o.Name .. ": the first fall's kill credit is " .. (if o.ZhaoFirst then "Zhao's 250 mastery and one ore" else "nothing (the Ox pays no Essence)"),
			if o.ZhaoFirst then s.PendingMastery.Jian == 250 and s.PendingOre == 1 else next(s.PendingMastery) == nil and s.PendingOre == 0)
		ko(second.Id, o.Id, o.WorldFirst)
		settle(o.Id)
		local after = snap(o.Id)
		paid(o.Name .. ": the clear pays one sovereign, 4,000 Essence, the boss materials and Zhao's kill credit once", before, after, CLEAR_AND_KILL)
		check(o.Name .. ": one remembrance, unspent, and the pair's flag in both records", after.Token and not after.Spent and after.Flag and after.Defeated)
		check(o.Name .. ": the fight completes once", fights[court.Id] == nil and count("BossDefeated") == 1 and count("BossReset") == 0)
		-- Repeated KO and victory events, a replayed defeat record and a second gate attempt pay nothing more.
		ko(second.Id, o.Id, o.WorldFirst); ko(first.Id, o.Id, o.WorldFirst)
		W.onBossDefeated(boss.Id, second.Id)
		settle(o.Id)
		assert(store4:RecordBossDefeat(o.Id, boss.Id, boss.Essence))
		local again = snap(o.Id)
		check(o.Name .. ": no victory event or replayed record pays the clear twice", again.Essence == after.Essence and again.Shard == after.Shard
			and again.Core == after.Core and again.Lightning == after.Lightning and again.Sovereigns == after.Sovereigns and count("BossDefeated") == 1)
		check(o.Name .. ": the victor cannot open the court again", select(2, enter(o.Id)) == "BossFelled")
		check(o.Name .. ": no listener or commit failed", #warnings == 0)
		assert(store4:Release(o.Id))
	end
	-- 6c. A repeated KO event for the same Zhao body: the live server emits one KO per body (CombatRules), and this records
	-- what WorldService.onEvent does if a second arrives. Reported, not judged: see the card's evidence.
	do
		reset()
		join(805)
		enter(805)
		local zhao, ox = twins()
		hit(805, zhao.Id, 300)
		ko(zhao.Id, 805)
		local once = sessions[805].PendingMastery.Jian
		ko(zhao.Id, 805)
		print(string.format("INFO M4-04 a repeated KO event for one Zhao body queues mastery %d -> %d (kill credit is per KO event)",
			once, sessions[805].PendingMastery.Jian))
		ko(ox.Id, 805)
		settle(805)
		assert(store4:Release(805))
	end

	-- 6d. A wipe after Zhao falls pays his mastery and ore, as today; a later clear still pays the clear once.
	reset()
	join(811)
	local start = snap(811)
	enter(811)
	local zhao, ox = twins()
	hit(811, zhao.Id, 300); hit(811, ox.Id, 300)
	ko(zhao.Id, 811)
	check("wipe: Zhao's fall queues 250 mastery and one ore", sessions[811].PendingMastery.Jian == 250 and sessions[811].PendingOre == 1)
	-- The Ox kills the player: the death goes through WorldService.onEvent (onPlayerDeath), then the gate sweep ends the fight.
	actors[811].Fighter.State, actors[811].Fighter.ActiveHP = "KO", 0
	W.onEvent({ Kind = "KO", Source = ox.Id, Target = 811, Value = 0 }, nil)
	W.updateGates()
	check("wipe: the fight resets unrewarded", fights[court.Id] == nil and count("BossReset") == 1 and count("BossDefeated") == 0
		and not AIService.IsBossPresent(boss.Id))
	local resetCue; for _, c in cues do if c.Kind == "BossReset" then resetCue = c end end
	check("wipe: the reset cue says it was a wipe, so his victory line may play", resetCue ~= nil and resetCue.Data.wipe == true)
	check("wipe: the death keeps the kill credit pending", sessions[811].PendingMastery.Jian == 250 and sessions[811].PendingOre == 1)
	check("wipe: the death drops held Essence into a bloodstain, as any death does", store4:Souls(811).essence == 0
		and store4:Souls(811).world.bloodstain ~= nil and store4:Souls(811).world.bloodstain.essence == start.Held)
	settle(811)
	local wiped = snap(811)
	paid("wipe after Zhao falls: his mastery and ore are paid, and no clear", start, wiped, KILL)
	check("wipe: no flag, token or Iron Oath gate opens", not wiped.Flag and not wiped.Defeated and not wiped.Token
		and Armor.acquireRefusal(store4:Get(811), "IronOath") == Armor.Sets.IronOath.Requirement)
	-- The same player respawns and clears it, Ox first this time.
	sessions[811].Life += 1
	actors[811].Fighter = Combat.new(811, "Jian", now)
	now += 5
	local retried, retryWhy = enter(811)
	check("wipe: the same player re-enters", retried and retryWhy == "FogTraversed")
	zhao, ox = twins()
	hit(811, zhao.Id, 300); hit(811, ox.Id, 300)
	ko(ox.Id, 811); ko(zhao.Id, 811)
	settle(811)
	local cleared = snap(811)
	paid("wipe then clear: the clear is paid once, with the second Zhao kill's credit", wiped, cleared, CLEAR_AND_KILL)
	check("wipe then clear: one remembrance and the pair's flag", cleared.Token and cleared.Flag and cleared.Defeated and not cleared.Spent)
	paid("wipe then clear: in all, one clear and two Zhao kills", start, cleared,
		{ Essence = 4000, Ore = 10, Shard = 4, Core = 2, Lightning = 1, Mastery = 500, Sovereigns = 1 })
	check("wipe then clear: no listener or commit failed", #warnings == 0)
	assert(store4:Release(811))
	-- A wipe after the Ox falls pays nothing: his agent pays no Essence (AIService partner Essence 0).
	reset()
	join(812)
	start = snap(812)
	enter(812)
	zhao, ox = twins()
	hit(812, zhao.Id, 300); hit(812, ox.Id, 300)
	ko(ox.Id, 812)
	actors[812].Fighter.State, actors[812].Fighter.ActiveHP = "KO", 0
	W.onEvent({ Kind = "KO", Source = zhao.Id, Target = 812, Value = 0 }, nil)
	W.updateGates()
	settle(812)
	paid("wipe after the Ox falls: nothing is paid", start, snap(812), {})
	assert(store4:Release(812))

	-- 6e. A double fall (both down before either KO is read) completes once and pays the clear once.
	reset()
	join(821)
	start = snap(821)
	enter(821)
	zhao, ox = twins()
	hit(821, zhao.Id, 300); hit(821, ox.Id, 300)
	zhao.Fighter.State, zhao.Fighter.ActiveHP = "KO", 0
	ox.Fighter.State, ox.Fighter.ActiveHP = "KO", 0
	ko(zhao.Id, 821); ko(ox.Id, 821)
	settle(821)
	check("double fall: no oath, one completion", count("BossEnrage") == 0 and count("BossDefeated") == 1 and fights[court.Id] == nil)
	paid("double fall: the clear and Zhao's kill credit are paid once", start, snap(821), CLEAR_AND_KILL)
	assert(store4:Release(821))

	-- 6f. Two players: each profile gets the clear once; only the killer gets the kill credit.
	reset()
	join(831)
	join(832, at(court.Outside, 4, 0)) -- in the forecourt: goes in with 831
	local a0, b0 = snap(831), snap(832)
	enter(831)
	check("two players: both are in the fight", sessions[831].Fight == court.Id and sessions[832].Fight == court.Id)
	zhao, ox = twins()
	hit(831, zhao.Id, 300); hit(832, zhao.Id, 300); hit(831, ox.Id, 300); hit(832, ox.Id, 300)
	ko(zhao.Id, 831); ko(ox.Id, 832)
	settle(831); settle(832)
	paid("two players: the Zhao killer gets the clear and the kill credit", a0, snap(831), CLEAR_AND_KILL)
	paid("two players: the partner gets the clear once and no kill credit", b0, snap(832), CLEAR)
	check("two players: each holds one remembrance", snap(831).Token and snap(832).Token)
	assert(store4:Release(831)); assert(store4:Release(832))

	-- 6g. Iron Oath still needs the pair's defeat flag, 3,600 Essence and two Starfall Shards.
	local oath = Armor.Sets.IronOath
	check("Iron Oath's price is the pair's flag, 3,600 Essence and two Starfall Shards", oath.Boss == "TwinSentinels" and oath.Price == 3600
		and oath.Material == "StarfallShard" and oath.Need == 2)
	assert(store4:Load(801))
	local function setFunds(id: number, qi: number, shards: number)
		assert(store4:Transaction(id, function(p) p.qiEssence = qi; p.souls.essence = qi; p.inventory.Materials.StarfallShard = shards end))
	end
	setFunds(801, 3599, 2)
	check("Iron Oath: 3,599 Essence is refused", Armor.acquireRefusal(store4:Get(801), "IronOath") == "Not enough Essence")
	setFunds(801, 3600, 1)
	check("Iron Oath: one shard is refused", Armor.acquireRefusal(store4:Get(801), "IronOath") == "Missing StarfallShard")
	setFunds(801, 3600, 2)
	check("Iron Oath: the flag, 3,600 and two shards are enough", Armor.acquireRefusal(store4:Get(801), "IronOath") == nil)
	check("Iron Oath: bought through a store transaction", store4:Transaction(801, function(p) Armor.acquire(p, "IronOath") end))
	local bought = store4:Get(801)
	check("Iron Oath: it costs exactly 3,600 and two shards", bought.qiEssence == 0 and bought.inventory.Materials.StarfallShard == 0
		and bought.inventory.Armor.IronOath ~= nil and bought.inventory.Armor.IronOath.Level == 0)
	check("Iron Oath: it cannot be bought twice", Armor.acquireRefusal(store4:Get(801), "IronOath") == "Already yours")
	assert(store4:Release(801))
	assert(store4:Load(812))
	setFunds(812, 3600, 2)
	check("Iron Oath: the Ox-first wipe profile, with funds and no clear, is refused", Armor.acquireRefusal(store4:Get(812), "IronOath") == oath.Requirement)
	assert(store4:Release(812))

	-- 6h. A migrated profile with the legacy alias and a spent token keeps its claims and cannot claim twice.
	local function seedLegacy(id: number, spent: boolean)
		local s = open4("legacy-seed"); assert(s:Load(id)); assert(s:RecordBossDefeat(id, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence)); assert(s:Release(id))
		local souls = data4["Player_" .. id].profile.souls
		souls.inventory.remembrances.AshPagodaGeneral = { Id = "BossRemembrance_AshPagodaGeneral", Kind = "BossRemembrance", Boss = "AshPagodaGeneral" }
		if spent then souls.inventory.spentRemembrances.AshPagodaGeneral = true; souls.inventory.weapons.HeavenPiercingGuandao = true end
		souls.world.bosses.AshPagodaGeneral = true
	end
	seedLegacy(841, true)
	reset()
	join(841) -- join's Shen record is a replay here and pays nothing
	local l0 = store4:Get(841)
	local inv0 = l0.souls.inventory
	check("legacy: the old token is re-keyed to the pair and stays spent", Inventory.owns(inv0, "TwinSentinels") and inv0.remembrances.AshPagodaGeneral == nil
		and inv0.spentRemembrances.TwinSentinels == true)
	check("legacy: the forged guandao is kept", inv0.weapons.HeavenPiercingGuandao == true and l0.inventory.Weapons.HeavenPiercingGuandao ~= nil)
	check("legacy: neither recipe can be forged", Inventory.recipeState(inv0, "Thunderfall") == "Spent" and Inventory.recipeState(inv0, "HeavenPiercingGuandao") == "Spent"
		and not store4:Transaction(841, function(p) assert(Inventory.forge(p.souls.inventory, "Thunderfall")) end))
	local legacyStart = snap(841)
	print(string.format("INFO M4-04 a migrated Ash Pagoda profile: legacy flag kept=%s, pair's flag=%s, Iron Oath refusal=%s",
		tostring(l0.defeatedBosses.AshPagodaGeneral == true), tostring(legacyStart.Flag), tostring(Armor.acquireRefusal(l0, "IronOath"))))
	-- It clears the court, Ox first.
	check("legacy: the court opens for it", enter(841))
	zhao, ox = twins()
	hit(841, zhao.Id, 300); hit(841, ox.Id, 300)
	ko(ox.Id, 841); ko(zhao.Id, 841)
	settle(841)
	local l1 = store4:Get(841)
	local legacyClear = snap(841)
	check("legacy: the clear neither renews nor un-spends the token", legacyClear.Token and legacyClear.Spent
		and Inventory.recipeState(l1.souls.inventory, "Thunderfall") == "Spent" and Inventory.recipeState(l1.souls.inventory, "HeavenPiercingGuandao") == "Spent")
	check("legacy: no second forge after the clear", not store4:Transaction(841, function(p) assert(Inventory.forge(p.souls.inventory, "Thunderfall")) end)
		and not store4:Transaction(841, function(p) assert(Inventory.forge(p.souls.inventory, "HeavenPiercingGuandao")) end))
	check("legacy: the guandao is still held and Thunderfall was not granted", l1.souls.inventory.weapons.HeavenPiercingGuandao == true
		and l1.souls.inventory.spells.Thunderfall == nil)
	print(string.format("INFO M4-04 a migrated Ash Pagoda profile's first court clear paid %d Essence, %d shards, %d ore",
		legacyClear.Essence - legacyStart.Essence, legacyClear.Shard - legacyStart.Shard, legacyClear.Ore - legacyStart.Ore))
	assert(store4:RecordBossDefeat(841, boss.Id, boss.Essence))
	local legacyAgain = snap(841)
	check("legacy: a second clear record pays nothing", legacyAgain.Essence == legacyClear.Essence and legacyAgain.Shard == legacyClear.Shard
		and legacyAgain.Ore == legacyClear.Ore and legacyAgain.Sovereigns == legacyClear.Sovereigns)
	check("legacy: the record validates", Store.ValidateSouls(store4:Souls(841)))
	assert(store4:Release(841))
	-- Reload from storage (migrate runs again): still spent, still one token, cannot forge.
	local reload = open4("legacy-reload")
	local back = assert(reload:Load(841)).souls.inventory
	check("legacy: after a reload the token is still spent and unforgeable", Inventory.owns(back, "TwinSentinels") and back.spentRemembrances.TwinSentinels == true
		and back.remembrances.AshPagodaGeneral == nil and not reload:Transaction(841, function(p) assert(Inventory.forge(p.souls.inventory, "Thunderfall")) end))
	assert(reload:Release(841))
	-- An unspent legacy token plus a court clear: still one token, one forge.
	seedLegacy(842, false)
	reset()
	join(842)
	enter(842)
	zhao, ox = twins()
	hit(842, zhao.Id, 300); hit(842, ox.Id, 300)
	ko(zhao.Id, 842); ko(ox.Id, 842)
	settle(842)
	local inv2 = store4:Souls(842).inventory
	check("legacy unspent: the clear adds no second token", Inventory.owns(inv2, "TwinSentinels") and inv2.remembrances.AshPagodaGeneral == nil
		and Inventory.recipeState(inv2, "HeavenPiercingGuandao") == "Ready")
	check("legacy unspent: one forge, then the other recipe is refused",
		store4:Transaction(842, function(p) assert(Inventory.forge(p.souls.inventory, "HeavenPiercingGuandao")) end)
		and not store4:Transaction(842, function(p) assert(Inventory.forge(p.souls.inventory, "Thunderfall")) end))
	check("legacy: no listener or commit failed", #warnings == 0)
	assert(store4:Release(842))

	-- 6i. Thunderfall's Salt Caravan cache listing is unchanged.
	local caravan = Catalog.Caches.SaltCaravan
	check("Salt Caravan: listed by name, in the Arid Basin at (-9510, 51.1, -1410)", caravan ~= nil and caravan.Name == "Salt Caravan"
		and caravan.Region == "AridBasin" and caravan.X == -9510 and math.abs(caravan.Y - 51.1) < 0.01 and caravan.Z == -1410)
	check("Salt Caravan: it sits where the overworld places it", Overworld.Caches.SaltCaravan ~= nil and Overworld.Caches.SaltCaravan.Position.X == caravan.X
		and select(2, Overworld.chestAt("SaltCaravan")) == caravan.Y and Overworld.Caches.SaltCaravan.Position.Z == caravan.Z and caravan.Region == Overworld.Caches.SaltCaravan.Region)
	check("Salt Caravan: it pays Thunderfall and nothing else", #caravan.Spells == 1 and caravan.Spells[1] == "Thunderfall" and caravan.Weapon == nil
		and caravan.Extras == nil and caravan.Materials == nil)
	assert(store4:Load(802))
	check("Salt Caravan: claimed through a store transaction", store4:Transaction(802, function(p) assert(Inventory.claim(p.souls.inventory, "SaltCaravan")) end))
	local cinv = store4:Souls(802).inventory
	check("Salt Caravan: Thunderfall is learned and the Twins' forge offers the guandao instead", cinv.spells.Thunderfall == true
		and Inventory.recipeState(cinv, "Thunderfall") == "Owned" and Inventory.recipeState(cinv, "HeavenPiercingGuandao") == "Ready")
	check("Salt Caravan: it cannot be claimed twice", not store4:Transaction(802, function(p) assert(Inventory.claim(p.souls.inventory, "SaltCaravan")) end))
	assert(store4:Release(802))
	local creload = open4("caravan-reload")
	local cback = assert(creload:Load(802)).souls.inventory
	check("Salt Caravan: the claim and Thunderfall survive a reload", cback.caches.SaltCaravan == true and cback.spells.Thunderfall == true)
	assert(creload:Release(802))

	-- 6j. An old Ash Pagoda profile (world.bosses holds only the retired AshPagodaGeneral) owes the Twins' first clear:
	-- the first-defeat Essence and materials pay once, and Iron Oath stays closed until the pair is beaten (M4-04 Q2).
	assert(store4:Load(851))
	assert(store4:Transaction(851, function(p) p.souls.world.bosses = { AshPagodaGeneral = true } end))
	local oldSouls = store4:Souls(851)
	check("old Ash Pagoda profile: world.bosses holds only the retired General", oldSouls.world.bosses.AshPagodaGeneral == true
		and oldSouls.world.bosses.TwinSentinels == nil and oldSouls.world.bosses.GrandmasterShen == nil)
	setFunds(851, 3600, 2)
	check("old Ash Pagoda profile: Iron Oath stays closed before the Twins", Armor.acquireRefusal(store4:Get(851), "IronOath") == oath.Requirement)
	local oldStart = snap(851)
	check("old Ash Pagoda profile: the Twins' first clear is recorded", store4:RecordBossDefeat(851, boss.Id, boss.Essence))
	paid("old Ash Pagoda profile: the Twins' first clear pays the first-defeat Essence and materials", oldStart, snap(851), CLEAR)
	check("old Ash Pagoda profile: Iron Oath opens once the Twins are beaten", Armor.acquireRefusal(store4:Get(851), "IronOath") == nil)
	local oldCleared = snap(851)
	check("old Ash Pagoda profile: a repeated Twins record pays nothing", store4:RecordBossDefeat(851, boss.Id, boss.Essence)
		and snap(851).Essence == oldCleared.Essence and snap(851).Ore == oldCleared.Ore)
	assert(store4:Release(851))

	print(string.format("boss rewards M4-04 (Twin Sentinels): %d passed, %d failed", ok4, bad4))
	if bad4 > 0 then error("boss rewards M4-04 regression failed") end
end
