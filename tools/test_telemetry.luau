--!nonstrict
-- Analytics through Telemetry: the real Telemetry, the real TutorialService and the real WorldService boss hooks,
-- against a fake AnalyticsService that records every call. Each training step logs once and in order, a repeat
-- logs nothing, a failing or yielding service never reaches the caller, and a boss win or loss logs one event
-- carrying the boss id. Every report names the Player only as the API's first argument.
-- Run: python3 tools/lune_compat.py tools/test_telemetry.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local World = require("../src/shared/WorldDefinitions") :: any
local Rules = require("../src/shared/TutorialRules") :: any
local Progress = require("../src/shared/ProgressionRules") :: any
local Protocol = require("../src/infrastructure/IntentProtocol") :: any
local BossRules = require("../src/shared/BossEncounterRules") :: any
local Opening = require("../src/shared/OpeningRules") :: any
local V3 = roblox.Vector3

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
-- A scenario that raises counts as one failure and the run goes on.
local function scenario(name: string, body: () -> ())
	local ok, err = pcall(body)
	if not ok then failed += 1; print("FAIL " .. name .. " raised: " .. tostring(err)) end
end
local function src(path: string): string return fs.readFile(path) end
local function count(t: any): number local n = 0 for _ in t do n += 1 end return n end
local function occurrences(text: string, needle: string): number
	local n, at = 0, 1
	while true do
		local a = string.find(text, needle, at, true)
		if not a then return n end
		n += 1
		at = a + #needle
	end
end

local TELEMETRY = src("src/server/Services/Telemetry.luau")
local TS = src("src/server/Services/TutorialService.luau")
local WS = src("src/server/Services/WorldService.luau")

---------------------------------------------------------------------------------------------------------------------
-- Fakes: AnalyticsService, Players, player objects and the Telemetry loader.
---------------------------------------------------------------------------------------------------------------------
local calls: { any } = {}
local mode = "record" -- "throw" or "yield" after recording the call
local function logger(kind: string)
	return function(_, ...)
		table.insert(calls, { Kind = kind, Args = table.pack(...) })
		if mode == "throw" then error("analytics throttled") end
		if mode == "yield" then coroutine.yield() end
	end
end
local Analytics = { LogOnboardingFunnelStepEvent = logger("Onboarding"), LogCustomEvent = logger("Custom"), LogFunnelStepEvent = logger("Funnel") }
local FakeEnum = { AnalyticsCustomFieldKeys = { CustomField01 = { Name = "CustomField01" }, CustomField02 = { Name = "CustomField02" },
	CustomField03 = { Name = "CustomField03" } } }

local roster: { any } = {}
local removing: { (any) -> () } = {}
local PlayersService = {
	GetPlayers = function() return table.clone(roster) end,
	PlayerRemoving = { Connect = function(_, f) table.insert(removing, f); return { Disconnect = function() end } end },
}
-- Reading Name or DisplayName is counted: no report may carry them.
local personalReads = 0
local function newPlayer(id: number): any
	local attrs = {}
	local fields = { UserId = id, Attrs = attrs, SetAttribute = function(_, k, v) attrs[k] = v end, GetAttribute = function(_, k) return attrs[k] end }
	return setmetatable({}, { __index = function(_, k)
		if k == "Name" or k == "DisplayName" then personalReads += 1 end
		return fields[k]
	end })
end
local function leave(player: any)
	local i = table.find(roster, player)
	if i then table.remove(roster, i) end
	for _, f in removing do f(player) end
end

