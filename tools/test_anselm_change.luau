--!nonstrict
-- Anselm's long change (AnselmScenes), offline: the real beginTransition, finishTransition, Hold and the head of updateBoss (cut from
-- AIService), the real EncounterHandoff, BossHandoff and CombatRules on stub bodies. Who gets the long scene, that nobody acts or is
-- hurt while it runs, how skipping, leaving and falling end it, and that with the switch off the change is today's.
-- Run: python3 tools/lune_compat.py tools/test_anselm_change.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local World = require("../src/shared/WorldDefinitions")
local HandoffRules = require("../src/shared/BossHandoff")
local BossRules = require("../src/shared/BossEncounterRules")
local Combat = require("../src/simulation/CombatRules")
local Shim = require("./roblox_shim")
local Vector3, CFrame = Shim.Vector3, Shim.CFrame
local passed, failed = 0, 0
local function check(name, ok) if ok then passed += 1 else failed += 1; print("FAIL " .. name) end end
local function near(a, b) return math.abs(a - b) < 1e-6 end
local function cut(source, from, to)
	local a = string.find(source, from, 1, true)
	local b = a and string.find(source, to, a + #from, true)
	assert(a and b, "slice not found: " .. from)
	return string.sub(source, a, b - 1)
end

local place = {}
local studio = true
local Scenes = luau.load(fs.readFile("src/shared/AnselmScenes.luau"), { environment = {
	game = { GetService = function() return { IsStudio = function() return studio end } end },
	workspace = { GetAttribute = function(_, name) return place[name] end } } })()
check("the scenes are off as shipped, and on only in a Studio session that asks", Scenes.Enabled == false and not Scenes.on())
place.AsuraAnselmScenes = true
check("the switch turns them on in Studio", Scenes.on())
studio = false
check("an attribute alone turns nothing on for players", not Scenes.on())
studio = true

local now, actors, cues, waves, bodies, asked, seen = 100, {}, {}, {}, {}, {}, {}
local Characters = {
	Now = function() return now end, GetEntity = function(id) return actors[id] end,
	Cinematic = function(id, seconds) if actors[id] then Combat.cinematic(actors[id].Fighter, now, seconds) end end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Id = id, Data = data }) end,
	Teleport = function(id, to) actors[id].Root.Position = to.Position; actors[id].Root.Look = to.LookVector end,
}
local Handoff = luau.load(fs.readFile("src/server/Services/EncounterHandoff.luau"), { environment = {
	game = { GetService = function() return { WaitForChild = function() return { Shared = { BossHandoff = HandoffRules } } end } end },
	script = { Parent = { CharacterService = Characters } }, require = function(m) return m end } })()
-- the real lists of blows that wait for a late parry, and what empties them
local waiting = { sword = {}, boss = {} }
Characters.CallOff = luau.load("local Service = {}\n" .. cut(fs.readFile("src/server/CharacterService.luau"), "function Service.CallOff(", "-- Chain and launch attacks") .. "\nreturn Service.CallOff",
	{ environment = { pendingContacts = waiting.sword, bossContacts = waiting.boss } })()
-- the real timetable of his named attacks
local schedules = {}
local mind = false -- his own mind for the first form is switched on
local Tactics = luau.load("local Tactics = {}\n" .. cut(fs.readFile("src/server/Services/BossTactics.luau"), "function Tactics.hold(", "function Tactics.step(") .. "\nreturn Tactics",
	{ environment = { schedules = schedules, Anselm = { on = function(_, phase) return mind and phase ~= 2 end, leads = function() return false end } } })()
