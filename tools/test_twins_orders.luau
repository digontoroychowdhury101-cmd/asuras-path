--!nonstrict
-- Expansion M4-02: both kill orders, a near-simultaneous double fall, a wipe and a same-client retry, outsiders and late
-- players, and one player's death in a two-player fight, on the Twin Sentinels' court (M4-01). Offline: the real
-- BossDuo, BossTactics, BossAttackService, BossMotion, BossHazards and EncounterHandoff modules; the real AIService
-- spawn, targets, despawn, party-scale and KO code (cut from source); and WorldService's real gate functions (lakeGate ..
-- Event wiring, plus onBossDefeated), all on stub players and engine fakes. Party scale (coordinator, 4 Dec): each Twin
-- rescales from its own Allowed roster, the oath's full restore fills to the scaled health of the living fighters, and a
-- retry after a wipe respawns both at base health for the new roster. Acceptance 6 (the overhead tag) is read from the
-- real DuoBars and reported as a FINDING line, not a check: the fix belongs to the UI session. Not a Studio run: the
-- Play probe is tools/probes/m4_02_orders.luau.
-- Run: python3 tools/lune_compat.py tools/test_twins_orders.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Combat = require("../src/simulation/CombatRules")
local PartyScaling = require("../src/shared/PartyScaling")
local DamageShare = require("../src/shared/DamageShare")
local BossRules = require("../src/shared/BossEncounterRules")
local LakeRules = require("../src/shared/ShenLakeRules")
local place = { On = false } -- the Workspace attribute AsuraTwinOath; off for all but the last section
function place:GetAttribute(name) return if name == "AsuraTwinOath" then self.On else nil end
local HandoffRules = luau.load(fs.readFile("src/shared/BossHandoff.luau"), { debugName = "BossHandoff", environment = { workspace = place } })()
local Types = require("../src/shared/BossTypes")
local Bodies = require("../src/shared/BossBodies")
local Weapons = require("../src/simulation/WeaponSchema")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3, CF = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function count(t) local n = 0 for _ in t do n += 1 end return n end
local function cut(source: string, from: string, to: string): string
	local a = string.find(source, from, 1, true)
	local b = a and string.find(source, to, a + #from, true)
	assert(a and b, "slice not found: " .. from)
	return string.sub(source, a, b - 1)
end
local function near(a: number, b: number) return math.abs(a - b) < 1e-6 end

-- Engine fakes --------------------------------------------------------------------------------------------------------
local now = 100
local actors, cues, removed = {}, {}, {}
local nextEnemy = -100
local function model(name: string)
	local m = { Name = name, Parent = true, Attributes = {} }
	function m:SetAttribute(k, v) self.Attributes[k] = v end
	function m:GetAttribute(k) return self.Attributes[k] end
	function m:GetScale() return self.Attributes.__scale or 1 end
	return m
end
local function body(id: number, kind: string, name: string, weapon: string?, position)
	local root = { Position = position, CFrame = CF.new(position.X, position.Y, position.Z), Anchored = false, AssemblyLinearVelocity = V3.zero,
		Size = V3.new(2, 2, 1) }
	local m = model(name)
	function m:PivotTo(cf) root.Position, root.CFrame = cf.Position, cf end
	local e = { Id = id, Kind = kind, Model = m, Root = root, Fighter = Combat.new(id, weapon or "Jian", now), Respawning = false,
		Humanoid = { HipHeight = 2, MoveTo = function() end } }
	actors[id] = e
	return e
end
local Characters = {}
function Characters.GetEntity(id) return actors[id] end
function Characters.Entities() return actors end
function Characters.Now() return now end
function Characters.StopMoving() end
function Characters.SetGuard() end
local faced = {} -- { id, where, when }
function Characters.Face(id, at) table.insert(faced, { Id = id, At = at, When = now }) end
function Characters.Teleport(id, cf) local e = actors[id]; if e then e.Root.Position = cf.Position end end
function Characters.Cue(kind, id, data) table.insert(cues, { Kind = kind, Id = id, Data = data }) end
function Characters.ApplyBossAttack(id, target, damage, posture, kind)
	return Combat.applyBossAttack(actors[id].Fighter, actors[target].Fighter, now, damage, posture, kind, true, {})
end
function Characters.ApplyArea(id, target, damage, posture, unblockable)
	return Combat.applyArea(actors[id].Fighter, actors[target].Fighter, now, damage, posture, unblockable, true, {})
end
-- As CharacterService.RestoreFighter: a KO stays a KO; otherwise a full restore and Idle.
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
function Characters.SetMotionLimits(id, _, _, low) actors[id].Low = low end
function Characters.SpawnEnemy(spec)
	nextEnemy -= 1
	local e = body(nextEnemy, "Enemy", spec.Name, spec.Weapon, spec.CFrame.Position)
	Combat.applyStats(e.Fighter, spec.Stats, true)
	e.Definition = spec.Definition
	return nextEnemy
end
function Characters.DespawnEnemy(id)
	local e = actors[id]
	if not e then return end
	e.Model.Parent = nil
	actors[id] = nil
	removed[id] = true
	for _, listener in Characters.Removed do listener(id, "Enemy") end
end
Characters.Removed = {}

-- The real boss modules ----------------------------------------------------------------------------------------------
local Services = { CharacterService = Characters }
local Replicated = {
	AsurasPath = {
		Shared = { WorldDefinitions = World, BossTypes = Types, BossEncounterRules = BossRules, BossHandoff = HandoffRules, BossBodies = Bodies,
			NarrativeCatalog = require("../src/shared/NarrativeCatalog") }, -- BossDuo: the oath on the enrage banner
		Simulation = { CombatRules = Combat, WeaponSchema = Weapons },
	},
}
function Replicated:WaitForChild(name) return self[name] end
local engine = {
	ReplicatedStorage = Replicated,
	Players = { GetPlayers = function() return {} end },
	Workspace = { Blockcast = function() return nil end, Raycast = function() return nil end },
}
local game = { GetService = function(_, name) return engine[name] end }
-- BossDuo's oath runs on the task library: its thread moves only when pass() moves the clock.
local threads = {}
local function resume(thread) local fine, err = coroutine.resume(thread); if not fine then error(err, 0) end end
local clockwork = {
	spawn = function(f) resume(coroutine.create(f)) end,
	wait = function(seconds) table.insert(threads, { At = now + seconds, Thread = coroutine.running() }); coroutine.yield() end,
}
local function pass(seconds: number)
	local till = now + seconds
	while true do
		table.sort(threads, function(a, b) return a.At < b.At end)
		if not threads[1] or threads[1].At > till + 1e-9 then break end
		local due = table.remove(threads, 1)
		now = math.max(now, due.At)
		resume(due.Thread)
	end
	now = till
end
local function loadService(name: string)
	local env = { script = { Parent = Services }, game = game, task = clockwork, require = function(m) return m end, Vector3 = V3, CFrame = CF,
		RaycastParams = { new = function() return {} end }, Enum = { RaycastFilterType = { Exclude = "Exclude" } } }
	local path = "src/server/Services/" .. name .. ".luau"
	local m = luau.load(fs.readFile(path), { debugName = path, environment = env })()
	Services[name] = m
	return m
end
local Motion = loadService("BossMotion")
loadService("BossHazards")
local Handoff = loadService("EncounterHandoff")
local Attacks = loadService("BossAttackService")
local Tactics = loadService("BossTactics")
local Duo = loadService("BossDuo")

-- AIService: applyPhase, updatePartyScale, newAgent, spawnBoss .. GetMode, and onEvent / onRemoved, cut from source.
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
		cut(source, "local function onEvent(", "local function onAdded("),
	}, "\n") .. "\nreturn { onEvent = onEvent, onRemoved = onRemoved, updatePartyScale = updatePartyScale }"
	local env = {
		AIService = AIService, agents = agents, bossSpawns = bossSpawns, bossAgents = bossAgents, bossLedgers = bossLedgers,
		bossListeners = bossListeners, noises = {}, sheltered = {}, spawnAgents = {},
		Characters = Characters, World = World, PartyScaling = PartyScaling, DamageShare = DamageShare, BossAttacks = Attacks,
		BossTactics = Tactics, BossDuo = Duo, Handoff = Handoff, HandoffRules = HandoffRules, Arrival = { from = function() return nil end, Key = "" }, arrivalSeen = {}, Bodies = Bodies, BossRules = BossRules,
		GuardRoster = {}, SCALE_INTERVAL = 0.25, scalingMembers = function() return {} end,
		BossAppearance = { apply = function() end, phase = function(m, set) m:SetAttribute("AsuraAnimationSet", set) end },
		Random = { new = function() return { NextNumber = function() return 0.5 end, NextInteger = function(_, a) return a end } end },
		CFrame = CF, Vector3 = V3,
		toCFrame = function(p) return CF.new(p.X, p.Y, p.Z) * CF.Angles(0, math.rad(p.Yaw or 0), 0) end,
		setMode = function(agent, mode, t) agent.Mode, agent.ModeSince = mode, t end,
		isTargetable = function() return true end, clearThreat = function() end,
		workspace = { GetAttribute = function() return nil end }, -- no switch is on (AsuraSkarnStorm)
	}
	local api = luau.load(chunk, { debugName = "AIService slices", environment = env })()
	AIService.onEvent, AIService.onRemoved, AIService.updatePartyScale = api.onEvent, api.onRemoved, api.updatePartyScale
	table.insert(Characters.Removed, api.onRemoved)
