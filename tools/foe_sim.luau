--!nonstrict
-- Test helper (not a test): an offline fight between scripted players and ordinary foes.
-- The foes run AIService's own source (react, decide, queueAttack and the per-tick update, cut out by its section marks)
-- over the real CombatRules, StrikeGeometry and MobSpacing. Bodies are flat discs moved at the game's own speeds.
-- What it does not model: animation, network delay, terrain, the exact blade sweep (a contact is distance and angle).
-- A result here ranks tactics against each other. It is not evidence of how a fight feels.
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local Schema = require("../src/simulation/MoveSchema")
local Tempo = require("../src/simulation/Tempo")
local Strike = require("../src/simulation/StrikeGeometry")
local Buffer = require("../src/simulation/InputBuffer")
local Settings = require("../src/shared/CombatSettings")
local Spacing = require("../src/shared/MobSpacing")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local ThreatCode = require("../src/shared/ThreatCode")
local GuardRoster = require("../src/shared/GuardRoster")
local hasTactics, Tactics = fs.isFile("src/shared/FoeTactics.luau"), nil
if hasTactics then Tactics = require("../src/shared/FoeTactics") end

local TICK = Tempo.TickSeconds
local BODY = 1.2 -- MobSpacing.ContactRadius
local Sim = { Combat = Combat, Weapons = Weapons, Settings = Settings, World = World, Tactics = Tactics, TICK = TICK }

local function between(text, from, to)
	local a = assert(string.find(text, from, 1, true), "AIService mark missing: " .. from)
	local b = assert(string.find(text, to, a, true), "AIService mark missing: " .. to)
	return string.sub(text, a, b - 1)
end

-- `source` is AIService's text. Returns its own functions bound to this fight's Characters.
local function brain(source, env)
	local helpers = between(source, "local Telegraph = {}", "AIService.Telegraph = table.freeze(Telegraph)")
	local think = between(source, "local function flat(v: Vector3)", "-- Boss multi-phase manager")
	local loop = between(source, "local function update(agent: Agent, now: number)", "local function newAgent(")
	local chunk = helpers .. "\n" .. think .. [[

local function updatePartyScale() end
local function updateBoss(agent, boss, self, now)
	if not BossTactics.step then return false end
]] .. between(source, "	local busy = BossTactics.step(agent.Id", "	local special = boss.Phases[agent.Phase].Special") .. [[
	return false
end
local function updateSignature() return false end
local function perceive(agent) return Characters.GetEntity(1), nil end
]] .. loop .. "\nreturn { update = update, mindFor = mindFor, tacticsEvent = tacticsEvent }"
	for name, value in string.gmatch(source, "\nlocal ([A-Z_]+) = ([%d%.]+)") do env[name] = tonumber(value) end
	return luau.load(chunk, { debugName = "AIService", environment = env })()
end

local function rng(seed)
	local r = Random and Random.new(seed)
	if r then return r end
	local state = seed % 2147483647
	if state <= 0 then state += 2147483646 end
	local self = {}
	function self:NextNumber(a, b)
		state = state * 48271 % 2147483647
		local u = state / 2147483647
		return if a then a + (b - a) * u else u
	end
	function self:NextInteger(a, b) return math.min(b, a + math.floor(self:NextNumber() * (b - a + 1))) end
	return self
end
Sim.rng = rng
function Sim.gauss(r, mean, sd)
	return mean + sd * math.sqrt(-2 * math.log(math.max(r:NextNumber(), 1e-9))) * math.cos(2 * math.pi * r:NextNumber())
end

local ROOT = {}
ROOT.__index = function(root, key)
	if key == "CFrame" then
		local x, z = Strike.look(root.Yaw)
		return { LookVector = Vector3.new(x, 0, z), Position = root.Position }
	end
	return nil
end

local function body(id, weapon, x, z, stats, definition)
	local f = Combat.new(id, weapon, 0)
	if stats then Combat.applyStats(f, stats, true) end
	local attributes = { AsuraDefinition = definition }
	local e = {
		Id = id, Kind = if id > 0 then "Player" else "Enemy", Fighter = f, Ordinary = id < 0, Pace = 1, Goal = nil, LastFace = 0, YawFor = -1, Yaw = 0, Aim = 0,
		Root = setmetatable({ Position = Vector3.new(x, 3, z), Yaw = 0, AssemblyLinearVelocity = Vector3.zero, Size = Vector3.new(2, 2, 1) }, ROOT),
		Humanoid = { HipHeight = 2 },
		Model = { Parent = true, Attributes = attributes,
			GetAttribute = function(_, k) return attributes[k] end,
			SetAttribute = function(_, k, v) attributes[k] = v end,
			GetScale = function() return 1 end },
	}
	e.Buffer = Buffer.new(nil :: any, nil :: any)
	return e