Tactics.reset = function(id) schedules[id] = nil end
local boss = World.Bosses.GrandmasterShen
local agents = {}
local source = fs.readFile("src/server/Services/AIService.luau")
local AI = luau.load(table.concat({
	cut(source, "-- Whether this player sees a scene for the first time", "-- Bosses spread their attention"),
	cut(source, "local function playScene(", '	if f.State ~= "DeathblowVictim"') .. "	return false\nend",
	cut(source, "function AIService.Hold(", "function AIService.SetBossTargets("),
}, "\n") .. "\nreturn { begin = beginTransition, step = updateBoss, first = AIService.SetFirstTime }", { environment = {
	AIService = {}, World = World, agents = agents, Characters = Characters, Handoff = Handoff, HandoffRules = HandoffRules, Scenes = Scenes, BossRules = BossRules,
	BossTactics = Tactics, Vector3 = Vector3, CFrame = CFrame,
	BossDuo = { members = function() return { -1 } end },
	BossAppearance = { stage = function(_, index, reveal, duration) table.insert(bodies, { "stage", index, reveal, duration }) end,
		phase = function(_, _, index) table.insert(bodies, { "phase", index, now }) end },
	setMode = function(agent, mode) agent.Mode = mode end,
	applyPhase = function(agent, _, index) agent.Applied = index end,
	scheduleShockwave = function(_, _, at, _, earliest) table.insert(waves, { At = at, Earliest = earliest }) end,
	releaseShockwave = function() end,
} })()
AI.first(function(id, scene) asked[id] = scene; if seen[id] then return false end; seen[id] = true; return true end)

local function start(ids, fallen)
	now += 100
	Handoff.forget(boss.Id)
	table.clear(actors); table.clear(cues); table.clear(waves); table.clear(bodies); table.clear(asked)
	local allowed = {}
	for _, id in ids do allowed[id] = true; actors[id] = { Fighter = Combat.new(id, "Jian", now), Root = { Position = Vector3.new(0, 0, 20) } } end
	if fallen then actors[fallen].Fighter.State = "KO" end
	local marks = { [BossRules.PhaseTimelineAttribute] = "running", AsuraTelegraph = "Perilous|Skyfall|1" }
	for _, list in waiting do table.clear(list) end
	for _, id in { 1, 77 } do table.insert(waiting.sword, { Defender = { Id = id } }); table.insert(waiting.boss, { Target = id }) end
	local self = { Id = -1, Fighter = Combat.new(-1, "Guandao", now), Root = { Position = Vector3.new(0, 1.15, 0) }, Model = { SetAttribute = function(_, k, v) marks[k] = v end } }
	self.Fighter.BurnRate, self.Fighter.BurnUntil = 5, now + 4
	actors[-1] = self
	local agent = { Id = -1, Allowed = allowed, Phase = 1, TransitionEnd = math.huge, Rng = { NextNumber = function(_, a) return a end } }
	agents[-1] = agent
	AI.begin(agent, boss, 2, self, now)
	return agent, self, marks, now
end
local function run(agent, self, till)
	while now < till - 1e-9 do now = math.min(now + 1 / 60, till); AI.step(agent, boss, self, now) end
end
local function helpless(id)
	local f = actors[id].Fighter
	local hp = f.ActiveHP
	local struck = Combat.applyArea(Combat.new(99, "Jian", now), f, now, 40, 20, true, true, {})
	Combat.tryAttack(f, "Light", now)
	return struck == "Whiff" and f.ActiveHP == hp and f.State == "Recovery" and f.Move == nil
end
local L, BODY = Scenes.Change.Length, Scenes.Change.Body

place.AsuraAnselmScenes = "Wake"
check("the awakening alone: it is on, his change is not", Scenes.on() and Scenes.on("Wake") and not Scenes.on("Change"))
for file, wrong in { ["server/Services/WorldService"] = "Change", ["server/Services/AIService"] = "Wake", ["server/Services/BossSkin"] = "Wake" } do
	local text = fs.readFile("src/" .. file .. ".luau")
	check(file .. " asks for its own scene", string.find(text, `Scenes.on("{if wrong == "Wake" then "Change" else "Wake"}")`, 1, true) ~= nil and not string.find(text, `Scenes.on("{wrong}")`, 1, true))