end

-- WorldService: the gate functions (lakeGate .. Event wiring) and onBossDefeated, cut from source.
local court = World.CourtGates.Gate_TwinSentinels
local boss = World.Bosses.TwinSentinels
local sessions, fights, sealed = {}, {}, {}
local log = { Loot = 0, Recorded = {} }
local G
do
	local source = fs.readFile("src/server/Services/WorldService.luau")
	local chunk = cut(source, "local function lakeGate", "-- Event wiring") .. "\n"
		.. cut(source, "local function onBossDefeated(", "local function onPlayerAdded(")
		.. "\nreturn { traverseGate = traverseGate, updateGates = updateGates, endFight = endFight, onBossDefeated = onBossDefeated }"
	local env = {
		World = World, Overworld = Overworld, BossRules = BossRules, LakeRules = LakeRules, Characters = Characters, AI = AIService,
		BossArenas = { ready = function() return true end, loot = function() log.Loot += 1 end, still = function() end },
		EncounterHandoff = Handoff,
		Workspace = { SetAttribute = function() end, GetServerTimeNow = function() return now end },
		sessions = sessions, fights = fights, relicPrompts = {}, connections = {}, hasTelemetry = false, Telemetry = {},
		lake = { State = "Dormant", Since = 0, Summoners = {} }, LAKE_RELIC_DISTANCE = 14, running = true,
		Vector3 = V3, os = { clock = function() return now end }, task = { spawn = function() end },
		setGate = function(id, v) sealed[id] = v end,
		toCFrame = function(p) return CF.new(p.X, p.Y, p.Z) end,
		inBounds = function(b, p) return World.contains(b, p.X, p.Y, p.Z) end,
		entityPosition = function(id) return actors[id] and actors[id].Root.Position end,
		session = function(id) return sessions[id] end,
		publish = function() end, flush = function() end, souls = function() return nil end,
		enqueue = function(s, label, run)
			run({ RecordBossDefeat = function(_, userId, bossId) table.insert(log.Recorded, { User = userId, Boss = bossId, Label = label }); return true end })
		end,
	}
	G = luau.load(chunk, { debugName = "WorldService gates", environment = env })()
	table.insert(bossListeners, G.onBossDefeated)
end

-- Scenario helpers ---------------------------------------------------------------------------------------------------
local function at(p, dx: number?, dz: number?) return V3.new(p.X + (dx or 0), p.Y, p.Z + (dz or 0)) end
local function player(id: number, flagged: boolean, position)
	local e = body(id, "Player", "Player" .. id, "Jian", position or at(court.Outside))
	local attributes = {}
	local p = { UserId = id, Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end }
	e.Player = p
	sessions[id] = { UserId = id, Player = p, Bosses = if flagged then { GrandmasterShen = true } else {}, Unpaid = {}, Fight = nil }
	return e
end
local function setup(players: { [number]: boolean })
	if AIService.IsBossPresent(boss.Id) then AIService.DespawnBoss(boss.Id) end
	for id in table.clone(actors) do if id > 0 then actors[id] = nil end end
	table.clear(sessions); table.clear(fights); table.clear(sealed); table.clear(cues); table.clear(log.Recorded); table.clear(removed)
	log.Loot = 0
	now += 30
	for id, flagged in players do player(id, flagged) end
end
local function cueCount(kind: string): number
	local n = 0
	for _, c in cues do if c.Kind == kind then n += 1 end end
	return n
end
local function lastCue(kind: string)
	for i = #cues, 1, -1 do if cues[i].Kind == kind then return cues[i] end end
	return nil
