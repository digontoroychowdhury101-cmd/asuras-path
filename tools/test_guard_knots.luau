--!nonstrict
-- The two-knot rule and the quiet opener (expansion card M1-01; DESIGN.md EX-01, EX-03), on the real CombatRules.
-- A guard with Knots = 2 lives twice: the finish after its first posture break takes one knot and it stands again
-- whole; the finish after the second break kills it. A foe without Knots keeps today's rule. The first strike of
-- a player the guard has not seen takes one knot, once per fight. AIService owns the count and publishes it as
-- the KnotsLeft attribute; the client sends nothing about knots (source checks).
-- Run from the project root: python3 tools/lune_compat.py tools/test_guard_knots.luau (also in --all)
local fs = require("@lune/fs")
local Combat = require("../src/simulation/CombatRules")
local Settings = require("../src/shared/CombatSettings")
local Tempo = require("../src/simulation/Tempo")
local Roster = require("../src/shared/GuardRoster")
local World = require("../src/shared/WorldDefinitions")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end

local TICK = Tempo.TickSeconds
local PLAYER, FOE = 1, 2
local GUARD_STATS = { MaxHP = 480, MaxStamina = 160, PostureCapacity = 190, StrengthScale = 1.15, DexterityScale = 0.85, PoiseArmor = 0.45 }

local function has(events: { any }, kind: string, target: number?): any
	for _, event in events do
		if event.Kind == kind and (target == nil or event.Target == target) then return event end
	end
	return nil
end

local function fighters(now: number): (any, any)
	local player = Combat.new(PLAYER, "Jian", now)
	local foe = Combat.new(FOE, "Guandao", now)
	Combat.applyStats(foe, GUARD_STATS, true)
	return player, foe
end

-- Steps the foe until its finish stun ends, as the server does every tick.
local function settle(foe: any, from: number, events: { any }): number
	local now = from
	for _ = 1, math.ceil((Settings.Stun.DeathblowVictim + 0.2) / TICK) do
		now += TICK
		Combat.step(foe, now, TICK, events)
	end
	return now
end

-- One posture break and its finish. `knots` stands in for AIService: on the Deathblow event it takes a knot.
local function breakAndFinish(player: any, foe: any, knots: any, now: number): (number, { any }, string?)
	local events = {}
	local broke = Combat.addPosture(foe, Combat.maxPosture(foe) + 1, now, events, PLAYER)
	check("the posture break lands at " .. now, broke and foe.State == "StanceBroken")
	Combat.executeDeathblow(player, foe, now, events)
	local outcome = nil
	if knots and has(events, "Deathblow", FOE) then
		outcome = Roster.takeKnot(knots, foe)
	end
	now = settle(foe, now, events)
	return now, events, outcome
end

-- 1. Knots = 2: survives the first break whole with one knot left, dies on the second.
do
	local now = 100
	local player, foe = fighters(now)
	local knots = Roster.newKnots(2)
	check("Knots = 2 gives a knot state", knots ~= nil and knots.Count == 2 and knots.Left == 2)
	Roster.arm(knots, foe)
	check("a fresh guard is armed with both knots", knots.Left == 2 and foe.KOProtected == true)

	local before = Combat.applyDamage(foe, 10000, "Heavy", now)
	check("in its first life no blow can drop it", foe.ActiveHP >= 1 and foe.State ~= "KO", before)
	foe.ActiveHP = foe.MaxHP

	local events, outcome
	now, events, outcome = breakAndFinish(player, foe, knots, now + 1)
	check("the first finish takes one knot", outcome == "Rise" and knots.Left == 1, knots.Left)
	check("it survives the first break", foe.State ~= "KO" and not has(events, "KO", FOE), foe.State)
	check("it stands again with full health and no posture", foe.ActiveHP == foe.MaxHP and foe.Posture == 0, foe.ActiveHP)
	check("with one knot left it can fall again", foe.KOProtected == false)

	now, events, outcome = breakAndFinish(player, foe, knots, now + 1)
	check("the second finish takes the last knot", outcome == "Fall" and knots.Left == 0, knots.Left)
	check("it dies on the second break", foe.State == "KO" and foe.ActiveHP <= 0, foe.State)
	local ko = has(events, "KO", FOE)
	check("the kill is credited to the player who finished it", ko ~= nil and ko.Source == PLAYER, ko and ko.Source)