end
place.AsuraAnselmScenes = "anything"
check("a word that names no scene switches nothing on", not Scenes.on() and not Scenes.on("Wake"))
for _, mode in { false, "Wake" } do -- switched off, or the awakening alone: the numbers of today
	place.AsuraAnselmScenes = mode or nil
	table.clear(asked)
	local agent, _, _, t = start({ 1 })
	local d = cues[1].Data
	check("off: nobody is asked what he has seen", next(asked) == nil)
	check("off: today's cue", d.duration == 2.4 and d.reveal == 0.9 and d.shot == 1.2 and d.scene == nil)
	check("off: today's wave, no sooner than it may fall", #waves == 1 and near(waves[1].Earliest, t + 1.2 + 0.35 + 0.9))
	check("off: today's lock, body and end", near(actors[1].Fighter.InvulnerableUntil, t + 1.55) and near(actors[-1].Fighter.InvulnerableUntil, t + 2.4)
		and bodies[1][3] == 0.9 and bodies[1][4] == 2.4 and near(agent.TransitionEnd, t + 2.4))
	check("off: blows on their way, his mark and his burn stay as they are", #waiting.sword == 2 and #waiting.boss == 2 and actors[-1].Fighter.BurnUntil == t + 4)
	Handoff.skip(1)
	check("off: skipping never shortened his change, and does not now", near(agent.TransitionEnd, t + 2.4) and near(actors[-1].Fighter.InvulnerableUntil, t + 2.4))
	place.AsuraAnselmScenes = true
end
do -- one who has never seen it
	local agent, self, marks, t = start({ 1 })
	local d = cues[1].Data
	local ends = t + L + HandoffRules.Blend
	check("new player: the long scene, told to the client", d.scene == "SceneAnselmChange" and d.shot == L and d.reveal == BODY and near(d.duration, L + HandoffRules.Blend))
	check("new player: the client's clock gets the long times", bodies[1][3] == BODY and near(bodies[1][4], L + HandoffRules.Blend))
	check("new player: no wave and no warning of one", #waves == 0 and agent.Shockwave == nil)
	check("new player: a blow that already touched him and waited for his parry is called off, a stranger's is not",
		#waiting.sword == 1 and waiting.sword[1].Defender.Id == 77 and #waiting.boss == 1 and waiting.boss[1].Target == 77)
	check("new player: the mark of the blow he broke off is gone, and he burns no longer", marks.AsuraTelegraph == nil and self.Fighter.BurnUntil == 0)
	local safe = true
	for _, at in { 0.1, 3, BODY - 0.05, BODY + 0.05, 10, L, L + 0.3 } do
		run(agent, self, t + at)
		safe = safe and helpless(1) and helpless(-1) and agent.Applied == nil
	end
	check("new player: neither he nor the player can strike or be struck, from first to last", safe)
	check("new player: the new body comes once, at its moment", #bodies == 2 and bodies[2][1] == "phase" and bodies[2][3] - (t + BODY) < 1 / 60 + 1e-6)
	run(agent, self, ends + 0.02)
	check("new player: then he fights as the Host", agent.Applied == 2 and agent.Mode == "Combat" and agent.TransitionEnd == math.huge)
	check("new player: and starts nothing before it can be read", near(schedules[-1].Next, ends) and near(agent.HoldUntil, ends + HandoffRules.Lead * 0.5))
	mind = true
	Handoff.forget(boss.Id); table.clear(seen)
	local led, _, _, from = start({ 1 })
	check("his own mind led the first form: today's rules begin the second one no sooner", near(led.HoldUntil, from + L + HandoffRules.Blend + HandoffRules.Lead * 0.5), led.HoldUntil - from)
	mind = false
	start({ 1 })
	check("the second time: the short change", cues[1].Data.scene == nil and cues[1].Data.duration == 2.4 and #waves == 1)
end
do -- those who stand far off are brought near while the lens is on him alone; he keeps his place
	table.clear(seen)
	local C = Scenes.Change
	local agent, self, _, t = start({ 1, 2, 3, 4 }, 4)
	local at = { Vector3.new(60, 0, 80), Vector3.new(0, 0, -C.Reach + 1), Vector3.new(-90, 3, 0), Vector3.new(70, 0, 0) }
	for id, p in at do actors[id].Root.Position = p end
	run(agent, self, t + 2)
	Handoff.skip(3)
	run(agent, self, t + C.Near - 0.05)
	check("before its moment nobody is moved", actors[1].Root.Position == at[1])
	run(agent, self, t + C.Near + 0.05)
	local to = actors[1].Root.Position
	check("whoever stands far off is brought near, on the line between them, and looks at him", near(to.X, C.Reach * 0.6) and near(to.Z, C.Reach * 0.8) and actors[1].Root.Look.X < 0)
	check("whoever is near enough stays", actors[2].Root.Position == at[2])
	check("whoever has skipped stays, and so does one who lies fallen", actors[3].Root.Position == at[3] and actors[4].Root.Position == at[4])
	check("he himself is not moved", self.Root.Position == Vector3.new(0, 1.15, 0))
	actors[1].Root.Position = at[1]
	run(agent, self, t + C.Walk)
	check("it happens once", actors[1].Root.Position == at[1])
end
do -- three from the same side, and one who falls after it has begun
	table.clear(seen)
	local agent, self, _, t = start({ 1, 2, 3, 4 })
	for id, p in { Vector3.new(40, 0, 0), Vector3.new(60, 0, 0), Vector3.new(90, 0, 2), Vector3.new(70, 0, 0) } do actors[id].Root.Position = p end
	run(agent, self, t + Scenes.Change.Near - 0.05)
	actors[4].Fighter.State = "KO"
	run(agent, self, t + Scenes.Change.Near + 0.05)
	local least, far = math.huge, 0
	for a = 1, 3 do
		far = math.max(far, math.abs((actors[a].Root.Position * Vector3.new(1, 0, 1)).Magnitude - Scenes.Change.Reach))
		for b = 1, a - 1 do least = math.min(least, (actors[a].Root.Position - actors[b].Root.Position).Magnitude) end
	end
	check("friends from one side stand beside one another, not in one another, and equally far off", least >= 5 and far < 0.01)
	check("who falls before that moment is left where they lie", actors[4].Root.Position == Vector3.new(70, 0, 0))
end
for _, late in { false, true } do -- led by his own mind he walks before the picture is back with them
	table.clear(seen)
	local leads = Tactics.leads
	Tactics.leads = function() return true end
	local agent, self, marks, t = start({ 1 })
	local f = self.Fighter
	run(agent, self, t + Scenes.Change.Walk - 0.05)
	Combat.step(f, now, 1 / 60, {})
	check("until then he is held", agent.Applied == nil and f.State == "Recovery")
	run(agent, self, t + Scenes.Change.Walk + 0.05)
	Combat.step(f, now, 1 / 60, {})
	check("then his mind may lead him, and his body no longer plays the change", agent.Applied == 2 and agent.TransitionEnd == math.huge and f.State == "Idle" and marks[BossRules.PhaseTimelineAttribute] == nil)
	if late then Handoff.skip(1) end
	run(agent, self, t + L + (if late then 0 else 0.3))
	Combat.step(f, now, 1 / 60, {})
	check("nothing holds him again, not even a late skip" .. tostring(late), agent.HoldUntil < now and f.State == "Idle")
	check("nothing hurts him until they are free", Combat.applyArea(Combat.new(99, "Jian", now), f, now, 40, 20, true, true, {}) == "Whiff")
	run(agent, self, t + L + HandoffRules.Blend + 0.05)
	check("then he can be hurt", Combat.applyArea(Combat.new(99, "Jian", now), f, now, 40, 20, true, true, {}) ~= "Whiff")
	Tactics.leads = leads
end
do -- one newcomer among friends; both watch, one skips, then the other
	local agent, self, marks, t = start({ 1, 2 })
	check("one newcomer: everybody in the ring gets it whole", cues[1].Data.scene ~= nil and helpless(1) and helpless(2) and seen[2])
	run(agent, self, t + 2)
	Handoff.skip(1)
	run(agent, self, t + 5)
	check("one of two skips: he is free, the other watches on, the boss still can't be hurt", actors[1].Fighter.InvulnerableUntil < now and helpless(2) and helpless(-1) and near(agent.TransitionEnd, t + L + HandoffRules.Blend))
	Handoff.skip(2)
	run(agent, self, t + 5.05)
	check("both have skipped: the new body stands there at once, and its clip is not played late", bodies[2] ~= nil and bodies[2][2] == 2 and marks[BossRules.PhaseTimelineAttribute] == nil)
	check("both have skipped: he is held no longer than their cameras need", near(agent.TransitionEnd, t + 5 + HandoffRules.Blend) and near(agent.HoldUntil, agent.TransitionEnd + HandoffRules.Lead * 0.5))
	local s = schedules[-1]
	check("both have skipped: his named attacks come forward with him", near(s.Next, agent.TransitionEnd) and near(s.NextClose, agent.TransitionEnd) and near(s.FarSince, agent.TransitionEnd))
	run(agent, self, t + 5.5)
	check("both have skipped: the fight goes on once, in his second form", agent.Applied == 2 and #bodies == 2 and agent.Scene == nil)
end
do -- skipped after the new body has come
	seen[1] = nil
	local agent, self, _, t = start({ 1 })
	run(agent, self, t + 9)
	Handoff.skip(1)
	run(agent, self, t + 9.5)
	check("skipped late: no second new body, and he fights", #bodies == 2 and agent.Applied == 2)
end
do -- the last one watching leaves; the friend who had skipped does not wait
	seen[1], seen[2] = nil, nil
	local agent, self, _, t = start({ 1, 2 })
	Handoff.skip(1)
	run(agent, self, t + 2)
	Handoff.release(2)
	run(agent, self, t + 2.5)
	check("the last one watching leaves: the fight goes on for the other", agent.Applied == 2)
end
do -- leaving the game: the player is out of the fight's list before its own loop could release him
	local gone = cut(fs.readFile("src/server/Services/WorldService.luau"), "Players.PlayerRemoving:Connect(", "if not s.Processing and not flushPending(s)")
	check("whoever leaves the game is released from the scene too", string.find(gone, "EncounterHandoff.release(player.UserId)", 1, true) ~= nil)
end
do -- somebody lies fallen in the ring
	seen[1], seen[2] = nil, nil
	start({ 1, 2 }, 2)
	check("one who lies fallen is not noted as having seen it, and stays down", seen[1] == true and seen[2] == nil and actors[2].Fighter.State == "KO")
	seen[1] = true
	start({ 1, 2 }, 2)
	check("he alone does not call the long scene for the rest", cues[1].Data.scene == nil)
end
do -- another boss
	seen[1] = nil
	table.clear(asked)
	local other = World.Bosses.VenerableBaize
	local kept = boss
	boss = other
	start({ 1 })
	boss = kept
	check("another boss's change is his own", cues[1].Data.scene == nil and next(asked) == nil)
end

-- WorldService answers whether it is the first time, saves it, and tells no player that he has discovered a place.
do
	local world = fs.readFile("src/server/Services/WorldService.luau")
	local saved, told = {}, nil
	local s = { UserId = 1, Discoveries = { Bellwood = true }, Minibosses = {}, Player = { SetAttribute = function(_, _, v) told = v end } }
	local api = luau.load(cut(world, "local function publishDiscoveries(", "-- Read-only mirror of the guards") .. cut(world, "function WorldService.ReadFind(", "function WorldService.GrantCrewDrop(")
		.. "\nreturn WorldService", { environment = { WorldService = {}, sessions = { [1] = s }, Scenes = Scenes,
		enqueue = function(_, _, run) run({ RecordDiscovery = function(_, _, id) table.insert(saved, id); return true end }) end } })()
	local id = Scenes.Change.Id
	check("asked once: yes, saved; asked again: no", api.ReadFind(1, id) == "Read" and saved[1] == id and api.ReadFind(1, id) == "Known" and #saved == 1)
	check("it is not shown as a place he found", told == "Bellwood")
	check("a player without a loaded save never holds the others for it", api.ReadFind(7, id) ~= "Read")
	check("every scene's name is one the save accepts and the map leaves out", Scenes.Saved[id] == true and string.match(id, "^[%w_]+$") ~= nil)
	check("WorldService hands its answer to the boss", string.find(world, 'AI.SetFirstTime(function(userId: number, scene: string): boolean return WorldService.ReadFind(userId, scene) == "Read" end)', 1, true) ~= nil)
end

print(string.format("anselm change: %d passed, %d failed", passed, failed))
if failed > 0 then error("anselm change regression failed") end
