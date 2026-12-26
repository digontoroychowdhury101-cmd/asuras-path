--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/AIService
-- PvE combat coordinator. Every agent drives the same CombatRules fighter as a player does, through
-- CharacterService intents; nothing here applies damage directly except authored boss shockwaves,
-- which are telegraphed and routed through CombatRules.applyArea.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local World = require(Shared.Shared.WorldDefinitions)
local Overworld = require(Shared.Shared.Overworld) :: any
local Progression = require(Shared.Shared.ProgressionRules)
local Settings = require(Shared.Shared.CombatSettings) :: any
local Weapons = require(Shared.Simulation.WeaponSchema) :: any
local Tempo = require(Shared.Simulation.Tempo) :: any
local Schema = require(Shared.Simulation.MoveSchema) :: any
local Combat = require(Shared.Simulation.CombatRules)
local Characters = require(script.Parent:WaitForChild("CharacterService") :: ModuleScript)
local PartyScaling = require(Shared.Shared.PartyScaling)
local DamageShare = require(Shared.Shared.DamageShare)
local PartyService = require(script.Parent.PartyService)
local BossAttacks = require(script.Parent.BossAttackService)
local BossTactics = require(script.Parent.BossTactics)
local BossDuo = require(script.Parent.BossDuo)
local BossAppearance = require(script.Parent.BossAppearance)
local BossMotion = require(script.Parent.BossMotion)
local BossRules = require(Shared.Shared.BossEncounterRules)
local Handoff = require(script.Parent.EncounterHandoff)
local HandoffRules = require(Shared.Shared.BossHandoff)
local Arrival = require(Shared.Shared.SkarnArrival)
local Scenes = require(Shared.Shared.AnselmScenes)
local Bodies = require(Shared.Shared.BossBodies)
local Targeting = require(Shared.Shared.BossTargeting)
local AnimationRules = require(Shared.Shared.BossAnimationRules)
local Zones = require(Shared.Shared.MonasteryZones)
local Campaign = require(Shared.Shared.CampaignZones)
local Spacing = require(Shared.Shared.MobSpacing)
local Tactics = require(Shared.Shared.FoeTactics)
local GuardRoster = require(Shared.Shared.GuardRoster)
local ThreatCode = require(Shared.Shared.ThreatCode)
local SpellDodge = require(Shared.Shared.SpellDodge)
local Environment = require(script.Parent.EnvironmentService)

type Entity = Characters.Entity
type MobDef = World.MobDef
type BossDef = World.BossDef
type AIProfile = World.AIProfile
type Shockwave = World.Shockwave

export type Mode = "Idle" | "Patrol" | "Alert" | "Engage" | "Combat" | "StanceBroken" | "Return" | "Cinematic" | "Dead"
export type TelegraphClass = "Light" | "Heavy" | "Perilous"
export type AgentInfo = { Kind: "Mob" | "Boss", Definition: string, SpawnId: string?, Region: string, Essence: number, Ledger: DamageShare.Ledger }

