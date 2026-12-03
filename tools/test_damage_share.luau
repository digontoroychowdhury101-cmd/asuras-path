--!strict
-- M2-03 rework (creator, 3 Dec 2026): "Players must do efficient damage to bosses, for now, it'll be 10% total
-- damage and only then can they get exp, currency, etc." The ledger itself, then the real WorldService reward
-- paths run against it: the mob kill (killer and party), the miniboss reward, the boss Essence, and the save queue.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local DamageShare = require("../src/shared/DamageShare")
local Scaling = require("../src/shared/PartyScaling")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Inventory = require("../src/simulation/ArsenalInventory")
local Vector3 = roblox.Vector3

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local A, B, C, D = 1001, 1002, 1003, 1004
local FOE = -7

-------------------------------------------------------------------------------------------------
-- The ledger
-------------------------------------------------------------------------------------------------
do
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 90, true)
	ledger:record("CounterHit", B, 10, true)
	check("a tenth of the damage earns", ledger:earned(B, nil))
	check("most of the damage earns", ledger:earned(A, nil))
	check("no damage earns nothing", not ledger:earned(C, nil))
	check("no damage earns nothing even as the killer", not ledger:earned(C, C))
	ledger:record("Hit", A, 1, true)
	check("just under a tenth earns nothing", not ledger:earned(B, nil))

	local kinds = DamageShare.new()
	for _, kind in { "Hit", "CounterHit", "Armored", "Deathblow", "Block" } do
		kinds:record(kind, A, 2, true)
	end
	check("every health-removing blow counts", kinds.Total == 10 and kinds.By[A] == 10)
	kinds:record("KO", B, 50, true)
	kinds:record("GuardBreak", B, 50, true)
	kinds:record("DeflectSpark", B, 50, true)
	kinds:record("Rally", B, 50, true)
	check("a KO repeats the last blow and is not counted twice", kinds.Total == 10 and kinds.By[B] == nil)
	kinds:record("Hit", -3, 500, false)
	check("another foe's blow is no player's share", kinds.Total == 10 and kinds.By[-3] == nil)
	kinds:record("Hit", B, 0 / 0, true)
	kinds:record("Hit", B, math.huge, true)
	kinds:record("Hit", B, -4, true)
	check("broken values are ignored", kinds.Total == 10 and kinds.By[B] == nil)

	local empty = DamageShare.new()
	check("with nothing counted only the killer earns", empty:earned(A, A) and not empty:earned(B, A) and not empty:earned(A, nil))
	ledger:clear()
	check("a foe that heals at home starts a new ledger", ledger.Total == 0 and next(ledger.By) == nil and not ledger:earned(A, nil))
	check("the share is a tenth", DamageShare.THRESHOLD == 0.10)
end

-------------------------------------------------------------------------------------------------
-- AIService records every hit and keeps one ledger per boss fight
-------------------------------------------------------------------------------------------------
local ai = fs.readFile("src/server/Services/AIService.luau"):gsub("\r\n", "\n")
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end
check("every agent starts with its own ledger", has(ai, "Ledger = DamageShare.new(),"))
check("the event listener records each player's share",
	has(ai, "victim.Ledger:record(event.Kind, event.Source, event.Value, by ~= nil and by.Kind == \"Player\")"))
check("the record sits after the entry guard, before the guards' knots", (function()
	local guard = string.find(ai, "if not victim or victim.AwaitingEntry then", 1, true)
	local record = string.find(ai, "victim.Ledger:record(", 1, true)
	local knots = string.find(ai, "local knots = victim.Knots", 1, true)
	return guard ~= nil and record ~= nil and knots ~= nil and guard < record and record < knots
end)())
check("a leashed mob clears its ledger when it heals at home, a boss's shared ledger stays",
	has(ai, "Characters.RestoreFighter(agent.Id)\n\t\t\tif not agent.Boss then agent.Ledger:clear() end"))
check("a boss fight keeps its ledger by boss id", has(ai, "bossLedgers[bossId] = agent.Ledger"))
check("a duo's partner shares the boss ledger", has(ai, "ally.Boss, ally.Mode, ally.Ledger = partnerBoss, \"Engage\", agent.Ledger"))
check("GetAgent hands WorldService the ledger", has(ai, "Essence = agent.Essence, Ledger = agent.Ledger }"))
local projectJson = fs.readFile("default.project.json"):gsub("\r\n", "\n")
check("the game maps DamageShare where AIService requires it",
	has(projectJson, '"DamageShare": {\n            "$path": "src/shared/DamageShare.luau"'))

