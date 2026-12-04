--!strict
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Types = require(Shared.Shared.BossTypes)
local World = require(Shared.Shared.WorldDefinitions)
local Rules = require(Shared.Shared.BossEncounterRules)
local Characters = require(script.Parent.CharacterService)
local Motion = require(script.Parent.BossMotion)
local Hazards = require(script.Parent.BossHazards)
local Handoff = require(script.Parent.EncounterHandoff)
local Catalog = require(Shared.Shared.BossAttackCatalog)
local Service = {}
-- The Twins' moves by id (expansion R-01): their later pulses carry the lane's origin and aim, as their first cue does.
local TWINS: { [string]: boolean } = {}
-- An offline suite may load this service without the catalog; then no move is the Twins'.
local attackLists = (Catalog :: any) or {}
for _, list in { attackLists.Zhao or {}, attackLists.Bull or {} } do
	for _, attack in list do TWINS[attack.Id] = true end
end
type Active = { Attack: Types.Attack, Impact: number, Origin: Vector3, Aim: Vector3, Target: number,
	Allowed: { [number]: boolean }?, Hazard: Hazards.Hazard?, Pulse: number, LastWave: number? }
local active: { [number]: Active } = {}
-- Clients queue a later ring for each extra Repeat; BossEffects draws Breath, Gravity, Ritual and a frost Leap as one shape instead.
local function queuesWaves(a: Types.Attack): boolean
	return (a.Repeats or 1) > 1 and a.Kind ~= "Breath" and a.Kind ~= "Gravity" and a.Kind ~= "Ritual"
		and not (a.Kind == "Leap" and a.Element == "Frost")
end
function Service.cancel(id: number)
	local current = active[id]
	active[id] = nil
	Motion.cancel(id)
	local e = Characters.GetEntity(id)
	if e then e.Model:SetAttribute("AsuraBossAttack", nil) end
	-- Rings still queued on clients for a hazard that stopped early are retracted once; a hazard that ran its course has none.
	if current and current.LastWave and Characters.Now() < current.LastWave then
		Characters.Cue("BossHazardCancel", id, { move = current.Attack.Id, boss = if e then e.Model:GetAttribute("AsuraEncounter") else nil })
	end