-- Like Roblox task.spawn it runs at once until the first yield; unlike Roblox an error escapes to the caller,
-- so a report left unprotected fails this suite.
local spawnTask = { spawn = function(f, ...)
	local co = coroutine.create(f)
	local ok, err = coroutine.resume(co, ...)
	if not ok then error(err, 0) end
	return co
end }
local warnings = 0
local SHARED = { Shared = { TutorialRules = Rules, ProgressionRules = Progress, IntentProtocol = Protocol, WorldDefinitions = World, OpeningRules = Opening } }
local openingOn = false -- the workspace attribute that turns the new opening on in Studio
local WORKSPACE = { GetAttribute = function(_, name) return if name == Opening.Attribute then openingOn else nil end }
local function loadTelemetry(): any
	local env = {
		game = { GetService = function(_, name: string)
			if name == "AnalyticsService" then return Analytics end
			if name == "Players" then return PlayersService end
			if name == "ReplicatedStorage" then return { WaitForChild = function() return SHARED end } end
			error("Telemetry asked for the " .. name .. " service")
		end },
		require = function(m) return m end, task = spawnTask, Enum = FakeEnum, warn = function() warnings += 1 end, workspace = WORKSPACE,
	}
	return luau.load(TELEMETRY, { debugName = "Telemetry", environment = env })()
end
local TELEMETRY_MODULE = { Name = "Telemetry" } -- what FindFirstChild returns where the module is mapped

local function onboarding(player: any): { any }
	local list = {}
	for _, c in calls do if c.Kind == "Onboarding" and c.Args[1] == player then table.insert(list, c) end end
	return list
end
local function customs(player: any, event: string): { any }
	local list = {}
	for _, c in calls do if c.Kind == "Custom" and c.Args[1] == player and c.Args[2] == event then table.insert(list, c) end end
	return list
end

---------------------------------------------------------------------------------------------------------------------
-- The real TutorialService on fakes, as test_live_world_mechanics runs it, with Telemetry mapped or not.
---------------------------------------------------------------------------------------------------------------------
local phantomSpawn = assert(World.spawnById("DM_Sparring_Phantom"), "phantom spawn")
local HOME = V3.new(phantomSpawn.Placement.X, phantomSpawn.Placement.Y, phantomSpawn.Placement.Z)
local function newProfile(): any
	return { souls = { world = { tutorial = nil, altars = {}, bosses = {} } }, weaponMastery = {}, inventory = { LoreEntries = {}, Weapons = {} } }
end
local function newEntity(): any
	return { Root = { Position = HOME }, Fighter = { KOProtected = false, State = "Idle" }, Model = { GetAttribute = function() return nil end } }
end
local function newTutorial(telemetry: any?): any
	local h = { profiles = {}, entities = {}, clock = 0 }
	h.phantom = { Root = { Position = HOME }, Fighter = {}, Model = { Tag = nil, GetAttribute = function(self) return self.Tag end } }
	h.entities[-50] = h.phantom
	local parent = {
		CharacterService = { Subscribe = function(f) h.listener = f; return function() end end, GetEntity = function(i) return h.entities[i] end,
			Now = function() return 100 end, Cue = function() end },
		AIService = { SpawnMob = function() end },
		PersistenceService = { Get = function(id) return h.profiles[id] end, Transaction = function(id, fn) fn(h.profiles[id]); return true end },
		FindFirstChild = function(_, name) return if name == "Telemetry" and telemetry then TELEMETRY_MODULE else nil end,
	}
	local env = {
		game = { GetService = function(_, name)
			if name == "Players" then return PlayersService end
			return { WaitForChild = function() return { Shared = SHARED.Shared, Net = { WaitForChild = function()
				return { OnServerEvent = { Connect = function(_, f) h.handler = f; return { Disconnect = function() end } end } } end } } end }
		end },
		script = { Parent = parent },
		require = function(m) if m == TELEMETRY_MODULE then return telemetry end; assert(m ~= nil, "require(nil)"); return m end,
		task = { wait = function() error("__poll_yield__", 0) end, spawn = function(f, ...) if not h.loop then h.loop = f else f(...) end end },
		os = { clock = function() h.clock += 10; return h.clock end }, -- every packet finds a refilled rate bucket
		Vector3 = V3, warn = function() end,
	}
	h.Service = luau.load(TS, { debugName = "TutorialService", environment = env })()
	h.Service.Start()
	return h