end

-- 2. A foe without Knots keeps today's rule, untouched by the knot code.
do
	check("no Knots means no knot state", Roster.newKnots(nil) == nil)
	check("one knot is today's rule, so no knot state", Roster.newKnots(1) == nil)
	check("a bad count is ignored", Roster.newKnots(0) == nil and Roster.newKnots(-3) == nil)

	local now = 200
	local player, foe = fighters(now)
	foe.ActiveHP = foe.MaxHP * 0.5 -- worn down in the fight, inside one finish's reach
	check("a knotless foe is not protected", foe.KOProtected == false)
	local events
	now, events = breakAndFinish(player, foe, nil, now + 1)
	check("a knotless foe dies on one break, as today", foe.State == "KO" and has(events, "KO", FOE) ~= nil, foe.State)
	-- Today's finish takes DamageFraction of max health, so an unhurt foe survives one; that stays as it is.
	local _, unhurt = fighters(now)
	local dealt = Combat.executeDeathblow(player, unhurt, now, {})
	local expected = math.max(Settings.Deathblow.MinimumDamage, unhurt.MaxHP * Settings.Deathblow.DamageFraction)
	check("an unhurt knotless foe takes today's finish damage and lives", math.abs(dealt - expected) < 1e-6
		and unhurt.ActiveHP > 0 and unhurt.PendingKO == false, dealt)
end

-- 3. The quiet opener: unseen only, within reach, once per fight, never the last knot.
do
	check("an idle guard has not seen the player", Roster.quiet("Idle", 0, PLAYER, 3))
	check("a patrolling guard has not seen the player", Roster.quiet("Patrol", 0, PLAYER, 3))
	check("a guard alerted by a noise has not seen the player", Roster.quiet("Alert", 0, PLAYER, 3))
	check("a guard that has spotted this player has seen them", not Roster.quiet("Alert", PLAYER, PLAYER, 3))
	check("co-op: a guard that has spotted anyone gives no opener to the other player", not Roster.quiet("Alert", PLAYER + 1, PLAYER, 3))
	for _, mode in { "Engage", "Combat", "StanceBroken", "Return", "Cinematic", "Dead" } do
		check("a guard in " .. mode .. " is not open to the opener", not Roster.quiet(mode, 0, PLAYER, 3))
	end
	check("a strike from beyond reach is no opener", not Roster.quiet("Idle", 0, PLAYER, Roster.OpenerReach + 0.5))

	local now = 300
	local _, foe = fighters(now)
	local knots = Roster.newKnots(2)
	Roster.arm(knots, foe)
	check("a seen strike takes no knot", not Roster.opener(knots, foe, false) and knots.Left == 2)
	foe.ActiveHP = foe.MaxHP - 40 -- the opening strike's damage
	check("the unseen first strike takes one knot", Roster.opener(knots, foe, true) and knots.Left == 1)
	check("after the opener the guard fights its last life whole", foe.ActiveHP == foe.MaxHP and foe.KOProtected == false)
	check("only once per fight", not Roster.opener(knots, foe, true) and knots.Left == 1)

	Roster.arm(knots, foe) -- the fight ends: leash return, reset or respawn
	check("a new fight restores both knots", knots.Left == 2 and foe.KOProtected == true)
	check("and the opener is ready again", Roster.opener(knots, foe, true) and knots.Left == 1)
	knots.Opened = false
	check("the opener never takes the last knot", not Roster.opener(knots, foe, true) and knots.Left == 1)

	-- Co-op: a guard that has sighted anyone gives no opener, even after its target clears to 0.
	local _, watchful = fighters(now + 5)
	local watch = Roster.newKnots(2)
	Roster.arm(watch, watchful)
	Roster.sighted(watch)
	check("a guard that sighted someone gives no opener, even back to target 0", not Roster.opener(watch, watchful, Roster.quiet("Alert", 0, PLAYER + 1, 3)) and watch.Left == 2)
	Roster.arm(watch, watchful)
	check("a new fight forgets the sighting", Roster.opener(watch, watchful, true) and watch.Left == 1)

	-- An opening strike that also breaks the stance: the guard stands again and cannot be finished at once.
	local player2, broken = fighters(now + 10)
	local fresh = Roster.newKnots(2)
	Roster.arm(fresh, broken)
	Combat.addPosture(broken, Combat.maxPosture(broken) + 1, now + 10, {}, PLAYER)
	check("the opening strike broke the stance", broken.State == "StanceBroken", broken.State)
	check("and the opener still takes a knot", Roster.opener(fresh, broken, true) and fresh.Left == 1)
	check("the guard stands again, no longer broken", broken.State == "Idle" and broken.Posture == 0, broken.State)
	local ok = Combat.canDeathblow(player2, broken, 2, 1, now + 10)
	check("so no finish is open without a fresh posture break", not ok)