end
local function twins(): (any, any)
	local members = Duo.members(boss.Id)
	return actors[members[1]], actors[members[2]]
end
local function ko(id: number, source: number?)
	local e = actors[id]
	e.Fighter.State, e.Fighter.ActiveHP, e.Fighter.PendingKO = "KO", 0, false
	AIService.onEvent({ Kind = "KO", Source = source or 1, Target = id, Value = 0 }, nil)
end
local function rescale(advance: number?)
	now += advance or 1
	for _, id in Duo.members(boss.Id) do
		local agent, e = agents[id], actors[id]
		if agent and e and e.Fighter.State ~= "KO" then
			-- The oath's two-second cinematic and the entry handoff are Recovery; party scale may run in it.
			AIService.updatePartyScale(agent, e, now)
		end
	end
end
local function allowedList(id: number): { number }
	local list = {}
	for userId in (agents[id] and agents[id].Allowed or {}) do table.insert(list, userId) end
	table.sort(list)
	return list
end
local function enter(id: number): (boolean, string)
	actors[id].Root.Position = at(court.Outside)
	return G.traverseGate(id, court)
end
local baseZhao, baseOx = boss.Phases[1].Stats.MaxHP, boss.Partner.Stats.MaxHP
check("the Twins are the court's boss, with the Ox as partner", court.Court and court.Boss == "TwinSentinels" and boss.Partner ~= nil
	and baseZhao == 1000 and baseOx == 1600)

-- 1. Zhao first: the Ox takes the oath once, fully restored; the Ox's fall completes the fight once.
setup({ [1] = true })
local ok, why = enter(1)
check("a flagged player opens the court and the fight seals", ok and why == "FogTraversed" and fights[court.Id] ~= nil and sealed[court.Id] == true)
local zhao, ox = twins()
check("both Twins spawn: Zhao first in the member list, the Ox second", zhao and ox and zhao.Model.Name == boss.Name and ox.Model.Name == boss.Partner.Name)
check("the Ox strikes at a standing player's height; Zhao, no taller than his polearm needs, does not", ox.Low == true and not zhao.Low)
check("both start at full base health for one fighter", zhao.Fighter.ActiveHP == baseZhao and zhao.Fighter.MaxHP == baseZhao
	and ox.Fighter.ActiveHP == baseOx and ox.Fighter.MaxHP == baseOx)
check("both Twins target the same roster", table.concat(allowedList(zhao.Id), ",") == "1" and table.concat(allowedList(ox.Id), ",") == "1"
	and agents[zhao.Id].Allowed ~= agents[ox.Id].Allowed)
rescale()
check("for one fighter neither Twin is sized up", zhao.Fighter.MaxHP == baseZhao and ox.Fighter.MaxHP == baseOx
	and zhao.Model:GetAttribute("AsuraSizedFor") == nil and ox.Model:GetAttribute("AsuraSizedFor") == nil)
