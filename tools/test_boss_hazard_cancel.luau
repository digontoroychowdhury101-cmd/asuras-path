--!nonstrict
-- Boss hazard waves stop with the attack: the real BossAttackService, BossHazards and BossTactics send one BossHazardCancel
-- for an attack cut short (24 Dec 2026: any attack, since a lane or a burning floor stays to be seen too; before, only one with a ring still
-- due), and the real BossEffects then drops only what is that boss's. Server
-- collaborators and the client clock are stubs, and cues arrive with no latency; this is not a Studio view of the rings.
-- Run from the project root: lune run tools/test_boss_hazard_cancel.luau
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number): boolean return math.abs(a - b) < 1e-6 end

-- Server: a simulation clock, the cue log and the entities an attack reads.
local now = 100
local cues, entities = {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
}
for _, name in { "StopMoving", "SetGuard", "Face", "ApplyBossAttack", "Teleport" } do Characters[name] = function() end end
local function actor(id: number, kind: string, position, encounter: string?)
	local attributes = { AsuraEncounter = encounter }
	local model = {}
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle" }, Model = model, Humanoid = { HipHeight = 6 },
		Root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.new(0, 0, 0) } }
	return entities[id]
end
-- Hester alone has a body in the world here: her spells read her own poise from it (Firm).
local Bosses = { SovereignWu = { Id = "SovereignWu", Spawn = V3.new(0, 3, 0), Arena = { Center = V3.new(0, 0, 0), Size = V3.new(200, 40, 200), Radius = 100 }, Phases = { { Stats = { PoiseArmor = 0.5 } }, { Stats = { PoiseArmor = 0.6 } } } } }
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = { Bosses = Bosses, FogGates = {} } },
		Simulation = { CombatRules = {} } } }
end }
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, approach = function() end,
	step = function() end, partner = function() return nil end }
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } },
	-- An open hall: a thrown stone (Hurl) meets nothing on its way.
	workspace = { Raycast = function() return nil end }, RaycastParams = { new = function() return {} end },
	Enum = { RaycastFilterType = { Exclude = "Exclude" } } })