end

-- opts: { Source, Mob, Count, Seed, Seconds, Policy(fight, player, now), Setup(fight)?, Pair?, Named? }. Returns the fight's record.
function Sim.fight(opts)
	local now = 100
	local entities, agents, order, events = {}, {}, {}, {}
	local record = { Took = 0, Dealt = 0, Swings = 0, Moves = {}, Outcomes = {}, FoeOutcomes = {}, Openings = 0, Unwarned = 0, Astray = 0, Rear = 0, Time = 0, Won = false, Warnings = {}, Strikes = {}, Log = {} }
	local fight = { Sim = Sim, Entities = entities, Agents = agents, Record = record, Rng = rng(opts.Seed * 7919 + 17), Now = now }
	local Characters = {}
	fight.Characters = Characters
	local function calm(e, before) if e.Fighter.Flow then Buffer.discard(e.Buffer, "Light", before) end end -- CharacterService.calmLights
	function Characters.Now() return now end
	function Characters.GetEntity(id) return entities[id] end
	function Characters.Entities() return entities end
	function Characters.PushIntent(id, action, variant, dx, dz) return Buffer.push(entities[id].Buffer, action, now, variant, dx, dz) end
	function Characters.SetGuard(id, held)
		if not held then Buffer.discard(entities[id].Buffer, "Block") end
		local ok = Combat.setGuard(entities[id].Fighter, held, now)
		if ok and held then calm(entities[id], now) end
		return ok
	end
	function Characters.BreakStance(id, by) local f = entities[id].Fighter; Combat.addPosture(f, Combat.maxPosture(f), now, events, by) end
	function Characters.SetSprint(id, on) return Combat.setSprint(entities[id].Fighter, on, now) end
	function Characters.MoveTo(id, point) entities[id].Goal = point end
	function Characters.StopMoving(id) entities[id].Goal = nil end
	function Characters.SetPace(id, pace) entities[id].Pace = math.clamp(pace, 0, 2) end
	function Characters.Cue(kind, id, data) if opts.Trace then table.insert(record.Log, { now - 100, "Cue", kind, id, data }) end end
	function Characters.CueTo() end
	function Characters.RestoreFighter() end
	function Characters.DeathblowTarget(id)
		local e = entities[id]
		for _, other in entities do
			if Characters.IsHostile(id, other.Id) then
				local to = other.Root.Position - e.Root.Position
				local lx, lz = Strike.look(e.Root.Yaw)
				if Combat.canDeathblow(e.Fighter, other.Fighter, to.Magnitude, (to.X * lx + to.Z * lz) / math.max(to.Magnitude, 1e-6), now) then return other end
			end
		end
		return nil
	end
	function Characters.IsHostile(a, b) return (a > 0) ~= (b > 0) end
	function Characters.Face(id, point)
		local e = entities[id]
		local f = e.Fighter
		if f.State == "Dashing" or f.State == "Active" or Schema.isStunned(f.State) or Schema.isLocked(f.State) then return end
		local dt = math.clamp(now - e.LastFace, TICK, 0.25)
		e.LastFace = now
		local wanted = Strike.yaw(point.X - e.Root.Position.X, point.Z - e.Root.Position.Z)
		if wanted then
			e.Root.Yaw = Strike.turn(e.Root.Yaw, wanted, Strike.turnStep(f.State, now - f.StateStart, if f.Move then f.Move.Timing.StartupSeconds else 0, dt))
		end
	end

	local turns = {}
	local env = { Characters = Characters, Settings = Settings, World = World, Weapons = Weapons, Tempo = Tempo, Schema = Schema, Combat = Combat, Spacing = Spacing,
		Bodies = Bodies, ThreatCode = ThreatCode, GuardRoster = GuardRoster, Tactics = Tactics, Vector3 = Vector3, agents = agents, turns = turns, finishes = {}, AIService = {},
		BossRules = { scoreAnnounce = function() return false end, crowded = require("../src/shared/BossEncounterRules").crowded }, AnimationRules = require("../src/shared/BossAnimationRules"), Zones = {}, Telemetry = nil,
		-- Pair: two foes with Boss set are brothers, as the Twins are. Named(id, ..., now): whether that one is in a listed attack.
		BossMotion = { clamp = function(_, at) return at end, standing = function(e) return e.Root.Position end, duoGap = function() return 2.5 end, partner = function(e)
			if opts.Pair then
				for id, other in entities do if id < 0 and other ~= e and other.Fighter.State ~= "KO" then return other end end
			end
			return nil
		end },
		BossTactics = { step = opts.Named, leads = function() return false end },
		workspace = { GetAttribute = function() return nil end }, -- every switch off
	}
	local mind = brain(opts.Source, env)

	local player = body(1, opts.Weapon or "Jian", 0, 0, opts.PlayerStats)
	player.Fighter.DeflectScale = opts.DeflectScale
	if opts.Flow then player.Fighter.Flow, player.Buffer.LightWindow = true, Settings.Flow.LightWait end
	entities[1] = player
	local mob = World.Mobs[opts.Mob or "CorruptWanderingMonk"]
	for n = 1, opts.Count or 1 do
		local id = -1000 - n
		local e = body(id, mob.Weapon, (n - 1) * 5 - (if (opts.Count or 1) > 1 then 2.5 else 0), -(opts.Apart or 25), mob.Stats, mob.Id)
		entities[id] = e
		local profile = table.clone(mob.AI)
		profile.LeashRange = math.huge -- the field has no edge
		agents[id] = { Id = id, Kind = "Mob", Definition = mob.Id, Profile = profile, Rng = rng(opts.Seed * 104729 + n * 31), Mode = "Engage", ModeSince = now, Target = 1,
			Home = { Position = e.Root.Position }, Patrol = {}, LastSeen = now, Suspicion = 1, NextThink = now, PlannedFor = -math.huge, DeflectAt = math.huge,
			GuardUntil = -math.huge, RecomposeUntil = -math.huge, StrafeSign = 1, StrafeUntil = -math.huge, NextSpecial = math.huge, HoldUntil = -math.huge }
		agents[id].Mind = if opts.New then mind.mindFor(agents[id], true) else nil -- without it, the dice every foe without a list rolls
	end
	for _, e in entities do table.insert(order, e) end
	table.sort(order, function(a, b) return a.Id > b.Id end)
	fight.Body, fight.TacticsEvent = body, mind.tacticsEvent
	if opts.Setup then opts.Setup(fight) end

	local warned = {} -- foe id -> when its current warning was first shown
	local function push(e) -- one action start per tick, as CharacterService.drainBuffer
		local action, press, _, dx, dz = Buffer.pop(e.Buffer, now, e.Eligible)
		if not action then return end
		local f = e.Fighter
		local victim = nil
		if action == "Heavy" then
			victim = Characters.DeathblowTarget(e.Id)
		end
		if victim then
			Combat.executeDeathblow(f, victim.Fighter, now, events, victim.Ordinary)
		elseif action == "Light" or action == "Heavy" or action == "WeaponArt" then
			local kind = if action == "Light" and f.Sprinting and f.State == "Idle" then "RunningAttack" else action
			local previous = f.State
			if Combat.tryAttack(f, kind, now) then
				e.Aim = if e.Id > 0 and previous ~= "Blocking" then Strike.yaw(dx or 0, dz or 0) or e.Root.Yaw else e.Root.Yaw
				if e.Id < 0 then
					record.Moves[f.Move.Id] = (record.Moves[f.Move.Id] or 0) + 1
					record.Swings += 1
					-- One warning covers one swing: this move, landing when the marker said.
					local tell = warned[e.Id]
					local told = tell and not tell.Used and tell.Move == f.Move.Id and math.abs(now + f.Move.Timing.StartupSeconds - tell.Impact) < 0.05
					e.WarnedAt = if told then tell.At else nil
					if told then tell.Used = true else record.Astray += 1 end
					e.WarnedFair = e.WarnedAt ~= nil and (tell.Front or tell.Impact - tell.At >= Spacing.RearLead - TICK) -- the mark at the screen's edge has that long
				end
			end
		elseif action == "Dash" or action == "Roll" then
			Combat.tryDash(f, action, now, dx or 0, dz or 0, events, press)
			calm(e, press)
		elseif action == "Deflect" then
			Combat.tryDeflect(f, now, press)
			calm(e, press)
		end
	end
	for _, e in entities do
		e.Eligible = function(action)
			local f = e.Fighter
			if action == "Block" then return true end
			if action == "Deflect" and Combat.defenceLocked(f, now) then return false end
			local kind = if action == "Light" and f.Sprinting and f.State == "Idle" then "RunningAttack" else action
			-- As the server asks (CharacterService): by the move's own cost, not the action's usual one.
			local move = if kind == "Light" or kind == "Heavy" or kind == "WeaponArt" or kind == "RunningAttack" then Combat.selectMove(f, kind, now) else nil
			return (Schema.canAct(f.State, kind, f.Stamina, f.Posture, Combat.context(f, now, if move then { StaminaCost = move.StaminaCost, ComboWindowOpen = Combat.comboWindowOpen(f, now, kind) } else nil)))
		end
	end

	local limit = now + (opts.Seconds or 90)
	while now < limit do
		now += TICK
		fight.Now = now
		table.clear(events)
		for _, agent in agents do
			mind.update(agent, now)
			if not agent.Boss then Characters.SetPace(agent.Id, (if agent.Mind then Tactics.pace(agent.Mind, entities[agent.Id].Fighter, agent.Pending ~= nil and agent.Pending.Run == true) else nil) or Spacing.pace(agent.Mode, (player.Root.Position - entities[agent.Id].Root.Position).Magnitude, 4)) end
			local tell = entities[agent.Id].Model.Attributes.AsuraTelegraph
			if not tell then warned[agent.Id] = nil end -- withdrawn
			if tell and tell ~= (warned[agent.Id] and warned[agent.Id].Raw) then
				local class, move, impact = string.match(tell, "^(%a+)|([^|]*)|([%d%.]+)$")
				local to = entities[agent.Id].Root.Position - player.Root.Position
				local lx, lz = Strike.look(player.Root.Yaw)
				warned[agent.Id] = { Raw = tell, At = now, Opener = entities[agent.Id].Fighter.State == "Idle", Class = class, Move = move, Impact = tonumber(impact), Front = to.X * lx + to.Z * lz >= 0.2 * to.Magnitude }
				table.insert(record.Warnings, warned[agent.Id])
			end
		end
		fight.Warned = warned
		opts.Policy(fight, player, now)
		for _, e in order do
			local f = e.Fighter
			if not (f.State == "Active" and now >= f.StateEnd) then
				Combat.step(f, now, TICK, events)
				if f.GuardHeld and (f.State == "Idle" or f.State == "Hitstun") then Combat.setGuard(f, true, now) end
				push(e)
			end
		end
		local contacts = {}
		for _, e in order do
			local f = e.Fighter
			local move = f.Move
			if f.State == "Active" and move then
				if e.YawFor ~= f.MoveStart then
					if e.Id < 0 then table.insert(record.Strikes, { e.Id, now, move.Id }) end
					e.YawFor, e.Yaw = f.MoveStart, Strike.commit(e.Aim, e.Root.Yaw, move.Timing.StartupSeconds)
				end
				for _, other in order do
					if Characters.IsHostile(e.Id, other.Id) and not f.HitRegistry[other.Id] and other.Fighter.State ~= "KO" then
						local to = other.Root.Position - e.Root.Position
						local bearing = Strike.yaw(to.X, to.Z)
						local reach = move.Reach + f.ReachBonus + move.Lunge * 0.35 + BODY
						local slack = math.atan(BODY / math.max(to.Magnitude, 0.5)) + (if move.Arc > Strike.SlashArc then math.rad(move.Arc) * 0.5 else 0)
						if to.Magnitude <= reach and (not bearing or math.abs(Strike.delta(e.Yaw, bearing)) <= slack) then
							table.insert(contacts, { e, other, move, bearing or 0 })
						end
					end
				end
			end
		end
		for _, c in contacts do
			local attacker, defender, move, bearing = c[1], c[2], c[3], c[4]
			local facing = math.cos(Strike.delta(defender.Root.Yaw, bearing + math.pi)) >= 0.15
			local before, first = defender.Fighter.ActiveHP, #events
			if opts.OnContact then opts.OnContact(fight, attacker, defender, move) end
			local outcome = Combat.resolveHit(attacker.Fighter, defender.Fighter, now, { Facing = facing, NoRearBonus = attacker.Id < 0, Region = "Torso" }, events)
			for index = first + 1, #events do events[index].Move = move end
			local list = if attacker.Id > 0 then record.Outcomes else record.FoeOutcomes
			list[outcome] = (list[outcome] or 0) + 1
			if opts.Trace then table.insert(record.Log, { now - 100, attacker.Id, move.Id, outcome, before - defender.Fighter.ActiveHP, defender.Fighter.Posture }) end
			if attacker.Id < 0 then
				if not attacker.WarnedAt then
					record.Unwarned += 1
					if opts.Trace then table.insert(record.Log, { now - 100, "UNWARNED", attacker.Id, move.Id }) end
				end
				if not facing and outcome ~= "Whiff" and not attacker.WarnedFair then record.Rear += 1 end -- from behind, and not announced in front or in good time
			end
		end
		for _, event in events do
			local by, thrown = entities[event.Source], entities[event.Target]
			local mind_ = thrown and agents[thrown.Id] and agents[thrown.Id].Mind
			if event.Kind == "DeflectSpark" and by and mind_ and mind_.Spec.Room and thrown.Fighter.State ~= "StanceBroken" then -- WeaponEffects.turnedAside
				local away, room = (thrown.Root.Position - by.Root.Position).Unit, mind_.Spec.Room
				thrown.Side = -(thrown.Side or 1)
				local a = math.rad(room.Off) * thrown.Side
				thrown.Thrown = Vector3.new(away.X * math.cos(a) - away.Z * math.sin(a), 0, away.X * math.sin(a) + away.Z * math.cos(a)) * (room.Given / 0.18)
				thrown.ThrownUntil = now + 0.18
			end
			mind.tacticsEvent(event)
			if opts.OnEvent then opts.OnEvent(fight, event) end
			if opts.Flow and event.Source == 1 and (event.Kind == "Hit" or event.Kind == "CounterHit") and event.Move and event.Move.Kind == "Heavy" and entities[event.Target].Ordinary then
				local foe = entities[event.Target] -- WeaponEffects.shove, all at once
				foe.Root.Position += (foe.Root.Position - player.Root.Position).Unit * Settings.Flow.Shove
			end
			if opts.Trace and event.Kind ~= "Whiff" then table.insert(record.Log, { now - 100, "Event", event.Kind, event.Source, event.Target, event.Value }) end
		end
		for _, e in order do
			local f = e.Fighter
			if f.State == "Active" and now >= f.StateEnd then Combat.step(f, now, TICK, events) end
			local from, velocity = e.Root.Position, Vector3.zero
			if e.ThrownUntil and now < e.ThrownUntil then
				velocity = e.Thrown
			elseif f.State == "Dashing" then
				velocity = Vector3.new(f.DashDirX, 0, f.DashDirZ) * (f.DashDistance / f.DashDuration)
			elseif e.Goal and f.State ~= "KO" then
				local to = Vector3.new(e.Goal.X - from.X, 0, e.Goal.Z - from.Z)
				local speed = Settings.Movement.WalkSpeed * Combat.speedMultiplier(f) * e.Pace
				if to.Magnitude > 0.05 then velocity = to.Unit * math.min(speed, to.Magnitude / TICK) end
			end
			local at = from + velocity * TICK
			for _, other in order do -- two bodies never overlap
				if other ~= e and other.Fighter.State ~= "KO" then
					local gap = Vector3.new(at.X - other.Root.Position.X, 0, at.Z - other.Root.Position.Z)
					if gap.Magnitude < 2 and f.State ~= "Dashing" then at = other.Root.Position + (if gap.Magnitude > 1e-3 then gap.Unit else Vector3.xAxis) * 2 end
				end
			end
			e.Root.Position, e.Root.AssemblyLinearVelocity = at, velocity
		end
		local standing = 0
		for id, e in entities do if id < 0 and e.Fighter.State ~= "KO" then standing += 1 end end
		if player.Fighter.State == "KO" or standing == 0 then
			record.Won = standing == 0 and player.Fighter.State ~= "KO"
			break
		end
	end
	record.Time = now - 100
	record.Health = player.Fighter.ActiveHP
	record.FoeHealth = 0
	for id, e in entities do if id < 0 then record.FoeHealth += e.Fighter.ActiveHP end end
	return record
end

return Sim