end
-- One pass of the service loop; any error other than the loop's own wait is raised.
local function poll(h: any)
	local ok, err = pcall(h.loop)
	if ok or err ~= "__poll_yield__" then error("TutorialService poll failed: " .. tostring(err), 0) end
end
local function join(h: any, player: any)
	table.insert(roster, player)
	h.profiles[player.UserId] = h.profiles[player.UserId] or newProfile()
	h.entities[player.UserId] = newEntity()
end
local function event(h: any, kind: string, source: number, target: number)
	h.listener({ Kind = kind, Source = source, Target = target, Value = 0 }, nil)
end
-- Proves training step n the way play does: lock-on and Air Glide over TutorialIntent, the rest from
-- authoritative combat events and a spent gourd charge.
local function prove(h: any, player: any, n: number)
	local id = player.UserId
	local fighter = h.entities[id].Fighter
	local step = Rules.Steps[n].Id
	if step == "LockOn" or step == "Glide" then
		h.handler(player, { action = "Signal", signal = step })
	elseif step == "Light" then
		fighter.State, fighter.Move = "Active", { Kind = "Light" }; event(h, "Hit", id, -50); fighter.State, fighter.Move = "Idle", nil
	elseif step == "Guard" then
		event(h, "Block", -50, id)
	elseif step == "Deflect" then
		event(h, "DeflectSpark", id, -50)
	elseif step == "Dodge" then
		fighter.State = "Dashing"; event(h, "Evade", id, -50); fighter.State = "Idle"
	elseif step == "Rally" then
		event(h, "Rally", id, id)
	elseif step == "Heal" then
		player:SetAttribute("AsuraElixirs", 3); poll(h); player:SetAttribute("AsuraElixirs", 2); poll(h)
	elseif step == "Perilous" then
		h.phantom.Model.Tag = "Perilous|Unarmed_Art|100.300"
		fighter.State = "Dashing"; event(h, "Evade", id, -50); fighter.State = "Idle"
		h.phantom.Model.Tag = nil
	elseif step == "Deathblow" then
		event(h, "Deathblow", id, -50)
	end
end
local function numberedInOrder(list: { any }, from: number, to: number): boolean
	if #list ~= to - from + 1 then return false end
	for i, c in list do
		local n = from + i - 1
		if c.Args[2] ~= n or c.Args[3] ~= Rules.Steps[n].Id or c.Args.n ~= 3 then return false end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- 1. Funnel numbers are places in TutorialRules.Steps and must never shift.
---------------------------------------------------------------------------------------------------------------------
local ORDER = { "LockOn", "Light", "Guard", "Deflect", "Dodge", "Rally", "Heal", "Perilous", "Deathblow", "Glide" }
do
	local same = #Rules.Steps == #ORDER
	for i, id in ORDER do same = same and Rules.Steps[i].Id == id end
	check("TutorialRules.Steps keeps its ten ids in funnel order (step numbers never change)", same)
end

local T = loadTelemetry()
local h = newTutorial(T)
local ana, bo, cy, dee, eve = newPlayer(101), newPlayer(102), newPlayer(103), newPlayer(104), newPlayer(105)