type PendingAttack = { Action: "Light" | "Heavy" | "WeaponArt", At: number, Answer: ThreatCode.Answer?, Run: boolean?, Move: string? } -- Run: a running attack (FoeTactics); Move: the blow it was warned as (every other foe)
-- Origin/StandY: a thrown wave's landing point and the thrower's standing height (nil: the source's own root).
-- DirX/DirZ: horizontal aim direction for a linear thrust corridor (wave.HalfWidth).
type PendingShockwave = { At: number, Wave: Shockwave, Cancelable: boolean, Origin: Vector3?, StandY: number?, Target: number?, DirX: number?, DirZ: number?,
	LockCued: boolean? } -- LockCued: the landing point or heading has been sent to clients (ShockwaveLock)

type Agent = {
	Id: number,
	Kind: "Mob" | "Boss",
	Definition: string,
	SpawnId: string?,
	Region: string,
	Essence: number,
	Home: CFrame,
	Patrol: { Vector3 },
	PatrolIndex: number,
	Profile: AIProfile,
	Rng: Random,
	Mode: Mode,
	ModeSince: number,
	Target: number,
	LastSeen: number,
	LastKnown: Vector3?,
	Suspicion: number,
	NextThink: number,
	PlannedFor: number,
	DeflectAt: number,
	GuardUntil: number,
	RecomposeUntil: number,
	Pending: PendingAttack?,
	SubmittedThreat: ThreatCode.Answer?,
	ThreatModel: Model?,
	ScoreTold: { [number]: boolean }?, -- a miniboss only: the players told its fight is on (its theme)
	ScaleBase: PartyScaling.Base,
	Ledger: DamageShare.Ledger,
	ScaleSize: number,
	NextScaleAt: number,
	StrafeSign: number,
	StrafeUntil: number,
	-- Boss only
	Boss: BossDef?,
	AwaitingEntry: boolean,
	Stalks: boolean?, -- still awaiting it, but he comes nearer (StalkBoss)
	WyrmCursor: number?, WyrmLast: string?,
	Step: { Till: number, To: Vector3 }?, -- walking in while it warns (StepIn)
	Attended: { [number]: number }?, -- when the boss was last on each fighter (BossTargeting)
	HeldId: number?,
	HeldSince: number?,
	TacticsBusy: boolean?, -- a BossTactics move ran on the last step
	SeenCast: SpellDodge.Seen?, -- the last spell he saw begun (SpellDodge)
	DodgeRested: number?, -- when he may answer the next
	WyrmRest: { [Weld | Bone]: CFrame }?,
	WyrmRestSkin: Instance?,
	Phase: number,
	Deathblows: number,
	Allowed: { [number]: boolean }?,
	Shockwave: PendingShockwave?,
	TransitionEnd: number,
	Scene: boolean?, -- the change he is in is the long one (AnselmScenes): it ends early once everybody has skipped it
	Brought: boolean?, -- in it, whoever stood far from him has been brought near
	RevealAt: number?, -- a transition with Transition.Reveal: the moment the new body replaces the old under the camera
	NextSpecial: number,
	HoldUntil: number, -- encounter handoff: the boss stands until readable control returns (#16)
	Pillars: { Bodies.Pillar }?, -- arena columns a long body steers around
	Clearance: number,
	Zone: Zones.Zone?, -- Monastery spawns fight only inside their zone (batch 15, #27)
	Mind: Tactics.Mind?, -- a mob that fights by its Tactics list; nil: the dice below (react, decide)
	Against: number?, -- the target its Mind has been fighting
	Knots: GuardRoster.Knots?, -- guards only (a Mobs row with Knots): the server-owned knot count
}

type Noise = { Position: Vector3, Time: number, Source: number, Target: number }

local AIService = {}

local PLAYER_REACTION = 0.25
local PERILOUS_LEAD = 0.65 -- the warning sting starts 0.5 s before the blow; the rest is for a slow connection (DEFLECT_WARNINGS, 24 Dec 2026)
local NOISE_LIFETIME = 1.5
local LOS_HEIGHT = Vector3.new(0, 1.5, 0)
local CLOSE_DETECT = 6
local SCALE_INTERVAL = 0.25

local agents: { [number]: Agent } = {}
local turns: { [number]: { Holder: number, Since: number, Until: number, Struck: boolean? } } = {} -- target id -> whose attack turn (MobSpacing)
local finishes: { [number]: number } = {} -- target id -> the tick a foe last pressed a finish on it
local spawnAgents: { [string]: number } = {}
local bossAgents: { [string]: number } = {}
local bossSpawns: { [string]: {} } = {}
local bossLedgers: { [string]: DamageShare.Ledger } = {} -- one per fight, shared by a duo's members
local noises: { Noise } = {}
local bossListeners: { (bossId: string, entityId: number) -> () } = {}
local disconnectors: { () -> () } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local ignoreDirty = true
local running = false
local lifetime = 0 -- bumped by Destroy: a SpawnMob still waiting for its ground across a teardown builds nothing
local partyMembers: { PartyScaling.Member }? = nil

-------------------------------------------------------------------------------------------------
-- Telegraphing (pure): schedules attacks so a warning always precedes impact by a fair margin.
-------------------------------------------------------------------------------------------------

local Telegraph = {}
-- Ticks from the first of a swing that cuts to the one that meets somebody at sword's length, counted in simulated fights (Anselm's guandao, 26 Dec 2026).
-- With them the warning names the moment that counts, and what is timed by it, his clip, the glint, the sound, comes with it. For him alone, until one
-- blow of each other boss has been counted: while his own mind leads him (AnselmMind), or with the Workspace attribute AsuraTrueMoment (off).
Telegraph.Reach = { GrandmasterShen = { Guandao_L1 = 2, Guandao_L2 = 2, Guandao_L3 = 1, Guandao_Heavy = 2, Guandao_Art = 5, Guandao_Running = 1 } } :: { [string]: { [string]: number } }

function Telegraph.classify(move: Combat.MoveData): TelegraphClass
	if move.Unblockable then
		return "Perilous"
	elseif move.Kind == "Heavy" or move.Kind == "WeaponArt" or move.Kind == "RunningAttack" then
		return "Heavy"
	end
	return "Light"
end

function Telegraph.lead(class: TelegraphClass, reactionFloor: number, lightLead: number?): number
	if class == "Perilous" then
		return math.max(PERILOUS_LEAD, reactionFloor)
	elseif class == "Heavy" then
		return math.max(Tempo.HeavyMinSeconds, reactionFloor)
	end
	return math.max(Tempo.LightMinSeconds, lightLead or 0) -- a boss look may need its lights read (BossAnimationRules.LightLead)
end

-- Returns (attackAt, warnAt, impactAt). The warning is published at `now`; if the move's own startup
-- is shorter than the required lead the attack itself is delayed so impact - warn >= lead. `ready` is when
-- the target can first answer (Combat.defendableAt); the lead is counted from it, so a target still in
-- hitstun gets its full reaction floor once it can act (Windows acceptance 2026-11-03: a monk's Heavy
-- chosen during the player's heavy hitstun landed 0.14-0.24 s after the player could act).
function Telegraph.plan(move: Combat.MoveData, now: number, reactionFloor: number, ready: number?, lightLead: number?, meleeLead: number?, latest: number?): (number, number, number)
	local class = Telegraph.classify(move)
	local lead = math.max(Telegraph.lead(class, reactionFloor, lightLead), meleeLead or 0) -- BossAnimationRules.MeleeLead: every class
	local startup = move.Timing.StartupSeconds
	local from = math.max(now, ready or now)
	local attackAt = Tempo.quantizeUp(now + math.max(0, from - now + lead - startup))
	if latest then attackAt = math.min(attackAt, latest) end -- the fight's clock ticks beside the whole ones, and the rounding up may cost the last tick of a combo window
	return attackAt, now, attackAt + startup
end

-- When a swing pressed at `attackAt` meets them. The fight's clock goes in exact ticks beside the whole ones: the press waits for the first of them.
function Telegraph.moment(move: Combat.MoveData, now: number, attackAt: number, reach: number): number
	return now + math.ceil((attackAt - now) / Tempo.TickSeconds - 1e-3) * Tempo.TickSeconds + move.Timing.StartupSeconds + reach * Tempo.TickSeconds
end

function Telegraph.shockwave(wave: Shockwave, now: number): (number, number)
	return now, Tempo.quantizeUp(now + math.max(wave.Windup, PERILOUS_LEAD))
end

AIService.Telegraph = table.freeze(Telegraph)

-------------------------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatUnit(v: Vector3): Vector3
	local f = flat(v)
	local m = f.Magnitude
	return if m > 1e-5 then f / m else Vector3.zero
end

-- Where a fighting AI aims (StrikeGeometry): the target's position a short beat ahead along its
-- ground velocity, so steady circling is read while a late reversal or dodge still makes it whiff.
local function leadPoint(target: Entity, extra: number?): Vector3
	return target.Root.Position + flat(target.Root.AssemblyLinearVelocity) * (Settings.Tracking.AimLeadSeconds + (extra or 0))
end

local function toCFrame(p: World.Placement): CFrame
	return CFrame.new(p.X, p.Y, p.Z) * CFrame.Angles(0, math.rad(p.Yaw), 0)
end

-- A miniboss (a mob with a Reward) has a fight theme. Each player it fights or is struck by is told once, and everyone
-- is told when it breaks off or is removed. Clients end it themselves on its KO.
local function scoreAnnounce(agent: Agent, e: Entity?)
	local told = agent.ScoreTold
	local player = if e then e.Player else nil
	if told and e and player and BossRules.scoreAnnounce(told, e.Id) then
		Characters.CueTo(player, "MinibossEngaged", agent.Id, { mob = agent.Definition })
	end
end
local function scoreRelease(agent: Agent)
	local told = agent.ScoreTold
	if told and next(told) ~= nil then
		table.clear(told)
		Characters.Cue("MinibossDisengaged", agent.Id, { mob = agent.Definition })
	end
end

local function setMode(agent: Agent, mode: Mode, now: number)
	-- Before the early return: a foe struck while it stood idle and then reset is already in the mode it is set to.
	if mode == "Return" or mode == "Idle" or mode == "Patrol" then scoreRelease(agent) end
	if agent.Mode == mode then
		return
	end
	agent.Mode = mode
	agent.ModeSince = now
	local e = Characters.GetEntity(agent.Id)
	if e then
		e.Model:SetAttribute("AsuraAIMode", mode)
	end
end

local function rebuildIgnore()
	local list: { Instance } = {}
	for _, e in Characters.Entities() do
		table.insert(list, e.Model)
	end
	rayParams.FilterDescendantsInstances = list
	ignoreDirty = false
end

local function lineOfSight(from: Vector3, to: Vector3): boolean
	if ignoreDirty then
		rebuildIgnore()
	end
	local direction = to - from
	return Workspace:Raycast(from, direction, rayParams) == nil
end

-- Altar shelter: a player who has just rested or respawned at an altar is left alone by ordinary foes until they
-- step out of its circle or attack. Resting revives the region's foes, and at the Cloister their posts see the
-- altar, so without it they re-engaged within seconds, refused Travel ("EnemiesNearby") and killed each respawn
-- (Windows acceptance, 3 November 2026). Bosses ignore it; it never starts mid-fight (rest is refused while hunted).
local sheltered: { [number]: { X: number, Z: number, Radius: number } } = {}

local function isSheltered(e: Entity): boolean
	local shelter = sheltered[e.Id]
	if not shelter then
		return false
	end
	local p, state = e.Root.Position, e.Fighter.State
	local inside = (p.X - shelter.X) ^ 2 + (p.Z - shelter.Z) ^ 2 <= shelter.Radius ^ 2
	if not inside or state == "Startup" or state == "Active" then
		sheltered[e.Id] = nil
		return false
	end
	return true
end

local function isTargetable(agent: Agent, e: Entity): boolean
	if e.Kind ~= "Player" or e.Fighter.State == "KO" or e.Respawning or e.Duel ~= nil then
		return false
	end
	if agent.Boss == nil and isSheltered(e) then
		return false
	end
	local allowed = agent.Allowed
	return allowed == nil or allowed[e.Id] == true
end

local function noisy(e: Entity): boolean
	local state = e.Fighter.State
	return e.Fighter.Sprinting or state == "Startup" or state == "Active" or state == "Dashing"
end

local function reachOf(agent: Agent, f: Combat.Fighter): number
	local weapon = Weapons.get(f.Weapon)
	return weapon.Light[1].Reach + f.ReachBonus
end

-- A clawed boss's spacing and claw reach come from the body it wears now (BossBodies.bodyFight), so a phase skin with
-- a longer head stops further off and still lands its strikes. Returns the standoff, or nil for any other fighter.
local function fitBody(agent: Agent, self: Entity): number?
	if not agent.Boss then return nil end
	local f = self.Fighter
	local shape = Bodies.shapeFor(self.Model, agent.Boss.Archetype)
	local standoff, bonus = Bodies.bodyFight(shape, f.Weapon, self.Model:GetScale(), Weapons.get(f.Weapon).Light[1].Reach)
	if standoff then f.ReachBonus = bonus end
	return standoff
end

-- A guard starts every fight with all its knots; the count goes out on its model for the UI to draw.
local function armKnots(agent: Agent)
	local knots = agent.Knots
	local e = if knots then Characters.GetEntity(agent.Id) else nil
	if knots and e then
		GuardRoster.arm(knots, e.Fighter)
		e.Model:SetAttribute(GuardRoster.KnotAttribute, knots.Left)
	end
end

-------------------------------------------------------------------------------------------------
-- Stays down (expansion M5-04, creator decision D11)
-------------------------------------------------------------------------------------------------
-- A foe whose row carries StaysDown (only the Hollow-Bell Warden so far) stays down for players who hold its defeat flag
-- (Reward.Flag), as a beaten mini-boss does in Elden Ring, Sekiro and Dark Souls while ordinary foes return on a rest.
-- WorldService hands over `holdsFlag` (the live session's flags); without it every foe rises as before.
--   * It is raised or respawned only while a standing player without the flag is within StaysDown.Near of its post.
--     A spawn the gate refuses is held: the sweep below raises it when such a player comes near.
--   * It never picks a flag holder as a new foe. A flag holder may join a fight already under way, as a summoned helper.
--   * Once no player without the flag is within StaysDown.Settle (a fallen one still counts: the Lift may raise them) and
--     its foe is not one of them, it is taken down and held, even mid-fight with a helper: in a Souls game the host's
--     death or leaving sends the helpers home and resets the boss.
-- A killed one stays dead until a rest or a death respawns its region, as before; only a held one rises on its own.
local holdsFlag: ((userId: number, flag: string) -> boolean)? = nil
local held: { [string]: boolean } = {} -- spawn id -> the gate kept it down
local rising: { [string]: boolean } = {} -- spawn id -> its rig is loading
local nextSettle = -math.huge
local SETTLE_INTERVAL = 1

-- The flag and the rule of a foe that stays down, or nil (no rule, no reward flag, or no check handed over).
local function staysDown(definition: string): (string?, { Near: number, Settle: number }?)
	local mob = World.Mobs[definition]
	local rule = if mob then mob.StaysDown else nil
	local reward = if mob then mob.Reward else nil
	if rule and reward and holdsFlag then
		return reward.Flag, rule
	end
	return nil, nil
end

local function fightUnderWay(agent: Agent): boolean
	return agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "StanceBroken"
end

-- A flag holder is no new foe for it; inside a fight already under way it is fair game.
local function spared(agent: Agent, e: Entity): boolean
	if agent.Boss or fightUnderWay(agent) then
		return false
	end
	local flag = staysDown(agent.Definition)
	local check = holdsFlag
	return flag ~= nil and check ~= nil and check(e.Id, flag)
end

-- Is a player without the flag within `radius` (flat) of (x, z)? `standing`: count only one on their feet.
local function unclearedNear(flag: string, x: number, z: number, radius: number, standing: boolean): boolean
	local check = holdsFlag
	if not check then
		return true
	end
	for _, e in Characters.Entities() do
		if e.Kind == "Player" and e.Model.Parent and not (standing and (e.Fighter.State == "KO" or e.Respawning)) then
			local p = e.Root.Position
			if (p.X - x) ^ 2 + (p.Z - z) ^ 2 <= radius * radius and not check(e.Id, flag) then
				return true
			end
		end
	end
	return false
end

-- May a standing one stay up? A player without the flag is near, or its foe is one.
local function mayStay(agent: Agent, flag: string, rule: { Near: number, Settle: number }): boolean
	local post = agent.Home.Position
	if unclearedNear(flag, post.X, post.Z, rule.Settle, false) then
		return true
	end
	local foe = if agent.Target ~= 0 then Characters.GetEntity(agent.Target) else nil
	local check = holdsFlag
	return foe ~= nil and foe.Kind == "Player" and check ~= nil and not check(foe.Id, flag)
end

-- Takes a standing one down and holds its spawn (onRemoved forgets the agent and its threat mark).
local function putDown(spawnId: string, id: number)
	held[spawnId] = true
	spawnAgents[spawnId] = nil
	Characters.DespawnEnemy(id)
end

-- Once a second from the server step: raise a held one for a player without the flag, take down one no such player needs.
local function settleStaysDown()
	for _, entry in World.Spawns do
		local flag, rule = staysDown(entry.Mob)
		if not flag or not rule then
			continue
		end
		local id = spawnAgents[entry.Id]
		local agent = if id then agents[id] else nil
		local entity = if id then Characters.GetEntity(id) else nil
		if id and agent and entity then
			if entity.Fighter.State ~= "KO" and not mayStay(agent, flag, rule) then
				putDown(entry.Id, id)
			end
		elseif held[entry.Id] and not rising[entry.Id]
			and unclearedNear(flag, entry.Placement.X, entry.Placement.Z, rule.Near, true) then
			task.spawn(AIService.SpawnMob, entry.Id)
		end
	end
end

-------------------------------------------------------------------------------------------------
-- Perception
-------------------------------------------------------------------------------------------------

-- Returns the best visible target and whether any target was only heard.
local function perceive(agent: Agent, self: Entity, now: number): (Entity?, Vector3?)
	local profile = agent.Profile
	local origin = self.Root.Position
	local look = flatUnit(self.Root.CFrame.LookVector)
	local cosHalf = math.cos(math.rad(profile.FieldOfView) * 0.5)
	-- Fog shortens the noticing, never a fight that has begun (a foe on the alert already has a target, so the mode decides).
	local sight = profile.SightRange * (if agent.Boss or agent.Mode == "Engage" or agent.Mode == "Combat" then 1 else Environment.Sight(origin))
	local best: Entity? = nil
	local bestDistance = math.huge
	local heard: Vector3? = nil
	for _, e in Characters.Entities() do
		if isTargetable(agent, e) and e.Model.Parent and not spared(agent, e) then
			local offset = e.Root.Position - origin
			local distance = offset.Magnitude
			if distance <= sight then
				local inCone = profile.FieldOfView >= 360 or distance <= CLOSE_DETECT or look:Dot(flatUnit(offset)) >= cosHalf
				if inCone and distance < bestDistance and lineOfSight(origin + LOS_HEIGHT, e.Root.Position + LOS_HEIGHT) then
					best, bestDistance = e, distance
				end
			end
			if heard == nil and distance <= profile.HearingRange and noisy(e) then
				heard = e.Root.Position
			end
		end
	end
	if heard == nil then
		-- Gated like the bodies above: a boss hears only a fight one of its own roster is in (Titan's take 4, 15 Dec: an
		-- empty-roster Baize heard his frost field hit the held player, went Alert and walked onto him).
		local allowed = agent.Allowed
		for _, noise in noises do
			if now - noise.Time <= NOISE_LIFETIME and (noise.Position - origin).Magnitude <= profile.HearingRange
				and (allowed == nil or allowed[noise.Source] == true or allowed[noise.Target] == true) then
				heard = noise.Position
				break
			end
		end
	end
	return best, heard
end

-------------------------------------------------------------------------------------------------
-- Combat behaviour
-------------------------------------------------------------------------------------------------

local function meleeAnswer(move: Combat.MoveData, definition: string?): ThreatCode.Answer?
	if not move.Unblockable then return nil end
	local explicit = ThreatCode.answer(move.Answer)
	if explicit then return explicit end
	local archetype = if definition then GuardRoster.archetypeOf(definition) else nil
	return (archetype and ThreatCode.answer(GuardRoster.ArchetypeAnswers[archetype])) or "Deflect"
end

local function clearThreat(agent: Agent)
	local model = agent.ThreatModel
	if model then
		model:SetAttribute(ThreatCode.ATTRIBUTE_NAME, nil)
		agent.ThreatModel = nil
	end
end

local function syncThreat(agent: Agent, entity: Entity?, now: number)
	local submitted = agent.SubmittedThreat
	agent.SubmittedThreat = nil
	local answer: ThreatCode.Answer? = nil
	if entity and entity.Model.Parent and not agent.AwaitingEntry and entity.Fighter.State ~= "KO" then
		local fighter = entity.Fighter
		local move = fighter.Move
		if agent.Shockwave then
			answer = ThreatCode.answer(agent.Shockwave.Wave.Answer)
		elseif agent.Pending and agent.Pending.Answer then
			answer = agent.Pending.Answer
		elseif submitted then
			-- CharacterService consumes this tick's intent after the AI step.
			answer = submitted
		elseif move and fighter.State == "Startup" and now < fighter.StateEnd then
			answer = meleeAnswer(move, agent.Definition)
		end
	end
	if not (answer and entity) then
		clearThreat(agent)
		return
	end
	local model = entity.Model
	if agent.ThreatModel ~= model then
		clearThreat(agent)
		agent.ThreatModel = model
	end
	if model:GetAttribute(ThreatCode.ATTRIBUTE_NAME) ~= answer then
		model:SetAttribute(ThreatCode.ATTRIBUTE_NAME, answer)
	end
end

local function publishTelegraph(agent: Agent, move: Combat.MoveData, class: TelegraphClass, impactAt: number)
	local e = Characters.GetEntity(agent.Id)
	if e then
		e.Model:SetAttribute("AsuraTelegraphTarget", agent.Target) -- whose back the warning's sound is for (EdgeMarks)
		e.Model:SetAttribute("AsuraTelegraph", string.format("%s|%s|%.3f", class, move.Id, impactAt))
	end
	if class ~= "Light" then
		-- The swing's shape on the ground, for the warning the client draws (VFX kit): how far it reaches from the foe, across
		-- how wide an arc, and which way the foe faces. The ground is the root less its standing height.
		local root = if e then e.Root else nil
		local at, frame = if agent.Step then agent.Step.To elseif root then root.Position else nil, if root then root.CFrame else nil
		local stand = if e and root and e.Humanoid and root.Size then e.Humanoid.HipHeight + root.Size.Y * 0.5 else 3
		Characters.Cue("Telegraph", agent.Id, { class = class, move = move.Id, impact = impactAt,
			kind = if move.DamageType == "Pierce" then "WeaponThrust" else "WeaponCut",
			radius = (move.Reach or 0) + (move.Lunge or 0) * 0.35, arc = move.Arc,
			x = if at then at.X else nil, y = if at then at.Y - stand else nil, z = if at then at.Z else nil,
			yaw = if frame then math.atan2(frame.LookVector.X, frame.LookVector.Z) else nil })
	elseif agent.Boss and e and (Weapons.isBossOnly(e.Fighter.Weapon) or AnimationRules.Melee[e.Model:GetAttribute("AsuraLookKey")]
		or AnimationRules.MeleeLead[e.Model:GetAttribute("AsuraLookKey")]) then
		-- A light swing of a boss-only weapon, or of a look with its own melee clips (Zhao's Guandao),
		-- plays its own clip slot too (BossAnimationRules.Melee); no warning UI.
		Characters.Cue("BossSwing", agent.Id, { move = move.Id, impact = impactAt })
	end
end

-- A boss whose own swing clip carries the warning (BossAnimationRules.MeleeLead) stands while it runs, though the player steps out of
-- reach: walking on would slide him along on planted legs.
local function stands(agent: Agent, self: Entity): boolean
	return agent.Boss ~= nil and agent.Pending ~= nil and AnimationRules.MeleeLead[self.Model:GetAttribute("AsuraLookKey")] ~= nil
end

-- A finish is asked for only while its victim stays broken this much longer: on the tick they stand up the same press is a heavy
-- nobody was warned of.
local FINISH_SPARE = 0.05
-- A boss with a short blade (BossRoster StepIn, in studs; absent: it stands and cuts, as ever) begins to warn that much further off than it
-- reaches, walks in while it warns, stands, and then cuts. Not for a look with a MeleeLead clip: that one is planted while it warns.
local STRIDE_PACE = 10 -- studs a second
local STRIDE_STAND = 0.1 -- seconds it stands before the blow: the ground it marks is the ground it cuts

local function endStep(agent: Agent)
	agent.Step = nil
	Characters.SetPace(agent.Id, 1)
	Characters.StopMoving(agent.Id)
end
-- Walks `studs` towards the target; false when its partner or the court's edge is in the way.
local function stride(agent: Agent, self: Entity, target: Entity, studs: number, now: number): boolean
	local at, arena = self.Root.Position, (agent.Boss :: any).Arena
	local way = flatUnit(target.Root.Position - at)
	local partner = BossMotion.partner(self)
	local where = if partner then BossMotion.standing(partner) else nil
	local far = Bodies.stride(at.X, at.Z, way.X, way.Z, studs, if partner and where then { x = where.X, z = where.Z, gap = BossMotion.duoGap(self, partner) } else nil,
		if arena then { x = arena.Center.X, z = arena.Center.Z, hx = arena.Size.X / 2 - 4, hz = arena.Size.Z / 2 - 4 } else nil)
	if far < studs then return false end
	local to = at + way * far
	agent.Step = { Till = now + far / STRIDE_PACE, To = to }
	Characters.SetPace(agent.Id, STRIDE_PACE / (Settings.Movement.WalkSpeed * math.max(Combat.speedMultiplier(self.Fighter), 0.1)))
	Characters.MoveTo(agent.Id, to)
	return true
end

-- True when the target's back is turned on this foe.
local function unseen(agent: Agent): boolean
	local self, target = Characters.GetEntity(agent.Id), Characters.GetEntity(agent.Target)
	if not self or not target then return false end
	return flatUnit(target.Root.CFrame.LookVector):Dot(flatUnit(self.Root.Position - target.Root.Position)) < 0.3
end

-- Whether the server lets a warned blow begin on this very tick, and as the blow it was warned as. Struck, dodging, out of stamina, or
-- guarding out of its own combination, a foe would throw it late or throw another.
local function begins(f: Combat.Fighter, action: "Light" | "Heavy" | "WeaponArt", id: string?, now: number): boolean
	if not id then return not Schema.isStunned(f.State) end -- a foe that fights by a list keeps its own order
	if action == "Light" and f.Sprinting and f.State == "Idle" then return false end -- they fled and it ran after them: pressed now, it is a running blow
	local move = Combat.selectMove(f, action, now)
	return move.Id == id and (Schema.canAct(f.State, action, f.Stamina, f.Posture,
		Combat.context(f, now, { StaminaCost = move.StaminaCost, QiCost = if move.QiCost > 0 then move.QiCost else nil })))
end

-- Warns a blow and throws it when its warning has run. False: it warned of nothing.
local function queueAttack(agent: Agent, f: Combat.Fighter, action: "Light" | "Heavy" | "WeaponArt", now: number, ready: number?, lead: number?, run: boolean?): boolean
	local move = Combat.selectMove(f, if run then "RunningAttack" else action, now)
	local e = if agent.Boss then Characters.GetEntity(agent.Id) else nil
	local look = e and e.Model:GetAttribute("AsuraLookKey")
	local shortest = if type(look) == "string" then AnimationRules.MeleeLead[look] else nil
	if f.State == "Idle" and unseen(agent) then shortest = math.max(shortest or 0, Spacing.RearLead) end
	if lead then shortest = math.max(shortest or 0, lead) end
	if agent.Step then shortest = math.max(shortest or 0, agent.Step.Till - now + STRIDE_STAND + move.Timing.StartupSeconds) end
	local window = if action == "Light" and agent.Boss and BossTactics.leads(agent.Id) and f.State == "Recovery" and f.Move then Combat.recoveryStart(f) + f.Move.Timing.ComboWindowSeconds - Tempo.HalfTick else nil
	local seen = Characters.Now(true)
	local attackAt, _, impactAt = Telegraph.plan(move, now, PLAYER_REACTION, math.max(ready or now, seen), if type(look) == "string" then AnimationRules.LightLead[look] else nil, shortest, window)
	-- A boss's follow-up whose combo window will have shut is not warned: the press would wait out the recovery and land late. Nor is anybody's while
	-- a stall is made good, whose longer warning would shut it.
	if (agent.Boss or seen > now) and f.State == "Recovery" and not Combat.comboWindowOpen(f, attackAt) then return false end
	local atOnce = attackAt <= now + 1e-6
	if atOnce and (run or not begins(f, action, move.Id, now)) then return false end
	local reach = if agent.Boss and (BossTactics.leads(agent.Id) or workspace:GetAttribute("AsuraTrueMoment") == true) then Telegraph.Reach[agent.Boss.Id] else nil
	publishTelegraph(agent, move, Telegraph.classify(move), if reach and reach[move.Id] then Telegraph.moment(move, now, attackAt, reach[move.Id]) else impactAt)
	local answer = if agent.Kind == "Mob" then meleeAnswer(move, agent.Definition) else nil
	if atOnce then
		Characters.PushIntent(agent.Id, action)
		agent.SubmittedThreat = answer
	else
		agent.Pending = { Action = action, At = attackAt, Answer = answer, Run = run, Move = if run then nil else move.Id }
	end
	return true
end

-- True: it pressed a deflect or a dodge this tick. That press goes in first, so a blow warned on the same tick would never come.
local function react(agent: Agent, self: Entity, target: Entity, now: number): boolean
	local f = self.Fighter
	local tf = target.Fighter
	local profile = agent.Profile
	local pressed = now >= agent.DeflectAt
	if pressed then
		agent.DeflectAt = math.huge
		Characters.PushIntent(agent.Id, "Deflect")
	end
	if f.GuardHeld and now >= agent.GuardUntil then
		Characters.SetGuard(agent.Id, false)
	end
	local move = tf.Move
	if tf.State ~= "Startup" or move == nil or tf.MoveStart == agent.PlannedFor then
		return pressed
	end
	local distance = (target.Root.Position - self.Root.Position).Magnitude
	if distance > move.Reach + tf.ReachBonus + 4 then
		return pressed
	end
	agent.PlannedFor = tf.MoveStart
	local impact = tf.MoveStart + move.Timing.StartupSeconds
	local press = impact - f.DeflectWindow * 0.5 + agent.Rng:NextNumber(-profile.TimingJitter, profile.TimingJitter)
	local readable = press >= tf.MoveStart + profile.ReactionTime
	if move.Unblockable then
		-- Perilous: deflect only (guarding is useless); otherwise evade backwards.
		if readable and agent.Rng:NextNumber() < profile.DeflectChance then
			agent.DeflectAt = math.max(press, now)
		elseif f.Stamina > Settings.Stamina.Costs.Dash then
			local away = flatUnit(self.Root.Position - target.Root.Position)
			Characters.PushIntent(agent.Id, "Dash", nil, away.X, away.Z)
			return true
		end
		return pressed
	end
	if readable and agent.Rng:NextNumber() < profile.DeflectChance then
		agent.DeflectAt = math.max(press, now)
	elseif agent.Rng:NextNumber() < profile.GuardChance then
		agent.GuardUntil = impact + move.Timing.ActiveSeconds + 0.1
		Characters.SetGuard(agent.Id, true)
	end
	return pressed
end

-- Every agent walk goes through here; a long-bodied boss bends its path round the arena pillars.
local function moveTo(agent: Agent, point: Vector3)
	local pillars = agent.Pillars
	local e = if pillars and #pillars > 0 then Characters.GetEntity(agent.Id) else nil
	if pillars and e then
		-- the body it has now: a phase skin with its own proportions (BossSkin: AsuraBody) keeps its longer hull off the columns
		local hull = if agent.Boss then Bodies.hullFor(e.Model, agent.Boss.Archetype) else nil
		local clear = if hull then Bodies.clearance(hull, e.Model:GetScale()) else agent.Clearance
		local x, z = Bodies.steer(e.Root.Position.X, e.Root.Position.Z, point.X, point.Z, pillars, clear)
		point = Vector3.new(x, point.Y, z)
	end
	Characters.MoveTo(agent.Id, point)
end

-- How far apart two bodies stand. A colossus's root rides far above a player's, so his is measured on the ground, as
-- BossBodies.bodyFight measures his reach and stopping point (BossRoster: Colossal).
local function apart(agent: Agent, self: Entity, target: Entity): number
	local offset = target.Root.Position - self.Root.Position
	if agent.Boss and (agent.Boss :: any).Colossal then return Vector3.new(offset.X, 0, offset.Z).Magnitude end
	return offset.Magnitude
end

-- Engage just inside attack reach, never on the target's own root (BossBodies.closeIn).
-- A Twin flanks: it never takes the engage point its living partner already holds (Bodies.flank).
local function closeIn(agent: Agent, self: Entity, target: Entity, reach: number)
	local at, to = self.Root.Position, target.Root.Position
	if not agent.Boss then
		-- Ordinary foes stand off just inside reach (MobSpacing) and fan out round a shared target.
		local stop = Spacing.standoff(reach, self.Model:GetScale(), target.Model:GetScale())
		local x, z = Bodies.closeIn(at.X, at.Z, to.X, to.Z, stop)
		for id, other in agents do
			local ally = if id ~= agent.Id and other.Target == agent.Target and not other.Boss then Characters.GetEntity(id) else nil
			if ally and ally.Fighter.State ~= "KO" then
				local o = ally.Root.Position
				if (x - o.X) ^ 2 + (z - o.Z) ^ 2 < Spacing.AllyGap ^ 2 then
					x, z = Bodies.flank(at.X, at.Z, to.X, to.Z, stop, o.X, o.Z, Spacing.AllyGap)
				end
			end
		end
		moveTo(agent, Vector3.new(x, to.Y, z))
		return
	end
	local colossal = (agent.Boss :: any).Colossal
	-- Humanoid:MoveTo ends a stud or so short of its goal, and only half a stud lies between a colossus's standoff and where he may strike:
	-- he stood out of his own reach for as long as the player stood still. He aims 2 nearer; decide halts him once he is in reach, as before.
	local x, z = Bodies.closeIn(at.X, at.Z, to.X, to.Z, math.max(reach * 0.6, fitBody(agent, self) or 0) - (if colossal then 2 else 0))
	if colossal then
		-- He walks no further than his attacks aim (BossMotion.clamp), so his hull never wedges in the Underhall's pillar strip.
		local inside = BossMotion.clamp(agent.Id, Vector3.new(x, to.Y, z))
		x, z = inside.X, inside.Z
	end
	local encounter = self.Model:GetAttribute("AsuraEncounter")
	for _, id in if type(encounter) == "string" then BossDuo.members(encounter) else {} do
		local partner = if id ~= agent.Id then Characters.GetEntity(id) else nil
		if partner and partner.Fighter.State ~= "KO" then
			-- Where the partner will stand: its landing mark while it lunges (BossMotion.standing), so the walker does
			-- not take the spot the lunge is about to land on.
			local o = BossMotion.standing(partner)
			x, z = Bodies.flank(at.X, at.Z, to.X, to.Z, reach * 0.6, o.X, o.Z, 2.5 * (self.Model:GetScale() + partner.Model:GetScale()))
		end
	end
	moveTo(agent, Vector3.new(x, to.Y, z))
end

local function strafePoint(agent: Agent, self: Entity, target: Entity, spacing: number, now: number): Vector3
	if now >= agent.StrafeUntil then
		agent.StrafeSign = if agent.Rng:NextNumber() < 0.5 then -1 else 1
		agent.StrafeUntil = now + agent.Rng:NextNumber(1.2, 2.6)
	end
	local away = flatUnit(self.Root.Position - target.Root.Position)
	if away.Magnitude == 0 then
		away = Vector3.new(0, 0, 1)
	end
	local perpendicular = Vector3.new(-away.Z, 0, away.X) * agent.StrafeSign
	return target.Root.Position + away * spacing + perpendicular * 3
end

-- A Twin who has struck lets his brother go first, if they are on the same player. He could open again the moment he stood, so he never gave the turn away, and the other made no
-- ordinary swing while he lived. shortcut: ordinary groups have the same fault, mend them when their fights are measured.
local function yields(agent: Agent, self: Entity, turn: any, now: number): boolean
	local brother = if agent.Boss and turn.Holder == agent.Id and turn.Struck then BossMotion.partner(self) else nil
	local mind = brother and agents[brother.Id]
	return mind ~= nil and mind.Mode == "Combat" and mind.Target == agent.Target and now < turn.Until + Spacing.TurnPass
end

local function decide(agent: Agent, self: Entity, target: Entity, now: number)
	local f = self.Fighter
	local tf = target.Fighter
	local profile = agent.Profile
	local phantomUntil = target.Model:GetAttribute("PhantomUntil")
	local phantom = target.Model:GetAttribute("PhantomPosition")
	if type(phantomUntil)=="number" and now < phantomUntil and typeof(phantom)=="Vector3" then
		Characters.Face(agent.Id,phantom);moveTo(agent,phantom);return
	end
	local distance = apart(agent, self, target)
	fitBody(agent, self)
	local reach = reachOf(agent, f)
	-- An ordinary foe keeps its attack turn while its own swing runs or it reels from the player's punish. So does a Twin while his brother lives.
	local turn = if agent.Boss and not BossMotion.partner(self) then nil else turns[target.Id]
	if turn and turn.Holder == agent.Id and (agent.Pending ~= nil or f.State ~= "Idle") then
		turn.Until = now + Spacing.TurnGap
		turn.Struck = f.State ~= "Idle"
	end

	local led = agent.Boss ~= nil and BossTactics.leads(agent.Id)
	if not led then Characters.Face(agent.Id, leadPoint(target)) end

	if tf.State == "StanceBroken" and distance <= Settings.Deathblow.Range and not (led and BossTactics.spares(agent.Id, target)) then
		-- Only a finish that will take, and only one foe a tick: refused, the same press is a heavy nobody was warned of.
		if finishes[target.Id] ~= now and tf.StateEnd - now > FINISH_SPARE and Characters.DeathblowTarget(agent.Id) then
			finishes[target.Id] = now
			Characters.PushIntent(agent.Id, "Heavy")
		end
		return
	end

	if led then return end

	-- A boss whose clips plant its feet (BossRoster: Planted) has no dash, back-step or strafe to play: it closes or holds its ground.
	-- A turn cap alone (TurnRate, NeutralTurnRate) leaves them.
	local planted = agent.Boss ~= nil and (agent.Boss :: any).Planted == true
	-- Posture management: back off and let the bar drain before it breaks.
	local postureRatio = f.Posture / math.max(Combat.maxPosture(f), 1)
	if not planted and postureRatio >= profile.PostureGuard and now >= agent.RecomposeUntil then
		agent.RecomposeUntil = now + agent.Rng:NextNumber(1.2, 2.0)
		if f.Stamina > Settings.Stamina.Costs.Dash then
			local away = flatUnit(self.Root.Position - target.Root.Position)
			Characters.PushIntent(agent.Id, "Dash", nil, away.X, away.Z)
		end
	end
	if not planted and now < agent.RecomposeUntil then
		moveTo(agent, strafePoint(agent, self, target, reach * 1.8, now))
		return
	end

	if stands(agent, self) then
		Characters.StopMoving(agent.Id)
		return
	end
	if agent.Step then return end -- update ends it
	local stepIn = if agent.Boss then (agent.Boss :: any).StepIn or 0 else 0
	-- Its step over or struck short, with the blow still to come, it goes on closing in like any other boss.
	local hold = if stepIn == 0 then reach * 0.95 elseif agent.Pending then reach else (reach + stepIn) * 0.95
	-- 5% of a colossus's reach is more than the stud his standoff leaves inside it (BossBodies.bodyFight).
	if distance > (if agent.Boss and (agent.Boss :: any).Colossal then reach - 0.5 else hold) then
		closeIn(agent, self, target, reach)
		return
	end
	-- An ordinary foe left on top of its target (the player stepped in) steps back out before swinging.
	if not agent.Boss and f.State == "Idle" and agent.Pending == nil
		and Spacing.crowded(flat(target.Root.Position - self.Root.Position).Magnitude, self.Model:GetScale(), target.Model:GetScale()) then
		closeIn(agent, self, target, reach)
		return
	end
	-- A Twin left on top of the player or its partner (after a lunge) steps back out to its flank
	-- point before the next swing (BossRules.crowded, post-F26 Step 4). The partner is measured where it will
	-- stand, so an idle Twin clears a landing mark before the lunge arrives.
	local partner = if agent.Boss and f.State == "Idle" and agent.Pending == nil then BossMotion.partner(self) else nil
	if partner then
		local flatTo = flat(target.Root.Position - self.Root.Position).Magnitude
		local toPartner = flat(BossMotion.standing(partner) - self.Root.Position).Magnitude
		if BossRules.crowded(flatTo, reach * 0.6, toPartner, BossMotion.duoGap(self, partner)) then
			closeIn(agent, self, target, reach)
			return
		end
	end

	if not planted and f.Stamina < profile.RetreatStamina and agent.Rng:NextNumber() < 0.3 then
		local away = flatUnit(self.Root.Position - target.Root.Position)
		Characters.PushIntent(agent.Id, "Dash", nil, away.X, away.Z)
		return
	end
	if f.GuardHeld or agent.DeflectAt < math.huge or agent.Pending ~= nil then
		Characters.StopMoving(agent.Id)
		return
	end

	local comboOpen = Combat.comboWindowOpen(f, now)
	if f.State ~= "Idle" and not comboOpen then
		return
	end
	local short = if stepIn > 0 then distance - reach * 0.95 else 0 -- studs still missing to its own reach
	if comboOpen then
		if short <= 0 and agent.Rng:NextNumber() <= profile.ComboContinueChance
			and not (agent.Boss and turn and not Spacing.mayOpen(turn.Holder, agent.Id, turn.Since, turn.Until, now)) then -- a Twin breaks his chain off too
			-- Plant before the follow-up: the body used to keep walking into the target through the chain.
			Characters.StopMoving(agent.Id)
			queueAttack(agent, f, "Light", now)
		end
		return
	end
	-- Another of the pack is mid-swing on this target: wait in reach on the target's front arc, so the
	-- swing that opens when the turn passes is one the player can see coming, never a blind flank crit.
	if turn and (yields(agent, self, turn, now) or not Spacing.mayOpen(turn.Holder, agent.Id, turn.Since, turn.Until, now)) then
		if agent.Boss then closeIn(agent, self, target, reach) return end -- a Twin waits on his own flank: the front is where his brother stands
		local look = flatUnit(target.Root.CFrame.LookVector)
		local away = flatUnit(self.Root.Position - target.Root.Position)
		local side = if away.Magnitude > 0 then flatUnit(away + look) else look
		moveTo(agent, target.Root.Position + (if side.Magnitude > 0 then side else look) * reach * 0.8)
		return
	end
	if not planted and agent.Rng:NextNumber() < profile.StrafeChance * (1 - profile.Aggression) then
		moveTo(agent, strafePoint(agent, self, target, reach * 0.8, now))
		return
	end
	Characters.StopMoving(agent.Id, true) -- in reach, in neutral: a StopRamp body brakes to its stand
	if agent.Rng:NextNumber() > profile.Aggression then
		return
	end
	local weapon = Weapons.get(f.Weapon)
	local roll = agent.Rng:NextNumber()
	-- An ordinary foe's new opener waits for the target to be able to answer; combo follow-ups stay true links
	-- (light-hitstun defend point) and bosses keep their own tuned pressure.
	local ready = if agent.Boss then nil else Combat.defendableAt(target.Fighter, now)
	if short > 0 and not stride(agent, self, target, short, now) then -- it walks round, and warns of nothing
		closeIn(agent, self, target, reach)
		return
	end
	local action: "Light" | "Heavy" | "WeaponArt" = if roll < profile.ArtChance and f.Qi >= weapon.WeaponArt.QiCost then "WeaponArt"
		elseif roll < profile.ArtChance + profile.HeavyChance then "Heavy" else "Light"
	if queueAttack(agent, f, action, now, ready) and (not agent.Boss or BossMotion.partner(self)) then
		turns[target.Id] = { Holder = agent.Id, Since = now, Until = now + Spacing.TurnGap }
	end
end

-------------------------------------------------------------------------------------------------
-- Foes that fight by a Tactics list (FoeTactics decides, this moves the body)
-------------------------------------------------------------------------------------------------

local function stepMove(f: Combat.Fighter, step: Tactics.Step, now: number): Combat.MoveData
	local weapon = Weapons.get(f.Weapon)
	return if step.Move then weapon.Moves[step.Move] elseif step.Action == "Running" then weapon.RunningAttack
		else Combat.selectMove(f, step.Action :: any, now)
end

-- Made once for each foe; every call reads the bodies as they are then.
local function tacticsAct(agent: Agent): Tactics.Act
	local function bodies(): (Entity?, Entity?)
		return Characters.GetEntity(agent.Id), if agent.Target ~= 0 then Characters.GetEntity(agent.Target) else nil
	end
	return {
		Attack = function(step, ready, hold)
			local self = bodies()
			if not self then return end
			local f, now = self.Fighter, Characters.Now()
			local move = stepMove(f, step, now)
			if step.Move then f.HeavyMove = step.Move end
			local attackAt, _, impactAt = Telegraph.plan(move, now, PLAYER_REACTION, math.max(ready, Characters.Now(true)) + hold, nil,
				if unseen(agent) then math.max(step.Lead or 0, Spacing.RearLead) else step.Lead)
			publishTelegraph(agent, move, Telegraph.classify(move), impactAt)
			turns[agent.Target] = { Holder = agent.Id, Since = now, Until = now + Spacing.TurnGap }
			local run = step.Action == "Running"
			if run then Characters.SetSprint(agent.Id, true) end
			agent.Pending = { Action = if run then "Light" else step.Action :: any, At = attackAt, Answer = meleeAnswer(move, agent.Definition), Run = run }
		end,
		CanPay = function(step)
			local self = bodies()
			if not self then return false end
			local f = self.Fighter
			local move = stepMove(f, step, Characters.Now())
			return f.Qi >= move.QiCost and f.Stamina >= Combat.attackStaminaCost(f, move)
		end,
		Cancel = function()
			local self = bodies()
			if agent.Pending == nil and (not self or self.Fighter.State == "Startup") then return end -- that swing is still coming
			if agent.Pending ~= nil then Characters.SetSprint(agent.Id, false) end
			agent.Pending = nil
			if self then self.Model:SetAttribute("AsuraTelegraph", nil) end
		end,
		Guard = function(up) Characters.SetGuard(agent.Id, up) end,
		Hand = function(turns)
			local self = bodies()
			if self then self.Fighter.Turning = turns end
		end,
		Stance = function(name)
			local self = bodies()
			if self and self.Model:GetAttribute("AsuraFoeStance") ~= name then
				self.Model:SetAttribute("AsuraFoeStance", name)
				Characters.Cue("FoeStance", agent.Id, { stance = name })
			end
		end,
		SlipBack = function()
			local self, target = bodies()
			local back = if self and target then flatUnit(self.Root.Position - target.Root.Position) else Vector3.zero
			if self then self.Fighter.StepScale = nil end -- left by a step that was refused, it would cut this leap short
			Characters.PushIntent(agent.Id, "Dash", nil, back.X, back.Z)
		end,
		StepBack = function(studs, side)
			local self, target = bodies()
			if not self or not target then return end
			local back = flatUnit(self.Root.Position - target.Root.Position)
			self.Fighter.StepScale = studs / Settings.Movement.DashDistance
			Characters.PushIntent(agent.Id, "Dash", nil, back.X - back.Z * 0.45 * side, back.Z + back.X * 0.45 * side)
		end,
		Break = function() Characters.BreakStance(agent.Id, agent.Target) end,
		Hurt = function(hurt)
			local self = bodies()
			local shown = if hurt then true else nil
			if self and self.Model:GetAttribute("AsuraFoeHurt") ~= shown then self.Model:SetAttribute("AsuraFoeHurt", shown) end
		end,
		Approach = function()
			local self, target = bodies()
			if self and target then closeIn(agent, self, target, reachOf(agent, self.Fighter)) end
		end,
		Hover = function(distance)
			local self, target = bodies()
			if not self or not target then return end
			-- Its place is on the player's front arc, a little to one side; two foes take opposite sides.
			local look = flatUnit(target.Root.CFrame.LookVector)
			local side = Vector3.new(-look.Z, 0, look.X) * (if agent.Id % 2 == 0 then 0.45 else -0.45)
			local from = flatUnit(flatUnit(self.Root.Position - target.Root.Position) + flatUnit(look + side) * 0.6)
			moveTo(agent, target.Root.Position + (if from.Magnitude > 0 then from else look) * distance)
		end,
		Hold = function() Characters.StopMoving(agent.Id) end,
	}
end

-- `fired`: its warned blow was handed over this very tick and has not begun yet, so it still counts as pending.
local function tacticsView(agent: Agent, self: Entity, target: Entity, now: number, dt: number, fired: boolean): Tactics.View
	local offset = flat(self.Root.Position - target.Root.Position)
	local toward = flatUnit(offset)
	local turn = turns[target.Id]
	local free = turn == nil or Spacing.mayOpen(turn.Holder, agent.Id, turn.Since, turn.Until, now)
	local cover = false
	-- While a partner is being punished this one keeps off, until the string has gone on long enough to be greedy.
	for id, partner in agents do
		local other = if partner ~= agent and partner.Target == agent.Target and not partner.Boss then Characters.GetEntity(id) else nil
		if other and (other.Fighter.State == "Hitstun" or other.Fighter.State == "StanceBroken" or Combat.recoiling(other.Fighter, now)) then
			free = false
			cover = partner.Mind ~= nil and partner.Mind.Struck >= partner.Mind.Spec.CoverAfter
			break
		end
	end
	return {
		Now = now, Dt = dt, Self = self.Fighter, Foe = target.Fighter, Gap = offset.Magnitude, Reach = reachOf(agent, self.Fighter),
		Away = -flat(target.Root.AssemblyLinearVelocity):Dot(toward),
		InView = flatUnit(target.Root.CFrame.LookVector):Dot(toward) >= 0.3,
		Turn = if cover then "Cover" elseif free then "Open" else "Wait",
		Pending = agent.Pending ~= nil or fired,
	}
end

local function tacticsTick(agent: Agent, mind: Tactics.Mind, self: Entity, target: Entity, now: number, fired: boolean)
	local turn = turns[target.Id]
	if turn and turn.Holder == agent.Id and (agent.Pending ~= nil or fired or self.Fighter.State ~= "Idle") and self.Fighter.State ~= "Blocking" then
		turn.Until = now + Spacing.TurnGap
	end
	local view = tacticsView(agent, self, target, now, Tempo.TickSeconds, fired)
	if agent.Mode == "Combat" then Tactics.tick(mind, view) else Tactics.look(mind, view) end -- it runs a player down with its guard lowered
end

local function tacticsThink(agent: Agent, mind: Tactics.Mind, self: Entity, target: Entity, now: number, fired: boolean)
	local phantomUntil, phantom = target.Model:GetAttribute("PhantomUntil"), target.Model:GetAttribute("PhantomPosition")
	if type(phantomUntil) == "number" and now < phantomUntil and typeof(phantom) == "Vector3" then -- a decoy fools it, as in decide
		Characters.Face(agent.Id, phantom)
		moveTo(agent, phantom)
		return
	end
	-- It aims where a steady runner will be when the blow lands, not where they are when its turning stops: change direction to beat it.
	Characters.Face(agent.Id, leadPoint(target, Settings.Tracking.CommitLeadSeconds))
	if target.Fighter.State == "StanceBroken" and flat(target.Root.Position - self.Root.Position).Magnitude <= Settings.Deathblow.Range then
		-- Only the one whose turn it is takes the finish. Two asking at once left the second swinging an unwarned heavy.
		local turn = turns[target.Id]
		local mine = turn == nil or turn.Holder == agent.Id or now >= turn.Until
		-- Only when the finish itself will start: a Heavy with no victim in front would be a swing nobody was warned of.
		if mine and target.Fighter.StateEnd - now > FINISH_SPARE and Characters.DeathblowTarget(agent.Id) == target then
			turns[target.Id] = { Holder = agent.Id, Since = now, Until = now + Spacing.TurnGap }
			if agent.Pending then Tactics.withdraw(mind, self.Fighter) end -- what it had warned of is not coming any more
			Characters.PushIntent(agent.Id, "Heavy")
		end
		return
	end
	Tactics.think(mind, tacticsView(agent, self, target, now, 0, fired))
end

-- Both sides of a blow: what this foe's own strike met, and what struck it.
local function tacticsEvent(event: Combat.Event)
	for _, id in { event.Source, event.Target } do
		local agent = agents[id]
		local mind = if agent then agent.Mind else nil
		local self = if mind then Characters.GetEntity(id) else nil
		local other = if self then Characters.GetEntity(if id == event.Source then event.Target else event.Source) else nil
		if agent and mind and self and other and other.Id ~= id then
			-- A deflect or a dodge names the defender as its Source; every other blow names the striker.
			local defended = event.Kind == "DeflectSpark" or event.Kind == "Evade"
			local dealt = (id == event.Source) ~= defended
			-- A burn's tick, or a spell its poise bore: it teaches nothing and stops nothing. One that staggered it did so this very step.
			if event.Kind == "Hit" and not event.Move and not dealt and not (self.Fighter.State == "Hitstun" and self.Fighter.StateStart == Characters.Now()) then continue end
			local move = event.Move or (if dealt then self.Fighter.Move else other.Fighter.Move) -- the striker may have begun another since
			local now = Characters.Now()
			Tactics.event(mind, self.Fighter, event.Kind, if dealt then "Dealt" else "Took", if move then move.Kind else nil, now)
			if event.Kind == "DeflectSpark" and not dealt and other.Id ~= agent.Target then -- the answer is for the one who struck
				mind.Phrase, mind.Hurry, mind.GuardAt = nil, false, now
			end
		end
	end
end

local function mindFor(agent: Agent): Tactics.Mind?
	local mob = World.Mobs[agent.Definition]
	local e = Characters.GetEntity(agent.Id)
	if not mob or not mob.Tactics or not e then return nil end
	e.Model:SetAttribute("AsuraFoeTactics", true) -- the client lets the music fall away while this one fights
	return Tactics.new(mob.Tactics, tacticsAct(agent), e.Fighter.PoiseArmor, function() return agent.Rng:NextNumber() end, Characters.Now())
end

-- Its stance is broken or it is put back: guard, hand and phrase go.
local function calm(agent: Agent, f: Combat.Fighter, now: number)
	if agent.Mind then Tactics.stop(agent.Mind, f, now) end
end

-------------------------------------------------------------------------------------------------
-- Boss multi-phase manager
-------------------------------------------------------------------------------------------------

local function scheduleShockwave(agent: Agent, wave: Shockwave, now: number, cancelable: boolean, earliest: number?)
	local _, impactAt = Telegraph.shockwave(wave, Characters.Now(true))
	impactAt = math.max(impactAt, earliest or impactAt) -- never inside an encounter handoff
	agent.Shockwave = { At = impactAt, Wave = wave, Cancelable = cancelable }
	local e = Characters.GetEntity(agent.Id)
	-- The wave's shape on the ground, for the warning the client draws (VFX kit). x and z are where the foe stands now: a thrown
	-- wave lands on its target and a lane turns toward it, both followed until THROW_LOCK before the impact.
	local root = if e then e.Root else nil
	local at = if root then root.Position else nil
	local stand = if e and root and e.Humanoid and root.Size then e.Humanoid.HipHeight + root.Size.Y * 0.5 else 3
	Characters.Cue("Telegraph", agent.Id, { class = "Perilous", move = "Shockwave", impact = impactAt, radius = wave.Radius,
		kind = if wave.Thrown then "ThrownWave" elseif wave.HalfWidth then "LaneWave" else "Shockwave",
		width = wave.HalfWidth, -- reach either side of the lane's centre line, as the boss cues send it
		x = if at then at.X else nil, y = if at then at.Y - stand else nil, z = if at then at.Z else nil })
	if e then
		e.Model:SetAttribute("AsuraTelegraph", string.format("Perilous|Shockwave|%.3f", impactAt))
	end
end

local function releaseShockwave(agent: Agent, self: Entity)
	local pending = agent.Shockwave
	agent.Shockwave = nil
	if not pending then
		return
	end
	local wave = pending.Wave
	local origin = pending.Origin or self.Root.Position
	-- fx, fz: a lane's heading as it strikes (nil for a ring or a thrown wave), so its release is drawn along the lane.
	Characters.Cue("Shockwave", agent.Id, { radius = wave.Radius, fx = pending.DirX, fz = pending.DirZ, width = wave.HalfWidth,
		x = origin.X, y = origin.Y, z = origin.Z, kind = wave.Kind })
	-- A boss strikes only its fight's participants; a mob's signature reaches whoever stands in it.
	local open = agent.Kind == "Mob"
	local boss = agent.Boss
	local gate = if boss then World.FogGates[boss.FogGate] else nil
	-- The wave runs along the ground its source stands on and reaches a root up to 6 studs above that
	-- ground's standing height: an arena floor's 3, a summoned sovereign's spawn, or an overworld foe's own
	-- root (the Hollow-Bell Warden's terrace is near Y 140, where a fixed arena height reached nobody).
	-- A court's floor (expansion M4-01) is its spawn's height too.
	local standY = if boss and gate and (gate.Summons or gate.Court) then boss.Spawn.Y elseif boss then 3 else origin.Y
	-- A boss on a reserved site stands on its own floor, as its listed attacks do (BossAttacks.floor): at an arena's 3
	-- a wave from the Titan in his hall (floor Y 154) reached nobody.
	if boss and boss.Inactive then standY = BossAttacks.floor(agent.Id, self, boss, gate) + 3 end
	-- A thrown wave keeps the thrower's standing height; a wave with Reach is lower (the grave-robber captain's
	-- sweep: a jump clears it).
	if pending.StandY then standY = pending.StandY end
	local reachY = standY + 6
	if wave.Reach then reachY = standY + wave.Reach end
	local halfWidth, dirX, dirZ = wave.HalfWidth, pending.DirX, pending.DirZ
	for _, e in Characters.Entities() do
		if e.Kind == "Player" and (open or agent.Allowed and agent.Allowed[e.Id]) and e.Model.Parent
			and e.Root.Position.Y <= reachY then
			local hit = false
			if halfWidth and dirX and dirZ then
				local rx, rz = e.Root.Position.X - origin.X, e.Root.Position.Z - origin.Z
				local along = rx * dirX + rz * dirZ
				local side = math.abs(rx * dirZ - rz * dirX)
				hit = along >= -1 and along <= wave.Radius and side <= halfWidth
			else
				hit = (e.Root.Position - origin).Magnitude <= wave.Radius
			end
			if hit then
				Characters.ApplyArea(agent.Id, e.Id, wave.Damage, wave.Posture, wave.Unblockable)
			end
		end
	end
end

local function applyPhase(agent: Agent, boss: BossDef, index: number, self: Entity)
	local phase = boss.Phases[index]
	agent.Phase = index
	agent.Profile = phase.AI
	local round = if boss.Arena then (boss.Arena :: any).Radius else nil
	if round and phase.AI.SightRange < round * 2 then -- he sees to the far side of a round ring
		agent.Profile = table.clone(phase.AI)
		agent.Profile.SightRange, agent.Profile.HearingRange = round * 2, round * 2
	end
	agent.Deathblows = 0
	Characters.ForceWeapon(agent.Id, phase.Weapon)
	local f = self.Fighter
	-- ApplyStats carries deficit and recoverable HP in absolute units, so unscale first and rescale from
	-- the new phase's base after. An agent built outside newAgent (the boss runtime harness) has no base.
	local base: PartyScaling.Base? = agent.ScaleBase
	local stats = phase.Stats
	if base then
		PartyScaling.applyBoss(f, base, 1)
		stats = table.clone(phase.Stats)
		stats.MaxHP = stats.MaxHP or base.MaxHP
		stats.PostureCapacity = (stats.PostureCapacity or base.PostureCapacity) * BossTactics.stance(boss, index)
	end
	Characters.ApplyStats(agent.Id, stats, false)
	f.Posture = 0
	if base then
		agent.ScaleBase = { MaxHP = f.MaxHP, PostureCapacity = f.PostureCapacity }
		PartyScaling.applyBoss(f, agent.ScaleBase, agent.ScaleSize)
	end
	f.KOProtected = index < #boss.Phases
	f.FormToCome = f.KOProtected
	if phase.Transition then
		Characters.Tint(agent.Id, phase.Transition.BodyColor)
	end
	BossAppearance.phase(self.Model, phase.AnimationSet, index)
	self.Model:SetAttribute("AsuraBossPhases", #boss.Phases)
	self.Model:SetAttribute("AsuraBossPhase", index)
	self.Model:SetAttribute("AsuraBossPhaseName", phase.Name)
end

-- Whether this player sees a scene for the first time, noted as seen by asking. WorldService answers (SetFirstTime): it holds the saves.
local firstTime: (userId: number, scene: string) -> boolean = function() return false end

-- The long change, if one of those it holds has never seen it; otherwise nil, and he changes in the middle of the fight as ever.
local function longChange(boss: BossDef, participants: { number }): typeof(Scenes.Change)?
	if boss.Id ~= Scenes.Boss or not Scenes.on("Change") then return nil end
	local new = false
	for _, id in participants do
		local e = Characters.GetEntity(id)
		if e and e.Fighter.State ~= "KO" and firstTime(id, Scenes.Change.Id) then new = true end
	end
	return if new then Scenes.Change else nil
end

local function beginTransition(agent: Agent, boss: BossDef, index: number, self: Entity, now: number)
	local phase = boss.Phases[index]
	local transition = phase.Transition
	BossTactics.reset(agent.Id)
	agent.Pending = nil
	agent.DeflectAt = math.huge
	if not transition then
		applyPhase(agent, boss, index, self)
		return
	end
	setMode(agent, "Cinematic", now)
	-- The metamorphosis takes the camera: participants are locked and protected for the shot, and
	-- the unblockable wave lands no sooner than BossHandoff.Lead after control returns.
	local participants: { number } = {}
	local allowed: { [number]: boolean } = agent.Allowed or {}
	for id in allowed do table.insert(participants, id) end
	-- The long change holds him and everybody in the ring to its last second, then for the camera's way home.
	local long = longChange(boss, participants)
	local shot = if long then long.Length else HandoffRules.shot("Phase")
	if long then -- what was already on its way ends here: a blow still waiting for its late parry, a called blow's mark, a burn on him
		Characters.CallOff(participants)
		self.Model:SetAttribute("AsuraTelegraph", nil)
		self.Fighter.BurnUntil = 0
	end
	agent.Phase = index -- the hold that begins with the shot asks which form comes
	local window = Handoff.begin(boss.Id, "Phase", participants, if long then { agent.Id } else nil, shot)
	local duration = if long then window.Ends - now else transition.Duration
	local reveal = if long then long.Body else transition.Reveal
	agent.Scene = long ~= nil
	Characters.Cinematic(agent.Id, duration)
	Characters.Cue("BossPhase", agent.Id, { boss = boss.Id, phase = index, name = phase.Name, duration = duration, reveal = reveal,
		shot = shot, participants = participants, scene = if long then long.Id else nil })
	-- Out of the long change he only walks: no wave is owed, and its warning would stand over the whole scene.
	if not long then scheduleShockwave(agent, transition.Shockwave, now, false, HandoffRules.earliest(window)) end
	-- the body changes under the camera, at the reveal if the look has one (checked in updateBoss, so a reset simply drops it); the moveset at the end
	if reveal then
		agent.RevealAt = now + reveal
		BossAppearance.stage(self.Model, index, reveal, duration) -- the new body reaches every client hidden now, and shows whole at the reveal
	else
		BossAppearance.phase(self.Model, phase.AnimationSet, index)
	end
	agent.TransitionEnd = now + duration
end

local function finishTransition(agent: Agent, boss: BossDef, self: Entity, now: number)
	agent.RevealAt, agent.Scene, agent.Brought = nil, nil, nil
	applyPhase(agent, boss, agent.Phase, self)
	agent.TransitionEnd = math.huge
	local special = boss.Phases[agent.Phase].Special
	agent.NextSpecial = if special then now + agent.Rng:NextNumber(special.IntervalMin, special.IntervalMax) else math.huge
	setMode(agent, "Combat", now)
end

-- Bosses spread their attention over the party (BossTargeting): note who the boss is on every step, and at a free
-- moment, once it has held that fighter HOLD seconds, turn to the one it attended longest ago.
local function spreadTarget(agent: Agent, self: Entity, now: number, free: boolean)
	local id = agent.Target
	if id ~= agent.HeldId then agent.HeldId, agent.HeldSince = id, now end
	if id == 0 then return end
	local attended = agent.Attended or {}
	agent.Attended = attended
	attended[id] = now
	local allowed = agent.Allowed
	if not free or not allowed or now - (agent.HeldSince or now) < Targeting.HOLD then return end
	local candidates: { Targeting.Candidate } = {}
	for other in allowed do
		local e = Characters.GetEntity(other)
		if e and isTargetable(agent, e) then
			table.insert(candidates, { Id = other, Distance = (e.Root.Position - self.Root.Position).Magnitude })
		end
	end
	agent.Target = Targeting.pick(id, attended, candidates)
end

-- A boss who stands free and sees a spell begin answers it with his body, a person's time later (SpellDodge). One begun while his own
-- blow is on its way, or in the opening after it, always finds him: he is not asked then, and later it is too old to notice.
local function answersSpell(agent: Agent, boss: BossDef, self: Entity, now: number): SpellDodge.Way?
	if workspace:GetAttribute("AsuraSpellDodge") ~= true then return nil end
	if agent.TacticsBusy or agent.Pending or self.Fighter.State ~= "Idle" or (agent.Mode ~= "Combat" and agent.Mode ~= "Engage") then return nil end
	local target = if agent.Target ~= 0 then Characters.GetEntity(agent.Target) else nil
	local cast = if target then (target.Fighter :: any).Cast else nil
	if not target or not cast then return nil end
	local to = target.Root.Position - self.Root.Position
	local line = flatUnit(to)
	if line:Dot(flatUnit(self.Root.CFrame.LookVector)) < SpellDodge.View then return nil end
	local lands = SpellDodge.lands(cast, flat(to).Magnitude, self.Model:GetScale() * 4)
	if not lands then return nil end
	local way = SpellDodge.way(boss.Id, (boss :: any).Planted == true, self.Fighter.Weapon)
	local due, seen = SpellDodge.due(agent.SeenCast, cast, way, now, lands, agent.DodgeRested or 0, function() return agent.Rng:NextNumber() end)
	agent.SeenCast = seen
	if not due then return nil end
	if way == "Aside" then
		if self.Fighter.Stamina <= Settings.Stamina.Costs.Dash or self.Fighter.RootUntil > now then return nil end
		local side = if agent.Rng:NextNumber() < 0.5 then 1 else -1
		self.Fighter.StepScale = 1 -- a full spring, and he can be struck all through it
		Characters.PushIntent(agent.Id, "Dash", nil, -line.Z * side, line.X * side)
	elseif way == "Brace" then
		agent.GuardUntil = lands + SpellDodge.Hold
		Characters.SetGuard(agent.Id, true)
	elseif not BossAttacks.rouse(agent.Id, now, SpellDodge.Opening) then
		return nil
	end
	agent.DodgeRested = now + SpellDodge.Rest
	return way
end

local ASIDE, BEHIND = math.cos(math.rad(70)), math.cos(math.rad(100)) -- further round than his paws bring him before a wing blow; behind his shoulders
local function updateWyrm(agent: Agent, boss: BossDef, self: Entity, now: number): boolean
	local risen = answersSpell(agent, boss, self, now) ~= nil
	if BossAttacks.step(agent.Id, now) then spreadTarget(agent, self, now, false) return true end
	local allowed = agent.Allowed
	if not allowed then return true end
	spreadTarget(agent, self, now, self.Fighter.State == "Idle")
	local target = Characters.GetEntity(agent.Target)
	if not target or not isTargetable(agent, target) then
		target = nil
		local best = agent.Profile.SightRange
		for id in allowed do
			local candidate = Characters.GetEntity(id)
			if not candidate or not isTargetable(agent, candidate) then continue end
			local distance = (candidate.Root.Position - self.Root.Position).Magnitude
			if distance <= best then target, best = candidate, distance end
		end
		agent.Target = if target then target.Id else 0
	end
	-- his head turns to whoever he is on (BossBones' WyrmLayer); a changed value only replicates
	self.Model:SetAttribute("AsuraLookTarget", if target and target.Player then target.Player.UserId else nil)
	if not target or self.Fighter.State ~= "Idle" then return true end
	if agent.Mode ~= "Combat" then setMode(agent, "Combat", now) end
	local moves = boss.Phases[1].Attacks
	if not moves then return true end
	local distance = flat(target.Root.Position - self.Root.Position).Magnitude
	if (moves[1] :: any).Sky then -- the storm: his next move is drawn, never the same twice running and never two flights
		if BossAttacks.soared(agent.Id) then agent.WyrmLast = "Orbit" end -- he swept up out of his last blow by himself
		local open, last = {}, agent.WyrmLast
		local flew = last == "Orbit" or last == "StormVanish" or last == "HeavenlyBreathRun"
		-- He does not whip round on the ground: whoever stands behind his shoulders gets the tail that lies there, or sees him take off.
		local before = flat(target.Root.Position - self.Root.Position).Unit:Dot(self.Root.CFrame.LookVector)
		for _, attack in moves do
			local id = attack.Id
			local flight, close = id == "Orbit" or id == "StormVanish" or id == "HeavenlyBreathRun", id == "AzureTail" or id == "WingSweep" or id == "HeavenlyBreathRun"
			if id ~= last and not (flight and flew) and not (close and distance > attack.Radius) and not (before < ASIDE and id == "WingSweep") and (flight or not risen) then table.insert(open, attack) end
			if not risen and before < BEHIND and id == "AzureTail" and last ~= id and distance <= attack.Radius then open = { attack }; break end
		end
		local attack = if #open > 0 then open[BossRules.pickMove(open, nil, math.random())] else moves[1]
		agent.WyrmLast, agent.Pending = attack.Id, nil
		BossAttacks.start(agent.Id, attack, target.Id, allowed, now)
		return true
	end
	local cursor = agent.WyrmCursor or 0
	for offset = 0, #moves - 1 do
		local i = (cursor + offset) % #moves + 1
		local attack = moves[i]
		local close = attack.Id == "AzureTail" or attack.Id == "WingSweep" or attack.Id == "HeavenlyBreathRun"
		if close and distance > attack.Radius then continue end
		agent.WyrmCursor = i
		agent.Pending = nil
		BossAttacks.start(agent.Id, attack, target.Id, allowed, now)
		return true
	end
	return true
end

-- What the long change asks of him while it runs, by the clock of AnselmScenes. Near: whoever still watches and stands further off than Reach is brought to him, for the
-- lens is on him alone; he himself keeps his place. Walk: led by his own mind he is let go before they are, and comes at the pace of his calm. Nothing hurts him until
-- they are free, and his mind keeps the lead before his first blow.
local function playScene(agent: Agent, boss: BossDef, self: Entity, window: HandoffRules.Window, now: number)
	local long, at = Scenes.Change, self.Root.Position
	if not agent.Brought and now >= window.Start + long.Near then
		agent.Brought = true
		local brought = 0
		for id in agent.Allowed or {} do
			local e = if Handoff.isProtected(id) then Characters.GetEntity(id) else nil
			if not e or e.Fighter.State == "KO" then continue end
			local away = Vector3.new(e.Root.Position.X - at.X, 0, e.Root.Position.Z - at.Z)
			if away.Magnitude <= long.Reach then continue end
			local beside = CFrame.Angles(0, math.rad(12 * brought), 0) * away.Unit -- 6 studs apart, or friends from one side would stand in one another
			brought += 1
			Characters.Teleport(id, CFrame.lookAt(at + beside * long.Reach, at))
		end
	end
	if now >= window.Start + long.Walk and BossTactics.leads(agent.Id) then
		Handoff.letGo(boss.Id)
		Characters.Cinematic(agent.Id, 0)
		self.Fighter.InvulnerableUntil = window.Ends
		self.Model:SetAttribute(BossRules.PhaseTimelineAttribute, nil) -- the change is played out: his body walks
		agent.HoldUntil, agent.TransitionEnd = now, now
	end
end

local function updateBoss(agent: Agent, boss: BossDef, self: Entity, now: number): boolean
	local f = self.Fighter
	f.StepScale = nil -- left by a spring that was refused, it would cut his next dodge short
	if agent.TransitionEnd < math.huge then
		local window = if agent.Scene then Handoff.window(boss.Id) else nil
		if window and window.Skipped then -- the last one watching has skipped: he stands there as the Host now
			agent.Scene, agent.TransitionEnd = nil, window.Ends
			BossTactics.sooner(agent.Id, HandoffRules.window("Phase", window.Start, Scenes.Change.Length).Ends, window.Ends)
			if agent.RevealAt then agent.RevealAt = now end
			self.Model:SetAttribute(BossRules.PhaseTimelineAttribute, nil) -- or his body would still play the change
		elseif window then
			playScene(agent, boss, self, window, now)
		end
		if agent.RevealAt and now >= agent.RevealAt then
			agent.RevealAt = nil
			BossAppearance.phase(self.Model, boss.Phases[agent.Phase].AnimationSet, agent.Phase)
		end
		if agent.Shockwave and now >= agent.Shockwave.At then
			releaseShockwave(agent, self)
		end
		if now >= agent.TransitionEnd then
			finishTransition(agent, boss, self, now)
		end
		return true
	end
	if f.State ~= "DeathblowVictim" and f.State ~= "KO" then
		local fraction = f.ActiveHP / math.max(f.MaxHP, 1)
		local nextPhase = World.phaseFor(boss, agent.Phase, fraction, agent.Deathblows)
		if nextPhase > agent.Phase then
			beginTransition(agent, boss, nextPhase, self, now)
			return true
		end
	end
	local pending = agent.Shockwave
	if pending then
		if pending.Cancelable and (Schema.isStunned(f.State) or f.State == "KO") then
			agent.Shockwave = nil
		elseif now >= pending.At then
			releaseShockwave(agent, self)
		end
		return pending ~= nil and agent.Shockwave ~= nil
	end
	if now < agent.HoldUntil then
		agent.Pending = nil
		Characters.StopMoving(agent.Id)
		return true
	end
	if boss.Id == "AzureWyrm" then return updateWyrm(agent, boss, self, now) end
	-- re-pick before the step, so a move it starts this tick is aimed at the new target
	-- and never with a blow already warned: that one is for the player who was shown it
	spreadTarget(agent, self, now, not agent.TacticsBusy and agent.Pending == nil and f.State == "Idle" and agent.Mode == "Combat")
	if answersSpell(agent, boss, self, now) then return true end
	local busy = BossTactics.step(agent.Id, boss, agent.Phase, agent.Target, agent.Allowed, now)
	agent.TacticsBusy = busy
	if busy then
		agent.Pending = nil
		if BossTactics.leads(agent.Id) then agent.DeflectAt = math.huge end -- a deflect meant before his blow would cut off what follows it
		-- One Twin's named attack holds the turn: his brother starts no ordinary swing into it (24 Dec 2026: 777 of 904 double hits were that).
		if BossMotion.partner(self) then turns[agent.Target] = { Holder = agent.Id, Since = now, Until = now + Spacing.TurnGap, Struck = true } end
		return true
	end
	local special = boss.Phases[agent.Phase].Special
	if special and now >= agent.NextSpecial and f.State == "Idle" and agent.Mode == "Combat" and not BossTactics.cut(agent.Id) then
		agent.NextSpecial = now + agent.Rng:NextNumber(special.IntervalMin, special.IntervalMax)
		Characters.StopMoving(agent.Id)
		scheduleShockwave(agent, special.Shockwave, now, true)
		return true
	end
	return false
end

-- A thrown wave follows its target until this long before impact, then lands where it was aimed: a dodge
-- or a step out of the ring in the last moment answers it.
local THROW_LOCK = 0.35
local signatureLists: { [any]: { any } } = {}

-- An optional foe's signatures (the Hollow-Bell Warden's Hollow Toll; the grave-robber captain's low sweep and
-- thrown salt): the cancelable, telegraphed shockwave a sovereign's Special throws, called when its target
-- stands within a signature's MinRange..Range. A foe with more than one picks among those in range. The foe
-- holds still through the windup; a stagger, stance break or the walk home cancels it.
local function updateSignature(agent: Agent, mob: any, self: Entity, now: number): boolean
	local f = self.Fighter
	local pending = agent.Shockwave
	if pending then
		if Schema.isStunned(f.State) or f.State == "StanceBroken" or f.State == "DeathblowVictim" or agent.Mode == "Return" then
			agent.Shockwave = nil
			self.Model:SetAttribute("AsuraTelegraph", nil) -- the clip and the warning stop with it
			return false
		end
		if (pending.Wave.Thrown or pending.Wave.HalfWidth) and pending.Target and now < pending.At - THROW_LOCK then
			local aim = Characters.GetEntity(pending.Target)
			if aim then
				if pending.Wave.Thrown then
					pending.Origin = aim.Root.Position
				end
				if pending.Wave.HalfWidth then
					local dx, dz = aim.Root.Position.X - self.Root.Position.X, aim.Root.Position.Z - self.Root.Position.Z
					local len = math.sqrt(dx * dx + dz * dz)
					if len > 1e-4 then
						pending.DirX, pending.DirZ = dx / len, dz / len
					end
				end
				Characters.Face(agent.Id, aim.Root.Position)
			end
		elseif (pending.Wave.Thrown or pending.Wave.HalfWidth) and pending.Target and not pending.LockCued then
			-- The wave has stopped following its target. Tell clients where it will land (a thrown one) or which way it runs
			-- (a lane), so the warning can settle on the real spot for the last moment (VFX kit). Nothing here moves the wave.
			pending.LockCued = true
			local from = self.Root.Position
			local at = if pending.Wave.Thrown and pending.Origin then pending.Origin else from
			local stand = if self.Humanoid and self.Root.Size then self.Humanoid.HipHeight + self.Root.Size.Y * 0.5 else 3
			Characters.Cue("ShockwaveLock", agent.Id, { kind = if pending.Wave.Thrown then "ThrownWave" else "LaneWave",
				impact = pending.At, radius = pending.Wave.Radius, width = pending.Wave.HalfWidth, target = pending.Target,
				x = at.X, y = from.Y - stand, z = at.Z, ox = from.X, oz = from.Z, fx = pending.DirX, fz = pending.DirZ })
		end
		if now >= pending.At then
			releaseShockwave(agent, self) -- the telegraph stays: the client plays the toll's recovery out
		end
		Characters.StopMoving(agent.Id)
		return true
	end
	local list = signatureLists[mob]
	if not list then
		list = mob.Signatures or { mob.Signature }
		signatureLists[mob] = list
	end
	if agent.Mode ~= "Combat" then
		agent.NextSpecial = now + agent.Rng:NextNumber(list[1].IntervalMin * 0.4, list[1].IntervalMin * 0.7)
		return false
	end
	local target = if agent.Target ~= 0 then Characters.GetEntity(agent.Target) else nil
	if not target or now < agent.NextSpecial or f.State ~= "Idle" then
		return false
	end
	local distance = (target.Root.Position - self.Root.Position).Magnitude
	local signature, inRange = nil, 0
	for _, each in list do
		if distance <= each.Range and distance >= (each.MinRange or 0) then
			inRange += 1
			if inRange == 1 or agent.Rng:NextInteger(1, inRange) == 1 then
				signature = each -- an even pick among those in range; one in range draws nothing
			end
		end
	end
	if not signature then
		return false
	end
	agent.NextSpecial = now + agent.Rng:NextNumber(signature.IntervalMin, signature.IntervalMax)
	agent.Pending = nil
	Characters.StopMoving(agent.Id)
	Characters.SetGuard(agent.Id, false)
	Characters.Face(agent.Id, target.Root.Position)
	self.Model:SetAttribute("AsuraSignature", signature.Id) -- before the telegraph, so the client picks the right clip
	scheduleShockwave(agent, signature.Shockwave, now, true)
	local scheduled = agent.Shockwave
	if scheduled and signature.Shockwave.Thrown then
		scheduled.Origin = target.Root.Position
		scheduled.StandY = self.Root.Position.Y
		scheduled.Target = target.Id
	elseif scheduled and signature.Shockwave.HalfWidth then
		local dx, dz = target.Root.Position.X - self.Root.Position.X, target.Root.Position.Z - self.Root.Position.Z
		local len = math.sqrt(dx * dx + dz * dz)
		scheduled.DirX = if len > 1e-4 then dx / len else 0
		scheduled.DirZ = if len > 1e-4 then dz / len else 1
		scheduled.Target = target.Id
	end
	return true
end

-------------------------------------------------------------------------------------------------
-- Agent loop
-------------------------------------------------------------------------------------------------

local function scalingMembers(): { PartyScaling.Member }
	if partyMembers then
		return partyMembers
	end
	local members: { PartyScaling.Member } = {}
	for _, player in Players:GetPlayers() do
		local entity = Characters.GetEntity(player.UserId)
		if entity and entity.Model.Parent then
			local position = entity.Root.Position
			table.insert(members, {
				userId = player.UserId, position = { X = position.X, Y = position.Y, Z = position.Z },
				partyId = PartyService.PartyIdOf(player.UserId),
				alive = entity.Fighter.State ~= "KO" and not entity.Respawning,
				inDuel = entity.Duel ~= nil, leaving = player.Parent == nil,
			})
		end
	end
	partyMembers = members
	return members
end

local function updatePartyScale(agent: Agent, self: Entity, now: number)
	local fighter = self.Fighter
	if not PartyScaling.canRescale(fighter.State) or agent.Pending or agent.Shockwave
		or agent.TransitionEnd < math.huge or (agent.Boss and BossAttacks.lastImpact(agent.Id) ~= nil) then
		-- Refresh on the first safe step, even if the normal polling interval hasn't elapsed.
		agent.NextScaleAt = now
		return
	end
	if now < agent.NextScaleAt then
		return
	end
	agent.NextScaleAt = now + SCALE_INTERVAL

	local desired: number
	if agent.Boss then
		local living = 0
		-- WorldService keeps Allowed in sync with the fight through SetBossTargets.
		local allowed = agent.Allowed
		if allowed then
			for userId in allowed do
				local participant = Characters.GetEntity(userId)
				if participant and participant.Player and participant.Player.Parent and participant.Model.Parent
					and participant.Fighter.State ~= "KO" and not participant.Respawning then
					living += 1
				end
			end
		end
		desired = PartyScaling.bossSize(living)
	else
		local position = self.Root.Position
		desired = PartyScaling.resolve({ X = position.X, Y = position.Y, Z = position.Z }, nil, scalingMembers())
	end
	if desired ~= agent.ScaleSize then
		if agent.Boss then
			PartyScaling.applyBoss(fighter, agent.ScaleBase, desired)
		else
			PartyScaling.apply(fighter, agent.ScaleBase, desired)
		end
		agent.ScaleSize = desired
		self.Model:SetAttribute("AsuraSizedFor", if desired >= 2 then desired else nil)
	end
end

local function wyrmRestTurn(role: string): Vector3
	local side = if string.sub(role, -1) == "L" then 1 else -1
	if string.sub(role, 1, 4) == "Wing" then
		return Vector3.new(0, 38 * side, 12 * side)
	elseif role == "Neck" or role == "Jaw" then
		return Vector3.new(-28, 0, 0)
	elseif string.sub(role, 1, 4) == "Tail" then
		return Vector3.new(0, 36, 0)
	elseif string.sub(role, 1, 3) == "Leg" then
		return Vector3.new(if string.sub(role, 4, 4) == "F" then 28 else -28, 0, 0)
	end
	return Vector3.zero
end

local function foldWyrmAttire(model: Model, rest: { [Weld | Bone]: CFrame })
	local attire = model:FindFirstChild("AsuraAttire")
	if not attire then return end
	local joints: { [string]: { { Weld: Weld, Pivot: Vector3, Shoulder: Vector3? } } } = {}
	for _, part in attire:GetChildren() do
		local role, hinge = part:GetAttribute("AsuraJoint"), part:GetAttribute("AsuraPivot")
		local weld = part:FindFirstChild("AsuraBind")
		if not part:IsA("BasePart") or not weld or not weld:IsA("Weld") or type(role) ~= "string" or typeof(hinge) ~= "Vector3" then continue end
		local shoulder = part:GetAttribute("AsuraPivot2")
		local joint = { Weld = weld, Pivot = weld.C0:PointToWorldSpace(hinge * part.Size),
			Shoulder = if typeof(shoulder) == "Vector3" then weld.C0:PointToWorldSpace(shoulder * part.Size) else nil }
		local group = joints[role] or {}
		joints[role] = group
		table.insert(group, joint)
	end
	local function turn(pivot: Vector3, degrees: Vector3): CFrame
		return CFrame.new(pivot) * CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z)) * CFrame.new(-pivot)
	end
	local curl = CFrame.identity
	for i = 1, 4 do
		local group = joints["Tail" .. i]
		if not group then continue end
		curl *= turn(group[1].Pivot, wyrmRestTurn("Tail"))
		for _, joint in group do
			rest[joint.Weld] = joint.Weld.C0
			joint.Weld.C0 = curl * joint.Weld.C0
		end
		joints["Tail" .. i] = nil
	end
	for role, group in joints do
		for _, joint in group do
			local pose = turn(joint.Pivot, wyrmRestTurn(role))
			if role == "Jaw" and joints.Neck then pose = turn(joints.Neck[1].Pivot, wyrmRestTurn("Neck")) end
			if joint.Shoulder then pose = turn(joint.Shoulder, wyrmRestTurn((string.gsub(role, "Tip", "")))) * pose end
			rest[joint.Weld] = joint.Weld.C0
			joint.Weld.C0 = pose * joint.Weld.C0
		end
	end
end

local function foldWyrmSkin(agent: Agent)
	local rest, e = agent.WyrmRest, Characters.GetEntity(agent.Id)
	if not rest or not e then return end
	local skin = e.Model:FindFirstChild("AsuraBossSkin")
	if not skin or skin == agent.WyrmRestSkin then return end
	agent.WyrmRestSkin = skin
	local maps = require(Shared.Shared.CreatureBones)
	local template = skin:GetAttribute("Template")
	local map = if type(template) == "string" then maps.Maps[template] else nil
	if not map then return end
	local turns: { [Bone]: CFrame } = {}
	for _, link in map do
		local bone = skin:FindFirstChild(link.Bone, true)
		if not bone or not bone:IsA("Bone") then continue end
		local degrees = wyrmRestTurn(link.Role) * link.Weight
		local frame = e.Root.CFrame:ToObjectSpace(bone.WorldCFrame)
		local turn = maps.transform(frame, math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
		turns[bone] = (turns[bone] or CFrame.identity) * turn
	end
	for bone, turn in turns do
		rest[bone] = bone.CFrame
		bone.CFrame *= turn
	end
end

local function update(agent: Agent, now: number)
	if agent.AwaitingEntry then
		if agent.WyrmRest then foldWyrmSkin(agent) end
		local hunter, own = agent.Boss, if agent.Stalks then Characters.GetEntity(agent.Id) else nil
		if own and hunter and BossTactics.stalks(hunter) then -- towards the nearest of them, and on to that one while they live
			local known, best = Characters.GetEntity(agent.Target), math.huge
			if not known or not isTargetable(agent, known) then
				agent.Target = 0
				for id in agent.Allowed or {} do
					local e = Characters.GetEntity(id)
					local far = if e and isTargetable(agent, e) then flat(e.Root.Position - own.Root.Position).Magnitude else math.huge
					if far < best then agent.Target, best = id, far end
				end
			end
			BossTactics.step(agent.Id, hunter, agent.Phase, agent.Target, agent.Allowed, now, true)
		end
		return
	end
	local self = Characters.GetEntity(agent.Id)
	if not self then
		return
	end
	local f = self.Fighter
	if f.State == "KO" then
		setMode(agent, "Dead", now)
		return
	end
	updatePartyScale(agent, self, now)

	if agent.Step and (now >= agent.Step.Till or f.State ~= "Idle" or agent.TacticsBusy) then endStep(agent) end
	local boss = agent.Boss
	if boss and updateBoss(agent, boss, self, now) then
		return
	end
	local mob = if boss then nil else World.Mobs[agent.Definition]
	if mob and (mob.Signature or mob.Signatures) and updateSignature(agent, mob, self, now) then
		return
	end

	if f.State == "StanceBroken" or f.State == "DeathblowVictim" then
		if agent.Mode ~= "StanceBroken" then
			agent.Pending = nil
			agent.DeflectAt = math.huge
			calm(agent, f, now)
			setMode(agent, "StanceBroken", now)
		end
		return
	elseif agent.Mode == "StanceBroken" then
		setMode(agent, "Combat", now)
	end

	-- A foe with a mind fights one player at a time. When that one dies, hides or leaves, or it turns to another, it starts
	-- afresh, before anything it had warned can land on someone else.
	if agent.Mind then
		local known = if agent.Target ~= 0 then Characters.GetEntity(agent.Target) else nil
		if not known or not isTargetable(agent, known) then agent.Target = 0 end
		if agent.Against ~= agent.Target then
			Tactics.forget(agent.Mind, f, now)
			agent.Against = agent.Target
		end
	end

	local led = agent.Boss ~= nil and BossTactics.leads(agent.Id)
	if led then
		agent.DeflectAt = math.huge -- his own mind guards; one meant by the common rules a moment before would keep every cut of his back
		if agent.Pending and not BossTactics.cut(agent.Id) then -- he was struck out of it, or gave it up: it does not come out of his calm
			agent.Pending = nil
			self.Model:SetAttribute("AsuraTelegraph", nil)
		end
	end
	local pending = agent.Pending
	local fired = pending ~= nil and now >= pending.At
	if pending and fired then
		agent.Pending = nil
		-- Too winded to run and then strike: the warned knee is dropped, never swapped for a jab nobody was shown.
		if not begins(f, pending.Action, pending.Move, now) then
			self.Model:SetAttribute("AsuraTelegraph", nil) -- pressed now, it would land after its mark
		elseif not pending.Run or (f.Stamina >= Combat.attackStaminaCost(f, Weapons.get(f.Weapon).RunningAttack) + Settings.Stamina.SprintCostPerSecond * Tempo.TickSeconds
			and Characters.SetSprint(agent.Id, true)) then
			Characters.PushIntent(agent.Id, pending.Action)
			agent.SubmittedThreat = pending.Answer
		else
			Characters.SetSprint(agent.Id, false)
			self.Model:SetAttribute("AsuraTelegraph", nil)
		end
	end

	local target = if agent.Target ~= 0 then Characters.GetEntity(agent.Target) else nil
	if target and not isTargetable(agent, target) then
		target = nil
		agent.Target = 0
	end
	local reacted = false
	if target and (agent.Mode == "Combat" or agent.Mode == "Engage") then
		scoreAnnounce(agent, target)
		if agent.Mind == nil then
			reacted = not led and react(agent, self, target, now) -- a boss with a mind of his own guards by it
		else
			tacticsTick(agent, agent.Mind, self, target, now, fired)
		end
	end

	-- A boss whose own mind leads him (AnselmMind) names the cut he wants; asked every tick, because the window for the next one is six ticks long.
	local cut = if led and target and not fired and not reacted and agent.Pending == nil and not f.GuardHeld and agent.DeflectAt == math.huge then BossTactics.cut(agent.Id) else nil
	if cut and (f.State == "Idle" or not cut.Run and Combat.comboWindowOpen(f, now)) and Combat.selectMove(f, if cut.Run then "RunningAttack" else cut.Action, now).Id == cut.Swing then
		queueAttack(agent, f, cut.Action, now, if f.State == "Idle" then Combat.defendableAt(target.Fighter, now) else nil, cut.Lead, cut.Run)
	end

	if now < agent.NextThink then
		return
	end
	local profile = agent.Profile
	agent.NextThink = now + 1 / profile.ThinkRate

	local homeDistance = (self.Root.Position - agent.Home.Position).Magnitude
	-- Zone leash: a foe whose target leaves its zone (walls, the safe landing, the far bridgehead)
	-- breaks off instead of chasing; the distance leash still applies inside it.
	local zone = agent.Zone
	local fled = false
	if zone and agent.Target ~= 0 then
		local foe = Characters.GetEntity(agent.Target)
		fled = foe ~= nil and not Zones.contains(zone, foe.Root.Position.X, foe.Root.Position.Z, Zones.Grace)
	end
	if agent.Mode ~= "Return" and (homeDistance > profile.LeashRange or fled) then
		agent.Target = 0
		Characters.SetGuard(agent.Id, false)
		Characters.SetSprint(agent.Id, false)
		setMode(agent, "Return", now)
	end

	if agent.Mode == "Return" then
		moveTo(agent, agent.Home.Position)
		if homeDistance <= 4 then
			Characters.RestoreFighter(agent.Id)
			if not agent.Boss then agent.Ledger:clear() end -- a duo shares one ledger; a boss fight resets by respawning
			armKnots(agent)
			setMode(agent, if #agent.Patrol > 0 then "Patrol" else "Idle", now)
		end
		return
	end

	local seen, heard = perceive(agent, self, now)
	if seen and zone and not Zones.contains(zone, seen.Root.Position.X, seen.Root.Position.Z, Zones.Grace) then
		seen = nil -- noticed from beyond the zone: not worth leaving it for
	end
	if seen then
		agent.LastSeen = now
		agent.LastKnown = seen.Root.Position
		if agent.Knots then
			GuardRoster.sighted(agent.Knots) -- seen coming: no quiet opener this fight, for anyone
		end
	end

	if agent.Mode == "Idle" or agent.Mode == "Patrol" then
		if seen then
			agent.Target = seen.Id
			local close = (seen.Root.Position - self.Root.Position).Magnitude <= CLOSE_DETECT
			agent.Suspicion = if close then 1 else 0
			setMode(agent, if close then "Engage" else "Alert", now)
		elseif heard then
			agent.LastKnown = heard
			agent.Suspicion = 0
			setMode(agent, "Alert", now)
		elseif agent.Mode == "Idle" and #agent.Patrol > 0 and now - agent.ModeSince > agent.Rng:NextNumber(1, 3) then
			setMode(agent, "Patrol", now)
		elseif agent.Mode == "Patrol" then
			local point = agent.Patrol[agent.PatrolIndex]
			if (flat(self.Root.Position - point)).Magnitude <= 2.5 then
				agent.PatrolIndex = agent.PatrolIndex % #agent.Patrol + 1
				setMode(agent, "Idle", now)
				Characters.StopMoving(agent.Id)
			else
				moveTo(agent, point)
			end
		end
		return
	end

	if agent.Mode == "Alert" then
		local known = agent.LastKnown
		if known then
			Characters.Face(agent.Id, known)
		end
		if seen then
			agent.Target = seen.Id
			agent.Suspicion += (1 / profile.ThinkRate) / math.max(profile.AlertTime, 0.05)
			if agent.Suspicion >= 1 then
				setMode(agent, "Engage", now)
			end
		elseif known then
			agent.Suspicion += (0.5 / profile.ThinkRate) / math.max(profile.AlertTime, 0.05)
			-- Where it heard or last saw someone, a body's width short: a player may stand on that very point (Titan's take 4:
			-- Baize walked 6.3 studs straight at a held player and rose 0.8 studs onto him).
			local at = self.Root.Position
			-- A clawed boss stops where its body stands off in a fight (BossBodies.bodyFight: the head and forelimbs reach past the root).
			local stop = math.max(Spacing.ContactRadius * (self.Model:GetScale() + 1) + Spacing.MinGap, fitBody(agent, self) or 0)
			if flat(known - at).Magnitude <= stop then
				Characters.StopMoving(agent.Id)
			else
				local x, z = Bodies.closeIn(at.X, at.Z, known.X, known.Z, stop)
				moveTo(agent, Vector3.new(x, known.Y, z))
			end
		end
		if not seen and now - math.max(agent.LastSeen, agent.ModeSince) > profile.SearchTime then
			setMode(agent, "Return", now)
		end
		return
	end

	if not target then
		target = seen
		agent.Target = if seen then seen.Id else 0
		if seen and agent.Pending then self.Model:SetAttribute("AsuraTelegraphTarget", seen.Id) end -- the blow under way is for them now
	end
	if not target then
		if now - agent.LastSeen > profile.SearchTime then
			Characters.SetSprint(agent.Id, false)
			setMode(agent, "Return", now)
		elseif agent.LastKnown then
			moveTo(agent, agent.LastKnown :: Vector3)
		end
		return
	end

	local distance = apart(agent, self, target)
	fitBody(agent, self)
	local reach = reachOf(agent, f)
	if led and agent.Mode == "Engage" then -- he walks where his own mind sends him
		Characters.SetSprint(agent.Id, false)
		setMode(agent, "Combat", now)
	end
	if agent.Mode == "Engage" then
		Characters.Face(agent.Id, target.Root.Position)
		if stands(agent, self) then
			Characters.StopMoving(agent.Id)
			return
		end
		closeIn(agent, self, target, reach)
		Characters.SetSprint(agent.Id, distance > reach * 3 and f.Stamina > profile.RetreatStamina * 2)
		if distance <= (if agent.Mind then agent.Mind.Spec.Hover + 1 else reach * 1.1) then
			Characters.SetSprint(agent.Id, false)
			setMode(agent, "Combat", now)
		end
		return
	end

	if agent.Mode == "Combat" then
		if not led and distance > (if agent.Mind then agent.Mind.Spec.Hover * (if agent.Mind.Backed then 2.7 else 1.7) else reach * 1.8) then
			if agent.Mind then Tactics.pursue(agent.Mind, f, now) end
			setMode(agent, "Engage", now)
			return
		end
		if agent.Mind then
			tacticsThink(agent, agent.Mind, self, target, now, fired)
		elseif not fired and not reacted then -- never a second warning on the tick the warned blow goes in: it would paint over the first
			decide(agent, self, target, now)
		end
	end
end

local function newAgent(entityId: number, kind: "Mob" | "Boss", definition: string, profile: AIProfile, region: string, essence: number, home: CFrame, patrol: { Vector3 }): Agent
	local fighter = assert(Characters.GetEntity(entityId)).Fighter
	local agent: Agent = {
		Id = entityId,
		Kind = kind,
		Definition = definition,
		SpawnId = nil,
		Region = region,
		Essence = essence,
		Home = home,
		Patrol = patrol,
		PatrolIndex = 1,
		Profile = profile,
		Rng = Random.new(math.abs(entityId) * 7919 + os.time()),
		Mode = if #patrol > 0 then "Patrol" else "Idle",
		ModeSince = Characters.Now(),
		Target = 0,
		LastSeen = -math.huge,
		LastKnown = nil,
		Suspicion = 0,
		NextThink = Characters.Now(),
		PlannedFor = -math.huge,
		DeflectAt = math.huge,
		GuardUntil = -math.huge,
		RecomposeUntil = -math.huge,
		Pending = nil,
		SubmittedThreat = nil,
		ThreatModel = nil,
		ScoreTold = if kind == "Mob" and World.Mobs[definition] and World.Mobs[definition].Reward then {} else nil,
		StrafeSign = 1,
		StrafeUntil = -math.huge,
		ScaleBase = { MaxHP = fighter.MaxHP, PostureCapacity = fighter.PostureCapacity },
		Ledger = DamageShare.new(),
		ScaleSize = 1,
		NextScaleAt = -math.huge,
		Boss = nil,
		AwaitingEntry = false,
		Phase = 1,
		Deathblows = 0,
		Allowed = nil,
		Shockwave = nil,
		TransitionEnd = math.huge,
		NextSpecial = math.huge,
		HoldUntil = -math.huge,
		Pillars = nil,
		Clearance = 0,
		Zone = nil,
		Mind = nil,
		Knots = nil,
	}
	if kind == "Mob" then agent.Mind = mindFor(agent) end
	agents[entityId] = agent
	return agent
end

-------------------------------------------------------------------------------------------------
-- Spawning
-------------------------------------------------------------------------------------------------

-- The overworld ground is written in the background (OverworldService, spawn tiles right after the glade): a mob's
-- first spawn waits, bounded, for the tiles under it so it never falls into the void. Once the site flag is set
-- (and for every respawn) this returns at once without yielding.
local GROUND_TIMEOUT = 300 -- the whole overworld is written ~180 s after boot
local function awaitGround(spawnId: string): boolean
	local entry = World.spawnById(spawnId)
	local map = if Overworld.Active and entry and Overworld.Regions[entry.Region] then Workspace:FindFirstChild(Overworld.Root) else nil
	if not map then
		return true
	end
	local flag = "SiteReady_Spawn_" .. spawnId
	if Overworld.GroundFirst then
		return map:GetAttribute(flag) ~= nil -- a rest never waits for ground far away: WorldService raises this foe once its ground stands
	end
	local deadline = os.clock() + GROUND_TIMEOUT
	while not map:GetAttribute(flag) do
		if os.clock() >= deadline or not map.Parent then
			warn("[AIService] Ground under " .. spawnId .. " never became ready; not spawned.")
			return false
		end
		task.wait(0.1)
	end
	return true
end

function AIService.SpawnMob(spawnId: string): number?
	local born = lifetime
	if not awaitGround(spawnId) or born ~= lifetime then
		return nil
	end
	local entry = World.spawnById(spawnId)
	if not entry then
		warn("[AIService] Unknown spawn " .. spawnId)
		return nil
	end
	local mob = World.Mobs[entry.Mob]
	-- M5-04: a foe that stays down rises only for a player without its flag (held back otherwise).
	local flag, rule = staysDown(entry.Mob)
	-- Its body takes a while to load, and a death or a rest may ask for it again meanwhile: whoever does waits for that one. A second
	-- body would stand beside the first with no row of its own, and nothing would ever put it away.
	while not flag and rising[spawnId] do task.wait() end
	if born ~= lifetime then return nil end
	local existing = spawnAgents[spawnId]
	if existing and agents[existing] and Characters.GetEntity(existing) then
		return existing
	end
	if flag and rule then
		if rising[spawnId] then
			return nil
		end
		if not unclearedNear(flag, entry.Placement.X, entry.Placement.Z, rule.Near, true) then
			held[spawnId] = true
			return nil
		end
		held[spawnId] = nil
	end
	local home = toCFrame(entry.Placement)
	local spec = {
		Name = mob.Name,
		Weapon = mob.Weapon,
		CFrame = home,
		Stats = mob.Stats,
		Definition = mob.Id,
		BodyColor = mob.BodyColor,
		-- Ordinary: no one-time Reward (the Bell Warden and the guard captains carry one). A finisher kills it outright.
		Ordinary = (mob :: any).Reward == nil,
	}
	rising[spawnId] = true
	local ok, result = pcall(Characters.SpawnEnemy, spec)
	rising[spawnId] = nil -- never sticks, whatever went wrong
	if flag and (not ok or not result) then
		-- M5-04: a failed rise (an error or no rig) leaves it held, so the sweep tries again.
		if not ok then
			warn("[AIService] " .. spawnId .. " could not rise: " .. tostring(result))
		end
		held[spawnId] = true
		return nil
	end
	if not ok then error(result, 0) end
	local id: number? = result
	if not id then
		return nil
	end
	if mob.Scale and mob.Scale ~= 1 then
		Characters.ScaleEnemy(id, mob.Scale)
	end
	local patrol: { Vector3 } = {}
	for _, point in entry.Patrol do
		table.insert(patrol, Vector3.new(point.X, point.Y, point.Z))
	end
	local agent = newAgent(id, "Mob", mob.Id, mob.AI, entry.Region, Progression.regionEssence(mob.Essence, entry.Region), home, patrol)
	agent.SpawnId = spawnId
	agent.Knots = GuardRoster.newKnots(mob.Knots)
	armKnots(agent)
	local spawned = Characters.GetEntity(id)
	if spawned then
		spawned.Model:SetAttribute("AsuraSpawn", spawnId) -- lets clients voice one named foe (QuestRules.Guard)
	end
	-- Only the old corridor leashes its foes to layout zones (batches 15-21); the overworld spawns have none.
	if World.Regions.DesecratedMonastery then
		local zoneId = Zones.Spawns[spawnId]
		agent.Zone = if zoneId then Zones.get(zoneId) else Campaign.zoneForSpawn(spawnId) :: any
	end
	spawnAgents[spawnId] = id
	return id
end

-- Studio only (FoeTrial): one foe at `home`. It pays nothing.
local TRIAL_WAIT, TRIAL_NEAR = 2, 12 -- seconds, studs
function AIService.SpawnTrial(mobId: string, home: CFrame, name: string): number?
	local mob = World.Mobs[mobId]
	if not game:GetService("RunService"):IsStudio() or not mob then return nil end
	local id = Characters.SpawnEnemy({ Name = name, Weapon = mob.Weapon, CFrame = home, Stats = mob.Stats, Definition = mob.Id, BodyColor = mob.BodyColor,
		Ordinary = (mob :: any).Reward == nil })
	if not id then return nil end
	local agent = newAgent(id, "Mob", mob.Id, mob.AI, "", 0, home, {})
	agent.AwaitingEntry = true -- he stands for a breath: whoever typed the command has their hands on the keys again
	task.spawn(function()
		local till, near = os.clock() + TRIAL_WAIT, false
		while os.clock() < till and agent.AwaitingEntry and not near do -- walked up to, he does not stand there to be struck
			task.wait(0.1)
			for _, e in Characters.Entities() do
				near = near or e.Kind == "Player" and flat(e.Root.Position - home.Position).Magnitude < TRIAL_NEAR
			end
		end
		agent.AwaitingEntry = false
		table.clear(sheltered) -- typed beside the altar after a death, its shelter would keep him standing there
	end)
	return id
end

function AIService.ResetMob(spawnId: string): boolean
	local id = spawnAgents[spawnId]
	local agent = if id then agents[id] else nil
	if not id or not agent or not Characters.GetEntity(id) then
		return false
	end
	-- M5-04: a rest with no player without its flag near takes a foe that stays down down, instead of resetting it.
	local flag, rule = staysDown(agent.Definition)
	if flag and rule and not mayStay(agent, flag, rule) then
		putDown(spawnId, id)
		return true
	end
	Characters.SetGuard(id, false)
	calm(agent, (Characters.GetEntity(id) :: Entity).Fighter, Characters.Now())
	Characters.Teleport(id, agent.Home)
	Characters.RestoreFighter(id)
	armKnots(agent)
	agent.Target = 0
	agent.Pending = nil
	agent.Shockwave = nil
	agent.SubmittedThreat = nil
	clearThreat(agent)
	agent.NextSpecial = math.huge
	agent.DeflectAt = math.huge
	agent.PatrolIndex = 1
	setMode(agent, if #agent.Patrol > 0 then "Patrol" else "Idle", Characters.Now())
	return true
end

-- Respawns every non-boss mob in a region. Engaged mobs can be left alone so another player's
-- fight is not reset underneath them; a mob whose fight was with `freed` (the player who just died) or
-- with no one any more is not someone else's fight, and goes home (Windows acceptance: the Cloister monk and
-- swordsman waited at the altar for the respawn and killed the player twice more).
function AIService.RespawnRegion(region: string, skipEngaged: boolean, freed: number?)
	for _, entry in World.Spawns do
		if entry.Region == region then
			local id = spawnAgents[entry.Id]
			local agent = if id then agents[id] else nil
			local entity = if id then Characters.GetEntity(id) else nil
			if agent and entity and entity.Fighter.State ~= "KO" then
				local engaged = (agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "StanceBroken")
					and agent.Target ~= 0 and agent.Target ~= freed
				if not (skipEngaged and engaged) then
					AIService.ResetMob(entry.Id)
				end
			else
				if id and entity then
					Characters.DespawnEnemy(id)
				end
				spawnAgents[entry.Id] = nil
				AIService.SpawnMob(entry.Id)
			end
		end
	end
end

local function spawnBoss(bossId: string, awaitingEntry: boolean): number?
	if bossSpawns[bossId] then return nil end
	local boss = World.Bosses[bossId]
	if not boss then
		warn("[AIService] Unknown boss " .. bossId)
		return nil
	end
	local storm = if workspace:GetAttribute("AsuraSkarnStorm") == true then (boss :: any).Storm else nil -- Skarn as the weather itself (BossRoster)
	if storm then
		boss = table.clone(boss)
		boss.Phases = { storm }
	end
	local spawn = {}
	bossSpawns[bossId] = spawn
	local opening = boss.Phases[1]
	local home = toCFrame(boss.Spawn)
	local id = Characters.SpawnEnemy({
		Name = boss.Name,
		Weapon = opening.Weapon,
		CFrame = home,
		Stats = opening.Stats,
		Definition = boss.Id,
		BodyColor = boss.BodyColor,
		Boss = true,
	})
	if bossSpawns[bossId] ~= spawn then
		if id then Characters.DespawnEnemy(id) end
		return nil
	end
	if not id then
		bossSpawns[bossId] = nil
		return nil
	end
	local agent = newAgent(id, "Boss", boss.Id, opening.AI, boss.Region, boss.Essence, home, {})
	agent.Boss = boss
	-- A boss whose clips plant its feet names its own top speed and turn rate (BossRoster); most name neither.
	local moveCap, turnRate, neutralTurn = (boss :: any).MoveSpeedCap, (boss :: any).TurnRate, (boss :: any).NeutralTurnRate
	if moveCap or turnRate or neutralTurn or (boss :: any).Colossal then
		Characters.SetMotionLimits(id, moveCap, turnRate, (boss :: any).Colossal == true, neutralTurn, (boss :: any).MotionRamp, (boss :: any).StopRamp)
	end
	bossLedgers[bossId] = agent.Ledger
	agent.AwaitingEntry = awaitingEntry
	if not awaitingEntry then agent.Mode = "Engage" end
	agent.Pillars = Bodies.pillars(boss)
	local hull = (Bodies.Hulls :: any)[boss.Archetype]
	agent.Clearance = if hull then hull[3] * 0.5 * (boss.Scale or 1) + 0.5 else 0

	local entity = Characters.GetEntity(id)
	if entity then
		if awaitingEntry then
			-- Shen appears before the lake can support him. Use the combat lock until entry starts.
			entity.Root.Anchored = true
			Characters.Cinematic(id, math.huge)
			entity.Model:SetAttribute("AsuraBossAwaiting", true)
		end
		applyPhase(agent, boss, 1, entity)
		entity.Model:SetAttribute("AsuraBossTitle", boss.Title)
		entity.Model:SetAttribute("AsuraEncounter", boss.Id)
		entity.Model:SetAttribute("AsuraStorm", if storm then true else nil)
		BossAppearance.apply(entity.Model, boss.Archetype, boss.Scale)
		if boss.Id == "AzureWyrm" then
			local size = boss.Arena.Size
			entity.Model:SetAttribute("AsuraBossMotionRange", math.sqrt(size.X ^ 2 + size.Z ^ 2) + 60)
			if awaitingEntry then
				local rest: { [Weld | Bone]: CFrame } = {}
				foldWyrmAttire(entity.Model, rest)
				agent.WyrmRest = rest
			end
		end
		if awaitingEntry then
			local stand = entity.Humanoid.HipHeight + entity.Root.Size.Y * 0.5
			local floorLift = if boss.Id == "AzureWyrm" or (boss :: any).Away then 1 else 0
			Characters.Teleport(id, home + Vector3.yAxis * (stand - 3 + floorLift))
		end
	end
	local members = { id }
	local partner = boss.Partner
	if partner then
		local partnerId = Characters.SpawnEnemy({ Name = partner.Name, Weapon = partner.Weapon, CFrame = home * CFrame.new(16, 0, 0),
			Stats = partner.Stats, Definition = boss.Id, BodyColor = { 100, 88, 68 }, Boss = true })
		if bossSpawns[bossId] ~= spawn or not partnerId then
			if bossSpawns[bossId] == spawn then bossSpawns[bossId] = nil end
			agents[id] = nil
			Characters.DespawnEnemy(id)
			if partnerId then Characters.DespawnEnemy(partnerId) end
			return nil
		end
		local partnerBoss = table.clone(boss)
		local partnerPhase = table.clone(opening)
		partnerPhase.Weapon, partnerPhase.Stats, partnerPhase.Attacks = partner.Weapon, partner.Stats, partner.Attacks
		partnerPhase.AI = table.clone(opening.AI)
		partnerPhase.AI.Aggression, partnerPhase.AI.GuardChance, partnerPhase.AI.DeflectChance = 0.5, 0.95, 0.05
		partnerPhase.AttackInterval = 4
		partnerBoss.Phases, partnerBoss.Partner = { partnerPhase }, nil
		;(partnerBoss :: any).StepIn = (partner :: any).StepIn -- his own blade's, not his brother's
		local ally = newAgent(partnerId, "Boss", boss.Id, partnerPhase.AI, boss.Region, 0, home * CFrame.new(16, 0, 0), {})
		ally.Boss, ally.Mode, ally.Ledger = partnerBoss, "Engage", agent.Ledger
		local partnerEntity = Characters.GetEntity(partnerId)
		if partnerEntity then
			applyPhase(ally, partnerBoss, 1, partnerEntity)
			partnerEntity.Model:SetAttribute("AsuraEncounter", boss.Id)
			BossAppearance.apply(partnerEntity.Model, "IronBull", partner.Scale)
			Characters.SetMotionLimits(partnerId, nil, nil, true) -- at his height a blow from his own shoulder passes over a player's head
		end
		table.insert(members, partnerId)
	end
	bossSpawns[bossId] = nil
	bossAgents[bossId] = id
	BossDuo.register(boss, members)
	return id
end

function AIService.PreviewBoss(bossId: string): number?
	local boss = World.Bosses[bossId]
	if not boss or boss.Partner then return nil end
	-- The prior KO corpse can finish its dissolve while a new summon waits.
	return BossDuo.alive(bossId) or spawnBoss(bossId, true)
end

-- The gate has closed behind them and he sets out (WorldService, FogGate.Meet): he only walks, no blow of theirs hurts him yet, and SpawnBoss begins
-- the fight itself. A boss without such a walk stands and waits for that as before.
function AIService.StalkBoss(bossId: string, participants: { number })
	local id = BossDuo.alive(bossId)
	local agent, entity = if id then agents[id] else nil, if id then Characters.GetEntity(id) else nil
	if not id or not agent or not entity or not agent.AwaitingEntry or not agent.Boss or not BossTactics.stalks(agent.Boss) then return end
	AIService.SetBossTargets(bossId, participants)
	Characters.Cinematic(id, 0)
	entity.Fighter.InvulnerableUntil = math.huge
	entity.Root.Anchored = false
	BossMotion.own(entity.Root)
	entity.Model:SetAttribute("AsuraBossAwaiting", nil) -- they can lock on to him
	agent.Stalks = true
end

local arrivalSeen: { [number]: boolean } = {} -- players who have watched Skarn's arrival on this server

function AIService.SpawnBoss(bossId: string, participants: { number }?): number?
	local id = BossDuo.alive(bossId)
	local waiting = if id then agents[id] else nil
	local stalked = waiting ~= nil and waiting.Stalks == true
	local body = if id then Characters.GetEntity(id) else nil
	if waiting and waiting.AwaitingEntry and body and (World.Bosses[bossId] :: any).Storm
		and (body.Model:GetAttribute("AsuraStorm") == true) ~= (workspace:GetAttribute("AsuraSkarnStorm") == true) then
		AIService.DespawnBoss(bossId) -- the switch was turned while he slept in his court: he rises as the fight it now asks for
		id = nil
	end
	if id then
		local agent, entity = agents[id], Characters.GetEntity(id)
		if not agent or not agent.AwaitingEntry or not entity then return id end
		agent.AwaitingEntry, agent.Stalks = false, nil
		if agent.WyrmRest then
			for joint, frame in agent.WyrmRest do
				if not joint.Parent then continue end
				if joint:IsA("Weld") then joint.C0 = frame else joint.CFrame = frame end
			end
			agent.WyrmRest, agent.WyrmRestSkin = nil, nil
		end
		setMode(agent, "Engage", Characters.Now())
		if stalked then entity.Fighter.InvulnerableUntil = Characters.Now() else Characters.Cinematic(id, 0) end -- he does not break his step
		entity.Root.Anchored = false
		BossMotion.own(entity.Root)
		entity.Model:SetAttribute("AsuraBossAwaiting", nil)
	else
		if bossSpawns[bossId] then return nil end
		if bossAgents[bossId] then AIService.DespawnBoss(bossId) end
		id = spawnBoss(bossId, false)
		if not id then return nil end
	end
	local boss = World.Bosses[bossId]
	local members = BossDuo.members(bossId)
	if participants then AIService.SetBossTargets(bossId, participants) end
	-- Entry handoff: everyone locked and protected through the framing shot and the camera's return.
	local body = Characters.GetEntity(id)
	local arrival = if body and participants
		then Arrival.from(boss.Id, body.Model:GetAttribute("AsuraBossAnimation_" .. Arrival.Key) ~= nil, participants, arrivalSeen) else nil
	-- After his walk nobody's camera or hands are taken: he stands before them already.
	local shot = if participants and #participants > 0 and not stalked then (if arrival then Arrival.Shot - arrival else HandoffRules.shot("Intro")) else nil
	if participants and shot then Handoff.begin(boss.Id, "Intro", participants, members, shot) end
	if arrival and participants then
		for _, userId in participants do arrivalSeen[userId] = true end
	end
	Characters.Cue("BossIntro", id, { boss = boss.Id, title = boss.Title, phase = 1, name = boss.Phases[1].Name, members = members, participants = participants,
		roar = if arrival then Characters.Now() + Arrival.Times.Roar - arrival else nil, -- one server time for the scene and his storm
		quiet = BossTactics.quiet(boss), arrival = arrival, shot = shot })
	return id
end

-- Holds a boss's actors still until `untilTime` (+ half the readable lead) and keeps their first
-- scheduled attack after it; EncounterHandoff calls this through SetHolder.
function AIService.Hold(bossId: string, untilTime: number)
	for _, id in BossDuo.members(bossId) do
		local agent = agents[id]
		if agent then
			agent.HoldUntil = untilTime + (if BossTactics.stalks(World.Bosses[bossId], agent.Phase) then 0 else HandoffRules.Lead * 0.5) -- Anselm's own mind walks from the first moment, and keeps the lead itself
			BossTactics.hold(id, untilTime)
		end
	end
end
Handoff.SetHolder(AIService.Hold)

function AIService.SetFirstTime(ask: (userId: number, scene: string) -> boolean)
	firstTime = ask
end

function AIService.SetBossTargets(bossId: string, participants: { number })
	for _, id in BossDuo.members(bossId) do
		local agent = agents[id]
		if not agent then continue end
		-- Rewritten in place, never replaced: an attack or hazard in flight holds this same table, so a player who
		-- leaves the fight is out of reach of every hit it has yet to resolve.
		local allowed: { [number]: boolean } = agent.Allowed or {}
		table.clear(allowed)
		for _, participant in participants do allowed[participant] = true end
		agent.Allowed = allowed
		if agent.Target ~= 0 and not allowed[agent.Target] then agent.Target = 0 end
	end
end

function AIService.DespawnBoss(bossId: string)
	bossSpawns[bossId] = nil
	local members = table.clone(BossDuo.members(bossId))
	Handoff.forget(bossId)
	BossDuo.forget(bossId)
	bossAgents[bossId] = nil
	if bossId == "AzureWyrm" then
		for _, id in members do BossAttacks.cancel(id) end
	end
	for _, id in members do
		if BossTactics.leads(id) then BossTactics.reset(id) end
		agents[id] = nil; Characters.DespawnEnemy(id)
	end
end

function AIService.GetBossEntity(bossId: string): number?
	return BossDuo.alive(bossId)
end

function AIService.IsBossPresent(bossId: string): boolean
	return BossDuo.present(bossId)
end

function AIService.GetAgent(entityId: number): AgentInfo?
	local agent = agents[entityId]
	if not agent then
		return nil
	end
	return { Kind = agent.Kind, Definition = agent.Definition, SpawnId = agent.SpawnId, Region = agent.Region, Essence = agent.Essence, Ledger = agent.Ledger }
end

-- M2-03 (creator, 3 Dec): has this player taken at least a tenth of the foe's health? An unknown foe earns nothing.
function AIService.Earned(entityId: number, userId: number, killerId: number?): boolean
	local agent = agents[entityId]
	return agent ~= nil and agent.Ledger:earned(userId, killerId)
end

-- The boss fight's ledger, kept after the boss falls until it spawns again.
function AIService.BossLedger(bossId: string): DamageShare.Ledger?
	return bossLedgers[bossId]
end

function AIService.GetMode(entityId: number): Mode?
	local agent = agents[entityId]
	return if agent then agent.Mode else nil
end

-- True while any agent is actively fighting or chasing this player (blocks resting at an altar).
-- Shelters a player at an altar (see isSheltered); called after a rest and on respawn there.
function AIService.Shelter(playerId: number, x: number, z: number, radius: number)
	sheltered[playerId] = { X = x, Z = z, Radius = radius }
end

function AIService.IsHunting(playerId: number): boolean
	for _, agent in agents do
		if agent.Target == playerId and (agent.Mode == "Engage" or agent.Mode == "Combat" or agent.Mode == "Cinematic") then
			return true
		end
	end
	return false
end

-- M5-04: WorldService's check, "does this player hold this defeat flag?" (nil: every foe rises as before).
function AIService.SetStaysDownCheck(check: ((userId: number, flag: string) -> boolean)?)
	holdsFlag = check
end

function AIService.OnBossDefeated(listener: (bossId: string, entityId: number) -> ()): () -> ()
	table.insert(bossListeners, listener)
	return function()
		local index = table.find(bossListeners, listener)
		if index then
			table.remove(bossListeners, index)
		end
	end
end

-------------------------------------------------------------------------------------------------
-- Lifecycle
-------------------------------------------------------------------------------------------------

local function onEvent(event: Combat.Event, point: Vector3?)
	if point and (event.Kind == "Hit" or event.Kind == "DeflectSpark" or event.Kind == "Block" or event.Kind == "CounterHit" or event.Kind == "GuardBreak") then
		table.insert(noises, { Position = point, Time = Characters.Now(), Source = event.Source, Target = event.Target })
		if #noises > 32 then
			table.remove(noises, 1)
		end
	end
	local victim = agents[event.Target]
	if victim and victim.AwaitingEntry and not victim.Boss then victim.AwaitingEntry = false end -- a trial foe struck from afar wakes
	if not victim or victim.AwaitingEntry then
		return
	end
	if DamageShare.COUNTED[event.Kind] then -- M2-03: each player's share of the health taken off this foe
		local by = Characters.GetEntity(event.Source)
		victim.Ledger:record(event.Kind, event.Source, event.Value, by ~= nil and by.Kind == "Player")
		scoreAnnounce(victim, by)
	end
	-- Guards (GuardRoster, EX-01, EX-03): a finish takes a knot, and so does the first strike of a player the
	-- guard has not seen. The mode read here is from before this hit; the engage below comes after.
	local knots = victim.Knots
	local struck = if knots then Characters.GetEntity(victim.Id) else nil
	if knots and struck then
		local before = knots.Left
		if event.Kind == "Deathblow" then
			local by = Characters.GetEntity(event.Source)
			if GuardRoster.takeKnot(knots, struck.Fighter) == "Rise" and by and isTargetable(victim, by) then
				-- It stands again facing its finisher. Without this, a guard that never saw who broke it has no target
				-- when it rises, walks "home" (it is home) and re-arms both knots (M1-03 Studio probe, v276).
				victim.Target, victim.LastSeen, victim.LastKnown = by.Id, Characters.Now(), by.Root.Position
				GuardRoster.sighted(knots)
			end
		elseif event.Kind == "Hit" or event.Kind == "CounterHit" or event.Kind == "Armored" then
			-- Armored: a strike the guard's poise shrugged off still landed, so it still opens the fight.
			local by = Characters.GetEntity(event.Source)
			if by and by.Kind == "Player" then
				local distance = (by.Root.Position - struck.Root.Position).Magnitude
				GuardRoster.opener(knots, struck.Fighter, GuardRoster.quiet(victim.Mode, victim.Target, by.Id, distance))
			end
		elseif event.Kind == "KO" then
			knots.Left = 0
		end
		if knots.Left ~= before then
			struck.Model:SetAttribute(GuardRoster.KnotAttribute, knots.Left)
		end
	end
	if victim.Boss and (event.Kind == "Hit" or event.Kind == "CounterHit") then
		-- Cosmetic: which way the blow came from, for the flinch and the cloth (BossAnimations, BossCloth). The mark changes even if the side does not.
		local struck, by = Characters.GetEntity(victim.Id), Characters.GetEntity(event.Source)
		if struck and by then
			local from = by.Root.Position - struck.Root.Position
			local flat = Vector3.new(from.X, 0, from.Z)
			if flat.Magnitude > 1e-3 then
				struck.Model:SetAttribute("AsuraHitFrom", flat.Unit)
			else
				local look = struck.Root.CFrame.LookVector
				local fallback = Vector3.new(look.X, 0, look.Z)
				struck.Model:SetAttribute("AsuraHitFrom", if fallback.Magnitude > 1e-3 then fallback.Unit else Vector3.zAxis)
			end
			struck.Model:SetAttribute("AsuraHitMark", ((struck.Model:GetAttribute("AsuraHitMark") or 0) :: number + 1) % 1000)
		end
	end
	if event.Kind == "Deathblow" and victim.Boss then
		victim.Deathblows += 1
		local e = Characters.GetEntity(victim.Id)
		local final = e ~= nil and e.Fighter.PendingKO
		for _, member in BossDuo.members(victim.Boss.Id) do
			local other = Characters.GetEntity(member)
			if member ~= victim.Id and other and other.Fighter.State ~= "KO" then final = false end
		end
		if final and BossDuo.claimFinish(victim.Boss.Id) then Characters.Cue("BossFinish", victim.Id, { boss = victim.Boss.Id })
		elseif not final then
			-- A deathblow the boss survives. `phaseBreak` says it tips him into his next phase, by the same test the phase
			-- change itself uses on his next think (VFX kit: the heavier impact frame belongs to a phase break).
			local fraction = if e then e.Fighter.ActiveHP / math.max(e.Fighter.MaxHP, 1) else 1
			Characters.Cue("BossDeathblow", victim.Id, { boss = victim.Boss.Id, phase = victim.Phase, by = event.Source,
				phaseBreak = World.phaseFor(victim.Boss, victim.Phase, fraction, victim.Deathblows) > victim.Phase })
		end
	elseif (event.Kind == "Hit" or event.Kind == "CounterHit") and victim.Mode ~= "Combat" and victim.Mode ~= "Cinematic" then
		local source = Characters.GetEntity(event.Source)
		sheltered[event.Source] = nil -- striking a foe (a spell included) ends the altar shelter
		if source and isTargetable(victim, source) then
			victim.Target = source.Id
			victim.LastSeen = Characters.Now()
			victim.LastKnown = source.Root.Position
			setMode(victim, "Engage", Characters.Now())
		end
	elseif event.Kind == "KO" then
		setMode(victim, "Dead", Characters.Now())
		local boss = victim.Boss
		if boss and boss.Id == "AzureWyrm" then BossAttacks.cancel(victim.Id) end
		if boss and BossTactics.leads(victim.Id) then BossTactics.reset(victim.Id) end -- his lights and what he has opened in the lake go with him
		local won, oath = false, nil
		if boss then won, oath = BossDuo.onKO(boss.Id, victim.Id) end
		if boss and oath then
			local participants: { number } = {}
			local allowed: { [number]: boolean } = victim.Allowed or {}
			for id in allowed do table.insert(participants, id) end
			Handoff.begin(boss.Id, "Enrage", participants)
		end
		if boss and won then

			for _, listener in table.clone(bossListeners) do
				local ok, problem = pcall(listener, boss.Id, victim.Id)
				if not ok then
					warn("[AIService] Boss listener failed: " .. tostring(problem))
				end
			end
		end
	end
end

local function onRemoved(id: number, _kind: Characters.EntityKind)
	ignoreDirty = true
	local agent = agents[id]
	if not agent then
		return
	end
	clearThreat(agent)
	scoreRelease(agent)
	BossTactics.reset(id)
	agents[id] = nil
	if agent.SpawnId and spawnAgents[agent.SpawnId] == id then
		spawnAgents[agent.SpawnId] = nil
	end
	local boss = agent.Boss
	if boss and bossAgents[boss.Id] == id then
		bossAgents[boss.Id] = BossDuo.alive(boss.Id)
	end
end

local function onAdded(id: number, kind: Characters.EntityKind)
	ignoreDirty = true
	if kind ~= "Enemy" or agents[id] then
		return
	end
	-- Hand-placed tagged models carry a Definition attribute naming a mob archetype.
	task.defer(function()
		if agents[id] then
			return
		end
		local e = Characters.GetEntity(id)
		if not e then
			return
		end
		local definition = e.Definition
		local mob = if definition then World.Mobs[definition] else nil
		if not mob then
			return
		end
		Characters.ApplyStats(id, mob.Stats, true)
		local position = e.Root.Position
		local region = World.regionAt(position.X, position.Y, position.Z) or "DesecratedMonastery"
		local agent = newAgent(id, "Mob", mob.Id, mob.AI, region, Progression.regionEssence(mob.Essence, region), e.Root.CFrame, {})
		agent.Knots = GuardRoster.newKnots(mob.Knots)
		armKnots(agent)
	end)
end

function AIService.Start()
	assert(not running, "AIService already started")
	running = true
	table.insert(disconnectors, Characters.OnStep(function(now: number, _dt: number)
		partyMembers = nil
		for i = #noises, 1, -1 do
			if now - noises[i].Time > NOISE_LIFETIME then
				table.remove(noises, i)
			end
		end
		for _, agent in agents do
			update(agent, now)
			if not agent.Boss then
				local self = Characters.GetEntity(agent.Id)
				syncThreat(agent, self, now)
				local target = if self and agent.Target ~= 0 then Characters.GetEntity(agent.Target) else nil
				local distance = if self and target then flat(target.Root.Position - self.Root.Position).Magnitude else math.huge
				Characters.SetPace(agent.Id, (if agent.Mind and self then Tactics.pace(agent.Mind, self.Fighter, agent.Pending ~= nil and agent.Pending.Run == true) else nil) or Spacing.pace(agent.Mode, distance, if self then reachOf(agent, self.Fighter) else 1))
			end
			if agent.Boss then
				-- the server owns every boss root (BossMotion.holdOwner counts any catch in AsuraOwnerReasserts)
				local self = Characters.GetEntity(agent.Id)
				if self then BossMotion.holdOwner(self) end
			end
		end
		if holdsFlag and now >= nextSettle then -- M5-04
			nextSettle = now + SETTLE_INTERVAL
			settleStaysDown()
		end
	end))
	table.insert(disconnectors, Characters.Subscribe(tacticsEvent))
	table.insert(disconnectors, Characters.Subscribe(onEvent))
	table.insert(disconnectors, Characters.OnEntityRemoved(onRemoved))
	table.insert(disconnectors, Characters.OnEntityAdded(onAdded))
	-- A respawn binds a new body to the same entity; the sight ray must ignore it, not hit it.
	table.insert(disconnectors, Characters.OnCharacterSpawned(function() ignoreDirty = true end))
end

function AIService.Destroy()
	lifetime += 1
	table.clear(bossSpawns)
	for bossId in table.clone(bossAgents) do AIService.DespawnBoss(bossId) end
	running = false
	partyMembers = nil
	for _, disconnect in disconnectors do
		disconnect()
	end
	table.clear(disconnectors)
	for id, agent in agents do
		clearThreat(agent)
		Characters.DespawnEnemy(id)
	end
	table.clear(agents)
	table.clear(spawnAgents)
	table.clear(bossAgents)
	table.clear(noises)
	table.clear(held)
	table.clear(rising)
	nextSettle = -math.huge
end

return AIService