-------------------------------------------------------------------------------------------------
-- The real WorldService reward paths
-------------------------------------------------------------------------------------------------
local world = fs.readFile("src/server/Services/WorldService.luau"):gsub("\r\n", "\n")
local safe = 9007199254740991

local function session(userId: number)
	local attributes = {}
	return { UserId = userId, Player = { Parent = true, SetAttribute = function(_, key, value) attributes[key] = value end },
		Unbanked = 0, PendingOre = 0, PendingMastery = {}, Leaving = false, Attributes = attributes, Minibosses = {},
		MaxElixirs = 3, Elixirs = 3 }
end

local function rewardWorld(ledger: DamageShare.Ledger?, mob: any)
	local first = assert(string.find(world, "local MINIBOSS_SHARE", 1, true))
	local after = assert(string.find(world, "\nlocal function onBossDefeated(", first, true))
	local sessions = { [A] = session(A), [B] = session(B), [C] = session(C), [D] = session(D) }
	local bodies: { [number]: any } = { [FOE] = { Root = { Position = Vector3.zero } } }
	for id in sessions do
		bodies[id] = { Root = { Position = Vector3.new(4, 0, 0) }, Fighter = { State = "Idle", Weapon = "Jian" }, Model = { Parent = true } }
	end
	local agent = { Kind = "Mob", Essence = 15, Definition = "TestMob", Ledger = ledger }
	local claims: { number } = {}
	local handlers = luau.load(string.sub(world, first, after) .. "\nreturn { onPartyKill, onEvent }", { environment = {
		PartyScaling = Scaling,
		PartyService = { PartyIdOf = function(id) return if id == D then nil else "party" end },
		Characters = { GetEntity = function(id) return bodies[id] end, GetFighter = function(id) return bodies[id].Fighter end,
			IsInDuel = function() return false end, Cue = function() end },
		AI = { GetAgent = function() return agent end,
			Earned = function(_, userId, killerId) return ledger ~= nil and ledger:earned(userId, killerId) end },
		World = { Mobs = { TestMob = mob } }, sessions = sessions, MAX_SAFE_INTEGER = safe,
		flush = function() end, publish = function() end, souls = function() return nil end,
		enqueue = function(_s, _label, run)
			run({ RecordMinibossDefeat = function(_, userId) table.insert(claims, userId); return true, nil, true end })
		end,
		math = math, string = string, table = table, pairs = pairs, next = next,
	} })()
	return function(source: number)
		for _, handler in handlers do
			handler({ Kind = "KO", Target = FOE, Source = source })
		end
	end, sessions, claims
end

do
	-- A party of A, B and C. A carries the fight, B lands the last blow, C watches.
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 95, true)
	ledger:record("Hit", B, 5, true)
	local kill, sessions = rewardWorld(ledger, { Id = "TestMob" })
	kill(B)
	check("a last blow worth a twentieth earns no Essence, ore or mastery", sessions[B].Unbanked == 0
		and sessions[B].PendingOre == 0 and next(sessions[B].PendingMastery) == nil)
	check("the party member who did the work earns their own Essence and ore", sessions[A].Unbanked == 15
		and sessions[A].PendingOre == 1 and sessions[A].Attributes.AsuraUnbanked == 15)
	check("the party share never pays mastery", next(sessions[A].PendingMastery) == nil)
	check("a party member who only watched earns nothing", sessions[C].Unbanked == 0 and sessions[C].PendingOre == 0)
end

do
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 90, true)
	ledger:record("Deathblow", C, 10, true)
	local kill, sessions = rewardWorld(ledger, { Id = "TestMob" })
	kill(A)
	check("the killer with the damage earns Essence, ore and mastery", sessions[A].Unbanked == 15
		and sessions[A].PendingOre == 1 and sessions[A].PendingMastery.Jian == 30)
	check("a member with exactly a tenth earns their own share", sessions[C].Unbanked == 15 and sessions[C].PendingOre == 1)
	check("a member with none earns nothing", sessions[B].Unbanked == 0 and sessions[B].PendingOre == 0)
end