---------------------------------------------------------------------------------------------------------------------
-- 2. Each step logs once, in order; replay, respawn and rejoin log nothing again.
---------------------------------------------------------------------------------------------------------------------
scenario("training funnel", function()
	join(h, ana); poll(h)
	h.handler(ana, { action = "Signal", signal = "Light" })
	h.handler(ana, { action = "Signal", signal = "Deathblow", step = 9 })
	check("a client packet claiming a step it cannot prove logs nothing", #onboarding(ana) == 0)
	for n = 1, 10 do prove(h, ana, n) end
	check("the ten proofs finish the training", ana.Attrs.AsuraTutorial == "Complete")
	check("each training step logs one onboarding funnel step, numbered 1 to 10 in order", numberedInOrder(onboarding(ana), 1, 10))

	local before = #calls
	h.handler(ana, { action = "Replay" })
	for n = 1, 10 do prove(h, ana, n) end
	check("a replayed training is played through again", ana.Attrs.AsuraTutorial == "Complete")
	check("a replayed training logs nothing", #calls == before and #onboarding(ana) == 10)

	leave(ana); join(h, ana); poll(h)
	for n = 1, 10 do prove(h, ana, n) end
	check("a rejoin with finished training logs nothing", #calls == before)

	join(h, bo); poll(h)
	for n = 1, 3 do prove(h, bo, n) end
	h.entities[bo.UserId] = newEntity() -- respawned body
	for n = 4, 5 do prove(h, bo, n) end
	leave(bo); poll(h)
	join(h, bo); poll(h) -- training resumes from the saved record at Rally
	check("a rejoin resumes from the saved record", Rules.current(Rules.parse(bo.Attrs.AsuraTutorial)).Id == "Rally")
	for n = 1, 10 do prove(h, bo, n) end
	check("respawn and rejoin mid-training log each step once, still in order", bo.Attrs.AsuraTutorial == "Complete" and numberedInOrder(onboarding(bo), 1, 10))
end)

---------------------------------------------------------------------------------------------------------------------
-- 3. Skip records the step reached, once; nothing once training is over.
---------------------------------------------------------------------------------------------------------------------
scenario("training skip", function()
	join(h, cy); poll(h)
	for n = 1, 2 do prove(h, cy, n) end
	h.handler(cy, { action = "Skip" })
	local skips = customs(cy, "TrainingSkipped")
	check("Skip logs TrainingSkipped once with the step reached", cy.Attrs.AsuraTutorial == "Skipped" and #skips == 1 and skips[1].Args[3] == 1
		and skips[1].Args[4].CustomField01 == "Guard" and count(skips[1].Args[4]) == 1)
	h.handler(cy, { action = "Replay" }); prove(h, cy, 1); h.handler(cy, { action = "Skip" })
	check("a second skip after a replay logs nothing", #customs(cy, "TrainingSkipped") == 1 and #onboarding(cy) == 2)
	h.handler(ana, { action = "Skip" })
	check("Skip after finishing the training logs nothing", #customs(ana, "TrainingSkipped") == 0)
end)

---------------------------------------------------------------------------------------------------------------------
-- 4. Fought, Read and Forged: once each, only when newly earned, never as a reward.
---------------------------------------------------------------------------------------------------------------------
scenario("opening milestones", function()
	h.profiles[dee.UserId] = newProfile()
	local p = h.profiles[dee.UserId]
	p.weaponMastery.Katana = 12 -- Fought before this server saw the player
	p.qiEssence = 50
	local essence = p.qiEssence
	join(h, dee); poll(h)
	check("a milestone already held on joining logs nothing", #customs(dee, "OpeningMilestone") == 0)
	p.inventory.LoreEntries.Pillars = true; poll(h); poll(h)
	local got = customs(dee, "OpeningMilestone")
	check("Read logs once when first earned", #got == 1 and got[1].Args[4].CustomField01 == "Read" and got[1].Args[3] == 1)
	p.inventory.Weapons.Katana = { Level = 1 }; poll(h)
	p.inventory.Weapons.Katana.Level = 0; poll(h); p.inventory.Weapons.Katana.Level = 2; poll(h)
	got = customs(dee, "OpeningMilestone")
	check("Forged logs once, even when the flag drops and returns", #got == 2 and got[2].Args[4].CustomField01 == "Forged")
	check("milestones grant nothing", p.qiEssence == essence and count(p.weaponMastery) == 1)

	join(h, eve); poll(h) -- nothing earned yet
	leave(eve)
	h.profiles[eve.UserId].inventory.LoreEntries.Pillars = true -- earned on another server
	join(h, eve); poll(h); poll(h)
	check("a milestone earned elsewhere is a baseline on rejoin, not logged here", #customs(eve, "OpeningMilestone") == 0)

	local loading, broken = newPlayer(106), newPlayer(107)
	table.insert(roster, loading) -- no profile yet
	table.insert(roster, broken)
	h.profiles[broken.UserId] = { souls = newProfile().souls } -- no inventory to read
	h.entities[broken.UserId] = newEntity()
	poll(h)
	check("a missing or unreadable profile never breaks the training loop", broken.Attrs.AsuraTutorial == "" and #customs(broken, "OpeningMilestone") == 0)
	leave(loading); leave(broken)
end)

---------------------------------------------------------------------------------------------------------------------
-- 5. A throwing or yielding AnalyticsService, and a build without Telemetry.
---------------------------------------------------------------------------------------------------------------------
scenario("failing service", function()
	table.clear(roster)
	mode, warnings = "throw", 0
	local h2 = newTutorial(loadTelemetry())
	local fay = newPlayer(201)
	local before = #calls
	local ok, err = pcall(function()
		join(h2, fay); poll(h2)
		for n = 1, 10 do prove(h2, fay, n) end
	end)
	local finished = fay.Attrs.AsuraTutorial == "Complete" and h2.profiles[fay.UserId].souls.world.tutorial.Complete == true
	local ok2 = pcall(function()
		h2.handler(fay, { action = "Replay" }); prove(h2, fay, 1); h2.handler(fay, { action = "Skip" })
		h2.profiles[fay.UserId].inventory.LoreEntries.Pillars = true; poll(h2)
	end)
	mode = "record"
	check("a throwing AnalyticsService never throws into the tutorial (" .. tostring(err) .. ")", ok and ok2)
	check("training still finishes and saves while every report fails", finished and fay.Attrs.AsuraTutorial == "Skipped")
	check("the failing service was really called", #calls - before >= 12)
	check("failures warn once per server, not once per report", warnings == 1)

	mode = "yield"
	local h3 = newTutorial(loadTelemetry())
	local gus = newPlayer(301)
	before = #calls
	local ok3 = pcall(function() join(h3, gus); poll(h3); prove(h3, gus, 1); prove(h3, gus, 2) end)
	mode = "record"
	check("a yielding AnalyticsService never holds up the caller", ok3 and gus.Attrs.AsuraTutorial == "LockOn,Light" and #calls == before + 2)

	local h4 = newTutorial(nil)
	local hal = newPlayer(401)
	before = #calls
	join(h4, hal); poll(h4)
	for n = 1, 10 do prove(h4, hal, n) end
	check("a build without the Telemetry module trains the same and logs nothing", hal.Attrs.AsuraTutorial == "Complete" and #calls == before)
	table.clear(roster)
end)

---------------------------------------------------------------------------------------------------------------------
-- 6. WorldService boss outcome hooks: endFight, updateGates and the PlayerRemoving handler, as written.
---------------------------------------------------------------------------------------------------------------------
local function excerpt(startText: string, endText: string, from: number?): string
	local a = assert(string.find(WS, startText, from or 1, true), "WorldService has no " .. startText)
	local b = assert(string.find(WS, endText, a, true), "WorldService: no end for " .. startText)
	return string.sub(WS, a, b + #endText - 1)
end
local requireLine = assert(string.match(WS, "\n(local hasTelemetry, Telemetry = [^\n]*)"), "WorldService loads Telemetry")
local removingText = excerpt("function(player: Player)", "\n\tend))", assert(string.find(WS, "Players.PlayerRemoving:Connect(", 1, true)))
local chunk = requireLine .. "\n" .. excerpt("local function endFight(", "\nend\n") .. excerpt("local function updateGates()", "\nend\n")
	.. "local onRemoving = " .. string.sub(removingText, 1, #removingText - 2) .. "\nreturn endFight, updateGates, onRemoving, hasTelemetry\n"
local gateId, gate
for id, g in World.FogGates do if World.Bosses[g.Boss] then gateId, gate = id, table.clone(g); break end end
assert(gateId, "a fog gate with a boss")
gate.Summons = nil -- the sealed-arena path; the lake summons is not under test here
local BOSS = gate.Boss

local function newBossWorld(telemetry: any?): any
	local w = { fights = {}, sessions = {}, entities = {}, queue = {}, cues = {}, bossPresent = true }
	local env = {
		script = { Parent = { FindFirstChild = function(_, name) return if name == "Telemetry" and telemetry then TELEMETRY_MODULE else nil end } },
		require = function(m) if m == TELEMETRY_MODULE then return telemetry end; error("require(" .. tostring(m) .. ")") end,
		World = { FogGates = { [gateId] = gate }, Bosses = World.Bosses }, fights = w.fights, sessions = w.sessions, armed = {}, cameIn = {},
		lake = { State = "Idle", Summoners = {} }, LakeRules = { step = function(s) return s end }, setLake = function() end, tickLake = function() end,
		setGate = function() end, toCFrame = function(p) return p end, Vector3 = V3, running = true, task = spawnTask,
		EncounterHandoff = { forget = function() end, release = function() end },
		publish = function() end, flush = function() end, flushPending = function() return false end, destroyStain = function() end,
		enqueue = function(s, kind) table.insert(w.queue, { UserId = s.UserId, Kind = kind }) end,
		BossArenas = { loot = function() end }, BossRules = BossRules, startFight = function() end,
		inBounds = function() return true end, entityPosition = function() return nil end,
		Characters = { Cue = function(kind) table.insert(w.cues, kind) end, GetEntity = function(id) return w.entities[id] end,
			Teleport = function() end, IsInDuel = function() return false end },
		AI = { DespawnBoss = function() end, PreviewBoss = function() end, SetBossTargets = function() end, IsBossPresent = function() return w.bossPresent end },
	}
	w.endFight, w.updateGates, w.onRemoving, w.hasTelemetry = luau.load(chunk, { debugName = "WorldService.bossHooks", environment = env })()
	return w
end
local function fighter(state: string?, respawning: boolean?): any
	return { Root = { Position = V3.new(0, 0, 0) }, Fighter = { State = state or "Idle" }, Respawning = respawning }
end
-- A sealed fight with these players inside; entity kinds: "alive", "ko", "respawning" or "gone".
local function seal(w: any, roles: { [any]: string })
	local participants = {}
	for player, role in roles do
		local id = player.UserId
		participants[id] = true
		w.sessions[id] = { UserId = id, Player = player, Bosses = {}, Unpaid = {}, Fight = gateId, Leaving = false, Processing = false }
		w.entities[id] = if role == "gone" then nil else fighter(if role == "ko" then "KO" else "Idle", role == "respawning")
	end
	w.fights[gateId] = { BossId = BOSS, Gate = gate, Participants = participants, BossEntity = -9 }
end
local function outcomes(player: any): { any }
	local list = {}
	for _, c in calls do
		if c.Kind == "Custom" and c.Args[1] == player and (c.Args[2] == "BossWon" or c.Args[2] == "BossLost") then table.insert(list, c) end
	end
	return list
end

scenario("boss outcomes", function()
	local T5 = loadTelemetry()
	local w = newBossWorld(T5)
	check("WorldService's Telemetry line loads the mapped module", w.hasTelemetry == true)
	local ivy, jun = newPlayer(501), newPlayer(502)
	seal(w, { [ivy] = "alive", [jun] = "alive" })
	w.endFight(gateId, true)
	local won = outcomes(ivy)
	check("a boss win logs one BossWon carrying the boss id", #won == 1 and won[1].Args[2] == "BossWon" and won[1].Args[3] == 1
		and won[1].Args[4].CustomField01 == BOSS and count(won[1].Args[4]) == 1)
	check("every surviving participant logs its own win", #outcomes(jun) == 1 and outcomes(jun)[1].Args[2] == "BossWon")
	check("the win is still saved as before", #w.queue == 2 and w.queue[1].Kind == "BossDefeat" and w.sessions[ivy.UserId].Bosses[BOSS] == true)

	local ko, stay, gone, waking = newPlayer(503), newPlayer(504), newPlayer(505), newPlayer(506)
	seal(w, { [ko] = "ko", [stay] = "alive", [gone] = "gone", [waking] = "respawning" })
	w.updateGates(); w.updateGates()
	local function lost(player: any, how: string): boolean
		local list = outcomes(player)
		return #list == 1 and list[1].Args[2] == "BossLost" and list[1].Args[4].CustomField01 == BOSS and list[1].Args[4].CustomField02 == how
	end
	check("a knockout inside the arena logs one BossLost (Fell) with the boss id", lost(ko, "Fell") and lost(waking, "Fell"))
	check("a body gone from the fight logs one BossLost (Left)", lost(gone, "Left"))
	check("a fighter still standing logs nothing yet", #outcomes(stay) == 0 and w.fights[gateId] ~= nil)
	w.onRemoving(stay)
	check("leaving the game mid-fight logs one BossLost (Left)", lost(stay, "Left"))
	check("the emptied fight resets without logging a win", w.fights[gateId] == nil and #outcomes(stay) == 1 and table.find(w.cues, "BossReset") ~= nil)

	local kit = newPlayer(507)
	seal(w, { [kit] = "alive" })
	w.bossPresent = false
	w.updateGates()
	check("a fight reset because the boss is gone logs nothing", w.fights[gateId] == nil and #outcomes(kit) == 0)
	w.onRemoving(kit)
	check("leaving after the fight ended logs nothing", #outcomes(kit) == 0)

	mode = "throw"
	local lee = newPlayer(508)
	seal(w, { [lee] = "alive" })
	local ok = pcall(w.endFight, gateId, true)
	mode = "record"
	check("a throwing AnalyticsService never breaks a boss win or its save", ok and w.sessions[lee.UserId].Bosses[BOSS] == true and w.queue[#w.queue].UserId == lee.UserId)

	local unmapped = newBossWorld(nil)
	local mo = newPlayer(509)
	local before = #calls
	seal(unmapped, { [mo] = "alive" })
	unmapped.endFight(gateId, true)
	check("without the Telemetry module a boss win plays the same and logs nothing", unmapped.hasTelemetry == false
		and unmapped.sessions[mo.UserId].Bosses[BOSS] == true and #calls == before)
end)

---------------------------------------------------------------------------------------------------------------------
-- 7. Across every report: once per step, the Player only as the first argument, fixed ids, few event names.
---------------------------------------------------------------------------------------------------------------------
do
	local seen, repeated = {}, false
	for _, c in calls do
		if c.Kind == "Onboarding" then
			local key = tostring(c.Args[1].UserId) .. ":" .. tostring(c.Args[2])
			repeated = repeated or seen[key] == true
			seen[key] = true
		end
	end
	check("no player logs any onboarding step twice in the whole run", not repeated)
	check("no report reads a player's name", personalReads == 0)
	local allowed = {}
	for _, step in Rules.Steps do allowed[step.Id] = true end
	for _, name in T.Events do allowed[name] = true end
	for _, word in { "Fought", "Read", "Forged", "Fell", "Left" } do allowed[word] = true end
	for id in World.Bosses do allowed[id] = true end
	local clean = #calls > 0
	for _, c in calls do
		clean = clean and type(c.Args[1]) == "table" and c.Args[1].UserId ~= nil
		for i = 2, c.Args.n do
			local v = c.Args[i]
			if type(v) == "string" then
				clean = clean and allowed[v] == true
			elseif type(v) == "table" then
				for k, field in v do clean = clean and (k == "CustomField01" or k == "CustomField02") and allowed[field] == true end
			elseif type(v) ~= "number" then
				clean = false
			end
		end
	end
	check("every report carries the Player first and only fixed ids from code after it", clean)
	local names, declared = {}, true
	for _, c in calls do if c.Kind == "Custom" then names[c.Args[2]] = true end end
	for name in names do declared = declared and T.Events[name] == name end
	check("custom events use only the declared names, fewer than ten", declared and count(T.Events) < 10 and count(names) == count(T.Events))
	local funnel = 0
	for _, c in calls do if c.Kind == "Funnel" then funnel += 1 end end
	check("no recurring funnel is logged", funnel == 0)
end

---------------------------------------------------------------------------------------------------------------------
-- 8. Source: one way into AnalyticsService, current Log* names, guarded loading and the hooks in place.
---------------------------------------------------------------------------------------------------------------------
do
	local function walk(dir: string, out: { string }): { string }
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then walk(path, out) elseif string.sub(name, -5) == ".luau" then table.insert(out, path) end
		end
		return out
	end
	local users = {}
	for _, path in walk("src", {}) do if string.find(src(path), "AnalyticsService", 1, true) then table.insert(users, path) end end
	check("AnalyticsService is named only in Telemetry", #users == 1 and users[1] == "src/server/Services/Telemetry.luau")
	local clientUses = 0
	for _, path in walk("src/client", {}) do if string.find(src(path), "Telemetry", 1, true) then clientUses += 1 end end
	check("no client script reaches Telemetry", clientUses == 0)
	check("Telemetry uses the current Log* calls and no deprecated Fire* call", string.find(TELEMETRY, ":LogOnboardingFunnelStepEvent(", 1, true)
		and string.find(TELEMETRY, ":LogCustomEvent(", 1, true) and not string.find(TELEMETRY, ":Fire", 1, true))
	check("Telemetry is strict", string.sub(TELEMETRY, 1, 9) == "--!strict")
	local guarded = 'pcall(function() return require(script.Parent:FindFirstChild("Telemetry") :: ModuleScript) :: any end)'
	check("TutorialService and WorldService load Telemetry guarded, so an unmapped build still runs",
		string.find(TS, guarded, 1, true) and string.find(WS, guarded, 1, true) and not string.find(TS, "script.Parent.Telemetry", 1, true)
		and not string.find(WS, "script.Parent.Telemetry", 1, true))
	check("TutorialService reports at its three proof points", occurrences(TS, "Telemetry.trainingStep(") == 1
		and occurrences(TS, "Telemetry.trainingSkipped(") == 1 and occurrences(TS, "Telemetry.opening(") == 1)
	check("WorldService has one win hook and the two loss hooks", occurrences(WS, "Telemetry.bossWon(") == 1 and occurrences(WS, "Telemetry.bossLost(") == 2)
end

scenario("new opening funnel", function()
	local T2, fay = loadTelemetry(), newPlayer(160)
	T2.trainingStep(fay, Rules.Steps[1].Id)
	openingOn = true
	local gus = newPlayer(161)
	T2.openingStep(gus, Opening.Funnel.LoanOn, "LoanOn")
	T2.openingStep(gus, Opening.Funnel.LoanOn, "LoanOn")
	T2.trainingStep(gus, Rules.Steps[1].Id)
	openingOn = false
	local f, g = onboarding(fay), onboarding(gus)
	check("switch off: training keeps its numbers", #f == 1 and f[1].Args[2] == 1)
	check("switch on: the opening logs its step once, training moves up", #g == 2 and g[1].Args[2] == Opening.Funnel.LoanOn and g[1].Args[3] == "LoanOn"
		and g[2].Args[2] == 1 + Opening.TrainingOffset and g[2].Args[3] == Rules.Steps[1].Id)
end)

print(string.format("telemetry: %d passed, %d failed", passed, failed))
if failed > 0 then error("telemetry regression failed") end