ox.Fighter.ActiveHP = 300
table.clear(cues)
ko(zhao.Id)
local oath = lastCue("BossEnrage")
check("Zhao first: the Ox swears the oath", cueCount("BossEnrage") == 1 and oath and oath.Id == ox.Id and oath.Data.survivor == boss.Partner.Name)
check("Zhao first: the Ox is fully restored", ox.Fighter.ActiveHP == ox.Fighter.MaxHP and ox.Fighter.MaxHP == baseOx)
check("Zhao first: the Ox carries the oath's marks", ox.Model:GetAttribute("AsuraBossEnraged") == true and ox.Model:GetAttribute("AsuraAffinity") == "Lightning+Iron")
check("Zhao first: the oath opens its handoff for the fighter", Handoff.window(boss.Id) ~= nil)
check("Zhao first: he lies where he fell, and the Ox does not", zhao.Model:GetAttribute("AsuraLies") == true and ox.Model:GetAttribute("AsuraLies") == nil)
check("Zhao first: the Ox still holds the fight open", AIService.IsBossPresent(boss.Id))
actors[ox.Id] = nil
check("Zhao first: a survivor who vanished leaves no fight behind, though Zhao still lies there", not AIService.IsBossPresent(boss.Id))
actors[ox.Id] = ox
check("Zhao first: one fall does not end the fight", fights[court.Id] ~= nil and cueCount("BossDefeated") == 0 and log.Loot == 0)
ox.Fighter.ActiveHP = 500
ko(zhao.Id)
check("Zhao first: a repeated KO event swears no second oath and heals nothing", cueCount("BossEnrage") == 1 and ox.Fighter.ActiveHP == 500)
ko(ox.Id)
check("Zhao first: with his brother down he may go too", zhao.Model:GetAttribute("AsuraLies") == nil and ox.Model:GetAttribute("AsuraLies") == nil)
check("Zhao first: the Ox's fall completes the fight once", fights[court.Id] == nil and cueCount("BossDefeated") == 1 and log.Loot == 1
	and sessions[1].Bosses.TwinSentinels == true and sealed[court.Id] == false and #log.Recorded == 1)
ko(ox.Id)
check("Zhao first: a repeated final KO pays nothing twice", cueCount("BossDefeated") == 1 and log.Loot == 1 and #log.Recorded == 1)

-- 2. Ox first: Zhao takes the oath once, fully restored; Zhao's fall completes the fight once.
setup({ [1] = true })
enter(1)
zhao, ox = twins()
zhao.Fighter.ActiveHP = 120
ko(ox.Id)
oath = lastCue("BossEnrage")
check("Ox first: Zhao swears the oath", cueCount("BossEnrage") == 1 and oath and oath.Id == zhao.Id and oath.Data.survivor == boss.Name)
check("Ox first: Zhao is fully restored", zhao.Fighter.ActiveHP == zhao.Fighter.MaxHP and zhao.Fighter.MaxHP == baseZhao)
check("Ox first: Zhao carries the oath's marks", zhao.Model:GetAttribute("AsuraBossEnraged") == true and zhao.Model:GetAttribute("AsuraAffinity") == "Lightning+Iron")
check("Ox first: Zhao keeps his guandao", zhao.Fighter.Weapon == boss.Phases[1].Weapon)
ko(ox.Id)
check("Ox first: a repeated KO event swears no second oath", cueCount("BossEnrage") == 1)
check("Ox first: one fall does not end the fight", fights[court.Id] ~= nil and cueCount("BossDefeated") == 0)
ko(zhao.Id)
check("Ox first: Zhao's fall completes the fight once", fights[court.Id] == nil and cueCount("BossDefeated") == 1 and log.Loot == 1
	and sessions[1].Bosses.TwinSentinels == true)
ko(zhao.Id); ko(ox.Id)
check("Ox first: repeated KO events pay nothing twice", cueCount("BossDefeated") == 1 and log.Loot == 1 and #log.Recorded == 1)

-- 3. Two falls at almost the same moment complete the fight once, with no oath.
-- a) Both bodies are down before either KO event is read (an area hit felling both in one step).
setup({ [1] = true })
enter(1)
zhao, ox = twins()
zhao.Fighter.State, zhao.Fighter.ActiveHP = "KO", 0
ox.Fighter.State, ox.Fighter.ActiveHP = "KO", 0
AIService.onEvent({ Kind = "KO", Source = 1, Target = zhao.Id, Value = 0 }, nil)
AIService.onEvent({ Kind = "KO", Source = 1, Target = ox.Id, Value = 0 }, nil)
check("double fall in one step: nobody lies waiting", zhao.Model:GetAttribute("AsuraLies") == nil and ox.Model:GetAttribute("AsuraLies") == nil)
check("double fall in one step: no oath", cueCount("BossEnrage") == 0 and ox.Model:GetAttribute("AsuraBossEnraged") == nil and ox.Fighter.ActiveHP == 0)
check("double fall in one step: the fight completes once", fights[court.Id] == nil and cueCount("BossDefeated") == 1 and log.Loot == 1)
-- b) The partner is already in a killing deathblow (PendingKO; the KO lands when the 1.6 s execution ends) when the
-- first Twin's KO is read. The oath must not lift it out of a deathblow that has already killed it.
for _, order in { "Zhao", "Ox" } do
	setup({ [1] = true, [2] = true })
	actors[2].Root.Position = at(court.Outside, 4, 0) -- in the Muster: goes in with player 1
	enter(1)
	zhao, ox = twins()
	local first, second = if order == "Zhao" then zhao else ox, if order == "Zhao" then ox else zhao
	second.Fighter.State, second.Fighter.ActiveHP, second.Fighter.PendingKO = "DeathblowVictim", 0, true
	ko(first.Id, 1)
	check(order .. " falls while the other is being executed: no oath", cueCount("BossEnrage") == 0
		and second.Model:GetAttribute("AsuraBossEnraged") == nil)
	check(order .. " falls while the other is being executed: the execution still kills", second.Fighter.PendingKO == true
		and second.Fighter.ActiveHP == 0 and second.Fighter.State == "DeathblowVictim")
	check(order .. " falls while the other is being executed: the fight waits for the second KO", fights[court.Id] ~= nil
		and cueCount("BossDefeated") == 0)
	ko(second.Id, 2)
	check(order .. " falls while the other is being executed: the second KO completes the fight once", fights[court.Id] == nil
		and cueCount("BossDefeated") == 1 and log.Loot == 1 and #log.Recorded == 2)
	ko(second.Id, 2)
	check(order .. " falls while the other is being executed: no repeat", cueCount("BossDefeated") == 1 and log.Loot == 1)
end
-- c) A deathblow that does not kill (health left) is not a fall: the partner's KO still swears the oath.
setup({ [1] = true })
enter(1)
zhao, ox = twins()
ox.Fighter.State, ox.Fighter.ActiveHP, ox.Fighter.PendingKO = "DeathblowVictim", 400, false
ko(zhao.Id)
check("a deathblow that leaves health is no fall: the Ox still swears the oath", cueCount("BossEnrage") == 1
	and ox.Fighter.ActiveHP == ox.Fighter.MaxHP)

-- 4. A wipe resets both fighters and cancels their tactics, motion and pending waves; the same client retries.
setup({ [1] = true })
enter(1)
zhao, ox = twins()
local oldZhao, oldOx = zhao.Id, ox.Id
local spear, hammer
for _, a in boss.Phases[1].Attacks do if a.Id == "LightningSpear" then spear = a end end
for _, a in boss.Partner.Attacks do if a.Id == "ColossalHammer" then hammer = a end end
check("the Twins' Lightning Spear and Colossal Hammer are in the roster", spear and spear.Motion == "Lunge" and hammer and hammer.Kind == "Shockwave")
now += 10 -- past the entry handoff
actors[1].Root.Position = V3.new(zhao.Root.Position.X, zhao.Root.Position.Y, zhao.Root.Position.Z + 20)
Tactics.hold(zhao.Id, now); Tactics.hold(ox.Id, now)
Attacks.start(zhao.Id, spear, 1, agents[zhao.Id].Allowed, now)
Attacks.start(ox.Id, hammer, 1, agents[ox.Id].Allowed, now)
check("Zhao's lunge takes his root", zhao.Root.Anchored == true and Attacks.lastImpact(zhao.Id) ~= nil)
now += hammer.Windup + 0.05
Attacks.step(ox.Id, now)
check("the Ox's hammer wave is travelling", Attacks.lastImpact(ox.Id) ~= nil and lastCue("BossHazard") ~= nil)
agents[ox.Id].Shockwave = { At = now + 3, Wave = { Radius = 30, Damage = 10, Posture = 10, Windup = 1 }, Cancelable = true }
local zhaoRoot = zhao.Root
table.clear(cues)
actors[1].Fighter.State, actors[1].Fighter.ActiveHP = "KO", 0
G.updateGates()
check("the wipe ends the fight unrewarded", fights[court.Id] == nil and sealed[court.Id] == false and cueCount("BossReset") == 1
	and cueCount("BossDefeated") == 0 and log.Loot == 0 and sessions[1].Fight == nil and sessions[1].Bosses.TwinSentinels == nil)
check("the wipe removes both Twins", removed[oldZhao] and removed[oldOx] and actors[oldZhao] == nil and actors[oldOx] == nil
	and agents[oldZhao] == nil and agents[oldOx] == nil and not AIService.IsBossPresent(boss.Id))
check("the wipe forgets the pair", #Duo.members(boss.Id) == 0 and bossAgents[boss.Id] == nil and bossSpawns[boss.Id] == nil)
check("the wipe cancels both Twins' attacks and the wave in flight", Attacks.lastImpact(oldZhao) == nil and Attacks.lastImpact(oldOx) == nil
	and not Attacks.step(oldOx, now + 1) and not Attacks.step(oldZhao, now + 1))
check("the wipe releases Zhao's lunge", zhaoRoot.Anchored == false)
check("the wipe closes the handoff", Handoff.window(boss.Id) == nil)
-- The same client retries.
actors[1].Fighter = Combat.new(1, "Jian", now)
now += 5
ok, why = enter(1)
zhao, ox = twins()
check("the same client retries: the gate opens again", ok and why == "FogTraversed" and fights[court.Id] ~= nil and sessions[1].Fight == court.Id)
check("the retry brings two fresh Twins", zhao and ox and zhao.Id ~= oldZhao and ox.Id ~= oldOx and #Duo.members(boss.Id) == 2)
check("the retry's Twins are at full base health, with no oath marks", zhao.Fighter.ActiveHP == baseZhao and ox.Fighter.ActiveHP == baseOx
	and zhao.Model:GetAttribute("AsuraBossEnraged") == nil and ox.Model:GetAttribute("AsuraBossEnraged") == nil)
check("the retry's Twins have no attack or wave pending", Attacks.lastImpact(zhao.Id) == nil and Attacks.lastImpact(ox.Id) == nil
	and agents[zhao.Id].Shockwave == nil and agents[ox.Id].Shockwave == nil)
-- A wipe after the oath: the retry swears it afresh.
ko(zhao.Id)
check("the retry's first fall swears the oath", cueCount("BossEnrage") == 1 and ox.Model:GetAttribute("AsuraBossEnraged") == true)
oldZhao, oldOx = zhao.Id, ox.Id
actors[1].Fighter.State = "KO"
G.updateGates()
check("a wipe after the oath resets the fight", fights[court.Id] == nil and actors[oldOx] == nil and #Duo.members(boss.Id) == 0)
actors[1].Fighter = Combat.new(1, "Jian", now)
table.clear(cues)
enter(1)
zhao, ox = twins()
check("after the oath's wipe both Twins return unsworn and whole", zhao.Id ~= oldZhao and ox.Id ~= oldOx
	and ox.Model:GetAttribute("AsuraBossEnraged") == nil and zhao.Fighter.ActiveHP == baseZhao and ox.Fighter.ActiveHP == baseOx)
ko(ox.Id)
check("and the oath can be sworn once more", cueCount("BossEnrage") == 1 and zhao.Model:GetAttribute("AsuraBossEnraged") == true)
-- A wipe of two, a retry by one: both Twins respawn at base health for the new roster.
setup({ [1] = true, [2] = true })
actors[2].Root.Position = at(court.Outside, -4, 0)
enter(1)
zhao, ox = twins()
rescale()
check("two fighters: both Twins sized for two (1.5x)", near(zhao.Fighter.MaxHP, baseZhao * 1.5) and near(ox.Fighter.MaxHP, baseOx * 1.5)
	and zhao.Model:GetAttribute("AsuraSizedFor") == 2 and ox.Model:GetAttribute("AsuraSizedFor") == 2)
actors[1].Fighter.State, actors[2].Fighter.State = "KO", "KO"
G.updateGates()
check("both fighters down: the fight resets", fights[court.Id] == nil and not AIService.IsBossPresent(boss.Id))
actors[2] = nil; sessions[2] = nil -- player 2 left
actors[1].Fighter = Combat.new(1, "Jian", now)
enter(1)
zhao, ox = twins()
rescale()
check("a retry by one: both Twins at base health for one", zhao.Fighter.MaxHP == baseZhao and ox.Fighter.MaxHP == baseOx
	and zhao.Fighter.ActiveHP == baseZhao and ox.Fighter.ActiveHP == baseOx and zhao.Model:GetAttribute("AsuraSizedFor") == nil)

-- 5. A player outside the court is kept out, and a late player stays outside.
setup({ [1] = true, [2] = true, [3] = false })
actors[2].Root.Position = at(court.Outside, 0, 400) -- far down the way: not in the forecourt
actors[3].Root.Position = at(court.Outside, 4, 0) -- in the forecourt, without Shen's flag
enter(1)
zhao, ox = twins()
check("an unflagged player in the forecourt is not taken in", sessions[3].Fight == nil and table.concat(allowedList(zhao.Id), ",") == "1"
	and table.concat(allowedList(ox.Id), ",") == "1")
check("a flagged player far off is not taken in", sessions[2].Fight == nil)
actors[2].Root.Position = at(court.Outside)
ok, why = G.traverseGate(2, court)
check("a late flagged player is refused at the gate", not ok and why == "ArenaOccupied" and sessions[2].Fight == nil)
G.updateGates()
check("a late player waiting in the forecourt stays outside and untargeted", sessions[2].Fight == nil
	and not World.contains(boss.Arena, actors[2].Root.Position.X, actors[2].Root.Position.Y, actors[2].Root.Position.Z)
	and table.concat(allowedList(zhao.Id), ",") == "1")
actors[2].Root.Position = V3.new(court.Trigger.Center.X, court.Trigger.Center.Y - 7, court.Trigger.Center.Z)
G.updateGates()
check("a late player who slips into the trigger is put back outside", sessions[2].Fight == nil
	and near(actors[2].Root.Position.Z, court.Outside.Z))
actors[3].Root.Position = V3.new(boss.Arena.Center.X, court.Inside.Y, boss.Arena.Center.Z)
G.updateGates()
check("an outsider inside the fight box is put back outside", near(actors[3].Root.Position.Z, court.Outside.Z) and sessions[3].Fight == nil)
check("neither outsider is ever a target", table.concat(allowedList(zhao.Id), ",") == "1" and table.concat(allowedList(ox.Id), ",") == "1")

-- 6. Two players: one player's death leaves the fight running for the other; the survivor's oath health matches the living.
setup({ [1] = true, [2] = true })
actors[2].Root.Position = at(court.Outside, -4, 0)
enter(1)
zhao, ox = twins()
local zhaoAllowed, oxAllowed = agents[zhao.Id].Allowed, agents[ox.Id].Allowed
check("two fighters: both are taken in and both Twins target both", sessions[1].Fight == court.Id and sessions[2].Fight == court.Id
	and table.concat(allowedList(zhao.Id), ",") == "1,2" and table.concat(allowedList(ox.Id), ",") == "1,2")
rescale()
check("two fighters: each Twin sized for two", near(zhao.Fighter.MaxHP, baseZhao * 1.5) and near(ox.Fighter.MaxHP, baseOx * 1.5))
agents[zhao.Id].Target, agents[ox.Id].Target = 1, 1
table.clear(cues)
actors[1].Fighter.State, actors[1].Fighter.ActiveHP = "KO", 0
G.updateGates()
check("one death leaves the fight running", fights[court.Id] ~= nil and sealed[court.Id] == true and AIService.IsBossPresent(boss.Id)
	and cueCount("BossReset") == 0)
check("the fallen player leaves the fight; the other stays in it", sessions[1].Fight == nil and sessions[2].Fight == court.Id
	and cueCount("BossParticipantLeft") == 1)
check("both Twins drop the fallen player, in place", table.concat(allowedList(zhao.Id), ",") == "2" and table.concat(allowedList(ox.Id), ",") == "2"
	and agents[zhao.Id].Allowed == zhaoAllowed and agents[ox.Id].Allowed == oxAllowed
	and agents[zhao.Id].Target == 0 and agents[ox.Id].Target == 0)
zhao.Fighter.ActiveHP = baseZhao * 1.5 * 0.5
rescale()
check("the Twins rescale to the one living fighter, keeping their share", zhao.Fighter.MaxHP == baseZhao and ox.Fighter.MaxHP == baseOx
	and near(zhao.Fighter.ActiveHP, baseZhao * 0.5) and zhao.Model:GetAttribute("AsuraSizedFor") == nil)
ox.Fighter.ActiveHP = 200
ko(zhao.Id, 2)
check("the oath fills the Ox to the health sized for the living fighter", cueCount("BossEnrage") == 1 and ox.Fighter.ActiveHP == baseOx
	and ox.Fighter.MaxHP == baseOx)
ko(ox.Id, 2)
check("the other player's fight completes once", fights[court.Id] == nil and cueCount("BossDefeated") == 1
	and sessions[2].Bosses.TwinSentinels == true and sessions[1].Bosses.TwinSentinels == nil)
-- The oath while two still live, then a death: the restore is to the two-player size, then rescaled with its share.
setup({ [1] = true, [2] = true })
actors[2].Root.Position = at(court.Outside, -4, 0)
enter(1)
zhao, ox = twins()
rescale()
ox.Fighter.ActiveHP = 100
ko(zhao.Id, 1)
check("with two living the oath fills the Ox to the two-player size", near(ox.Fighter.ActiveHP, baseOx * 1.5) and near(ox.Fighter.MaxHP, baseOx * 1.5))
actors[1].Fighter.State = "KO"
G.updateGates()
rescale(2.5) -- past the oath's two-second cinematic
check("a death after the oath rescales the Ox to one fighter, still full", ox.Fighter.MaxHP == baseOx and near(ox.Fighter.ActiveHP, baseOx)
	and fights[court.Id] ~= nil)

-- A disconnect (acceptance 6, server side): the one who leaves drops out of both Twins' rosters; the last one leaving
-- resets the fight.
setup({ [1] = true, [2] = true })
actors[2].Root.Position = at(court.Outside, -4, 0)
enter(1)
zhao, ox = twins()
rescale()
sessions[1] = nil; actors[1] = nil -- player 1 disconnects
G.updateGates()
rescale()
check("a disconnect leaves the fight running for the one who stays", fights[court.Id] ~= nil and sessions[2].Fight == court.Id
	and table.concat(allowedList(zhao.Id), ",") == "2" and table.concat(allowedList(ox.Id), ",") == "2")
check("after a disconnect both Twins are sized for the one who stays", zhao.Fighter.MaxHP == baseZhao and ox.Fighter.MaxHP == baseOx)
sessions[2] = nil; actors[2] = nil
G.updateGates()
check("the last disconnect resets the fight and removes both Twins", fights[court.Id] == nil and not AIService.IsBossPresent(boss.Id)
	and #Duo.members(boss.Id) == 0)

-- 7. After cleanup no server state from the fight is left: no agent, member, schedule, attack, handoff or ledger owner.
setup({ [1] = true })
enter(1)
zhao, ox = twins()
local ids = { zhao.Id, ox.Id }
AIService.DespawnBoss(boss.Id)
local leftover = 0
for _, id in ids do
	if agents[id] or actors[id] or Attacks.lastImpact(id) then leftover += 1 end
end
check("after cleanup no Twin agent, body or attack remains", leftover == 0 and #Duo.members(boss.Id) == 0 and count(bossAgents) == 0
	and count(bossSpawns) == 0 and Handoff.window(boss.Id) == nil)
G.updateGates()
check("and the court's fight ends with it", fights[court.Id] == nil and sealed[court.Id] == false and sessions[1].Fight == nil)

-- Acceptance 6 (finding, not a check): DuoBars' overhead tag after the root streams out and back.
do
	local source = fs.readFile("src/client/Controllers/DuoBars.luau")
	local function object(props)
		local o = props or {}
		o.Destroy = function() o.Destroyed = true end
		o.FindFirstChild = function() return nil end
		o.SetAttribute = function() end -- DuoBars marks the strip's depth for DeviceLayout
		return o
	end
	local auto = setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function(_, j) return j end }); rawset(t, k, v); return v end })
	local Kit = { BodyFont = "Body", Palette = { Muted = 0, Ember = 0 },
		make = function(_, parent, props) local o = object(props); o.Parent = parent; return o end,
		label = function(parent, text, _, _, _, props) local o = object(props); o.Parent, o.Text = parent, text; return o end }
	local UDim2 = { new = function(...) return { ... } end, fromOffset = function(...) return { ... } end, fromScale = function(...) return { ... } end }
	local folder = { WaitForChild = function(self, name) return self[name] end }
	folder.HudKit, folder.SakuraKit = Kit, { Colors = setmetatable({}, { __index = function() return 0 end }) }
	local sharedFolder = { WaitForChild = function(self, name) return self[name] end }
	sharedFolder.Shared = { WaitForChild = function() return { label = function() return "Q" end } end }
	local env = { script = { Parent = folder }, require = function(m) return m end, Enum = auto, UDim2 = UDim2, Vector3 = V3,
		Vector2 = { new = function(...) return { ... } end },
		game = { GetService = function() return { WaitForChild = function() return sharedFolder end } end } }
	local DuoBars = luau.load(source, { debugName = "DuoBars", environment = env })()
	local view = DuoBars.new(object(), object())
	local function entity(id, name, root)
		return { Id = id, Name = name, Root = root, Model = { GetExtentsSize = function() return V3.new(4, 9, 4) end },
			Snapshot = { State = "Idle", MaxHP = 1000, ActiveHP = 800, RecoverableHP = 0, Posture = 0, PostureCapacity = 300 } }
	end
	local oldRoot, newRoot = { Name = "HumanoidRootPart (first)" }, { Name = "HumanoidRootPart (streamed back)" }
	local tracked = { [-1] = entity(-1, "Marshal Voss", oldRoot), [-2] = entity(-2, "The Horned Bulwark", { Name = "OxRoot" }) }
	local state = { Get = function(_, id) return tracked[id] end }
	DuoBars.bind(view, { -1, -2 }, "Q")
	DuoBars.update(view, state, nil, false)
	local row = view.Rows[1]
	check("acceptance 6: Zhao's row and tag are drawn", row and row.Tag and row.Tag.Adornee == oldRoot)
	-- WorldStateController: a root that streams out clears entity.Root; the one that streams back is a new instance. A
	-- whole model that streams out is untracked and re-tracked as a new entity with the same id.
	tracked[-1] = entity(-1, "Marshal Voss", newRoot)
	tracked[-1].Snapshot.ActiveHP = 400
	DuoBars.update(view, state, nil, false)
	check("acceptance 6: after a stream-out the bar still reads the fighter's health", near(row.Drawn.Fill, 0.4))
	print("FINDING acceptance 6: after the root streams back, Zhao's overhead tag is adorned to "
		.. (if row.Tag.Adornee == newRoot then "the new root (tag follows)" else "the OLD root (" .. tostring(row.Tag.Adornee.Name)
		.. "): the tag is not re-adorned, so it vanishes until the next bind. Owner fix in DuoBars.update"))
end

-- 8. R-02 (O-D12): two falls together share one finish shot. The BossFinish cue names the partner, and the body the shot
-- is for carries AsuraFinishPair. A fight won after an oath keeps its finish on the last to fall, with no pair.
local function paired(e, partner): boolean
	return e.Model:GetAttribute("AsuraFinishPair") == partner
end
-- a) Both bodies down in one step: one shared finish, each Twin named as the other's partner.
setup({ [1] = true })
enter(1)
zhao, ox = twins()
table.clear(cues)
zhao.Fighter.State, zhao.Fighter.ActiveHP = "KO", 0
ox.Fighter.State, ox.Fighter.ActiveHP = "KO", 0
AIService.onEvent({ Kind = "KO", Source = 1, Target = zhao.Id, Value = 0 }, nil)
AIService.onEvent({ Kind = "KO", Source = 1, Target = ox.Id, Value = 0 }, nil)
local shotCue = lastCue("BossFinish")
check("R-02 one step: one shared finish cue", cueCount("BossFinish") == 1 and shotCue ~= nil)
check("R-02 one step: the cue names the other Twin as its partner", shotCue ~= nil
	and shotCue.Data.with == (if shotCue.Id == zhao.Id then ox.Id else zhao.Id))