end

-- 4. No existing foe changes: none of today's rows carries Knots.
local built = {}
for _, g in Roster.Guards do
	if g.Status == "Built" then built[g.Id] = true end
end
for id, mob in World.Mobs do
	local count = (mob :: any).Knots
	if built[id] then
		check(id .. " is a built guard with one or two-plus knots", count == nil or (type(count) == "number" and count >= 2), count)
	else
		check(id .. " keeps one knot", count == nil)
	end
end

-- 5. The server owns the count; the client sends nothing about knots.
local ai = fs.readFile("src/server/Services/AIService.luau")
check("the attribute is named KnotsLeft", Roster.KnotAttribute == "KnotsLeft")
check("AIService requires GuardRoster", string.find(ai, "require(Shared.Shared.GuardRoster)", 1, true) ~= nil)
local _, armedAt = string.gsub(ai, "GuardRoster%.newKnots%(mob%.Knots%)", "")
check("both mob spawn paths read Knots from the row", armedAt >= 2, armedAt)
check("AIService publishes the count on the foe's model", string.find(ai, "SetAttribute(GuardRoster.KnotAttribute", 1, true) ~= nil)
local first = string.find(ai, "local function onEvent", 1, true)
local last = first and string.find(ai, "local function onRemoved", first, true)
local onEvent = if first and last then string.sub(ai, first, last) else ""
check("a finish on a guard takes a knot", string.find(onEvent, '"Deathblow"', 1, true) and string.find(onEvent, "GuardRoster.takeKnot(", 1, true))
check("the opener is judged on the server", string.find(onEvent, "GuardRoster.quiet(", 1, true) and string.find(onEvent, "GuardRoster.opener(", 1, true))
do
	local seenAt = string.find(ai, "agent.LastSeen = now", 1, true)
	local block = if seenAt then string.sub(ai, seenAt, seenAt + 300) else ""
	check("every sighting spends the opener (co-op)", string.find(block, "GuardRoster.sighted(agent.Knots)", 1, true) ~= nil)
end
check("an armored first strike still opens the fight", string.find(onEvent, 'event.Kind == "Armored"', 1, true) ~= nil)
local lines = string.split(ai, "\n")
local restores, rearmed = 0, 0
for i, line in lines do
	if string.find(line, "Characters.RestoreFighter(", 1, true) then
		restores += 1
		local nextLines = (lines[i + 1] or "") .. (lines[i + 2] or "")
		if string.find(nextLines, "armKnots(", 1, true) then rearmed += 1 end
	end
end
check("every full restore of a foe re-arms its knots", restores >= 2 and rearmed == restores, rearmed .. "/" .. restores)