local Tactics = Scene.load("src/server/Services/BossTactics.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossAttackService = Attacks, BossMotion = Motion } } })

local PLAYER, TITAN, PARTNER, LOCAL = 1, -10, -11, 7
local allowed = { [PLAYER] = true }
actor(PLAYER, "Player", V3.new(50, 3, 60))
local function stepAt(id: number, t: number): boolean now = t; return Attacks.step(id, t) end
local function count(kind: string, from: number, source: number?): number
	local n = 0
	for i = from, #cues do if cues[i].Kind == kind and (source == nil or cues[i].Source == source) then n += 1 end end
	return n
end
local function find(kind: string, from: number)
	for i = from, #cues do if cues[i].Kind == kind then return cues[i] end end
	return nil
end
local function slice(from: number) return table.move(cues, from, #cues, 1, {}) end
-- Starts `attack` a while after the last scenario and returns its impact time.
local function launch(id: number, attack): number
	now += 20
	Attacks.start(id, attack, PLAYER, allowed, now)
	return Rules.impact(now, attack.Windup)
end

-- Client: the real BossEffects on a stepped clock; every drawn ring leaves 32 floor parts at its origin (its top line is
-- counted apart, by height).
local clock, jobs = 0, {}
local clientTask = {
	delay = function(t, f) local job = { At = clock + t, Run = f }; table.insert(jobs, job); return job end,
	cancel = function(job) local i = table.find(jobs, job); if i then table.remove(jobs, i) end end,
}
local function advance(to: number)
	while true do
		local due = nil
		for _, job in jobs do if job.At <= to + 1e-9 and (due == nil or job.At < due.At) then due = job end end
		if not due then break end
		table.remove(jobs, table.find(jobs, due))
		clock = due.At
		due.Run()
	end
	clock = math.max(clock, to)
end
local drawn, screen = {}, Scene.Instance.new("Folder")
local Effects = Scene.load("src/client/Controllers/BossEffects.luau", {
	game = { GetService = function(_, name)
		if name == "TweenService" then return { Create = function() return { Play = function() end } end } end
		if name == "Debris" then return { AddItem = function(_, part)
			local x = math.round(part.Position.X)
			if part.Position.Y < 1 then drawn[x] = (drawn[x] or 0) + 1 end
		end } end
		return { AsurasPath = { Shared = { EffectsPreference = { flash = function(v) return v end } } } }
	end },
	script = { Parent = { WorldStateController = {} } },
	workspace = { CurrentCamera = screen, GetServerTimeNow = function() return clock end },
	task = clientTask,
	TweenInfo = { new = function() return {} end },
})
local state = { LocalId = LOCAL, Get = function() return nil end }
local function rings(x: number): number return math.floor((drawn[x] or 0) / 32) end
local function fresh()
	Effects.clear()
	table.clear(drawn)
	clock = 0
end
-- Delivers server cues at their server times, then runs the client on to `to`. `skip` withholds one kind.
local function replay(list, to: number, skip: string?)
	for _, cue in list do
		if cue.Kind ~= skip then
			advance(cue.Time)
			Effects.cue(cue, state)
		end
	end
	advance(to)
end

-- 1. A stagger between the Titan's two tremor rings: one cancel for that boss, and the second ring never draws.
local tremor = Catalog.Titan[1]
check("the Titan's World Tremor is a two-ring hazard", tremor.Id == "WorldTremor" and tremor.Kind == "Shockwave" and tremor.Repeats == 2
	and near(tremor.Interval, 1.6))
local titan = actor(TITAN, "Boss", V3.new(0, 3, 0), "SlumberingTitan")
local from = #cues + 1
local impact = launch(TITAN, tremor)
stepAt(TITAN, impact - 0.5); stepAt(TITAN, impact); stepAt(TITAN, impact + 0.5)
local hazard = find("BossHazard", from)
check("the hazard cue carries both rings", hazard ~= nil and hazard.Data.repeats == 2 and near(hazard.Data.interval, 1.6) and near(hazard.Time, impact))
titan.Fighter.State = "StanceBroken"
stepAt(TITAN, impact + 0.6)
local cancel = find("BossHazardCancel", from)
check("a stagger between the rings sends one cancel, named for that boss", count("BossHazardCancel", from) == 1 and cancel.Source == TITAN
	and cancel.Data.boss == "SlumberingTitan" and cancel.Data.move == "WorldTremor")
stepAt(TITAN, impact + 0.7); Attacks.cancel(TITAN); Tactics.reset(TITAN)
check("later steps and cancels of the stopped attack send nothing more", count("BossHazardCancel", from) == 1)
fresh(); replay(slice(from), impact + 4)
check("on the client the first ring draws and the second never does", rings(0) == 1)
fresh(); replay(slice(from), impact + 4, "BossHazardCancel")
check("without the cancel the second ring would still draw (control)", rings(0) == 2)
titan.Fighter.State = "Idle"

-- 2. Every attack-cancelling state sends exactly one cancel between the rings.
for _, stagger in { "KO", "StanceBroken", "DeathblowVictim", "Hitstun", "GuardBroken" } do
	local mark = #cues + 1
	local hit = launch(TITAN, tremor)
	stepAt(TITAN, hit); stepAt(TITAN, hit + 0.3)
	titan.Fighter.State = stagger
	stepAt(TITAN, hit + 0.4); stepAt(TITAN, hit + 0.5)
	check(stagger .. " between the rings sends exactly one cancel", count("BossHazardCancel", mark) == 1)
	titan.Fighter.State = "Idle"
end

-- 3. BossTactics' own cancels (reset, enrage, the Colossus kneel) pass through the attack service and cue once each.
local colossus = { Archetype = "Colossus", Phases = { { Attacks = {} } } }
for _, path in { "reset", "enrage", "kneel" } do
	local mark = #cues + 1
	local hit = launch(TITAN, tremor)
	stepAt(TITAN, hit); stepAt(TITAN, hit + 0.3)
	now = hit + 0.4
	if path == "reset" then Tactics.reset(TITAN)
	elseif path == "enrage" then Tactics.enrage(TITAN, {})
	else titan.Fighter.State = "StanceBroken"; Tactics.step(TITAN, colossus, 1, PLAYER, allowed, now) end
	check("Tactics " .. path .. " between the rings sends one cancel", count("BossHazardCancel", mark) == 1
		and (path ~= "kneel" or count("BossKneel", mark) == 1))
	titan.Fighter.State, titan.Humanoid.HipHeight = "Idle", 6
	Tactics.reset(TITAN)
end

-- 4. No cancel when no later ring is due.
local function staggered(attack, offset: number): number
	local mark = #cues + 1
	local start = now + 20
	local hit = launch(TITAN, attack)
	local t = start
	while t + 0.1 < hit + offset do t += 0.1; stepAt(TITAN, t) end
	titan.Fighter.State = "Hitstun"
	stepAt(TITAN, hit + offset)
	titan.Fighter.State = "Idle"
	return count("BossHazardCancel", mark)
end
local hammer, bloodWave = Catalog.Bull[2], Catalog.Chimera[1]
check("the Iron Bull's Colossal Hammer and Shen's Blood Wave are single rings", hammer.Id == "ColossalHammer" and hammer.Repeats == nil
	and bloodWave.Id == "BloodWave" and bloodWave.Repeats == nil)
check("a single-ring hazard staggered mid-ring sends one cancel", staggered(hammer, 0.6) == 1 and staggered(bloodWave, 0.6) == 1)
check("a stagger during the windup sends one cancel: its mark goes", staggered(tremor, -0.5) == 1)
check("and so does a stagger after the last ring started", staggered(tremor, tremor.Interval + 0.1) == 1)
do
	local mark = #cues + 1
	local hit = launch(TITAN, tremor)
	local t, steps, running = now, 0, true
	-- "Its course" is the hazard's, not the boss's: a move with a Hold lets him go while its rings travel on, and lastImpact
	-- stays set until they are spent.
	while running and steps < 400 do t += 0.1; steps += 1; running = stepAt(TITAN, t) or Attacks.lastImpact(TITAN) ~= nil end
	check("a tremor that runs its course ends without a cancel", not running and count("BossHazard", mark) == 1
		and count("BossHazardCancel", mark) == 0 and t >= hit + tremor.Radius / tremor.Speed + tremor.Interval)
end

-- 5. Two bosses: cancelling one boss's tremor leaves its partner's rings drawing.
actor(PARTNER, "Boss", V3.new(200, 3, 0), "SlumberingTitan")
do
	local mark = #cues + 1
	local hit = launch(TITAN, tremor)
	Attacks.start(PARTNER, tremor, PLAYER, allowed, now)
	for _, t in { hit - 0.5, hit, hit + 0.5 } do stepAt(TITAN, t); stepAt(PARTNER, t) end
	titan.Fighter.State = "StanceBroken"
	for _, t in { hit + 0.6, hit + 1, hit + 1.5, hit + 2 } do stepAt(TITAN, t); stepAt(PARTNER, t) end
	titan.Fighter.State = "Idle"
	check("only the staggered boss's attack sends a cancel", count("BossHazardCancel", mark, TITAN) == 1 and count("BossHazardCancel", mark, PARTNER) == 0)
	fresh(); replay(slice(mark), hit + 4)
	check("the staggered boss draws one ring and its partner both", rings(0) == 1 and rings(200) == 2)
end

-- 5b. Broken off, a warning's bars leave the screen, and only his own (24 Dec 2026).
do
	fresh()
	screen:ClearAllChildren()
	for source, x in { [TITAN] = 0, [PARTNER] = 200 } do
		Effects.cue({ Kind = "Telegraph", Source = source, Time = clock, Data = { kind = "PerilousSweep", move = "Probe", radius = 20, impact = clock + 2, x = x, y = 0, z = 0 } }, state)
	end
	Effects.cue({ Kind = "BossHazardCancel", Source = TITAN, Time = clock, Data = {} }, state)
	local left = { 0, 0 }
	for _, p in screen:GetChildren() do left[if p.Position.X < 100 then 1 else 2] += 1 end
	check("a warning broken off leaves no bar of its own, and his brother's ring stays", left[1] == 0 and left[2] == 32, left[1] .. " " .. left[2])
end

-- 6. Fight-wide endings still clear every boss's rings; another participant leaving keeps them.
local function wave(source: number, x: number)
	return { Kind = "BossHazard", Source = source, Time = clock,
		Data = { kind = "Shockwave", move = "Probe", radius = 30, speed = 30, repeats = 3, interval = 1, x = x, y = 0.3, z = 0 } }
end
for _, ending in { { "BossReset", TITAN, 1 }, { "BossDefeated", TITAN, 1 }, { "BossParticipantLeft", LOCAL, 1 }, { "BossParticipantLeft", 8, 3 } } do
	fresh()
	Effects.cue(wave(TITAN, 0), state); Effects.cue(wave(PARTNER, 200), state)
	advance(0.5)
	Effects.cue({ Kind = ending[1], Source = ending[2], Data = {}, Time = clock }, state)
	advance(4.5)
	check(string.format("%s from %d leaves %d ring(s) for each boss", ending[1], ending[2], ending[3]), rings(0) == ending[3] and rings(200) == ending[3])
end

-- 7. Every attack kind, cut short: one cancel takes back all the client shows of it, a ring still queued, a lane or a burning floor (24 Dec 2026).
local probes = { { Kind = "Leap", Element = "Frost" } }
for kind in Rules.AttackKinds do table.insert(probes, { Kind = kind }) end
table.sort(probes, function(a, b) return a.Kind .. (a.Element or "") < b.Kind .. (b.Element or "") end)
local retracted = {}
for i, probe in probes do
	local id, label = -100 - i, probe.Kind .. (if probe.Element then " (" .. probe.Element .. ")" else "")
	local boss = actor(id, "Boss", V3.new(-300 - i * 10, 3, 0), "Probe")
	local attack = { Id = "Probe", Kind = probe.Kind, Element = probe.Element, Windup = 1, Radius = 30, Damage = 1, Posture = 1,
		Repeats = 3, Interval = 1, Speed = 30, Duration = 2, Count = 3 }
	fresh()
	local mark = #cues + 1
	local hit = launch(id, attack)
	stepAt(id, hit); stepAt(id, hit + 0.5)
	replay(slice(mark), hit + 0.5)
	boss.Fighter.State = "Hitstun"
	local after = #cues + 1
	stepAt(id, hit + 0.6)
	local sent = count("BossHazardCancel", after)
	check(label .. ": cut short, one cancel takes its marks back", sent == 1, sent)
	replay(slice(after), hit + 0.6)
	check(label .. ": nothing stays queued once the attack stops", #jobs == 0)
	if sent == 1 then table.insert(retracted, label) end
	entities[id] = nil
end
check("every kind of attack takes its marks back", #retracted == #probes, #retracted)

-- 8. The cue reaches BossEffects through the existing boss-cue routing.
local interface = fs.readFile("src/client/Controllers/InterfaceController.luau")
check("boss cues, the cancel included, reach BossEffects by their Boss prefix", string.find(interface, 'string.sub(cue.Kind, 1, 4) == "Boss"', 1, true)
	and string.find(interface, "BossEffects.cue(cue, self.State)", 1, true))

-- BossTaunt (orchestrator, 11 Dec 2026): only in his rest after an attack, 2 s clear of the blow, at most once per 15 s.
do
	local resting = { Id = "SlumberingTitan", Archetype = "Colossus", Phases = { { Attacks = {}, Rest = 30 } } }
	Tactics.reset(TITAN)
	local mark = #cues + 1
	local start = now + 20
	now = start
	Attacks.start(TITAN, tremor, PLAYER, allowed, now)
	local hit, lastBusy = Rules.impact(start, tremor.Windup), start
	-- The Tactics schedule sees the attack running, as BossTactics.step does on the live server.
	local function tick(t: number) now = t; if Tactics.step(TITAN, resting, 1, PLAYER, allowed, t) then lastBusy = t end end
	for t = start, start + 40, 0.25 do tick(t) end
	local taunts = {}
	for i = mark, #cues do if cues[i].Kind == "BossTaunt" then table.insert(taunts, cues[i].Time) end end
	check("he taunts twice in a 30 s rest, 15 s apart", #taunts == 2 and taunts[2] - taunts[1] >= 15 - 1e-6, taunts)
	check("never while his attack runs, and 2 s into his rest", taunts[1] ~= nil and taunts[1] - lastBusy >= 2 - 1e-6 and taunts[1] - hit >= 2,
		{ taunts = taunts, busy = lastBusy, hit = hit })
	check("the taunt names the boss", find("BossTaunt", mark) ~= nil and (find("BossTaunt", mark) :: any).Data.boss == "SlumberingTitan")
	check("the taunt carries its phase, so a \"Taunt:<n>\" voice row can match (Anselm, 19 Dec)", (find("BossTaunt", mark) :: any).Data.phase == 1)
	Tactics.reset(TITAN)
	local quiet = #cues + 1
	for t = now + 1, now + 20, 0.5 do tick(t) end
	check("no taunt before he has struck at all", count("BossTaunt", quiet) == 0)
	Tactics.reset(TITAN)
end

-- Zones chain no kill (Combat 19 Dec): a player who stays inside takes the full hit once, then ZoneTick of it each 0.8 s.
do
	local dealt = {}
	Characters.ApplyBossAttack = function(_, target, damage) dealt[target] = (dealt[target] or 0) + damage end
	local function move(id: string)
		for _, list in Catalog do
			if type(list) == "table" then for _, m in list do if type(m) == "table" and m.Id == id then return m end end end
		end
		return nil
	end
	local worst = {}
	for _, id in { "MeteorPounce", "StarlessSingularity", "BloodflameRitual", "MagmaWake", "HeavenlyBreathRun" } do
		local m = move(id)
		check(id .. " is in the catalog", m ~= nil)
		if m then
			dealt[PLAYER] = 0
			local p = entities[PLAYER].Root.Position
			local origin = if m.Kind == "Breath" then p - V3.new(0, 0, 20) else p
			local h = Hazards.new(m, origin, p, now, allowed)
			local t, total = now, (m.Duration or 1) + 1
			while t <= now + total and Hazards.step(-10, h, t) do t += 0.1 end
			local ticks = math.floor((m.Duration or 1) / 0.8) + 1
			worst[id] = dealt[PLAYER]
			check(id .. " never chains to a kill (" .. tostring(dealt[PLAYER]) .. " of 100)", dealt[PLAYER] < 70)
			check(id .. " still hurts more the longer you stay", dealt[PLAYER] > m.Damage - 1e-6 and dealt[PLAYER] <= m.Damage * (1 + (ticks - 1) * Hazards.ZoneTick) + 1e-6)
		end
	end
	check("MeteorPounce lands 32 then 8 a tick, not 4 x 32", worst.MeteorPounce ~= nil and math.abs(worst.MeteorPounce - (32 + 3 * 8)) < 1e-6, worst.MeteorPounce)
	Characters.ApplyBossAttack = function() end
end
check("every gap closer (Pursuit, a Leap) winds up 1.2 s, the floor for unblockables", Tactics.PursuitWindup == 1.2)
-- Once (Combat 19 Dec, unwired): at or below AtHP the boss opens with its move a single time, then goes back to his rotation.
do
	local probe = { Id = "Probe", Kind = "Shockwave", Windup = 1.2, Radius = 30, Damage = 1, Posture = 1, Speed = 40, Height = 5 }
	local last = { Id = "LastStand", Kind = "Shockwave", Windup = 1.5, Radius = 30, Damage = 1, Posture = 1, Speed = 40, Height = 5 }
	local def = { Id = "SlumberingTitan", Archetype = "Colossus", Phases = { { Attacks = { probe }, AttackInterval = 3, Once = { AtHP = 0.2, Move = last } } } }
	local fighter = entities[TITAN].Fighter
	fighter.MaxHP, fighter.ActiveHP = 1000, 500
	local lastFinale: boolean? = nil
	local function opens(t: number): string?
		Tactics.reset(TITAN)
		local mark = #cues + 1
		now = t
		Tactics.step(TITAN, def, 1, PLAYER, allowed, t) -- a fresh schedule waits 2 s before his first move
		now = t + 2.1
		Tactics.step(TITAN, def, 1, PLAYER, allowed, now)
		local cue = find("Telegraph", mark)
		lastFinale = cue and cue.Data.finale
		return cue and cue.Data.move
	end
	check("above AtHP he keeps his rotation", opens(now + 30) == "Probe")
	check("a rotation move carries no finale flash", lastFinale == nil)
	fighter.ActiveHP = 150
	check("at or below AtHP he opens with the Once move", opens(now + 30) == "LastStand")
	check("the Once move's warning carries the finale flash (BossEffects turns it white 0.6 s before contact)", lastFinale == true)
	check("the catalog move itself is not marked (the flag rides a copy)", last.Finale == nil)
	local effects = fs.readFile("src/client/Controllers/BossEffects.luau")
	check("BossEffects: the finale flash is 0.6 s, white, and retracts with the attack (pendingWaves)",
		string.find(effects, "local FINALE_FLASH = 0.6", 1, true) ~= nil
		and string.find(effects, "boundary(center, tonumber(d.radius) or 15, math.min(FINALE_FLASH, duration), Color3.new(1, 1, 1), nil, nil, tonumber(d.yaw), tonumber(d.arc))", 1, true) ~= nil
		and string.find(effects, "pending = task.delay(math.max(0, duration - FINALE_FLASH), function()", 1, true) ~= nil)
	local mark = #cues + 1
	for t = now + 4, now + 40, 0.25 do now = t; Attacks.step(TITAN, t); Tactics.step(TITAN, def, 1, PLAYER, allowed, t) end
	local again = 0
	for i = mark, #cues do if cues[i].Kind == "Telegraph" and cues[i].Data.move == "LastStand" then again += 1 end end
	check("the Once move never comes back in the same phase", again == 0, again)
	local enraged = { Id = "SlumberingTitan", Archetype = "Colossus", Phases = { { Attacks = { probe }, AttackInterval = 3, Once = { AtHP = 0.5, Move = last, Enraged = true } } } }
	def = enraged
	check("an Enraged Once waits for the enrage", opens(now + 30) == "Probe")
	entities[TITAN].Model:SetAttribute("AsuraBossEnraged", true)
	check("and fires once he is enraged", opens(now + 30) == "LastStand")
	entities[TITAN].Model:SetAttribute("AsuraBossEnraged", nil)
	fighter.MaxHP, fighter.ActiveHP = nil, nil
	Tactics.reset(TITAN)
end
-- Pattern (Combat 19 Dec, unwired): spots and travelling lanes, one hit per player per cast.
do
	local dealt = 0
	Characters.ApplyBossAttack = function(_, _, damage) dealt += damage end
	local p0 = entities[PLAYER].Root.Position
	local function run(parts, at: any): number
		dealt = 0
		local origin = p0 - V3.new(0, 0, 20) -- he stands 20 studs south, facing the player (+Z)
		local h = Hazards.new({ Id = "P", Kind = "Pattern", Windup = 1.2, Radius = 0, Damage = 22, Posture = 22, Parts = parts }, origin, at or p0, now, allowed)
		local t = now
		while Hazards.step(-10, h, t) do t += 0.05 end
		return dealt
	end
	local ring = {}
	for i = 0, 7 do
		local a = math.rad(i * 45)
		table.insert(ring, { At = "Aim", Forward = math.cos(a) * 3, Right = math.sin(a) * 3, Radius = 6, Delay = 0.25 * i })
	end
	check("eight overlapping spots on the player land one hit (22), not 176", run(ring) == 22, dealt)
	check("a spot away from the player misses", run({ { At = "Aim", Forward = 20, Radius = 4, Delay = 0.3 } }) == 0, dealt)
	check("a spot bursts once, at its delay", run({ { At = "Aim", Radius = 4, Delay = 0.5 } }) == 22, dealt)
	local lanes = {}
	for _, angle in { -30, 0, 30 } do table.insert(lanes, { Lane = true, Forward = 6, Angle = angle, Length = 40, HalfWidth = 2.5, Speed = 45, Delay = 0 }) end
	check("three lanes over the player land one hit", run(lanes) == 22, dealt)
	-- The warning carries every part where and when it lands (Combat 20 Dec, Pattern plumbing), from the cast.
	local origin, aim = p0 - V3.new(0, 0, 20), p0
	local cue = Hazards.partsCue({ Id = "P", Kind = "Pattern", Windup = 1.2, Radius = 0, Damage = 22, Posture = 22, Parts = ring }, origin, aim, 50)
	local first = cue and cue[1]
	check("partsCue: one entry per part, each at start + its Delay", cue ~= nil and #cue == 8 and math.abs(cue[8].t - (50 + 1.75)) < 1e-6)
	check("partsCue: a spot sits where the hazard tests it (partFrame)", first ~= nil and first.r == 6
		and math.abs(first.x - (aim.X)) < 1e-6 and math.abs(first.z - (aim.Z + 3)) < 1e-6, first and string.format("%.2f,%.2f", first.x, first.z))
	local laneCue = Hazards.partsCue({ Id = "L", Kind = "Pattern", Windup = 1, Radius = 0, Damage = 1, Posture = 1, Parts = lanes }, origin, aim, 0)
	check("partsCue: a lane carries its direction, length and width", laneCue ~= nil and laneCue[2].lane == true and laneCue[2].length == 40
		and laneCue[2].width == 2.5 and math.abs(laneCue[2].dz - 1) < 1e-6)
	check("partsCue: every other kind sends no parts", Hazards.partsCue({ Id = "S", Kind = "Shockwave", Windup = 1, Radius = 9, Damage = 1, Posture = 1 }, origin, aim, 0) == nil)
	check("the Telegraph carries the parts, and BossEffects draws each from the cast (text)",
		string.find(fs.readFile("src/server/Services/BossAttackService.luau"), "parts = if attack.Kind == \"Pattern\" then Hazards.partsCue(attack, origin, aim, release or impact) else nil", 1, true) ~= nil
		and string.find(fs.readFile("src/client/Controllers/BossEffects.luau"), 'if d.kind == "Pattern" and type(d.parts) == "table" then', 1, true) ~= nil
		and string.find(fs.readFile("src/client/Controllers/BossEffects.luau"), 'elseif cue.Kind == "BossHazard" and d.kind ~= "Pattern" and d.kind ~= "Barrage" then', 1, true) ~= nil)
	check("a lane aimed away misses", run({ { Lane = true, Angle = 90, Length = 40, HalfWidth = 2.5, Speed = 45 } }) == 0, dealt)
	check("a lane too short to reach misses", run({ { Lane = true, Length = 10, HalfWidth = 2.5, Speed = 45 } }) == 0, dealt)
	check("the pattern lasts until its last lane is out", math.abs(Hazards.patternEnd({ Parts = { { Lane = true, Length = 45, Speed = 45, Delay = 1 }, { Delay = 0.5 } } } :: any) - 2.1) < 1e-6)
	Characters.ApplyBossAttack = function() end
end

-- 9. Firm (Combat's conditions, 24 Dec 2026): Hester's warned spells hold, it ends however they end, and her poise number is never touched.
do
	local HESTER, OWN = -20, 0.5
	local hester = actor(HESTER, "Boss", V3.new(0, 3, 0), "SovereignWu")
	local function begin(attack): number
		hester.Fighter.State, hester.Fighter.PoiseArmor = "Idle", OWN
		return launch(HESTER, attack)
	end
	local function firm(): boolean return near(hester.Fighter.Firm or 0, 0.9) and hester.Model:GetAttribute("AsuraFirm") == true and hester.Fighter.PoiseArmor == OWN end
	local function free(): boolean return hester.Fighter.Firm == nil and hester.Model:GetAttribute("AsuraFirm") == nil and hester.Fighter.PoiseArmor == OWN end
	local listed, others = {}, 0
	for list, moves in Catalog :: any do
		if type(moves) ~= "table" or list == "WyrmStorm" or list == "BaizeHunt" then continue end -- their own suites: test_wyrm_kit, test_pounce
		for _, m in moves do if type(m) == "table" and m.Firm then table.insert(listed, m); if list ~= "Wu" then others += 1 end end end
	end
	check("Firm is on Hester's three spells and nobody else's", #listed == 3 and others == 0, #listed)
	for _, attack in listed do
		local impact = begin(attack)
		check(attack.Id .. ": firm from the warning on", firm())
		stepAt(HESTER, impact - 0.05)
		check(attack.Id .. ": still firm just before it lands", firm())
		stepAt(HESTER, impact + 0.01)
		check(attack.Id .. ": free once it has landed", free())
		Attacks.cancel(HESTER)
	end
	local spell = listed[1]
	for _, state in { "StanceBroken", "DeathblowVictim", "KO", "GuardBroken", "Hitstun" } do
		local impact = begin(spell)
		hester.Fighter.State = state
		check(state .. " stops the spell and she is free", stepAt(HESTER, impact - 0.5) == false and free())
	end
	begin(spell); Attacks.cancel(HESTER)
	check("cancelled (reset, change of form, target gone): free", free())
	begin(spell); Attacks.start(HESTER, spell, PLAYER, allowed, now + 0.2); Attacks.cancel(HESTER)
	check("two warnings over each other don't leave her firm", free())
	begin(spell); Attacks.start(HESTER, spell, 999, allowed, now + 0.2)
	check("a second one that finds nobody leaves her free", free())
	begin(Catalog.Titan[1])
	check("a move without Firm never makes anyone firm", free())
	Attacks.cancel(HESTER)
end

print(string.format("boss hazard cancel: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss hazard cancel regression failed") end