check("R-02 one step: the shot's body carries the partner", shotCue ~= nil and paired(actors[shotCue.Id], shotCue.Data.with))
-- b) The partner is mid-execution when the first Twin falls: the shared finish starts at that first fall.
for _, order in { "Zhao", "Ox" } do
	setup({ [1] = true })
	enter(1)
	zhao, ox = twins()
	local first, second = if order == "Zhao" then zhao else ox, if order == "Zhao" then ox else zhao
	second.Fighter.State, second.Fighter.ActiveHP, second.Fighter.PendingKO = "DeathblowVictim", 0, true
	table.clear(cues)
	ko(first.Id, 1)
	local c = lastCue("BossFinish")
	check(order .. " falls while the other is being executed: one shared finish at the first fall", cueCount("BossFinish") == 1
		and c ~= nil and c.Id == first.Id and c.Data.with == second.Id)
	check(order .. " falls while the other is being executed: the first body carries the pair", paired(first, second.Id))
	ko(second.Id, 2)
	check(order .. " falls while the other is being executed: the second KO adds no second finish", cueCount("BossFinish") == 1)
end
-- c) Apart: the oath is sworn, then the second Twin's own deathblow finishes it. The finish stays on the last to fall, no pair.
for _, order in { "Zhao", "Ox" } do
	setup({ [1] = true })
	enter(1)
	zhao, ox = twins()
	local first, second = if order == "Zhao" then zhao else ox, if order == "Zhao" then ox else zhao
	ko(first.Id, 1)
	check(order .. " apart: the oath is sworn", cueCount("BossEnrage") == 1)
	second.Fighter.State, second.Fighter.ActiveHP, second.Fighter.PendingKO = "DeathblowVictim", 0, true
	table.clear(cues)
	AIService.onEvent({ Kind = "Deathblow", Source = 1, Target = second.Id, Value = 0 }, nil)
	ko(second.Id, 1)
	local c = lastCue("BossFinish")
	check(order .. " apart: the finish is on the last to fall, as before", cueCount("BossFinish") == 1 and c ~= nil
		and c.Id == second.Id and c.Data.with == nil)
	check(order .. " apart: no pair is named", not paired(second, first.Id) and not paired(first, second.Id))