do
	-- The protected progression harness hands onEvent a foe with no ledger; that path pays the killer as before.
	local kill, sessions = rewardWorld(nil, { Id = "TestMob" })
	kill(A)
	check("a foe without a ledger pays its killer as before", sessions[A].Unbanked == 15 and sessions[A].PendingMastery.Jian == 30)
	check("a foe without a ledger pays no one else", sessions[B].Unbanked == 0 and sessions[C].Unbanked == 0)
end

do
	-- D is in no party: a tenth of the damage earns D their own share all the same.
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 50, true)
	ledger:record("Hit", D, 50, true)
	local kill, sessions = rewardWorld(ledger, { Id = "TestMob" })
	kill(A)
	check("a contributor outside the party earns their own Essence and ore", sessions[D].Unbanked == 15 and sessions[D].PendingOre == 1)
	check("a stranger's share pays no mastery", next(sessions[D].PendingMastery) == nil)

	-- A stranger steals the last blow: the one who did the work is still paid, the thief is not.
	local steal = DamageShare.new()
	steal:record("Hit", D, 96, true)
	steal:record("Hit", B, 4, true)
	local killSteal, robbed = rewardWorld(steal, { Id = "TestMob" })
	killSteal(B)
	check("a stolen last blow still pays the fighter who did the work", robbed[D].Unbanked == 15 and robbed[B].Unbanked == 0)

	-- A foe felled by the world (source 0) still pays those who fought it.
	local fall = DamageShare.new()
	fall:record("Hit", A, 70, true)
	fall:record("Hit", C, 30, true)
	local killFall, fell = rewardWorld(fall, { Id = "TestMob" })
	killFall(0)
	check("a foe felled by the world pays its fighters", fell[A].Unbanked == 15 and fell[C].Unbanked == 15
		and next(fell[A].PendingMastery) == nil)
end