local function walk(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then walk(path, out) elseif string.sub(name, -5) == ".luau" then table.insert(out, path) end
	end
	return out
end
local sends, writes = {}, {}
for _, path in walk("src/client", {}) do
	for number, line in string.split(fs.readFile(path), "\n") do
		if string.find(line, "Knot", 1, true) then
			if string.find(line, "FireServer", 1, true) or string.find(line, "InvokeServer", 1, true) then
				table.insert(sends, path .. ":" .. number)
			end
			if string.find(line, "SetAttribute", 1, true) then table.insert(writes, path .. ":" .. number) end
		end
	end
end
check("no client remote carries knots", #sends == 0, table.concat(sends, ", "))
check("no client code writes the knot attribute", #writes == 0, table.concat(writes, ", "))
check("the intent protocol has no knot field", not string.find(fs.readFile("src/infrastructure/IntentProtocol.luau"), "Knot", 1, true))
local servers = {}
for _, path in walk("src/server", {}) do
	local text = fs.readFile(path)
	for _, token in { "KnotsLeft", "KnotAttribute", "takeKnot", "newKnots", "GuardRoster.opener" } do
		if string.find(text, token, 1, true) and not string.find(path, "AIService", 1, true) then
			table.insert(servers, path .. " (" .. token .. ")")
		end
	end
end
check("only AIService handles knots on the server", #servers == 0, table.concat(servers, ", "))

-- 6. The real AIService (loaded whole, engine stubbed) on the M1-03 probe's path: the grave-robber captain is
-- spawned, reset, broken and finished twice, then a second captain is spawned after the first one's corpse is gone.
-- A finish names its finisher, so a guard that never saw who broke it (Studio v276: the second captain) stands
-- again in the fight with one knot, instead of walking "home" (it is home) and re-arming both.
do
	local luau = require("@lune/luau")
	local roblox = require("@lune/roblox")
	local Vector3, CFrame = roblox.Vector3, roblox.CFrame
	local mods = {
		WorldDefinitions = World, Overworld = require("../src/shared/Overworld"), CombatSettings = Settings, Tempo = Tempo,
		WeaponSchema = require("../src/simulation/WeaponSchema"), MoveSchema = require("../src/simulation/MoveSchema"),
		CombatRules = Combat, PartyScaling = require("../src/shared/PartyScaling"), DamageShare = require("../src/shared/DamageShare"),
		BossEncounterRules = require("../src/shared/BossEncounterRules"), BossHandoff = require("../src/shared/BossHandoff"), SkarnArrival = require("../src/shared/SkarnArrival"), AnselmScenes = require("../src/shared/AnselmScenes"),
		BossBodies = require("../src/shared/BossBodies"), BossTargeting = require("../src/shared/BossTargeting"), BossAnimationRules = require("../src/shared/BossAnimationRules"),
		MonasteryZones = require("../src/shared/MonasteryZones"), CampaignZones = require("../src/shared/CampaignZones"),
		MobSpacing = require("../src/shared/MobSpacing"), FoeTactics = require("../src/shared/FoeTactics"), SpellDodge = require("../src/shared/SpellDodge"), GuardRoster = Roster, ThreatCode = require("../src/shared/ThreatCode"), ProgressionRules = require("../src/shared/ProgressionRules"), -- P-02
	}
	local now, nextId, frameEvents, deferred = 1000, -1000000, {}, {}
	local entities = {}
	local hooks = { event = {}, added = {}, removed = {}, step = {} }
	local sightBlocked = false -- true: the guard's sight ray never reaches anyone (it has not seen its finisher)
	local function body(id: number, kind: string, cf: any, weapon: string)
		local attributes = {}
		return { Id = id, Kind = kind, Respawning = false, Fighter = Combat.new(id, weapon, now),
			Root = { CFrame = cf, Position = cf.Position, AssemblyLinearVelocity = Vector3.new(0, 0, 0) },
			Model = { Parent = true, Attributes = attributes, SetAttribute = function(_, k, v) attributes[k] = v end,
				GetAttribute = function(_, k) return attributes[k] end, GetScale = function() return 1 end } }
	end
	local function place(e, cf) e.Root.CFrame = cf; e.Root.Position = cf.Position end
	local function fire(list, ...) for _, fn in list do fn(...) end end
	local function hook(list, fn) table.insert(list, fn); return function() end end
	local noop = function() end
	local Characters = {
		Now = function() return now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
		ScaleEnemy = noop, StopMoving = noop, MoveTo = noop, SetPace = noop, Cue = noop, Tint = noop, Cinematic = noop,
		ForceWeapon = noop, ApplyArea = noop,
		Subscribe = function(fn) return hook(hooks.event, fn) end, OnEntityAdded = function(fn) return hook(hooks.added, fn) end,
		OnEntityRemoved = function(fn) return hook(hooks.removed, fn) end, OnStep = function(fn) return hook(hooks.step, fn) end,
		OnCharacterSpawned = function() return noop end,
	}
	function Characters.SpawnEnemy(spec)
		local id = nextId
		nextId -= 1
		local e = body(id, "Enemy", spec.CFrame, spec.Weapon)
		if spec.Stats then Combat.applyStats(e.Fighter, spec.Stats, true) end
		entities[id] = e
		fire(hooks.added, id, "Enemy")
		return id
	end
	function Characters.DespawnEnemy(id)
		local e = entities[id]
		if e then entities[id] = nil; e.Model.Parent = nil; fire(hooks.removed, id, e.Kind) end
	end
	function Characters.Teleport(id, cf) if entities[id] then place(entities[id], cf) end end
	function Characters.RestoreFighter(id) -- CharacterService.RestoreFighter
		local e = entities[id]
		if not e or e.Fighter.State == "KO" then return end
		Combat.restore(e.Fighter, now, true)
		e.Fighter.State, e.Fighter.StateStart, e.Fighter.StateEnd = "Idle", now, math.huge
	end
	function Characters.SetGuard(id, held) if entities[id] then Combat.setGuard(entities[id].Fighter, held, now) end; return true end
	function Characters.SetSprint(id, on) if entities[id] then Combat.setSprint(entities[id].Fighter, on, now) end; return true end
	function Characters.ApplyStats(id, stats, refill) if entities[id] then Combat.applyStats(entities[id].Fighter, stats, refill) end end
	function Characters.Face(id, at)
		local e = entities[id]
		local p = e and e.Root.Position
		if p and (Vector3.new(at.X, p.Y, at.Z) - p).Magnitude > 1e-3 then place(e, CFrame.lookAt(p, Vector3.new(at.X, p.Y, at.Z))) end
	end
	function Characters.PushIntent(id, action)
		local e = entities[id]
		if e and (action == "Light" or action == "Heavy" or action == "WeaponArt") then Combat.tryAttack(e.Fighter, action, now) end
		return e ~= nil
	end
	local Workspace = { FindFirstChild = function() return nil end, Raycast = function() return if sightBlocked then {} else nil end }
	local function path(name: string): any
		return setmetatable({ Name = name }, { __index = function(_, k)
			if k == "WaitForChild" then return function(_, child) return path(child) end end
			return path(k)
		end })
	end
	local servers = {
		CharacterService = Characters, PartyService = { PartyIdOf = function() return nil end }, EnvironmentService = { Sight = function() return 1 end },
		BossAttackService = { lastImpact = function() return nil end },
		BossTactics = { reset = noop, step = function() return false end, hold = noop },
		BossDuo = { members = function() return {} end, alive = function() return nil end },
		BossAppearance = {}, BossMotion = {}, EncounterHandoff = { SetHolder = noop },
	}
	local source = string.gsub(fs.readFile("src/server/Services/AIService.luau"), "\r\n", "\n")
	local cut = assert(string.find(source, "\nreturn AIService%s*$"))
	source = string.sub(source, 1, cut) .. "AIService.__agents = agents\nreturn AIService\n"
	local env = setmetatable({
		game = { GetService = function(_, name) return if name == "Workspace" then Workspace elseif name == "Players" then { GetPlayers = function() return {} end } else path(name) end },
		script = path("script"), require = function(p) return mods[p.Name] or servers[p.Name] or error("no module " .. p.Name) end,
		task = { defer = function(fn, ...) table.insert(deferred, { fn, ... }) end, spawn = function(fn, ...) fn(...) end, delay = noop, wait = noop },
		Vector3 = Vector3, CFrame = CFrame, Random = roblox.Random, RaycastParams = roblox.RaycastParams, Enum = roblox.Enum,
	}, { __index = _G })
	local AI = luau.load(source, { environment = env, debugName = "AIService" })()
	AI.Start()

	-- One server tick in CharacterService's order: deferred work, the AI step, the fighters' timers, the events,
	-- and corpses removed after EnemyCorpseTime.
	local function tick()
		local jobs = deferred
		deferred = {}
		for _, job in jobs do job[1](table.unpack(job, 2)) end
		now += TICK
		fire(hooks.step, now, TICK)
		for _, e in entities do Combat.step(e.Fighter, now, TICK, frameEvents) end
		local batch = frameEvents
		frameEvents = {}
		for _, event in batch do fire(hooks.event, event, nil) end
		for id, e in entities do
			if e.Kind == "Enemy" and e.Fighter.State == "KO" then
				e.DespawnAt = e.DespawnAt or now + Settings.Respawn.EnemyCorpseTime
				if now >= e.DespawnAt then Characters.DespawnEnemy(id) end
			end
		end
	end
	local function wait(seconds: number) local stop = now + seconds; while now < stop do tick() end end

	local spawnId = mods.Overworld.Minibosses.GraveRobberCaptain.Spawn
	local home = World.spawnById(spawnId).Placement
	local player = body(PLAYER, "Player", CFrame.new(home.X + 40, home.Y, home.Z), "Jian")
	player.Fighter.KOProtected = true
	entities[PLAYER] = player
	-- The probe's finish: stand 2.5 studs in front, break the posture outright (no blow lands), press Heavy.
	local function finish(e)
		local g = e.Root.Position
		local spot = g + e.Root.CFrame.LookVector * 2.5
		place(player, CFrame.lookAt(spot, Vector3.new(g.X, spot.Y, g.Z)))
		wait(0.3)
		Combat.addPosture(e.Fighter, Combat.maxPosture(e.Fighter) + 1, now, nil, PLAYER)
		wait(0.1)
		local ok = Combat.canDeathblow(player.Fighter, e.Fighter, (g - player.Root.Position).Magnitude, 1, now)
		if ok then Combat.executeDeathblow(player.Fighter, e.Fighter, now, frameEvents) end
		wait(2.5)
		return ok
	end
	local function spawnFresh()
		for _ = 1, 100 do
			local id = AI.SpawnMob(spawnId)
			if id and entities[id] and entities[id].Fighter.State ~= "KO" then
				AI.ResetMob(spawnId)
				return id
			end
			wait(0.2)
		end
		return nil
	end

	for _, blind in { true, false } do
		sightBlocked = blind
		local label = if blind then "unseen finisher" else "seen finisher"
		for round = 1, 2 do
			local id = spawnFresh()
			local e = id and entities[id]
			check(label .. ", captain " .. round .. " spawns with two knots", e ~= nil and e.Model:GetAttribute("KnotsLeft") == 2)
			if not e then continue end
			local agent = AI.__agents[id]
			check(label .. ", captain " .. round .. ": the first finish lands", finish(e))
			check(label .. ", captain " .. round .. ": one knot after the first finish", e.Model:GetAttribute("KnotsLeft") == 1
				and e.Fighter.State ~= "KO", e.Model:GetAttribute("KnotsLeft"))
			check(label .. ", captain " .. round .. ": it stands in the fight, not walking home", agent.Mode ~= "Return"
				and agent.Mode ~= "Patrol" and agent.Mode ~= "Idle" and agent.Target == PLAYER, agent.Mode)
			check(label .. ", captain " .. round .. ": the second finish lands", finish(e))
			check(label .. ", captain " .. round .. " falls after the second", e.Fighter.State == "KO"
				and e.Model:GetAttribute("KnotsLeft") == 0, e.Fighter.State)
			wait(Settings.Respawn.EnemyCorpseTime + 1) -- the corpse goes, so the next round spawns a new captain
		end
	end

	-- A guard whose fight ends (no target, nothing seen for SearchTime) still walks home and re-arms both knots.
	sightBlocked = true
	local id = spawnFresh()
	local e, agent = entities[id], AI.__agents[id]
	finish(e)
	check("a mid-fight guard holds one knot", e.Model:GetAttribute("KnotsLeft") == 1)
	agent.Target, agent.LastSeen = 0, now - 60
	wait(1)
	check("a guard that lost its fight goes home and re-arms both knots", e.Model:GetAttribute("KnotsLeft") == 2
		and e.Fighter.KOProtected == true and e.Fighter.ActiveHP == e.Fighter.MaxHP, e.Model:GetAttribute("KnotsLeft"))
end

print(string.format("guard knots: %d passed, %d failed", passed, failed))
if failed > 0 then error("guard knots regression failed") end