end

-- d) The race: one Twin is already KO (its KO event still queued) when the other's deathblow lands. AIService sees the first
-- KO and sends a plain finish; BossDuo's pairFinish must not send a second. One BossFinish per fight, and a retry after a wipe
-- (a fresh encounter) still gets its own.
for _, order in { "Zhao", "Ox" } do
	setup({ [1] = true })
	enter(1)
	zhao, ox = twins()
	local first, second = if order == "Zhao" then zhao else ox, if order == "Zhao" then ox else zhao
	table.clear(cues)
	first.Fighter.State, first.Fighter.ActiveHP = "KO", 0 -- killed outside the step: its KO event is still queued
	second.Fighter.State, second.Fighter.ActiveHP, second.Fighter.PendingKO = "DeathblowVictim", 0, true
	AIService.onEvent({ Kind = "Deathblow", Source = 1, Target = second.Id, Value = 0 }, nil)
	AIService.onEvent({ Kind = "KO", Source = 1, Target = first.Id, Value = 0 }, nil)
	ko(second.Id, 1)
	check(order .. " queued-KO race: exactly one BossFinish", cueCount("BossFinish") == 1)
	-- Wipe and retry: the same fight again still gets its finish shot.
	setup({ [1] = true })
	enter(1)
	zhao, ox = twins()
	table.clear(cues)
	zhao.Fighter.State, zhao.Fighter.ActiveHP = "KO", 0
	ox.Fighter.State, ox.Fighter.ActiveHP = "KO", 0
	AIService.onEvent({ Kind = "KO", Source = 1, Target = zhao.Id, Value = 0 }, nil)
	AIService.onEvent({ Kind = "KO", Source = 1, Target = ox.Id, Value = 0 }, nil)
	check(order .. " queued-KO race, then a retry after a wipe: the retry still sends one BossFinish", cueCount("BossFinish") == 1)