do
	-- The Hollow-Bell Warden's one-time reward: only fighters with a tenth of the damage claim it.
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 60, true)
	ledger:record("Hit", D, 30, true)
	ledger:record("Hit", B, 10, true)
	local kill, _, claims = rewardWorld(ledger, { Id = "Warden", Reward = { Flag = "Warden", Essence = 400, ElixirCapacity = true, Banner = "x" } })
	kill(B)
	table.sort(claims)
	check("the miniboss reward goes to each fighter with a tenth, party or not", #claims == 3
		and claims[1] == A and claims[2] == B and claims[3] == D)

	local steal = DamageShare.new()
	steal:record("Hit", A, 97, true)
	steal:record("Hit", C, 3, true)
	local killSteal, _, stolen = rewardWorld(steal, { Id = "Warden", Reward = { Flag = "Warden", Essence = 400, ElixirCapacity = true, Banner = "x" } })
	killSteal(C)
	check("a last blow alone does not claim the miniboss reward", #stolen == 1 and stolen[1] == A)
end

-------------------------------------------------------------------------------------------------
-- Boss Essence: onBossDefeated marks who earned it, endFight records 0 for the rest
-------------------------------------------------------------------------------------------------
do
	local first = assert(string.find(world, "local function endFight(", 1, true))
	local after = assert(string.find(world, "\nlocal function startFight(", first, true))
	local defeatedAt = assert(string.find(world, "local function onBossDefeated(", 1, true))
	local defeatedEnd = assert(string.find(world, "\nlocal function onPlayerAdded(", defeatedAt, true))
	local sessions = { [A] = session(A), [B] = session(B), [C] = session(C) }
	for _, s in sessions do
		(s :: any).Bosses = {}
	end
	local paid: { [number]: number } = {}
	local ledger = DamageShare.new()
	ledger:record("Hit", A, 80, true)
	ledger:record("Hit", B, 20, true)
	local fights: any = { gate = { Gate = { Boss = "Wu" }, BossId = "Wu", BossEntity = -9, Participants = { [A] = true, [B] = true, [C] = true }, StartedAt = 0 } }
	local env: any = {
		fights = fights, sessions = sessions, setGate = function() end, hasTelemetry = false,
		EncounterHandoff = { forget = function() end }, World = { Bosses = { Wu = { Essence = 900, Arena = { Center = { X = 0, Z = 0 } } } } },
		publish = function() end, flush = function() end,
		enqueue = function(_s, _label, run)
			run({ RecordBossDefeat = function(_, userId, _boss, essence, credited) paid[userId] = if credited then essence else 0; return true end })
		end,
		BossArenas = { loot = function() end }, Vector3 = Vector3, Characters = { Cue = function() end, GetEntity = function() return nil end },
		AI = { BossLedger = function(id) return if id == "Wu" then ledger else nil end, DespawnBoss = function() end },
		table = table, next = next,
	}
	local endFight = luau.load(string.sub(world, first, after) .. "\nreturn endFight", { environment = env })()
	env.endFight = endFight
	local onBossDefeated = luau.load(string.sub(world, defeatedAt, defeatedEnd) .. "\nreturn onBossDefeated", { environment = env })()
	onBossDefeated("Wu", -9)
	check("the main fighter earns the boss Essence", paid[A] == 900)
	check("a fighter with a fifth earns the boss Essence", paid[B] == 900)
	check("a participant with no damage is recorded uncredited and keeps the defeat", paid[C] == 0 and sessions[C].Bosses.Wu == true)
	check("the fight ends", fights.gate == nil)
end

do
	-- The real store: an uncredited defeat moves progression and grants nothing; a later credited one gives the remembrance.
	local data: { [string]: any } = {}
	local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
		local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local store = Store.new(db, Profiles, { owner = "share", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	assert(store:Load(77))
	assert(store:Load(78))
	local essence = store:Souls(77).essence
	check("an uncredited defeat commits", store:RecordBossDefeat(77, "SovereignWu", 900, false))
	local souls = store:Souls(77)
	local materials = data["Player_77"].profile.inventory.Materials
	check("an uncredited defeat still records the boss for progression", souls.world.bosses.SovereignWu == true)
	check("an uncredited defeat grants no Essence", souls.essence == essence)
	check("an uncredited defeat grants no materials", (materials.SpiritIronOre or 0) == 0 and (materials.DragoniteCore or 0) == 0)
	check("an uncredited defeat grants no remembrance", not Inventory.owns(souls.inventory, "SovereignWu"))
	check("a later credited victory grants the remembrance", store:RecordBossDefeat(77, "SovereignWu", 900, true)
		and Inventory.owns(store:Souls(77).inventory, "SovereignWu"))
	local before = store:Souls(78).essence
	check("a credited defeat grants Essence and materials as before", store:RecordBossDefeat(78, "SovereignWu", 900)
		and store:Souls(78).essence == before + 900 and data["Player_78"].profile.inventory.Materials.SpiritIronOre == 8
		and Inventory.owns(store:Souls(78).inventory, "SovereignWu"))
end

-------------------------------------------------------------------------------------------------
-- The save queue: a commit that throws no longer strands every commit behind it
-------------------------------------------------------------------------------------------------
do
	local first = assert(string.find(world, "local function processQueue(", 1, true))
	local enqueueAt = assert(string.find(world, "local function enqueue(", first, true))
	local after = assert(string.find(world, "\nend\n", enqueueAt, true))
	local s: any = { UserId = A, Queue = {}, Processing = false, Leaving = false, Player = { Parent = true } }
	local ran: { string } = {}
	local warnings = 0
	local enqueue = luau.load(string.sub(world, first, after + 4) .. "\nreturn enqueue", { environment = {
		task = task, BUSY_RETRIES = 3, engine = function() return {} end, publish = function() end,
		sessions = { [A] = s }, flushPending = function() return false end, table = table, string = string, tostring = tostring,
		pcall = pcall, warn = function() warnings += 1 end,
	} })()
	local rolledBack, failedRolledBack = false, false
	enqueue(s, "Broken", function() error("publish exploded after the write") end, function() rolledBack = true end)
	enqueue(s, "Refused", function() return false, "Invalid" end, function() failedRolledBack = true end)
	enqueue(s, "Next", function() table.insert(ran, "Next"); return true end)
	enqueue(s, "BadRollback", function() return false, "DataStore down" end, function() error("rollback exploded") end)
	enqueue(s, "Last", function() table.insert(ran, "Last"); return true end)
	task.wait(0.2)
	check("a commit that throws may already have written, so it is not rolled back", not rolledBack)
	check("a refused commit still rolls back", failedRolledBack)
	check("commits behind a throwing commit and a throwing rollback still run", ran[1] == "Next" and ran[2] == "Last")
	check("the queue is free again afterwards", s.Processing == false and #s.Queue == 0)
	check("each failure is warned once", warnings == 4)
end

print(string.format("damage share: %d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