end
function Service.start(id: number, attack: Types.Attack, target: number, allowed: { [number]: boolean }?, now: number)
	Service.cancel(id)
	local e, victim = Characters.GetEntity(id), Characters.GetEntity(target)
	if not e or not victim or not allowed or not allowed[target] then return end
	local encounter = e.Model:GetAttribute("AsuraEncounter")
	-- No impact inside an encounter handoff: the windup stretches to the readable lead (#16).
	local impact = Rules.impact(now, attack.Windup)
	if type(encounter) == "string" then impact = Handoff.defer(encounter, impact) end
	local boss = if type(encounter) == "string" then World.Bosses[encounter] else nil
	local gate = if boss then World.FogGates[boss.FogGate] else nil
	-- Shen's lake and a court (expansion M4-01) strike from the spawn's height.
	local rootY = if boss and gate and (gate.Summons or gate.Court) then boss.Spawn.Y else 3
	local origin = Vector3.new(e.Root.Position.X, rootY, e.Root.Position.Z)
	local aim = Motion.clamp(id, Vector3.new(victim.Root.Position.X, e.Root.Position.Y, victim.Root.Position.Z))
	-- A charge reaches its listed distance and no farther (expansion R-01): the marked lane, the strike and the body all stop there.
	local limit = if attack.Kind == "ShieldCharge" then attack.Radius else nil
	if limit then
		local flat = Vector3.new(aim.X - origin.X, 0, aim.Z - origin.Z)
		if flat.Magnitude > limit then aim = Vector3.new(origin.X, aim.Y, origin.Z) + flat.Unit * limit end
	end
	active[id] = { Attack = attack, Impact = impact, Origin = origin, Aim = aim, Target = target, Allowed = allowed, Hazard = nil, Pulse = 0 }
	local _, counter = Rules.classify(attack.Kind)
	Characters.StopMoving(id)
	Characters.SetGuard(id, false)
	if attack.Kind ~= "Tail" then Characters.Face(id, aim) end
	e.Model:SetAttribute("AsuraBossAttack", attack.Kind)
	local warning = Rules.warning(attack.Kind)
	e.Model:SetAttribute("AsuraTelegraph", string.format("%s|%s|%.3f", warning, attack.Id, impact))
	Characters.Cue("Telegraph", id, { class = warning, move = attack.Id, kind = attack.Kind, counter = counter, impact = impact,
		radius = attack.Radius, ox = origin.X, oz = origin.Z, x = aim.X, y = rootY - 3, z = aim.Z, duration = attack.Duration, element = attack.Element })
	if attack.Motion then Motion.begin(id, attack.Motion, Motion.approach(id, attack.Motion, aim, limit), now, impact) end
end
-- A body feint or a flourish of the glaive: the motion only, no warning, no impact. He stands for it and any hit interrupts it like a real move.
function Service.feint(id: number, name: string, now: number)
	local spec = Rules.FeintMoves[name]
	local e = Characters.GetEntity(id)
	if not spec or not e then return end
	Service.cancel(id)
	active[id] = { Attack = { Id = name, Kind = "Feint", Windup = spec.Length, Radius = 0, Damage = 0, Posture = 0 } :: any, Impact = now + spec.Length, Origin = e.Root.Position, Aim = e.Root.Position, Target = id, Allowed = nil, Hazard = nil, Pulse = 0 }
	Characters.StopMoving(id)
	Characters.Cue("BossSwing", id, { move = name, impact = now + spec.Contact })
end
-- The final pulse of an attack in progress (the Twins' one-perilous-at-a-time rule), else nil.
function Service.lastImpact(id: number): number?
	local current = active[id]
	if not current then return nil end
	return current.Impact + Rules.pulseOffset(current.Attack, Rules.pulseCount(current.Attack) - 1)
end
local function strike(id: number, current: Active)
	local e = Characters.GetEntity(id)
	if not e then return end
	local a = current.Attack
	for target in current.Allowed or {} do
		local victim = Characters.GetEntity(target)
		if not victim or victim.Fighter.State == "KO" then continue end
		local delta = victim.Root.Position - e.Root.Position
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local within = flat.Magnitude <= a.Radius
		if a.Kind == "PerilousGrab" then within = delta.Magnitude <= a.Radius end
		if a.Kind == "PerilousThrust" or a.Kind == "ShieldCharge" then
			local p, origin, aim = victim.Root.Position, current.Origin, current.Aim
			within = Rules.segmentHit(p.X, p.Z, origin.X, origin.Z, aim.X, aim.Z, 5) and math.abs(delta.Y) < 8
		elseif a.Kind == "PerilousCut" then
			local look = e.Root.CFrame.LookVector
			within = Rules.cutHit(look.X, look.Z, flat.X, flat.Z, a.Radius, a.Arc or 150) and math.abs(delta.Y) < 8
		elseif a.Kind == "PerilousSweep" or a.Kind == "Tail" then
			within = within and victim.Root.Position.Y - current.Origin.Y <= (a.Height or 5)
			if a.Kind == "Tail" and flat.Magnitude > 0.01 then within = within and e.Root.CFrame.LookVector:Dot(flat.Unit) < 0.3 end
		end
		if within then Characters.ApplyBossAttack(id, target, a.Damage, a.Posture, a.Kind) end
	end
end
function Service.step(id: number, now: number): boolean
	local current, e = active[id], Characters.GetEntity(id)
	if not current then return false end
	if not e or e.Fighter.State == "KO" or e.Fighter.State == "StanceBroken" or e.Fighter.State == "DeathblowVictim"
		or e.Fighter.State == "Hitstun" or e.Fighter.State == "GuardBroken" then Service.cancel(id); return false end
	Characters.StopMoving(id)
	Motion.step(id, now)
	if now < current.Impact then return true end
	local a = current.Attack
	local kind = a.Kind
	if kind == "Feint" then -- a move that was never going to land: nothing to answer, nothing to deflect
		Service.cancel(id)
		return false
	elseif kind == "PerilousSweep" or kind == "PerilousThrust" or kind == "PerilousCut" or kind == "PerilousGrab" or kind == "Tail" or kind == "ShieldCharge" then
		if now >= current.Impact + Rules.pulseOffset(a, current.Pulse) then
			strike(id, current)
			current.Pulse += 1
			if current.Pulse < Rules.pulseCount(a) then
				local twins = TWINS[a.Id] == true
				Characters.Cue("Telegraph", id, { class = Rules.warning(kind), kind = kind, counter = select(2, Rules.classify(kind)),
					move = a.Id, element = if twins then a.Element else nil,
					ox = if twins then current.Origin.X else nil, oz = if twins then current.Origin.Z else nil, x = if twins then current.Aim.X else nil,
					y = if twins then current.Origin.Y - 3 else nil, z = if twins then current.Aim.Z else nil,
					impact = current.Impact + Rules.pulseOffset(a, current.Pulse) })
			else Service.cancel(id); return true end
		end
	else
		if not current.Hazard then
			local rootY = current.Origin.Y
			local origin = if kind == "Leap" then Vector3.new(current.Aim.X, rootY, current.Aim.Z) else current.Origin
			if kind == "Ritual" then
				local encounter = e.Model:GetAttribute("AsuraEncounter")
				local boss = if type(encounter) == "string" then World.Bosses[encounter] else nil
				if boss then origin = Vector3.new(boss.Arena.Center.X, rootY, boss.Arena.Center.Z) end
			end
			current.Hazard = Hazards.new(a, origin, current.Aim, current.Impact, current.Allowed)
			if kind == "Breath" then
				local direction = current.Aim - current.Origin
				local endpoint = current.Aim + (if direction.Magnitude > 0.1 then direction.Unit * 70 else Vector3.zAxis * 70)
				Motion.begin(id, "Aerial", endpoint, now, now + (a.Duration or 3))
			end
			Characters.Cue("BossHazard", id, { move = a.Id, start = current.Impact, kind = kind, radius = a.Radius, speed = a.Speed or 36, duration = a.Duration,
				repeats = a.Repeats or 1, interval = a.Interval or 1, element = a.Element, x = origin.X, y = origin.Y - 3 + 0.3, z = origin.Z,
				ax = current.Aim.X, az = current.Aim.Z })
			-- Timed from this cue, not the impact: each client counts its intervals from receiving it.
			if queuesWaves(a) then current.LastWave = now + ((a.Repeats or 1) - 1) * (a.Interval or 1) end
		end
		if not Hazards.step(id, current.Hazard :: Hazards.Hazard, now) then Service.cancel(id) end
	end
	return true
end
return Service