end
-- e) A wipe mid-fight (the first finish claimed, then the party falls and the Twins reset): the retry's finish is not suppressed.
setup({ [1] = true })
enter(1)
zhao, ox = twins()
zhao.Fighter.State, zhao.Fighter.ActiveHP = "KO", 0
ox.Fighter.State, ox.Fighter.ActiveHP, ox.Fighter.PendingKO = "DeathblowVictim", 0, true
AIService.onEvent({ Kind = "Deathblow", Source = 1, Target = ox.Id, Value = 0 }, nil)
check("a claimed finish is the fight's only one", Duo.claimFinish(boss.Id) == false)
setup({ [1] = true })
enter(1)
check("a new fight (retry after a wipe) can claim its finish again", Duo.claimFinish(boss.Id) == true and Duo.claimFinish(boss.Id) == false)

local sooner = {}
do
	local real = Tactics.sooner
	Tactics.sooner = function(...) table.insert(sooner, { ... }); return real(...) end
end
-- The oath's scene (Workspace attribute AsuraTwinOath): the survivor turns to his fallen brother, swears and turns back, locked and unhurt from first to last.
local function fell(apart: number): (any, any, any)
	setup({ [1] = true })
	enter(1)
	local a, b = twins()
	b.Root.Position = a.Root.Position + V3.new(apart, 0, 0)
	table.clear(threads); table.clear(faced); table.clear(cues); table.clear(sooner)
	ko(a.Id)
	return a, b, (lastCue("BossEnrage") :: any).Data
end
do -- switched off: today's moment, to the letter
	local a, b, data = fell(20)
	local today = { boss = boss.Id, duration = 2, name = "Oath of the Fallen", affinity = "Lightning+Iron", survivor = b.Model.Name, shot = 2.3 }
	local same = true
	for key, value in today do same = same and data[key] == value end
	for key in data do same = same and (today[key] ~= nil or key == "members" or key == "line") end
	check("switched off: the cue is today's, nothing more in it and nothing else", same)
	check("switched off: he is locked for two seconds, and held for the shot", b.Fighter.State == "Recovery" and near(b.Fighter.InvulnerableUntil, now + 2) and near(agents[b.Id].HoldUntil, now + 2.3 + HandoffRules.Blend + HandoffRules.Lead * 0.5))
	pass(0.5)
	Handoff.skip(1)
	pass(6)
	check("switched off: nobody turns him, nothing runs, a skip changes nothing in his next attack", #faced == 0 and #threads == 0 and #sooner == 0)
end
place.On = true
local TURN, LOOK, SHOT = HandoffRules.Turn, HandoffRules.Look, HandoffRules.Shots.Oath
do -- Voss is the one left: he looks past his brother by the reach of the glaive on his right, or it stands in him
	setup({ [1] = true })
	enter(1)
	local a, b = twins()
	b.Root.Position = a.Root.Position + V3.new(8, 0, 0)
	table.clear(faced)
	ko(b.Id)
	pass(TURN + 0.02)
	local past = if #faced > 1 then faced[#faced].At - b.Root.Position else V3.zero
	check("the oath: Voss's glaive points past his fallen brother, on its own side", near(past.Magnitude, 5) and near(past.Z, 5), past)
	setup({ [1] = true })
end
local function held(e, seconds) return e.Fighter.State == "Recovery" and near(e.Fighter.InvulnerableUntil, now + seconds) end
do
	local a, b, data = fell(20)
	local ahead = b.Root.Position + b.Root.CFrame.LookVector * 10
	check("the oath: the cue tells the client when he swears, and that both are in the frame", data.oath == LOOK and data.near == true and data.shot == SHOT)
	check("the oath: nobody can strike him while it lasts, nor a friend who skipped it", held(b, SHOT + HandoffRules.Blend))
	pass(TURN + 0.02)
	local toBrother = #faced >= 10
	for i, f in faced do if f.Id ~= b.Id or (i > 1 and (f.At - a.Root.Position).Magnitude > 1e-3) then toBrother = false end end
	check("the oath: he turns to his brother first, and to nothing else", toBrother)
	check("the oath: his first look is straight ahead, so the turn starts without a jump", (faced[1].At - b.Root.Position - b.Root.CFrame.LookVector).Magnitude < 1e-3)
	table.clear(faced)
	pass(LOOK + HandoffRules.Swear - TURN - 0.07)
	check("the oath: nobody turns him while he looks at him and his clip runs", #faced == 0)
	pass(SHOT - LOOK - HandoffRules.Swear)
	check("the oath: he turns back to whoever he was fighting", #faced >= 10 and (faced[#faced].At - ahead).Magnitude < 1e-3)
	check("the oath: also without a jump", (faced[1].At - b.Root.Position - b.Root.CFrame.LookVector).Magnitude < 1e-3)
	check("the oath: he has turned back before the shot ends", LOOK + HandoffRules.Swear + TURN <= SHOT)
	pass(6)
	check("the oath: and then it lets go of him", #threads == 0)
end
for _, at in { 0.3, 1.2, 2.6, 3.7 } do
	local _, b = fell(20)
	local began = now
	pass(at)
	Handoff.skip(1)
	pass(0.06)
	local when = string.format("the oath skipped at %.1f s: ", at)
	check(when .. "his next attack no longer waits for the end it would have had", #sooner == 1 and sooner[1][1] == b.Id and near(sooner[1][2], began + SHOT + HandoffRules.Blend) and near(sooner[1][3], began + at + HandoffRules.Blend))
	check(when .. "he and the player are free together", actors[1].Fighter.InvulnerableUntil <= now + HandoffRules.Blend and b.Fighter.InvulnerableUntil <= now + HandoffRules.Blend
		and b.Fighter.InvulnerableUntil > now and agents[b.Id].HoldUntil <= now + HandoffRules.Blend + HandoffRules.Lead)
	table.clear(faced)
	pass(6)
	check(when .. "nobody turns him afterwards", #faced == 0 and #threads == 0)
end
do
	local _, b, data = fell(90)
	check("the oath, brothers far apart: the same scene without a turn, and unhurt all the same", data.oath == LOOK and data.near == false and held(b, SHOT + HandoffRules.Blend))
end
do
	fell(20)
	pass(0.3)
	AIService.DespawnBoss(boss.Id)
	table.clear(faced)
	pass(6)
	check("the oath: a fight that ends leaves no turning behind", #faced == 0 and #threads == 0)
end

print(string.format("twins orders: %d passed, %d failed", passed, failed))
if failed > 0 then error("twins orders regression failed") end
